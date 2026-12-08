import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/api.dart';
import '../data/repositories/usuarios_repository.dart';

/// Envía en segundo plano los usuarios creados sin internet (cola SQLite).
/// Reintenta cada 30 s mientras haya pendientes y expone el contador.
class SincronizacionViewModel extends ChangeNotifier {
  final UsuariosRepository repo;
  SincronizacionViewModel([UsuariosRepository? repo]) : repo = repo ?? UsuariosRepository();

  static const intervalo = Duration(seconds: 30);
  int pendientes = 0;
  bool sincronizando = false;
  Timer? _timer;

  void iniciar() {
    _timer?.cancel();
    _timer = Timer.periodic(intervalo, (_) => sincronizar());
    sincronizar();
  }

  /// Devuelve cuántos registros se enviaron.
  Future<int> sincronizar() async {
    if (sincronizando || !Session.i.logged) return 0;
    sincronizando = true;
    notifyListeners();
    var enviados = 0;
    try {
      enviados = await repo.sincronizar();
      pendientes = await repo.pendientes();
    } catch (e) {
      debugPrint('Sincronización: $e');
    }
    sincronizando = false;
    notifyListeners();
    return enviados;
  }

  Future<void> actualizarContador() async {
    pendientes = await repo.pendientes();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
