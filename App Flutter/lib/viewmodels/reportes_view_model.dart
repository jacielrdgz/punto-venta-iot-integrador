import '../core/formato.dart';
import '../data/api.dart';
import '../data/repositories/catalogo_repository.dart';
import '../data/repositories/reportes_repository.dart';
import 'base_view_model.dart';

typedef ReportesData = ({Map? reporte, List productos, List almacenes});

/// Reportes del servidor (los mismos de la web): ventas por día/producto, cortes, kardex y stock bajo.
class ReportesViewModel extends AsyncViewModel<ReportesData> {
  final ReportesRepository repo;
  final CatalogoRepository catalogo;
  ReportesViewModel([ReportesRepository? repo, CatalogoRepository? catalogo])
      : repo = repo ?? ReportesRepository(),
        catalogo = catalogo ?? CatalogoRepository();

  static const tipos = [
    ('ventas_dia', 'Ventas por día'),
    ('ventas_producto', 'Por producto'),
    ('cortes', 'Cortes de caja'),
    ('kardex', 'Kardex'),
    ('stock_bajo', 'Stock bajo'),
  ];

  String tipo = 'ventas_dia';
  DateTime desde = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime hasta = DateTime.now();
  int? productoId, almacenId;

  bool get usaFechas => tipo != 'stock_bajo';
  bool get listo => tipo != 'kardex' || productoId != null;

  static String dia(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<ReportesData> fetch() async {
    // Catálogos para el kardex: se piden una vez; sin permiso quedan vacíos.
    var productos = data?.productos, almacenes = data?.almacenes;
    if (productos == null) {
      Future<List> seguro(Future<List> Function() f) async {
        try {
          return await f();
        } on ApiException catch (e) {
          if (e.status == 'offline') rethrow;
          return [];
        }
      }
      final r = await Future.wait([seguro(catalogo.productos), seguro(catalogo.almacenes)]);
      productos = r[0];
      almacenes = r[1];
    }
    Map? reporte;
    if (listo) {
      reporte = await repo.get(tipo, filtros);
    }
    return (reporte: reporte, productos: productos, almacenes: almacenes!);
  }

  Map<String, String> get filtros => {
        if (usaFechas) ...{'desde': dia(desde), 'hasta': dia(hasta)},
        if (tipo == 'kardex') 'producto_id': '$productoId',
        if (tipo == 'kardex' && almacenId != null) 'almacen_id': '$almacenId',
      };

  /// Hoy / 7 días / 30 días, como los botones de la web.
  void rango(int dias) {
    final n = DateTime.now();
    hasta = DateTime(n.year, n.month, n.day);
    desde = hasta.subtract(Duration(days: dias - 1));
    load();
  }

  Future<(List<int>, String)> excel() async =>
      (await repo.excel(tipo, filtros), '$tipo${usaFechas ? '_${dia(desde)}_${dia(hasta)}' : ''}.xlsx');

  /// Tarjetas de totales por tipo de reporte (mismas que la web).
  List<(String, String, String)> tarjetas(Map? r) {
    final t = r?['totales'] as Map?;
    if (t == null) return [];
    return switch (tipo) {
      'ventas_dia' => [
          ('Vendido', money(t['total']), '${t['ventas']} ventas'),
          ('Utilidad', money(t['utilidad']),
              num0(t['total']) == 0 ? '' : '${(num0(t['utilidad']) / num0(t['total']) * 1000).round() / 10}% de margen'),
          ('Descuentos', money(t['descuento']), '${t['canceladas']} cancelada(s)'),
          ('IVA incluido', money(t['iva']), 'Efectivo ${money(t['efectivo'])}'),
        ],
      'ventas_producto' => [
          ('Vendido', money(t['total']), '${t['cantidad']} unidades'),
          ('Costo', money(t['costo']), ''),
          ('Utilidad', money(t['utilidad']), '${t['margen']}% de margen'),
        ],
      'kardex' => [
          ('Saldo inicial', '${r!['saldo_inicial']}', '${r['producto'] ?? ''}'),
          ('Entradas', '${t['entrada']}', ''),
          ('Salidas', '${t['salida']}', ''),
          ('Saldo final', '${t['saldo']}', ''),
        ],
      _ => [],
    };
  }

  void cambiar({String? tipo, DateTime? desde, DateTime? hasta, int? Function()? producto, int? Function()? almacen}) {
    if (tipo != null) this.tipo = tipo;
    if (desde != null) this.desde = desde;
    if (hasta != null) this.hasta = hasta;
    if (producto != null) productoId = producto();
    if (almacen != null) almacenId = almacen();
    load();
  }

  /// Valor de una celda según el tipo de columna del servidor (moneda, numero, porcentaje, fecha, texto).
  static String formato(dynamic valor, String tipoCol) => switch (tipoCol) {
        'moneda' => money(valor),
        'numero' => '${int0(valor)}',
        'porcentaje' => '${num0(valor).toStringAsFixed(2)} %',
        'fecha' => valor == null ? '—' : ('$valor'.length <= 10 ? '$valor' : fecha(valor)),
        _ => '${valor ?? ''}',
      };
}
