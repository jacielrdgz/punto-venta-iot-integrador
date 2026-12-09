import '../core/formato.dart';
import '../data/repositories/catalogo_repository.dart';
import '../data/repositories/turnos_repository.dart';
import '../data/repositories/ventas_repository.dart';
import 'base_view_model.dart';

typedef PosData = ({List<Map<String, dynamic>> productos, Map? turno, Map? almacen});

/// Punto de venta: catálogo con stock del almacén POS, carrito y cobro.
class PosViewModel extends AsyncViewModel<PosData> {
  final CatalogoRepository catalogo;
  final TurnosRepository turnos;
  final VentasRepository ventas;
  PosViewModel([CatalogoRepository? catalogo, TurnosRepository? turnos, VentasRepository? ventas])
      : catalogo = catalogo ?? CatalogoRepository(),
        turnos = turnos ?? TurnosRepository(),
        ventas = ventas ?? VentasRepository();

  final Map<int, int> carrito = {}; // producto_id -> cantidad (en orden de alta)
  String filtro = 'todos'; // todos | disponibles | bajo
  String busqueda = '';
  double? pagoCon; // efectivo recibido
  String metodo = 'EFECTIVO'; // EFECTIVO | TARJETA | TRANSFERENCIA | MIXTO (tarjeta + efectivo)
  double descuento = 0; // descuento general de la venta (el servidor lo prorratea por línea)
  double montoTarjeta = 0; // solo en MIXTO
  String referencia = ''; // autorización de tarjeta o folio de transferencia

  @override
  Future<PosData> fetch() async {
    final r = await Future.wait([catalogo.productos(), catalogo.almacenes(), turnos.actual()]);
    final productos = [for (final p in r[0] as List) Map<String, dynamic>.from(p as Map)];
    final almacen = (r[1] as List).cast<Map>().where((a) => bool0(a['es_venta'])).firstOrNull;
    if (almacen != null) {
      // Stock del almacén POS (como la web). Sin permiso MOVIMIENTOS se usa el stock global.
      final stock = {
        for (final s in await catalogo.stock(almacenId: int0(almacen['almacen_id'])))
          int0(s['producto_id']): int0(s['stock_actual'])
      };
      if (stock.isNotEmpty) {
        for (final p in productos) {
          p['stock'] = stock[int0(p['producto_id'])] ?? 0;
        }
      }
    }
    for (final p in productos) {
      p['stock'] = int0(p['stock']);
    }
    return (productos: productos, turno: r[2] as Map?, almacen: almacen);
  }

  bool get operable => data!.turno != null && data!.almacen != null;
  Map<String, dynamic>? producto(int id) => data!.productos.where((p) => int0(p['producto_id']) == id).firstOrNull;
  double get subtotal => carrito.entries.fold(0, (s, e) => s + num0(producto(e.key)?['precio']) * e.value);
  double get total => _r2(subtotal - descuento.clamp(0, subtotal));
  int get articulos => carrito.values.fold(0, (s, c) => s + c);
  bool get usaEfectivo => metodo == 'EFECTIVO' || metodo == 'MIXTO';

  /// Efectivo que debe cubrir el cliente (total menos lo pagado con tarjeta en MIXTO).
  double get efectivoRequerido => switch (metodo) {
        'EFECTIVO' => total,
        'MIXTO' => _r2(total - montoTarjeta),
        _ => 0,
      };

  /// Error de cobro (mismas reglas que el servidor) o null si se puede cobrar.
  String? get errorCobro {
    if (!operable || carrito.isEmpty) return 'Agrega productos a la orden';
    if (descuento > subtotal) return 'El descuento es mayor que el total de la venta';
    if (metodo == 'MIXTO' && (montoTarjeta <= 0 || montoTarjeta > total)) {
      return 'El monto con tarjeta debe ser mayor a 0 y no superar el total';
    }
    if (usaEfectivo && (pagoCon ?? -1) < efectivoRequerido) return 'El pago es menor al total de la venta';
    return null;
  }

  bool get puedeCobrar => errorCobro == null;

  /// Pagos en el formato de `ventas/post`: [{metodo, monto, referencia?}].
  List<Map<String, dynamic>> get pagos {
    final ref = referencia.trim().isEmpty ? null : referencia.trim();
    return switch (metodo) {
      'TARJETA' || 'TRANSFERENCIA' => [
          {'metodo': metodo, 'monto': total, 'referencia': ref}
        ],
      'MIXTO' => [
          {'metodo': 'TARJETA', 'monto': montoTarjeta, 'referencia': ref},
          {'metodo': 'EFECTIVO', 'monto': pagoCon ?? 0},
        ],
      _ => [
          {'metodo': 'EFECTIVO', 'monto': pagoCon ?? 0}
        ],
    };
  }

  static double _r2(double v) => (v * 100).roundToDouble() / 100;
  static double _num(String t) => double.tryParse(t.replaceAll(',', '')) ?? 0;

  List<Map<String, dynamic>> get filtrados {
    final q = busqueda.trim().toLowerCase();
    return data!.productos.where((p) {
      final stock = p['stock'] as int;
      if (filtro == 'disponibles' && stock <= 0) return false;
      if (filtro == 'bajo' && (stock <= 0 || stock > 5)) return false;
      return q.isEmpty ||
          '${p['nombre']}'.toLowerCase().contains(q) ||
          '${p['codigo_barras'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }

  void buscar(String texto) {
    busqueda = texto;
    notifyListeners();
  }

  void cambiarFiltro(String f) {
    filtro = f;
    notifyListeners();
  }

  void setPago(String texto) {
    pagoCon = double.tryParse(texto.replaceAll(',', ''));
    notifyListeners();
  }

  void setMetodo(String m) {
    metodo = m;
    notifyListeners();
  }

  void setDescuento(String texto) {
    descuento = _num(texto);
    notifyListeners();
  }

  void setTarjeta(String texto) {
    montoTarjeta = _num(texto);
    notifyListeners();
  }

  void setReferencia(String texto) => referencia = texto;

  /// Suma o resta unidades respetando turno, almacén y stock. Devuelve un error o null.
  String? agregar(Map<String, dynamic> p, [int delta = 1]) {
    final almacen = data!.almacen;
    if (data!.turno == null) return 'Abre un turno de caja antes de agregar productos a la venta';
    if (almacen == null) return 'Configura un almacén de ventas en el módulo de Almacenes';
    final id = int0(p['producto_id']);
    final stock = p['stock'] as int;
    final nueva = (carrito[id] ?? 0) + delta;
    if (delta > 0 && stock <= 0) return 'Sin stock en ${almacen['nombre']} para ${p['nombre']}';
    if (nueva > stock) return 'Stock máximo alcanzado en ${almacen['nombre']} ($stock)';
    nueva <= 0 ? carrito.remove(id) : carrito[id] = nueva;
    notifyListeners();
    return null;
  }

  /// Producto por código de barras exacto, o el único resultado de la búsqueda.
  Map<String, dynamic>? porCodigo(String codigo) {
    codigo = codigo.trim();
    if (codigo.isEmpty) return null;
    final f = filtrados;
    return data!.productos.where((p) => p['codigo_barras'] == codigo).firstOrNull ?? (f.length == 1 ? f.first : null);
  }

  void limpiar() {
    carrito.clear();
    pagoCon = null;
    metodo = 'EFECTIVO';
    descuento = 0;
    montoTarjeta = 0;
    referencia = '';
    notifyListeners();
  }

  /// Registra la venta, vacía el carrito y recarga el stock. Devuelve el ticket.
  Future<Map> cobrar() async {
    final venta = await ventas.registrar(
        [for (final e in carrito.entries) {'producto_id': e.key, 'cantidad': e.value}], pagos,
        descuentoGlobal: _r2(descuento));
    limpiar();
    load();
    return venta;
  }
}
