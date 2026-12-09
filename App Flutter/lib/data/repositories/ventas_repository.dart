import '../api.dart';

class VentasRepository {
  /// Filtros opcionales como la web: desde/hasta (yyyy-MM-dd) y estado COMPLETADA | CANCELADA.
  Future<List> historial({String? estado, String? desde, String? hasta}) async {
    final params = {'estado': ?estado, 'desde': ?desde, 'hasta': ?hasta};
    return await Api.get('ventas/get', params.isEmpty ? null : params) as List;
  }

  /// items: [{producto_id, cantidad, descuento?}]; pagos: [{metodo, monto, referencia?}]
  Future<Map> registrar(List<Map<String, dynamic>> items, List<Map<String, dynamic>> pagos, {double descuentoGlobal = 0}) async =>
      await Api.post('ventas/post', {'items': items, 'pagos': pagos, 'descuento_global': descuentoGlobal}) as Map;

  /// Requiere permiso CANCELACIONES; solo ventas de un turno abierto. Devuelve el stock al almacén.
  Future<void> cancelar(dynamic ventaId, String motivo) => Api.post('ventas/cancelar', {'venta_id': ventaId, 'motivo': motivo});
}
