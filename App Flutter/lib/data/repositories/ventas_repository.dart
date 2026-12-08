import '../api.dart';

class VentasRepository {
  Future<List> historial() async => await Api.get('ventas/get') as List;

  /// items: [{producto_id, cantidad}]
  Future<Map> registrar(List<Map<String, dynamic>> items, double pagoCon) async =>
      await Api.post('ventas/post', {'pago_con': pagoCon, 'items': items}) as Map;
}
