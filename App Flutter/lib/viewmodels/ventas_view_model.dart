import '../data/repositories/ventas_repository.dart';
import '../core/formato.dart';
import 'base_view_model.dart';

/// Historial de ventas.
class VentasViewModel extends AsyncViewModel<List> {
  final VentasRepository repo;
  VentasViewModel([VentasRepository? repo]) : repo = repo ?? VentasRepository();

  @override
  Future<List> fetch() => repo.historial();

  /// Unidades vendidas en una venta (suma de cantidades del detalle).
  static int articulos(Map venta) =>
      (venta['detalles'] as List? ?? []).fold<int>(0, (s, d) => s + int0(d['cantidad']));
}
