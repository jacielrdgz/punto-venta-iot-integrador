# Punto de Venta – App Flutter

App móvil (Android) del sistema de punto de venta con acceso por tarjeta RFID.
Usa la misma API que la app web (Laravel) y se integra con un ESP32 vía backend + Pusher y ThingsBoard Cloud.

## Arquitectura integrada

```
Tarjeta RFID ─► ESP32 (RC522) ──POST /login_uid──► Backend Laravel ──Pusher rfid.scanned──► App (inicia sesión)
HC-SR04 ─────► ESP32 ──POST /presencia/actualizar─► Backend ──Pusher sensor.presencia──► App (cierra en 15 min)
ESP32 ◄──MQTT (telemetría / RPC)──► ThingsBoard Cloud ◄──REST──► App (pantalla Dispositivo: buzzer, LED)
App ◄──REST (JWT en header Token)──► Backend ──► MySQL
App ◄──► SQLite local (usuarios creados sin internet + histórico)
```

## Patrón MVVM (Provider)

```
lib/
  core/formato.dart          Conversión de datos de la API (decimales como string, fechas, moneda)
  models/                    Entidades (UsuarioLocal = fila de SQLite)
  data/
    api.dart                 Cliente HTTP, sesión (JWT) y errores de la API
    local_db.dart            Base SQLite (sqflite)
    realtime.dart            Pusher (eventos del ESP32)
    repositories/            Un repositorio por módulo: API y/o SQLite
  viewmodels/                Lógica y estado de cada pantalla (ChangeNotifier)
  views/                     Pantallas y widgets; solo dibujan y llaman al ViewModel
```

- **View** (`views/*.dart`): `VmView<XViewModel>` crea el ViewModel con Provider, muestra carga/error y redibuja con `notifyListeners()`.
- **ViewModel** (`viewmodels/*.dart`): filtros, carrito, validaciones, cálculos; no conoce widgets.
- **Model / Repository** (`data/`, `models/`): acceso a la API, SQLite y ThingsBoard.

Todas las peticiones son asíncronas (`Future`/`async`), la UI nunca se bloquea.

## Persistencia local (SQLite)

Crear un usuario sin internet lo guarda en el teléfono; `SincronizacionViewModel` lo envía cada 30 s
cuando vuelve la conexión. En **Usuarios → Histórico local** se consultan, reintentan o borran.

### Diccionario de datos – tabla `usuarios_locales`

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | INTEGER PK AUTOINCREMENT | Identificador local |
| `nombre_usuario` | TEXT NOT NULL | Nombre de usuario |
| `uid` | TEXT NOT NULL | UID de la tarjeta RFID (hex mayúsculas, ej. `4030861C`) |
| `password` | TEXT NULL | Contraseña; solo mientras está pendiente, se borra al sincronizar |
| `permisos` | TEXT NOT NULL | Lista JSON, ej. `["VENTAS","PRODUCTOS"]` |
| `foto` | BLOB NULL | Foto de perfil (cámara o galería) |
| `foto_nombre` | TEXT NULL | Nombre del archivo de la foto |
| `estado` | TEXT NOT NULL | `pendiente`, `sincronizado` o `error` |
| `error` | TEXT NULL | Mensaje del servidor si fue rechazado |
| `creado_en` | TEXT NOT NULL | Fecha ISO-8601 de creación |
| `sincronizado_en` | TEXT NULL | Fecha ISO-8601 de envío al servidor |

## Hardware del teléfono

- **Cámara**: foto de perfil (Usuarios → Tomar o elegir foto). Se sube al servidor (`foto_perfil`).

## Ejecutar

```powershell
flutter pub get
flutter run                      # Android conectado o emulador
flutter build apk --release      # APK en build/app/outputs/flutter-apk/app-release.apk
flutter test                     # pruebas (diseño responsivo, SQLite offline, carrito)
```

Para web (pruebas): `flutter run -d chrome --web-port 5000`.

## Configuración

- **Estación**: `estacionHashDefault` en `lib/data/api.dart` (se puede cambiar en el engrane del login).
- **ThingsBoard**: en la app, menú **Dispositivo** → correo y contraseña de thingsboard.cloud y el *Device ID*
  (ThingsBoard → Entidades → Dispositivos → tu ESP32 → *Copiar ID del dispositivo*). Solo se guarda el token de sesión.
- **ESP32**: ver `../ESP32/README.md`.

## Sesión

- Inactividad: 20 min sin tocar la app.
- Ausencia: 15 min después de que el sensor del ESP32 reporta que el cajero se alejó.
