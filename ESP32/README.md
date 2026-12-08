# Firmware ESP32 – Punto de Venta

Lector RFID RC522 + sensor ultrasónico HC-SR04 + LEDs + buzzer.
Valida la tarjeta contra la base de datos del backend, reporta presencia y se conecta a ThingsBoard Cloud.

## Conexiones

| Componente | Pin del módulo | GPIO ESP32 |
|---|---|---|
| RC522 | SDA (SS) | 5 |
| RC522 | SCK | 18 |
| RC522 | MOSI | 23 |
| RC522 | MISO | 19 |
| RC522 | RST | 27 |
| RC522 | 3.3V / GND | 3V3 / GND (**no a 5 V**) |
| HC-SR04 | TRIG | 25 |
| HC-SR04 | ECHO | 26 (con divisor de voltaje a 3.3 V) |
| LED verde | ánodo (con resistencia) | 12 |
| LED rojo | ánodo (con resistencia) | 14 |
| LED amarillo | ánodo (con resistencia) | 13 |
| Buzzer | + | 33 |

Si algún pin es distinto en tu armado, cambia los `#define` al inicio de `punto_venta_esp32.ino`.

## Librerías (Arduino IDE → Gestor de librerías)

- **MFRC522** (GithubCommunity)
- **PubSubClient** (Nick O'Leary)
- **ArduinoJson** v6 o v7 (Benoit Blanchon)

Placa: **ESP32 Dev Module** (paquete *esp32* de Espressif).

## Credenciales WiFi / Cloud

Las credenciales no se suben a GitHub: viven en `punto_venta_esp32/secrets.h`, que está en `.gitignore`.

1. Copia `punto_venta_esp32/secrets_example.h` como `punto_venta_esp32/secrets.h`.
2. Llena:
   - `WIFI_SSID`, `WIFI_PASSWORD`: red de **2.4 GHz** (el ESP32 no se conecta a 5 GHz).
   - `LOGIN_UID_TOKEN`: el mismo valor de `LOGIN_UID_TOKEN` del `.env` del backend.
   - `ESTACION_HASH`: hash de la estación (caja) registrada en la base de datos.
   - `TB_TOKEN`: *Access token* del dispositivo en ThingsBoard (Devices → tu ESP32 → *Copy access token*).
3. Abre `punto_venta_esp32.ino` en el Arduino IDE y carga.

## Prueba de hardware

`prueba_hardware/prueba_hardware.ino` verifica el armado sin WiFi: enciende cada LED, hace sonar el buzzer,
muestra la versión del RC522 y el UID de cada tarjeta, e imprime la distancia del HC-SR04 cada segundo
(Monitor Serie a 115200 baudios).

## Funcionamiento

| Evento | Qué hace |
|---|---|
| Tarjeta registrada | `POST /login_uid` responde 200 `{"status":"ok"}` → LED verde, 1 pitido; la app inicia sesión |
| Tarjeta no registrada | Respuesta distinta → LED rojo parpadea, 3 pitidos |
| Cajero se aleja (>80 cm por 2 s) | `POST /presencia/actualizar {presencia:false}`; la app cuenta 15 min |
| 15 min ausente | LED rojo, 2 pitidos; sesión bloqueada (la app también cierra) |
| Cajero regresa | `presencia:true`; se cancela el conteo |
| Tarjeta con sesión abierta | Se valida igual: si es válida cambia de cajero; si no, parpadea rojo y la sesión sigue |

### ThingsBoard (MQTT `thingsboard.cloud:1883`)

- Telemetría `v1/devices/me/telemetry` cada 10 s y en cada evento:
  `sesion_activa`, `presente`, `distancia_cm`, `led_amarillo`, `rssi`, `evento`, `uid`.
- Solo al pasar una tarjeta (una vez por escaneo, para el *RFID Scan Log* del dashboard):
  `last_uid` (con espacios, ej. `6E 5B 4B 5E`) y `access_granted` (`true`/`false`).
- Alarma **Acceso no autorizado** (Device → *Alarm rules*): se crea cuando `access_granted` es `false`.
- RPC (desde la app, pantalla **Dispositivo**):
  - `buzzer` `{"veces": 2}` → suena el buzzer.
  - `ledAmarillo` `true|false` → enciende/apaga el LED amarillo.
  - `getEstado` → devuelve el estado actual.

Optimización: la presencia solo se envía al backend cuando cambia (filtro de 2 s), la misma tarjeta
se ignora 3 s si se deja encima del lector y el WiFi/MQTT se reconecta sin bloquear la lectura.
El Monitor Serie muestra el código HTTP y el cuerpo de cada respuesta del backend.
