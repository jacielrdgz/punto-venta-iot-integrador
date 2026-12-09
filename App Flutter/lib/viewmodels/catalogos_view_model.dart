import 'dart:typed_data';

import '../core/formato.dart';
import '../data/api.dart';
import '../data/repositories/catalogo_repository.dart';
import 'base_view_model.dart';

/// CRUD común de catálogos (`{recurso}/post_or_put`, `{recurso}/delete`).
abstract class CatalogoViewModel<T> extends AsyncViewModel<T> {
  final CatalogoRepository repo;
  final String recurso, idKey;
  CatalogoViewModel(this.recurso, this.idKey, [CatalogoRepository? repo]) : repo = repo ?? CatalogoRepository();

  Future<void> guardar(Map<String, dynamic> body) async {
    await repo.guardar(recurso, body);
    await load();
  }

  Future<void> eliminar(Map registro) async {
    await repo.eliminar(recurso, idKey, registro[idKey]);
    await load();
  }
}

class AlmacenesViewModel extends CatalogoViewModel<List> {
  AlmacenesViewModel([CatalogoRepository? repo]) : super('almacen', 'almacen_id', repo);
  @override
  Future<List> fetch() => repo.almacenes();
}

class ConceptosViewModel extends CatalogoViewModel<List> {
  ConceptosViewModel([CatalogoRepository? repo]) : super('concepto', 'concepto_id', repo);
  @override
  Future<List> fetch() => repo.conceptos();
}

class CategoriasViewModel extends CatalogoViewModel<List> {
  CategoriasViewModel([CatalogoRepository? repo]) : super('categoria', 'categoria_id', repo);
  @override
  Future<List> fetch() => repo.categorias();
}

/// Estaciones (lectores ESP32). Cada una tiene un hash que se configura en el firmware.
class EstacionesViewModel extends CatalogoViewModel<List> {
  EstacionesViewModel([CatalogoRepository? repo]) : super('estacion', 'estacion_id', repo);
  @override
  Future<List> fetch() => repo.estaciones();
}

typedef ProductosData = ({List productos, List almacenes, List stock, List categorias});

/// Productos con stock por almacén y filtros (texto, almacén, nivel de stock).
class ProductosViewModel extends CatalogoViewModel<ProductosData> {
  ProductosViewModel([CatalogoRepository? repo]) : super('producto', 'producto_id', repo);

  String texto = '';
  int? almacenId;
  int? categoriaId;
  String filtroStock = ''; // '', con_stock, bajo, sin_stock

  @override
  Future<ProductosData> fetch() async {
    final r = await Future.wait([repo.productos(), repo.almacenes(), repo.stock(), _categorias()]);
    return (productos: r[0], almacenes: r[1], stock: r[2], categorias: r[3]);
  }

  /// Sin la migración de categorías en el servidor, el módulo sigue funcionando sin ellas.
  Future<List> _categorias() async {
    try {
      return await repo.categorias();
    } on ApiException catch (e) {
      if (e.status == 'offline') rethrow;
      return [];
    }
  }

  Future<void> guardarProducto(Map<String, dynamic> body, {Uint8List? foto, String? fotoNombre}) async {
    await repo.guardarProducto(body, foto: foto, fotoNombre: fotoNombre);
    await load();
  }

  void filtrar({String? texto, int? Function()? almacen, int? Function()? categoria, String? stock}) {
    if (texto != null) this.texto = texto.trim();
    if (almacen != null) almacenId = almacen();
    if (categoria != null) categoriaId = categoria();
    if (stock != null) filtroStock = stock;
    notifyListeners();
  }

  void limpiarFiltros() => filtrar(texto: '', almacen: () => null, categoria: () => null, stock: '');

  bool get hayFiltros => texto.isNotEmpty || almacenId != null || categoriaId != null || filtroStock.isNotEmpty;

  /// Stock bajo: en o por debajo del stock mínimo del producto (5 si no tiene mínimo).
  static bool esBajo(Map p, int stock) {
    final minimo = int0(p['stock_minimo']);
    return minimo > 0 ? stock <= minimo : stock <= 5;
  }

  String? get nombreAlmacen =>
      data!.almacenes.where((a) => int0(a['almacen_id']) == almacenId).map((a) => '${a['nombre']}').firstOrNull;

  /// Stock distinto de cero por almacén, agrupado por producto.
  Map<int, List<Map>> get desglose {
    final r = <int, List<Map>>{};
    for (final s in data!.stock) {
      if (int0(s['stock_actual']) != 0) r.putIfAbsent(int0(s['producto_id']), () => []).add(s as Map);
    }
    return r;
  }

  /// Stock total, o el del almacén filtrado.
  int stockDe(Map p) {
    if (almacenId == null) return int0(p['stock']);
    return int0((desglose[int0(p['producto_id'])] ?? [])
        .where((d) => int0(d['almacen_id']) == almacenId)
        .firstOrNull?['stock_actual']);
  }

  List get filtrados {
    final q = texto.toLowerCase();
    return data!.productos.where((p) {
      final s = stockDe(p as Map);
      if (filtroStock == 'con_stock' && s <= 0) return false;
      if (filtroStock == 'bajo' && (s <= 0 || !esBajo(p, s))) return false;
      if (filtroStock == 'sin_stock' && s > 0) return false;
      if (categoriaId != null && int0(p['categoria_id']) != categoriaId) return false;
      return q.isEmpty || '${p['nombre']} ${p['codigo_barras'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }
}
