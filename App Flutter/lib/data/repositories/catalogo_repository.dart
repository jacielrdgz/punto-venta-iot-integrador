import 'dart:typed_data';

import '../api.dart';

/// Productos, categorías, almacenes, conceptos y estaciones: mismo CRUD (`{recurso}/get`, `/post_or_put`, `/delete`).
class CatalogoRepository {
  Future<List> productos() async => await Api.get('producto/get') as List;
  Future<List> almacenes() async => await Api.get('almacen/get') as List;
  Future<List> conceptos() async => await Api.get('concepto/get') as List;
  Future<List> categorias() async => await Api.get('categoria/get') as List;
  Future<List> estaciones() async => await Api.get('estacion/listar') as List;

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
  /// Producto con foto opcional: multipart como el FormData de la web (todos los campos como texto).
  Future<void> guardarProducto(Map<String, dynamic> body, {Uint8List? foto, String? fotoNombre}) => foto == null
      ? guardar('producto', body)
      : Api.multipart('producto/post_or_put', {for (final e in body.entries) if (e.value != null) e.key: '${e.value}'},
          'foto', foto, fotoNombre ?? 'foto.jpg');

  Future<void> eliminar(String recurso, String idKey, dynamic id) => Api.post('$recurso/delete', {idKey: id});
}
