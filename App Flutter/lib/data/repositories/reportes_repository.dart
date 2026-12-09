import '../api.dart';

/// Reportes del servidor: {titulo, desde, hasta, columnas: [{field, header, tipo}], filas, totales}.
class ReportesRepository {
  Future<Map> get(String tipo, Map<String, String> filtros) async => await Api.get('reportes/$tipo', filtros) as Map;

  /// Mismo reporte en .xlsx (lo genera el servidor, como en la web).
  Future<List<int>> excel(String tipo, Map<String, String> filtros) =>
      Api.bytes('reportes/$tipo', {...filtros, 'formato': 'excel'});
}
