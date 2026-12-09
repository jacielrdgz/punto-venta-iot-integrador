import '../data/repositories/ventas_repository.dart';
import '../core/formato.dart';
import 'base_view_model.dart';

/// Historial de ventas.
class VentasViewModel extends AsyncViewModel<List> {
  final VentasRepository repo;
  VentasViewModel([VentasRepository? repo]) : repo = repo ?? VentasRepository();

  String? estado; // null = todas, COMPLETADA, CANCELADA
  DateTime? desde, hasta;

  static String? _dia(DateTime? d) =>
      d == null ? null : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<List> fetch() => repo.historial(estado: estado, desde: _dia(desde), hasta: _dia(hasta));

  void filtrar(String? e) {
    estado = e;
    notifyListeners();
  }

  void fechas({DateTime? desde, DateTime? hasta}) {
    if (desde != null) this.desde = desde;
    if (hasta != null) this.hasta = hasta;
    notifyListeners();
  }

  void hoy() {
    final n = DateTime.now();
    desde = hasta = DateTime(n.year, n.month, n.day);
    load();
  }

  void limpiar() {
    estado = desde = hasta = null;
    load();
  }

  /// Resumen del encabezado: completadas, total vendido y canceladas.
  ({int completadas, double total, int canceladas}) get resumen {
    final ok = (data ?? []).where((v) => !cancelada(v as Map));
    return (
      completadas: ok.length,
      total: ok.fold(0.0, (s, v) => s + num0(v['total'])),
      canceladas: (data?.length ?? 0) - ok.length,
    );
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
