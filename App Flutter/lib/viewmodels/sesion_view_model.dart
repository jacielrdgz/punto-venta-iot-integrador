import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/api.dart';
import '../data/realtime.dart';

/// Cierre automático de sesión:
///  - 20 min sin tocar la app (inactividad), o
///  - 15 min después de que el sensor de presencia del ESP32 reporta que el
///    usuario se alejó (canal Pusher `sensor-presencia.{hash}`, evento `sensor.presencia`).
class SesionViewModel extends ChangeNotifier {
  static const inactividad = Duration(minutes: 20);
  static const ausencia = Duration(minutes: 15);

  Timer? _timer;
  String? _canal;
  bool presente = true;
  String? motivoCierre;

  void iniciar() {
    actividad();
    final hash = Session.i.estacionHash;
    if (hash.isEmpty) return;
    _canal = 'sensor-presencia.$hash';
    Realtime.listen(_canal!, 'sensor.presencia', (e) => presencia(e['presencia'] == true));
  }

  /// Evento del sensor: presente detiene el conteo; ausente inicia 15 min.
  void presencia(bool hayAlguien) {
    presente = hayAlguien;
    _timer?.cancel();
    _timer = hayAlguien ? null : Timer(ausencia, () => _cerrar('ausencia en la estación'));
    notifyListeners();
  }

  /// Toque o movimiento en pantalla: reinicia el conteo de inactividad.
  void actividad() {
    presente = true;
    _timer?.cancel();
    _timer = Timer(inactividad, () => _cerrar('inactividad'));
  }

  void _cerrar(String motivo) {
    motivoCierre = 'Sesión cerrada por $motivo';
    notifyListeners();
    Session.i.logout();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_canal != null) Realtime.leave(_canal!);
    super.dispose();
  }
}
