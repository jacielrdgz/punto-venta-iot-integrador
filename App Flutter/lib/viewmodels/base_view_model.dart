import 'package:flutter/foundation.dart';

/// Base de los ViewModels (patrón MVVM): carga datos de un repositorio,
/// expone estado (cargando / error / datos) y notifica a la vista.
abstract class AsyncViewModel<T> extends ChangeNotifier {
  T? data;
  Object? error;
  bool loading = false;
  bool _disposed = false;

  /// Obtiene los datos desde los repositorios.
  @protected
  Future<T> fetch();

  /// Carga (o recarga) sin borrar los datos anteriores, para evitar parpadeo.
  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      data = await fetch();
    } catch (e) {
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
