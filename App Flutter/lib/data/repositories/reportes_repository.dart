import '../api.dart';

/// Reportes del servidor: {titulo, desde, hasta, columnas: [{field, header, tipo}], filas, totales}.
class ReportesRepository {
  Future<Map> get(String tipo, Map<String, String> filtros) async => await Api.get('reportes/$tipo', filtros) as Map;
}
