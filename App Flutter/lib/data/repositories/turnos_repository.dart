import '../api.dart';

class TurnosRepository {
  Future<Map?> actual() async => await Api.get('turno_caja/actual') as Map?;
  Future<List> historial() async => await Api.get('turno_caja/historial') as List;
  Future<void> abrir(double montoInicial) => Api.post('turno_caja/abrir', {'monto_inicial': montoInicial});
  Future<Map> cerrar(Map<String, dynamic> body) async => await Api.post('turno_caja/cerrar', body) as Map;
}
