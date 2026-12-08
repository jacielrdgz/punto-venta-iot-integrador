// ==========================================================================
// PUNTO DE VENTA - ESP32
//   Acceso con tarjeta RFID (RC522) validada contra la base de datos del
//   backend, cierre automático por ausencia (HC-SR04) y telemetría + control
//   remoto por ThingsBoard Cloud (MQTT).
//
//   Flujo:
//     Tarjeta -> ESP32 -> POST /login_uid (backend) -> la app inicia sesión (Pusher)
//                      -> respuesta "ok": LED verde | otra: LED rojo
//     HC-SR04 -> ESP32 -> POST /presencia/actualizar -> la app cierra en 15 min
//     ESP32  <-> ThingsBoard (telemetría + RPC "buzzer" / "ledAmarillo" desde la app)
//
//   Librerías (Gestor de librerías del IDE de Arduino):
//     - MFRC522        (GithubCommunity)
//     - PubSubClient   (Nick O'Leary)
//     - ArduinoJson    (Benoit Blanchon, v6 o v7)
//   Placa: "ESP32 Dev Module" (paquete esp32 de Espressif).
// ==========================================================================

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>
#include <SPI.h>
#include <MFRC522.h>

// Compatible con ArduinoJson v6 y v7 (v6 necesita tamaño fijo).
#if ARDUINOJSON_VERSION_MAJOR >= 7
using Doc = JsonDocument;
#else
struct Doc : DynamicJsonDocument {
  Doc() : DynamicJsonDocument(1024) {}
};
#endif

// ==========================================================================
// CONFIGURACIÓN DE RED Y NUBE
//   WiFi, LOGIN_UID_TOKEN, estación y token de ThingsBoard van en secrets.h
//   (no se sube a GitHub). Copia secrets_example.h como secrets.h y llénalo.
// ==========================================================================
#include "secrets.h"

// ---------- RC522 - SPI ----------
#define RC522_SS    5
#define RC522_RST   27
#define RC522_SCK   18
#define RC522_MISO  19
#define RC522_MOSI  23

// ---------- SENSOR HC-SR04 ----------
#define TRIG_PIN 25
#define ECHO_PIN 26

// ---------- INDICADORES / ACTUADORES ----------
#define LED_GREEN  12
#define LED_RED    14
#define LED_YELLOW 13  // controlado desde la app vía ThingsBoard (ajusta el pin si es otro)
#define BUZZER_PIN 33

// ---------- CONFIGURACIÓN ----------
const float DISTANCIA_PRESENCIA_CM = 80.0;
const unsigned long TIEMPO_AUSENCIA_MS = 15UL * 60UL * 1000UL;  // 15 min, igual que la app
const unsigned long CONFIRMAR_CAMBIO_MS = 2000;     // filtra lecturas sueltas del sensor
const unsigned long INTERVALO_MEDICION_MS = 200;
const unsigned long INTERVALO_TELEMETRIA_MS = 10000; // telemetría periódica
const unsigned long REINTENTO_RED_MS = 5000;

const int BUZZER_FREQ_HZ = 2000;
const int BUZZER_DUTY = 10;

// ---------- ESTADO ----------
MFRC522 rfid(RC522_SS, RC522_RST);
WiFiClient tbNet;
PubSubClient mqtt(tbNet);

bool sesionActiva = false;
String uidActual = "";
String cajeroActual = "";

bool presente = true;              // estado ya confirmado (filtrado)
bool lecturaPresente = true;       // última lectura cruda
unsigned long cambioDesde = 0;     // desde cuándo la lectura cruda difiere del estado
unsigned long ausenteDesde = 0;
float ultimaDistancia = -1;

unsigned long ultimaMedicion = 0;
unsigned long ultimaTelemetria = 0;
unsigned long ultimoIntentoWifi = 0;
unsigned long ultimoIntentoMqtt = 0;
unsigned long ultimoChequeoRfid = 0;

// ==========================================================================
// BUZZER
// ==========================================================================
void buzzerInit() {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  ledcAttach(BUZZER_PIN, BUZZER_FREQ_HZ, 8);
  ledcWrite(BUZZER_PIN, 0);
#else
  ledcSetup(0, BUZZER_FREQ_HZ, 8);
  ledcAttachPin(BUZZER_PIN, 0);
  ledcWrite(0, 0);
#endif
}

void buzzerWrite(int duty) {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  ledcWrite(BUZZER_PIN, duty);
#else
  ledcWrite(0, duty);
#endif
}

void pitidos(int veces, unsigned long ms = 120, unsigned long pausa = 120) {
  for (int i = 0; i < veces; i++) {
    buzzerWrite(BUZZER_DUTY);
    delay(ms);
    buzzerWrite(0);
    if (i < veces - 1) delay(pausa);
  }
}

// ==========================================================================
// WIFI Y THINGSBOARD (MQTT)
// ==========================================================================
// En setup espera hasta 10 s; en loop solo reintenta sin bloquear la lectura de tarjetas.
void conectarWifi(bool esperar = false) {
  if (WiFi.status() == WL_CONNECTED) return;
  if (!esperar) {
    if (millis() - ultimoIntentoWifi >= REINTENTO_RED_MS * 6) {
      ultimoIntentoWifi = millis();
      Serial.println("[WIFI] Reintentando conexión...");
      WiFi.reconnect();
    }
    return;
  }
  ultimoIntentoWifi = millis();
  Serial.printf("[WIFI] Conectando a %s...\n", WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  unsigned long inicio = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - inicio < 10000) delay(250);
  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("[WIFI] Conectado. IP: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("[WIFI] Sin conexión, se reintentará.");
  }
}

void publicar(const char* topic, JsonDocument& doc) {
  if (!mqtt.connected()) return;
  char buffer[384];
  size_t n = serializeJson(doc, buffer, sizeof(buffer));
  mqtt.publish(topic, (const uint8_t*)buffer, n, false);
}

void enviarTelemetria(const char* evento = nullptr) {
  Doc doc;
  doc["sesion_activa"] = sesionActiva;
  doc["presente"] = presente;
  if (ultimaDistancia > 0) doc["distancia_cm"] = ultimaDistancia;
  doc["led_amarillo"] = digitalRead(LED_YELLOW) == HIGH;
  doc["rssi"] = WiFi.RSSI();
  if (uidActual.length()) doc["uid"] = uidActual;
  if (evento) {
    doc["evento"] = evento;
    // Claves del dashboard: solo cuando se pasa una tarjeta, así el "RFID Scan Log"
    // registra un renglón por escaneo y no se repite con la telemetría periódica.
    bool concedido = !strcmp(evento, "acceso_concedido");
    if (concedido || !strcmp(evento, "acceso_denegado")) {
      doc["access_granted"] = concedido;
      String conEspacios;  // "6E 5B 4B 5E"
      for (unsigned int i = 0; i < uidActual.length(); i += 2) {
        if (i) conEspacios += ' ';
        conEspacios += uidActual.substring(i, i + 2);
      }
      doc["last_uid"] = conEspacios;
    }
  }
  publicar("v1/devices/me/telemetry", doc);
}

void responderRpc(const String& id, JsonDocument& resp) {
  String topic = "v1/devices/me/rpc/response/" + id;
  char buffer[256];
  size_t n = serializeJson(resp, buffer, sizeof(buffer));
  mqtt.publish(topic.c_str(), (const uint8_t*)buffer, n, false);
}

// Comandos que la app manda a través de ThingsBoard (RPC):
//   {"method":"buzzer","params":{"veces":2}}
//   {"method":"ledAmarillo","params":true}
//   {"method":"getEstado","params":{}}
void alRecibirMqtt(char* topic, byte* payload, unsigned int length) {
  String t = topic;
  if (!t.startsWith("v1/devices/me/rpc/request/")) return;
  String id = t.substring(strlen("v1/devices/me/rpc/request/"));

  Doc req;
  if (deserializeJson(req, payload, length)) return;
  String metodo = req["method"] | "";
  Serial.printf("[RPC] %s\n", metodo.c_str());

  Doc resp;
  if (metodo == "buzzer") {
    int veces = req["params"]["veces"] | 1;
    pitidos(constrain(veces, 1, 5), 200, 150);
    resp["ok"] = true;
  } else if (metodo == "ledAmarillo") {
    bool encender = req["params"].is<bool>() ? req["params"].as<bool>() : (req["params"]["on"] | false);
    digitalWrite(LED_YELLOW, encender ? HIGH : LOW);
    resp["led_amarillo"] = encender;
  } else if (metodo == "getEstado") {
    resp["sesion_activa"] = sesionActiva;
    resp["presente"] = presente;
    resp["distancia_cm"] = ultimaDistancia;
    resp["led_amarillo"] = digitalRead(LED_YELLOW) == HIGH;
  } else {
    resp["error"] = "metodo desconocido";
  }
  responderRpc(id, resp);
  enviarTelemetria("rpc");
}

void conectarMqtt() {
  if (WiFi.status() != WL_CONNECTED || mqtt.connected()) return;
  if (millis() - ultimoIntentoMqtt < REINTENTO_RED_MS && ultimoIntentoMqtt != 0) return;
  ultimoIntentoMqtt = millis();
  Serial.print("[TB] Conectando a ThingsBoard... ");
  // ThingsBoard: el access token del dispositivo va como usuario MQTT.
  if (mqtt.connect("esp32-punto-venta", TB_TOKEN, nullptr)) {
    Serial.println("OK");
    mqtt.subscribe("v1/devices/me/rpc/request/+");
    Doc attrs;
    attrs["firmware"] = "punto_venta_esp32 1.0";
    attrs["estacion_hash"] = ESTACION_HASH;
    attrs["ip"] = WiFi.localIP().toString();
    publicar("v1/devices/me/attributes", attrs);
    enviarTelemetria("conectado");
  } else {
    Serial.printf("error %d\n", mqtt.state());
  }
}

// ==========================================================================
// BACKEND (HTTPS)
// ==========================================================================

// POST JSON al backend. Devuelve el código HTTP (o negativo si falló la red).
int postBackend(const char* ruta, JsonDocument& body, JsonDocument& respuesta) {
  if (WiFi.status() != WL_CONNECTED) return -1;
  WiFiClientSecure cliente;
  cliente.setInsecure();  // shortcut: no valida el certificado; cargar el CA raíz para producción
  HTTPClient http;
  http.setTimeout(8000);
  http.begin(cliente, String(API_URL) + ruta);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("Accept", "application/json");
  String json;
  serializeJson(body, json);
  int codigo = http.POST(json);
  String texto = codigo > 0 ? http.getString() : http.errorToString(codigo);
  Serial.printf("[API] POST %s -> HTTP %d\n", ruta, codigo);
  Serial.printf("[API] Respuesta: %s\n", texto.c_str());
  if (codigo > 0) deserializeJson(respuesta, texto);
  http.end();
  return codigo;
}

// El backend busca el UID en la base de datos. Si existe responde
// HTTP 200 con {"status":"ok", "dataset": {nombre_usuario, ...}} y además
// avisa a la app por Pusher para que inicie sesión.
bool validarUid(const String& uid, String& nombre) {
  Doc body, resp;
  body["uid"] = uid;
  body["token"] = LOGIN_UID_TOKEN;
  body["estacion_hash"] = ESTACION_HASH;
  int codigo = postBackend("/login_uid", body, resp);
  String status = resp["status"] | "";
  Serial.printf("[API] login_uid -> HTTP %d, status=%s\n", codigo, status.c_str());
  if (codigo == 200 && status == "ok") {
    nombre = resp["dataset"]["nombre_usuario"] | "Cajero";
    return true;
  }
  return false;
}

void reportarPresencia(bool hayAlguien) {
  Doc body, resp;
  body["presencia"] = hayAlguien;
  body["token"] = LOGIN_UID_TOKEN;
  body["estacion_hash"] = ESTACION_HASH;
  int codigo = postBackend("/presencia/actualizar", body, resp);
  Serial.printf("[API] presencia=%s -> HTTP %d\n", hayAlguien ? "true" : "false", codigo);
}

// ==========================================================================
// SENSOR HC-SR04
// ==========================================================================
float medirDistanciaCm() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  unsigned long duracion = pulseIn(ECHO_PIN, HIGH, 30000UL);
  if (duracion == 0) return -1;
  return duracion * 0.0343f / 2.0f;
}

// ==========================================================================
// RFID RC522
// ==========================================================================

// Mismo formato que la columna "uid" de la base: hexadecimal en mayúsculas sin espacios (ej. 4030861C).
String leerUid() {
  String uid = "";
  for (byte i = 0; i < rfid.uid.size; i++) {
    if (rfid.uid.uidByte[i] < 0x10) uid += "0";
    uid += String(rfid.uid.uidByte[i], HEX);
  }
  uid.toUpperCase();
  return uid;
}

// ==========================================================================
// CONTROL DE SESIÓN
// ==========================================================================
void indicarSesionCerrada() {
  digitalWrite(LED_GREEN, LOW);
  digitalWrite(LED_RED, HIGH);
}

void abrirSesion(const String& uid, const String& nombre) {
  sesionActiva = true;
  uidActual = uid;
  cajeroActual = nombre;
  // La presencia se vigila siempre; si al entrar no hay nadie, el conteo de 15 min arranca ya.
  ausenteDesde = presente ? 0 : millis();
  digitalWrite(LED_RED, LOW);
  digitalWrite(LED_GREEN, HIGH);
  pitidos(1, 80);
  Serial.println("================================");
  Serial.printf("[SESION ABIERTA] Cajero: %s (UID %s)\n", nombre.c_str(), uid.c_str());
  Serial.println("================================");
  enviarTelemetria("acceso_concedido");
}

void cerrarSesion() {
  Serial.println("================================");
  Serial.printf("[SESION CERRADA] Cajero: %s - ausencia de 15 min\n", cajeroActual.c_str());
  Serial.println("================================");
  sesionActiva = false;
  indicarSesionCerrada();
  pitidos(2);
  enviarTelemetria("sesion_cerrada");
  uidActual = "";
  cajeroActual = "";
}

void denegarAcceso(const String& uid) {
  Serial.printf("[ACCESO DENEGADO] UID %s no registrado o sin conexión\n", uid.c_str());
  String uidSesion = uidActual;  // si hay sesión abierta, se conserva
  uidActual = uid;
  enviarTelemetria("acceso_denegado");
  uidActual = uidSesion;
  digitalWrite(LED_GREEN, LOW);
  for (int i = 0; i < 3; i++) {
    digitalWrite(LED_RED, HIGH);
    delay(150);
    digitalWrite(LED_RED, LOW);
    delay(150);
  }
  pitidos(3, 60, 60);
  // Regresa los LEDs al estado de la sesión
  digitalWrite(LED_GREEN, sesionActiva ? HIGH : LOW);
  digitalWrite(LED_RED, sesionActiva ? LOW : HIGH);
}

// Cada 5 s confirma que el RC522 responde; si no, lo reinicia (cable flojo, falso contacto).
void revisarLector() {
  if (millis() - ultimoChequeoRfid < 5000) return;
  ultimoChequeoRfid = millis();
  byte v = rfid.PCD_ReadRegister(MFRC522::VersionReg);
  if (v == 0x00 || v == 0xFF) {
    Serial.printf("[RFID] El RC522 no responde (0x%02X). Revisa SDA=%d SCK=%d MOSI=%d MISO=%d RST=%d, 3.3V y GND\n",
                  v, RC522_SS, RC522_SCK, RC522_MOSI, RC522_MISO, RC522_RST);
    rfid.PCD_Init();
    rfid.PCD_SetAntennaGain(rfid.RxGain_max);
  }
}

void leerCredencial() {
  revisarLector();
  if (!rfid.PICC_IsNewCardPresent() || !rfid.PICC_ReadCardSerial()) return;
  String uid = leerUid();
  rfid.PICC_HaltA();
  rfid.PCD_StopCrypto1();
  // Evita repetir la misma tarjeta si se deja encima del lector
  static String ultimoUid;
  static unsigned long ultimoUidMs = 0;
  if (uid == ultimoUid && millis() - ultimoUidMs < 3000) return;
  ultimoUid = uid;
  ultimoUidMs = millis();
  Serial.printf("\n[RFID] Tarjeta detectada. UID: %s\n", uid.c_str());

  String nombre;
  if (validarUid(uid, nombre)) {
    abrirSesion(uid, nombre);
  } else {
    denegarAcceso(uid);
  }
}

// ==========================================================================
// VIGILANCIA DE PRESENCIA
// ==========================================================================
void vigilarPresencia() {
  unsigned long ahora = millis();
  if (ahora - ultimaMedicion < INTERVALO_MEDICION_MS) return;
  ultimaMedicion = ahora;

  ultimaDistancia = medirDistanciaCm();
  bool lectura = ultimaDistancia > 0 && ultimaDistancia <= DISTANCIA_PRESENCIA_CM;

  // Solo se acepta un cambio si se mantiene CONFIRMAR_CAMBIO_MS (evita falsos avisos).
  if (lectura != presente) {
    if (lectura != lecturaPresente) cambioDesde = ahora;
    if (ahora - cambioDesde >= CONFIRMAR_CAMBIO_MS) {
      presente = lectura;
      ausenteDesde = presente ? 0 : ahora;
      Serial.printf("[SENSOR] %s (%.1f cm)\n", presente ? "Cajero presente" : "Cajero se alejó", ultimaDistancia);
      reportarPresencia(presente);  // la app inicia/detiene su conteo de 15 min
      enviarTelemetria(presente ? "presente" : "ausente");
    }
  }
  lecturaPresente = lectura;

  if (sesionActiva && !presente && ausenteDesde && ahora - ausenteDesde >= TIEMPO_AUSENCIA_MS) {
    cerrarSesion();
  }

  if (ahora - ultimaTelemetria >= INTERVALO_TELEMETRIA_MS) {
    ultimaTelemetria = ahora;
    enviarTelemetria();
  }
}

// ==========================================================================
// SETUP Y LOOP
// ==========================================================================
void setup() {
  Serial.begin(115200);
  pinMode(LED_GREEN, OUTPUT);
  pinMode(LED_RED, OUTPUT);
  pinMode(LED_YELLOW, OUTPUT);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  digitalWrite(TRIG_PIN, LOW);
  digitalWrite(LED_YELLOW, LOW);
  buzzerInit();
  indicarSesionCerrada();

  Serial.println("\n================================");
  Serial.println(" INICIANDO PUNTO DE VENTA ESP32");
  Serial.println("================================");

  SPI.begin(RC522_SCK, RC522_MISO, RC522_MOSI, RC522_SS);
  rfid.PCD_Init();
  rfid.PCD_SetAntennaGain(rfid.RxGain_max);
  byte version = rfid.PCD_ReadRegister(MFRC522::VersionReg);
  if (version == 0x00 || version == 0xFF) {
    Serial.println("[ERROR] No se detecta el RC522. Revisa cableado (3.3 V, no 5 V).");
  } else {
    Serial.printf("[OK] RC522 detectado (version 0x%02X)\n", version);
  }

  mqtt.setServer(TB_HOST, TB_PORT);
  mqtt.setCallback(alRecibirMqtt);
  mqtt.setBufferSize(512);

  conectarWifi(true);
  conectarMqtt();
  Serial.println("Estado: caja bloqueada. Acerca una tarjeta...");
}

void loop() {
  conectarWifi();
  conectarMqtt();
  mqtt.loop();

  // Ambos siempre activos: la tarjeta se puede pasar con sesión abierta (cambio de cajero)
  leerCredencial();
  vigilarPresencia();
}
