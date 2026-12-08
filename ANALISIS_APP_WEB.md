# Análisis: Punto de Venta ESP32 (repo `devdanilo82/INTEGRADOR`)

Código clonado en `app web/`. Producción: https://punto-venta-esp32.duckdns.org/#/login
API producción: `https://punto-venta-esp32.duckdns.org/backend/api`

## 1. Arquitectura

```
ESP32 (lector RFID + sensor presencia)
   │  POST /login_uid, POST /presencia/actualizar   (token compartido LOGIN_UID_TOKEN + estacion_hash)
   ▼
Backend Laravel 12 (PHP) + MySQL  ──broadcast──►  Pusher (cluster us2)
   ▲  REST JSON, header "Token: <JWT>"                    │ websockets
   │                                                       ▼
Frontend Vue 3 + PrimeVue + Tailwind (SPA, hash router)  ◄─┘
```

- **Backend**: `app web/backend` — Laravel, JWT propio (`firebase/php-jwt`, HS256, 6 h), MySQL.
- **Frontend**: `app web/frontend` — Vue 3, Pinia, vue-router (hash `#/`), axios, PrimeVue 4 (tema Aura oscuro), Chart.js, laravel-echo + pusher-js, SweetAlert2.
- **Tiempo real**: Pusher público (`key aaaea1775d0b15871616`, cluster `us2`), canales públicos por estación.

## 2. Autenticación

### Login RFID (el que usa la web en producción)
La pantalla de login **no tiene usuario/contraseña**: espera tarjeta.
1. El navegador debe tener `localStorage.estacion_hash` (identifica la caja/estación). Sin él muestra "Estación no configurada".
2. Se suscribe al canal Pusher `rfid-login.{estacion_hash}`, evento `.rfid.scanned`.
3. El ESP32 lee la tarjeta y hace `POST /api/login_uid` `{uid, token, estacion_hash}`.
4. Backend valida token compartido + estación activa + usuario con ese `uid` y `status != 0`. Registra en `accesos_uid`.
5. Emite evento con `{autorizado, estacion_hash, data:{token, nombre_usuario, uid, foto_perfil, estacion_hash, permisos[]}}`.
6. La web recibe el evento, guarda `data` en `localStorage.user` y pone header `Token`.

### Login usuario/contraseña
`POST /api/login` `{usuario, password}` → mismo `data` (sin foto). Existe en API pero la vista Login actual no lo usa. **Útil para Flutter** (pruebas, o modo sin lector).

### Sesión
- JWT `{usuario_id, init, exp}`; el backend guarda `sha256(jwt)` en `usuarios.token` → un solo login activo por usuario (login nuevo invalida el anterior).
- Todas las rutas protegidas exigen header `Token`.
- **Auto-logout por presencia** (`App.vue`): con sesión activa escucha `sensor-presencia.{estacion_hash}` evento `.sensor.presencia`. `presencia=false` → arranca timer de cierre; `presencia=true` o actividad del usuario → cancela.

## 3. Formato de respuesta

```json
{ "status": "ok", "dataset": <datos>, "message": "" }
```
Errores de validación/negocio: HTTP 400 `{ "status": "bad_request", "message": "texto" }`. Error 500: `{ "status": "error" }`.

| status | HTTP | Significado |
|---|---|---|
| ok / deleted / created | 200/200/201 | éxito |
| invalid_json, bad_request, wrong_user, username_in_use | 400 | |
| invalid | 401 | token inválido → borrar sesión, ir a login |
| no_auth | 401 | sin auth |
| no_permission | 401 | sin permiso → ir a dashboard |

## 4. Permisos

Strings en `usuarios_permisos.permiso`: `USUARIOS, VENTAS, PRODUCTOS, ALMACENES, CONCEPTOS, MOVIMIENTOS`.
El router, antes de cada pantalla, llama un endpoint `check*` (si responde 200 deja pasar):

| Pantalla | Permiso | Check |
|---|---|---|
| Dashboard | (solo login) | `GET checkUser` |
| Punto de Venta, Turnos, Ventas | VENTAS | `GET checkVentas` |
| Productos | PRODUCTOS | `GET checkProductos` |
| Movimientos | MOVIMIENTOS | `GET checkMovimientos` |
| Almacenes | ALMACENES | `GET checkAlmacenes` |
| Conceptos | CONCEPTOS | `GET checkConceptos` |
| Usuarios | USUARIOS | `GET checkUsuarios` |

En Flutter basta con ocultar menú según `permisos[]` del login; el backend igual valida.

## 5. Endpoints (base `/api`)

Públicos (los usa el ESP32): `POST login`, `POST login_uid`, `POST presencia/actualizar`.

Protegidos (header `Token`):

| Módulo | Endpoints | Body principal |
|---|---|---|
| Dashboard | `GET dashboard?anio=YYYY` | — |
| Usuarios | `GET usuario/get`, `POST usuario/post_or_put`, `POST usuario/delete` | `{usuario_id?, nombre_usuario, uid, password?, permisos[], foto_perfil?(imagen ≤2MB)}` · delete `{usuario_id}` |
| Productos | `GET producto/get`, `POST producto/post_or_put`, `POST producto/delete` | `{producto_id?, codigo_barras?, nombre, precio}` |
| Almacenes | `GET almacen/get`, `POST almacen/post_or_put`, `POST almacen/delete` | `{almacen_id?, nombre, ubicacion?, es_venta?}` |
| Conceptos | `GET concepto/get`, `POST concepto/post_or_put`, `POST concepto/delete` | `{concepto_id?, nombre, tipo(ENTRADA/SALIDA), es_traspaso}` |
| Movimientos | `GET movimiento/get`, `GET movimiento/stock?almacen_id&producto_id`, `GET movimiento/conceptos`, `POST movimiento/registrar` | `{almacen_origen_id, almacen_destino_id?, concepto_id, venta_id?, observaciones?, productos:[{producto_id,cantidad}]}` |
| Turno caja | `GET turno_caja/actual`, `POST turno_caja/abrir`, `POST turno_caja/cerrar`, `GET turno_caja/historial` | abrir `{monto_inicial}` · cerrar `{turno_id, monto_contado, observaciones_cierre?}` |
| Ventas | `GET ventas/get`, `POST ventas/post` | `{pago_con, items:[{producto_id,cantidad}]}` |

`post_or_put`: sin id = crear, con id = editar. Usuario con foto se manda como multipart.

## 6. Reglas de negocio clave

- **Venta** requiere: turno ABIERTO del usuario, un almacén `activo=1, es_venta=1` (almacén POS), un concepto SALIDA activo no-traspaso. Valida stock en `v_stock_almacen`, `pago_con >= total`. Precio lo toma el backend (no confía en el cliente). Genera `ventas` + `venta_detalles` + un movimiento de salida por producto (`sp_registrar_movimiento`). Devuelve venta con `detalles` y `cambio`.
- **Turno de caja**: uno abierto por usuario. `monto_esperado = monto_inicial + ventas del turno`. Al cerrar: `diferencia = monto_contado - monto_esperado`. Solo quien abrió puede cerrar.
- **Movimientos**: entrada, salida o traspaso (origen→destino). Salidas/traspasos validan stock. Stock = vista `v_stock_almacen` (calculada de movimientos, no hay columna stock en productos).
- **Punto de Venta (UI)**: buscador que acepta código de barras (lector tipo teclado, Enter = coincidencia exacta por `codigo_barras`), atajos de teclado, carrito, cobro con cambio.
- **Dashboard**: totales globales, ventas de hoy, unidades vendidas, stock total, turno abierto actual, resumen y últimos 10 cortes, ventas por mes del año elegido, top 5 productos, ventas recientes.

## 7. Base de datos (MySQL)

Tablas: `usuarios`, `usuarios_permisos`, `productos`, `almacenes`, `conceptos_movimiento`, `movimientos_inventario`, `ventas`, `venta_detalles`, `turnos_caja`, `estaciones`, `accesos_uid`.
Objetos SQL usados: vista `v_stock_almacen` (almacen_id, almacen, producto_id, producto, stock_actual) y procedimiento `sp_registrar_movimiento(producto, almacen_origen, almacen_destino, concepto, cantidad, usuario, venta, observaciones)` que lanza SQLSTATE `45000` en errores de negocio.

**El esquema SQL (tablas, vista, SP) no está en el repo**: las migraciones solo crean tablas default de Laravel. Para correr un backend propio hace falta el dump de la BD.

## 8. Observaciones / riesgos

- `backend/backend.zip` (~114 MB, carpeta `vendor` completa) commiteado en el repo.
- Frontend manda header `API-KEY` fijo que el backend no usa.
- Key de Pusher en el frontend: normal (es pública), canales sin autenticación → cualquiera que conozca un `estacion_hash` puede escuchar el login RFID de esa estación y recibir el JWT en `data.token`. Riesgo de diseño a tener presente.
- `dashboard` no valida permiso (solo login).
- Sin tests reales.

## 9. Implicaciones para la versión Flutter

Lo más simple: **cliente Flutter contra la misma API de producción** (no reescribir backend).

| Web (Vue) | Flutter equivalente |
|---|---|
| axios + header Token | `http` o `dio` con interceptor de header `Token` y manejo de `status` |
| Pinia + localStorage | `shared_preferences` (sesión + `estacion_hash`) + state simple (`provider`/`ChangeNotifier`) |
| vue-router + guards | `go_router` con `redirect` según sesión/permisos |
| laravel-echo + pusher-js | `pusher_channels_flutter` (canales `rfid-login.*`, `sensor-presencia.*`) |
| PrimeVue DataTable | `DataTable`/`PaginatedDataTable` de Material |
| Chart.js | `fl_chart` |
| Lector código de barras (teclado) | `TextField` con `onSubmitted` (lector USB/BT) o `mobile_scanner` (cámara) |

Pantallas a replicar (10): Login (RFID + opcional usuario/contraseña), Dashboard, Punto de Venta, Turnos, Productos, Movimientos, Ventas, Almacenes, Conceptos, Usuarios.
