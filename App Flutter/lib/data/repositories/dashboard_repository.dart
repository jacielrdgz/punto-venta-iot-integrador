import '../api.dart';

class DashboardRepository {
  Future<Map> resumen({int? anio}) async => await Api.get('dashboard', anio == null ? null : {'anio': '$anio'}) as Map;
}
