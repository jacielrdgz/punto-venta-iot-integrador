import '../api.dart';

class MovimientosRepository {
  Future<List> kardex() async => await Api.get('movimiento/get') as List;
  Future<List> stock() async => await Api.get('movimiento/stock') as List;
  Future<List> conceptos() async => await Api.get('movimiento/conceptos') as List;
  Future<void> registrar(Map<String, dynamic> body) => Api.post('movimiento/registrar', body);
}
