import '../core/formato.dart';
import '../data/repositories/catalogo_repository.dart';
import '../data/repositories/movimientos_repository.dart';
import 'base_view_model.dart';

typedef MovimientosData = ({List movimientos, List stock, List almacenes, List productos, List conceptos});

/// Kardex y stock por almacén con filtros; registro de movimientos en tanda.
class MovimientosViewModel extends AsyncViewModel<MovimientosData> {
  final MovimientosRepository repo;
  final CatalogoRepository catalogo;
  MovimientosViewModel([MovimientosRepository? repo, CatalogoRepository? catalogo])
      : repo = repo ?? MovimientosRepository(),
        catalogo = catalogo ?? CatalogoRepository();

  String vista = 'kardex'; // kardex | stock
  String texto = '';
  int? almacenId;
  String tipo = ''; // '' | ENTRADA | SALIDA

  @override
  Future<MovimientosData> fetch() async {
    final r = await Future.wait([repo.kardex(), repo.stock(), catalogo.almacenes(), catalogo.productos(), repo.conceptos()]);
    return (movimientos: r[0], stock: r[1], almacenes: r[2], productos: r[3], conceptos: r[4]);
  }

  void filtrar({String? vista, String? texto, int? Function()? almacen, String? tipo}) {
    if (vista != null) this.vista = vista;
    if (texto != null) this.texto = texto.trim();
    if (almacen != null) almacenId = almacen();
    if (tipo != null) this.tipo = tipo;
    notifyListeners();
  }

  void limpiarFiltros() => filtrar(texto: '', almacen: () => null, tipo: '');
  bool get hayFiltros => texto.isNotEmpty || almacenId != null || tipo.isNotEmpty;

  List get movimientos {
    final q = texto.toLowerCase();
    return data!.movimientos.where((m) {
      if (almacenId != null && int0(m['almacen_id']) != almacenId) return false;
      if (tipo.isNotEmpty && m['tipo'] != tipo) return false;
      return q.isEmpty ||
          '${m['producto']} ${m['concepto']} ${m['observaciones'] ?? ''} ${m['usuario']}'.toLowerCase().contains(q);
    }).toList();
  }

  List get stock {
    final q = texto.toLowerCase();
    return data!.stock.where((s) {
      if (almacenId != null && int0(s['almacen_id']) != almacenId) return false;
      return q.isEmpty || '${s['producto']} ${s['codigo_barras'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }

  Map? concepto(int? id) => data!.conceptos.where((c) => int0(c['concepto_id']) == id).firstOrNull;
  bool esTraspaso(int? conceptoId) => bool0(concepto(conceptoId)?['es_traspaso']);
  bool requiereStock(int? conceptoId) {
    final c = concepto(conceptoId);
    return c != null && (c['tipo'] == 'SALIDA' || bool0(c['es_traspaso']));
  }

  /// Existencia de un producto en un almacén (null si no hay almacén elegido).
  int? disponible(int? almacen, int productoId) {
    if (almacen == null) return null;
    return int0(data!.stock
        .where((s) => int0(s['almacen_id']) == almacen && int0(s['producto_id']) == productoId)
        .firstOrNull?['stock_actual']);
  }

  /// Valida y registra. Devuelve un mensaje de validación o null si se registró.
  Future<String?> registrar({
    required int? conceptoId,
    required int? origen,
    required int? destino,
    required String observaciones,
    required List<({int productoId, int cantidad})> items,
  }) async {
    if (conceptoId == null || origen == null) return 'Selecciona concepto y almacén';
    final traspaso = esTraspaso(conceptoId);
    if (traspaso && (destino == null || destino == origen)) return 'Selecciona un almacén destino distinto al origen';
    if (items.isEmpty) return 'Agrega al menos un producto';
    await repo.registrar({
      'concepto_id': conceptoId,
      'almacen_origen_id': origen,
      'almacen_destino_id': traspaso ? destino : null,
      'observaciones': observaciones.trim().isEmpty ? null : observaciones.trim(),
      'productos': [for (final i in items) {'producto_id': i.productoId, 'cantidad': i.cantidad}],
    });
    await load();
    return null;
  }
}
