import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/api.dart';
import '../data/realtime.dart';
import '../data/repositories/auth_repository.dart';

/// Login por tarjeta RFID (evento Pusher `rfid.scanned` que dispara el ESP32)
/// o por usuario y contraseña.
class LoginViewModel extends ChangeNotifier {
  final AuthRepository repo;
  LoginViewModel([AuthRepository? repo]) : repo = repo ?? AuthRepository();

  /// Estado del websocket ("Lector en línea" / "Conectando...").
  ValueListenable<bool> get conectado => Realtime.connected;

  String estado = 'configurar'; // configurar | esperando | autorizado | denegado | sin_rfid
  String mensaje = '';
  bool loading = false;
  String? _canal;
  Timer? _reset;
  bool _disposed = false;

  /// Estaciones activas para el selector (igual que el login web).
  List<Map<String, dynamic>> estaciones = [];
  bool cargandoEstaciones = false;

  static const mensajeEspera = 'Acerca tu tarjeta al lector para iniciar sesión';
  static const mensajeConfigurar = 'Selecciona la estación de este equipo para habilitar el lector';

  /// Carga estaciones activas; conserva la guardada si sigue activa, o elige la única.
  Future<void> cargarEstaciones() async {
    cargandoEstaciones = true;
    if (!_disposed) notifyListeners();
    try {
      estaciones = [
        for (final e in await repo.estaciones())
          if (e['activo'] == true || '${e['activo']}' == '1') Map<String, dynamic>.from(e as Map),
      ];
      final guardada = Session.i.estacionHash;
      final hash = estaciones.any((e) => e['estacion_hash'] == guardada)
          ? guardada
          : (estaciones.length == 1 ? '${estaciones.first['estacion_hash']}' : '');
      if (hash != guardada) await Session.i.setEstacion(hash);
      if (estaciones.isEmpty) {
        _set('denegado', 'No hay estaciones activas configuradas');
      } else {
        await escucharRfid();
      }
    } catch (_) {
      _set('denegado', 'No se pudieron cargar las estaciones');
    } finally {
      cargandoEstaciones = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> escucharRfid() async {
    if (_canal != null) await Realtime.leave(_canal!);
    _canal = null;
    final hash = Session.i.estacionHash;
    if (!Realtime.supported) return _set('sin_rfid', 'Lector RFID no disponible en esta plataforma');
    if (hash.isEmpty) return _set('configurar', mensajeConfigurar);
    _canal = 'rfid-login.$hash';
    final ok = await Realtime.listen(_canal!, 'rfid.scanned', (e) {
      if (e['estacion_hash'] != null && e['estacion_hash'] != hash) return;
      if (e['autorizado'] == true) {
        final data = Map<String, dynamic>.from(e['data'] as Map);
        _set('autorizado', 'Bienvenido, ${data['nombre_usuario']}');
        Session.i.save(data);
      } else {
        _denegar('Tarjeta no autorizada', const Duration(milliseconds: 2500));
      }
    });
    ok ? _esperando() : _set('sin_rfid', 'No se pudo conectar al servicio en tiempo real');
  }

  void _esperando() => _set('esperando', mensajeEspera);

  void _denegar(String msg, Duration volver) {
    _set('denegado', msg);
    _reset?.cancel();
    _reset = Timer(volver, escucharRfid);
  }

  void _set(String e, String msg) {
    estado = e;
    mensaje = msg;
    if (!_disposed) notifyListeners();
  }

  /// Usuario y contraseña. Lanza ApiException si son incorrectos.
  Future<void> login(String usuario, String password) async {
    if (usuario.trim().isEmpty || password.isEmpty) return;
    loading = true;
    notifyListeners();
    try {
      await Session.i.save(await repo.login(usuario.trim(), password));
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> configurarEstacion(String hash) async {
    await Session.i.setEstacion(hash);
    await escucharRfid();
  }

  @override
  void dispose() {
    _disposed = true;
    _reset?.cancel();
    if (_canal != null) Realtime.leave(_canal!);
    super.dispose();
  }
}
