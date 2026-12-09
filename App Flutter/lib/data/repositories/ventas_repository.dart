import '../api.dart';

class VentasRepository {
  /// estado: COMPLETADA | CANCELADA (null = todas).
  Future<List> historial({String? estado}) async =>
      await Api.get('ventas/get', estado == null ? null : {'estado': estado}) as List;

  /// items: [{producto_id, cantidad, descuento?}]; pagos: [{metodo, monto, referencia?}]
  Future<Map> registrar(List<Map<String, dynamic>> items, List<Map<String, dynamic>> pagos, {double descuentoGlobal = 0}) async =>
      await Api.post('ventas/post', {'items': items, 'pagos': pagos, 'descuento_global': descuentoGlobal}) as Map;

  /// Requiere permiso CANCELACIONES; solo ventas de un turno abierto. Devuelve el stock al almacén.
  Future<void> cancelar(dynamic ventaId, String motivo) => Api.post('ventas/cancelar', {'venta_id': ventaId, 'motivo': motivo});
}
