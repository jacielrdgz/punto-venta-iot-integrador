import '../core/formato.dart';
import '../data/repositories/turnos_repository.dart';
import 'base_view_model.dart';

typedef TurnosData = ({Map? turno, List historial});

/// Turno de caja actual, apertura, corte e historial con métricas.
class TurnosViewModel extends AsyncViewModel<TurnosData> {
  final TurnosRepository repo;
  TurnosViewModel([TurnosRepository? repo]) : repo = repo ?? TurnosRepository();

  @override
  Future<TurnosData> fetch() async {
    final r = await Future.wait([repo.actual(), repo.historial()]);
    return (turno: r[0] as Map?, historial: r[1] as List);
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
