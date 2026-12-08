# Punto de Venta con acceso RFID (IoT + App Móvil)

Proyecto integrador de **Internet de las Cosas (DTC-2205)** y **Desarrollo de Apps Móviles (TIF2504)**.

Un punto de venta donde el cajero entra pasando su tarjeta RFID. Un ESP32 valida la tarjeta contra la base
de datos y la sesión se abre sola en la app. Un sensor de proximidad bloquea la caja si el cajero se aleja
15 minutos. Todo se monitorea y controla desde ThingsBoard Cloud y la app Android.

| Carpeta | Contenido |
|---|---|
| [`App Flutter/`](App%20Flutter/README.md) | App Android (Flutter, MVVM con Provider, SQLite) |
| [`ESP32/`](ESP32/README.md) | Firmware del ESP32 (RC522, HC-SR04, LEDs, buzzer, ThingsBoard) y sketch de prueba de hardware |
| `app web/` | Backend Laravel + frontend Vue (submódulo de [`devdanilo82/INTEGRADOR`](https://github.com/devdanilo82/INTEGRADOR)) |
| [`ANALISIS_APP_WEB.md`](ANALISIS_APP_WEB.md) | Análisis de la API y la app web que la app móvil reutiliza |

## 1. Problemática

En un punto de venta pequeño, varias personas usan la misma caja. Con usuario y contraseña compartidos:

- no se sabe quién hizo cada venta o movimiento de efectivo;
- las sesiones se quedan abiertas cuando el cajero se aleja, y cualquiera puede cobrar o sacar dinero;
- el dueño no ve en tiempo real quién está en la caja ni los intentos de acceso no autorizados.

**Solución:** acceso por tarjeta RFID personal validada contra la base de datos, cierre automático por
ausencia detectada con un sensor, alarma en la nube por cada tarjeta no autorizada, y una app móvil
para operar la caja (ventas, turnos, inventario, usuarios) y controlar el dispositivo a distancia.

## 2. Arquitectura integrada

```mermaid
flowchart LR
  subgraph Hardware
    RC522[Lector RFID RC522] --> ESP32
    HCSR04[Sensor HC-SR04] --> ESP32
    ESP32 --> LEDs[LEDs verde/rojo/amarillo]
    ESP32 --> BUZ[Buzzer]
  end
  ESP32 -- "HTTPS POST /login_uid, /presencia/actualizar" --> API[Backend Laravel + MySQL]
  API -- "Pusher: rfid.scanned, sensor.presencia" --> APP[App Android Flutter]
  APP -- "REST + JWT (header Token)" --> API
  ESP32 <-- "MQTT: telemetría / RPC" --> TB[ThingsBoard Cloud]
  APP <-- "REST: telemetría / RPC buzzer, LED" --> TB
  APP <--> SQLITE[(SQLite local)]
```

Flujo bidireccional completo:

1. **Sensores → MCU → Nube → App:** tarjeta y presencia van al backend, que avisa a la app por Pusher.
   La telemetría va a ThingsBoard.
2. **App → Nube → MCU → Actuador:** el botón **Sonar buzzer** y el switch **LED amarillo** de la app
   mandan un RPC a ThingsBoard, que lo reenvía al ESP32 por MQTT. El ESP32 responde.

## 3. Hardware

| Componente | Función | Justificación |
|---|---|---|
| **ESP32 DevKit** | Microcontrolador con WiFi | WiFi integrado para HTTPS y MQTT, doble núcleo, SPI por hardware, bajo costo |
| **RC522** (13.56 MHz) | Sensor 1: identificación por tarjeta | Lee UID de tarjetas MIFARE por SPI; tarjetas baratas y personales |
| **HC-SR04** | Sensor 2: presencia del cajero | Mide distancia (≤ 80 cm = presente) sin contacto |
| **LEDs** verde / rojo / amarillo | Actuadores de estado | Verde = acceso concedido, rojo = caja bloqueada o denegado, amarillo = controlado desde la app |
| **Buzzer** | Actuador sonoro | Confirma acceso (1 pitido), denegado (3), cierre (2) y se activa desde la app |
| **ThingsBoard Cloud** | Plataforma Cloud | MQTT nativo, dashboards, alarmas y RPC bidireccional sin servidor propio |

Conexiones y pines: [`ESP32/README.md`](ESP32/README.md#conexiones).

## 4. App móvil

- **Patrón MVVM** con Provider: `views/` (pantallas) → `viewmodels/` (estado y lógica) → `data/repositories/`
  (API, SQLite, ThingsBoard). Detalle en [`App Flutter/README.md`](App%20Flutter/README.md).
- **Módulos:** dashboard, punto de venta, ventas, productos/catálogos, movimientos de efectivo, turnos,
  usuarios y dispositivo ESP32.
- **Interfaz** responsiva (teléfono, tablet y escritorio), tema oscuro consistente con la app web.
- **SQLite:** los usuarios creados sin internet se guardan en el teléfono, sobreviven a reinicios y se
  sincronizan solos cada 30 s. La pestaña **Histórico local** permite consultarlos, reintentarlos y borrarlos.
  Diccionario de datos en el [README de la app](App%20Flutter/README.md#diccionario-de-datos--tabla-usuarios_locales).
- **Asíncrono:** todas las peticiones usan `Future`/`async`, sin bloquear el hilo de la UI.
- **Hardware del teléfono:** la cámara toma la foto de perfil, que se sube al servidor.

## 5. Credenciales WiFi / Cloud

Ninguna credencial está en el repositorio.

| Dónde | Archivo | Qué llenar |
|---|---|---|
| ESP32 | `ESP32/punto_venta_esp32/secrets.h` (copia de `secrets_example.h`) | WiFi 2.4 GHz, `LOGIN_UID_TOKEN`, `ESTACION_HASH`, token de ThingsBoard |
| App | Pantalla **Dispositivo** dentro de la app | Correo y contraseña de thingsboard.cloud y Device ID; solo se guarda el token de sesión |
| App | `App Flutter/lib/data/api.dart` | URL de la API y `estacionHashDefault` (también se cambia desde el engrane del login) |
| Backend | `.env` del backend (no incluido) | `LOGIN_UID_TOKEN`, base de datos, Pusher |

Pasos detallados: [ESP32](ESP32/README.md#credenciales-wifi--cloud) y [App](App%20Flutter/README.md#configuración).

## 6. Cómo ejecutar

**ESP32**
1. Instala las librerías MFRC522, PubSubClient y ArduinoJson. Elige la placa *ESP32 Dev Module*.
2. Carga `ESP32/prueba_hardware/prueba_hardware.ino` para revisar el armado.
3. Crea `secrets.h` y carga `ESP32/punto_venta_esp32/punto_venta_esp32.ino`.

**App**
```powershell
cd "App Flutter"
flutter pub get
flutter test
flutter build apk --release
```
APK en `App Flutter/build/app/outputs/flutter-apk/app-release.apk`.

**Clonar con la app web**
```powershell
git clone --recurse-submodules <url-de-este-repo>
```

## 7. Cumplimiento de la rúbrica

| Fase | Criterio | Dónde se cubre |
|---|---|---|
| 1 | Problemática | Sección 1 |
| 1 | Hardware IoT (MCU de red, ≥ 2 sensores, ≥ 1 actuador, Cloud) | Sección 3: ESP32, RC522 + HC-SR04, LEDs + buzzer, ThingsBoard |
| 1 | Arquitectura móvil (MVVM, SQLite) | Sección 4 y `App Flutter/README.md` |
| 1 | Diagrama de arquitectura integrada | Sección 2 |
| 2 | Prototipo y lectura local de ≥ 2 sensores | `prueba_hardware.ino` y Monitor Serie del firmware |
| 2 | UI Android responsiva | `App Flutter/lib/views/`; pruebas de diseño en 360–1280 px (`test/layout_test.dart`) |
| 2 | Estructura de código y patrón | `views/` → `viewmodels/` → `data/repositories/` |
| 3 | Telemetría Cloud con intervalo optimizado | Telemetría MQTT cada 10 s + por evento; presencia solo al cambiar |
| 3 | Persistencia SQLite | `lib/data/local_db.dart`, `usuarios_repository.dart`; pruebas en `test/offline_test.dart` |
| 3 | Optimización hardware ↔ nube | Filtro de 2 s del sensor, antirrebote de tarjeta de 3 s, reconexión sin bloqueo |
| 3 | README con credenciales WiFi/Cloud | Sección 5 |
| 4 | Control bidireccional de actuadores | Pantalla **Dispositivo**: buzzer y LED amarillo por RPC de ThingsBoard |
| 4 | Consumo asíncrono | `Future`/`async` en todos los repositorios; Pusher en segundo plano |
| 4 | Hardware del smartphone | Cámara para la foto de perfil (`image_picker`) |
| 4 | Ramas por funcionalidad | `feature/app-flutter`, `feature/esp32-firmware`, `feature/documentacion`, unidas a `main` |
| 5 | Código fuente final | Este repositorio |

Pendiente fuera del código: wireframes como imágenes, video de demostración, reporte técnico con pruebas de
estrés y la defensa oral.
