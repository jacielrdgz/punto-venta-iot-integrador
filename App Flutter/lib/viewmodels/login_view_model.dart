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

  String estado = 'esperando'; // esperando | autorizado | denegado | sin_rfid
  String mensaje = '';
  bool loading = false;
  String? _canal;
  Timer? _reset;
  bool _disposed = false;

  // shortcut: el token del simulador vive solo en memoria; quitar el simulador al tener la placa.
  static String loginUidToken = '';

  Future<void> escucharRfid() async {
    if (_canal != null) await Realtime.leave(_canal!);
    _canal = null;
    final hash = Session.i.estacionHash;
    if (!Realtime.supported) return _set('sin_rfid', 'Lector RFID no disponible en esta plataforma');
    if (hash.isEmpty) return _set('sin_rfid', 'Estación no configurada (falta estacion_hash)');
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

  void _esperando() => _set('esperando', 'Acerca tu tarjeta al lector para iniciar sesión');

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

  /// Simula la placa ESP32: mismo POST /login_uid que haría el lector RFID.
  Future<void> simularTarjeta(String uid, String token) async {
    loginUidToken = token;
    try {
      await Session.i.save(await repo.loginUid({'uid': uid, 'token': token, 'estacion_hash': Session.i.estacionHash}));
    } on ApiException catch (e) {
      _denegar(
        switch (e.status) {
          'wrong_user' => 'Tarjeta no autorizada (UID no registrado o usuario inactivo)',
          'invalid' => 'LOGIN_UID_TOKEN incorrecto',
          _ => e.message,
        },
        const Duration(seconds: 3),
      );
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
