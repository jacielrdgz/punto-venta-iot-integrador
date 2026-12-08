import 'dart:async';

import '../data/repositories/thingsboard_repository.dart';
import 'base_view_model.dart';

/// Estado del ESP32 (telemetría de ThingsBoard) y control del actuador.
/// Refresca cada 5 s mientras la pantalla está abierta.
class DispositivoViewModel extends AsyncViewModel<Map<String, dynamic>> {
  final ThingsBoardRepository repo;
  DispositivoViewModel([ThingsBoardRepository? repo]) : repo = repo ?? ThingsBoardRepository();

  static const refresco = Duration(seconds: 5);
  Timer? _timer;
  bool enviando = false;

  @override
  Future<Map<String, dynamic>> fetch() async {
    await repo.cargar();
    if (!repo.configurado) return {};
    _timer ??= Timer.periodic(refresco, (_) => _refrescar());
    return repo.telemetria();
  }

  Future<void> _refrescar() async {
    try {
      data = await repo.telemetria();
      error = null;
    } catch (e) {
      error = e;
    }
    notifyListeners();
  }

  bool get configurado => repo.configurado;

  Future<void> configurar(String usuario, String password, String deviceId) async {
    await repo.configurar(usuario: usuario, password: password, deviceId: deviceId);
    await load();
  }

  Future<void> olvidar() async {
    _timer?.cancel();
    _timer = null;
    await repo.olvidar();
    await load();
  }

  /// Envía un comando y refresca la telemetría con el resultado.
  Future<dynamic> comando(String metodo, Object params) async {
    enviando = true;
    notifyListeners();
    try {
      final r = await repo.rpc(metodo, params);
      await _refrescar();
      return r;
    } finally {
      enviando = false;
      notifyListeners();
    }
  }

  Future<dynamic> buzzer([int veces = 2]) => comando('buzzer', {'veces': veces});
  Future<dynamic> ledAmarillo(bool encender) => comando('ledAmarillo', encender);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
