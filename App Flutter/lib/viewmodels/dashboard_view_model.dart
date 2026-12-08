import '../core/formato.dart';
import '../data/repositories/dashboard_repository.dart';
import 'base_view_model.dart';

/// Resumen de ventas, gráfica por año y últimos registros.
class DashboardViewModel extends AsyncViewModel<Map<String, dynamic>> {
  final DashboardRepository repo;
  DashboardViewModel([DashboardRepository? repo]) : repo = repo ?? DashboardRepository();

  int? anio;
  String tab = 'ingresos';

  @override
  Future<Map<String, dynamic>> fetch() async => Map<String, dynamic>.from(await repo.resumen(anio: anio));

  void cambiarAnio(int a) {
    anio = a;
    load();
  }

  void cambiarTab(String t) {
    tab = t;
    notifyListeners();
  }

  Map<String, dynamic> get resumen => Map<String, dynamic>.from(data!['resumen'] as Map);
  List get meses => data!['ventas_por_mes'] as List;
  double get totalAnio => meses.fold<double>(0, (s, m) => s + num0(m['total']));
  double get ticketPromedio {
    final n = int0(resumen['cantidad_ventas']);
    return n > 0 ? num0(resumen['total_vendido']) / n : 0;
  }
}
