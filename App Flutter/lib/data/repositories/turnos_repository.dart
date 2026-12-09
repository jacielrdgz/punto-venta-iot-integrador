import '../api.dart';

class TurnosRepository {
  Future<Map?> actual() async => await Api.get('turno_caja/actual') as Map?;
  Future<List> historial() async => await Api.get('turno_caja/historial') as List;
  Future<void> abrir(double montoInicial) => Api.post('turno_caja/abrir', {'monto_inicial': montoInicial});
  /// Entradas y salidas de efectivo del turno abierto.
  Future<List> movimientos() async => await Api.get('turno_caja/movimientos') as List;
  Future<void> movimiento(String tipo, double monto, String concepto) =>
      Api.post('turno_caja/movimiento', {'tipo': tipo, 'monto': monto, 'concepto': concepto});
  Future<Map> cerrar(Map<String, dynamic> body) async => await Api.post('turno_caja/cerrar', body) as Map;
}
