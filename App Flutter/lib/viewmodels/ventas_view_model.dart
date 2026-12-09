import '../data/repositories/ventas_repository.dart';
import '../core/formato.dart';
import 'base_view_model.dart';

/// Historial de ventas.
class VentasViewModel extends AsyncViewModel<List> {
  final VentasRepository repo;
  VentasViewModel([VentasRepository? repo]) : repo = repo ?? VentasRepository();

  String? estado; // null = todas, COMPLETADA, CANCELADA

  @override
  Future<List> fetch() => repo.historial(estado: estado);

  void filtrar(String? e) {
    estado = e;
    load();
  }

  static bool cancelada(Map venta) => venta['estado'] == 'CANCELADA';

  /// Cancela la venta (devuelve el stock) y recarga el historial.
  Future<void> cancelar(Map venta, String motivo) async {
    await repo.cancelar(venta['venta_id'], motivo.trim());
    await load();
  }

  /// Unidades vendidas en una venta (suma de cantidades del detalle).
  static int articulos(Map venta) =>
      (venta['detalles'] as List? ?? []).fold<int>(0, (s, d) => s + int0(d['cantidad']));
}
