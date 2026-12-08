// ==========================================================================
// PRUEBA DE HARDWARE - ESP32 (sin WiFi, sin backend)
//   Verifica el armado antes de cargar punto_venta_esp32.ino:
//     1. LEDs verde, rojo y amarillo (uno por uno)
//     2. Buzzer (2 pitidos)
//     3. RC522: versión del chip y lectura de UID
//     4. HC-SR04: distancia cada segundo
//   Monitor Serie a 115200 baudios.
//   Librería: MFRC522 (GithubCommunity)
// ==========================================================================

#include <SPI.h>
#include <MFRC522.h>

// Mismos pines que punto_venta_esp32.ino
#define RC522_SS    5
#define RC522_RST   27
#define RC522_SCK   18
#define RC522_MISO  19
#define RC522_MOSI  23
#define TRIG_PIN    25
#define ECHO_PIN    26
#define LED_GREEN   12
#define LED_RED     14
#define LED_YELLOW  13
#define BUZZER_PIN  33

MFRC522 rfid(RC522_SS, RC522_RST);
unsigned long ultimaDistancia = 0;
unsigned long ultimoChequeo = 0;

void buzzer(bool on) {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  ledcWrite(BUZZER_PIN, on ? 10 : 0);
#else
  ledcWrite(0, on ? 10 : 0);
#endif
}

void pitido(int ms) {
  buzzer(true);
  delay(ms);
  buzzer(false);
}

void probarLed(int pin, const char* nombre) {
  Serial.printf("[LED] %s (GPIO %d) encendido 1 s\n", nombre, pin);
  digitalWrite(pin, HIGH);
  delay(1000);
  digitalWrite(pin, LOW);
}

float medirCm() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  unsigned long d = pulseIn(ECHO_PIN, HIGH, 30000UL);
  return d == 0 ? -1 : d * 0.0343f / 2.0f;
}

void revisarRc522() {
  byte v = rfid.PCD_ReadRegister(MFRC522::VersionReg);
  if (v == 0x00 || v == 0xFF) {
    Serial.printf("[RC522] NO RESPONDE (0x%02X). Revisa cables SPI, RST y 3.3V\n", v);
  } else {
    Serial.printf("[RC522] OK, version 0x%02X (0x91/0x92 = original, 0x88/0x12 = clon)\n", v);
  }
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("\n===== PRUEBA DE HARDWARE =====");

  pinMode(LED_GREEN, OUTPUT);
  pinMode(LED_RED, OUTPUT);
  pinMode(LED_YELLOW, OUTPUT);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  ledcAttach(BUZZER_PIN, 2000, 8);
#else
  ledcSetup(0, 2000, 8);
  ledcAttachPin(BUZZER_PIN, 0);
#endif

  probarLed(LED_GREEN, "Verde");
  probarLed(LED_RED, "Rojo");
  probarLed(LED_YELLOW, "Amarillo");

  Serial.println("[BUZZER] 2 pitidos");
  pitido(200);
  delay(200);
  pitido(200);

  SPI.begin(RC522_SCK, RC522_MISO, RC522_MOSI, RC522_SS);
  rfid.PCD_Init();
  rfid.PCD_SetAntennaGain(rfid.RxGain_max);
  revisarRc522();

  Serial.println("Acerca una tarjeta y mueve la mano frente al sensor...");
}

void loop() {
  // RFID: al leer una tarjeta muestra el UID, LED verde y un pitido
  if (rfid.PICC_IsNewCardPresent() && rfid.PICC_ReadCardSerial()) {
    String uid = "";
    for (byte i = 0; i < rfid.uid.size; i++) {
      if (rfid.uid.uidByte[i] < 0x10) uid += "0";
      uid += String(rfid.uid.uidByte[i], HEX);
    }
    uid.toUpperCase();
    Serial.printf("[RC522] Tarjeta leida. UID: %s\n", uid.c_str());
    rfid.PICC_HaltA();
    rfid.PCD_StopCrypto1();
    digitalWrite(LED_GREEN, HIGH);
    pitido(100);
    delay(700);
    digitalWrite(LED_GREEN, LOW);
  }

  // HC-SR04 cada segundo; LED amarillo si hay alguien a 80 cm o menos
  if (millis() - ultimaDistancia >= 1000) {
    ultimaDistancia = millis();
    float cm = medirCm();
    if (cm < 0) {
      Serial.println("[HC-SR04] Sin eco (revisa TRIG/ECHO y 5V del sensor)");
    } else {
      Serial.printf("[HC-SR04] %.1f cm %s\n", cm, cm <= 80 ? "(presente)" : "");
    }
    digitalWrite(LED_YELLOW, cm > 0 && cm <= 80 ? HIGH : LOW);
  }

  // Revisa el RC522 cada 10 s por si hay falso contacto
  if (millis() - ultimoChequeo >= 10000) {
    ultimoChequeo = millis();
    revisarRc522();
  }
}
