import '../api.dart';

/// Productos, almacenes y conceptos: mismo CRUD (`{recurso}/get`, `/post_or_put`, `/delete`).
class CatalogoRepository {
  Future<List> productos() async => await Api.get('producto/get') as List;
  Future<List> almacenes() async => await Api.get('almacen/get') as List;
  Future<List> conceptos() async => await Api.get('concepto/get') as List;

  /// Stock por almacén; requiere permiso MOVIMIENTOS (si falla devuelve lista vacía).
  Future<List> stock({int? almacenId}) async {
    try {
      return await Api.get('movimiento/stock', almacenId == null ? null : {'almacen_id': '$almacenId'}) as List;
    } on ApiException catch (e) {
      if (e.status == 'offline') rethrow;
      return [];
    }
  }

  Future<void> guardar(String recurso, Map<String, dynamic> body) => Api.post('$recurso/post_or_put', body);
  Future<void> eliminar(String recurso, String idKey, dynamic id) => Api.post('$recurso/delete', {idKey: id});
}
