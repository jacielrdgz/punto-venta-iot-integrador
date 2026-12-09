import '../core/formato.dart';
import '../data/api.dart';
import '../data/repositories/turnos_repository.dart';
import 'base_view_model.dart';

typedef TurnosData = ({Map? turno, List historial, List caja});

/// Turno de caja actual, apertura, corte e historial con métricas.
class TurnosViewModel extends AsyncViewModel<TurnosData> {
  final TurnosRepository repo;
  TurnosViewModel([TurnosRepository? repo]) : repo = repo ?? TurnosRepository();

  @override
  Future<TurnosData> fetch() async {
    final r = await Future.wait([repo.actual(), repo.historial()]);
    final turno = r[0] as Map?;
    return (turno: turno, historial: r[1] as List, caja: turno == null ? [] : await _caja());
  }

  /// Entradas/salidas de efectivo del turno; vacío si el servidor aún no tiene la migración.
  Future<List> _caja() async {
    try {
      return await repo.movimientos();
    } on ApiException catch (e) {
      if (e.status == 'offline') rethrow;
      return [];
    }
  }

  /// Registra una entrada o salida de efectivo (el servidor valida que alcance el efectivo en caja).
  Future<void> movimientoCaja(String tipo, double monto, String concepto) async {
    await repo.movimiento(tipo, monto, concepto.trim());
    await load();
  }

  List get _h => data!.historial;
  double get totalVendido => _h.fold<double>(0, (s, t) => s + num0(t['ventas_totales']));
  int get totalVentas => _h.fold<int>(0, (s, t) => s + int0(t['cantidad_ventas']));
  double get diferenciaNeta => _h.fold<double>(0, (s, t) => s + num0(t['diferencia']));
  int get exactos => _h.where((t) => num0(t['diferencia']) == 0).length;
  int get sobrantes => _h.where((t) => num0(t['diferencia']) > 0).length;
  int get faltantes => _h.where((t) => num0(t['diferencia']) < 0).length;

  Future<void> abrir(double montoInicial) async {
    await repo.abrir(montoInicial);
    await load();
  }

  /// Cierra el turno y devuelve la diferencia (contado - esperado).
  Future<double> cerrar(double montoContado, String observaciones) async {
    final r = await repo.cerrar({
      'turno_id': data!.turno!['turno_id'],
      'monto_contado': montoContado,
      'observaciones_cierre': observaciones.trim().isEmpty ? null : observaciones.trim(),
    });
    await load();
    return num0(r['diferencia']);
  }
}
