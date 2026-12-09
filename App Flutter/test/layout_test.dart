import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:punto_venta/data/api.dart';
import 'package:punto_venta/data/local_db.dart';
import 'package:punto_venta/main.dart';
import 'package:punto_venta/views/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Renderiza cada módulo con datos de ejemplo en móvil y escritorio:
/// cualquier RenderFlex overflow hace fallar el test.
final _productos = [
  for (var i = 1; i <= 6; i++)
    {
      'producto_id': i,
      'nombre': i.isEven ? 'Coca-Cola Sin Azúcar 600ml retornable' : 'Sabritas',
      'codigo_barras': i == 3 ? null : '750105530007$i',
      'precio': '${i * 17}.50',
      'stock': i * 3,
      'stock_minimo': 5,
      'categoria_id': i.isEven ? 1 : null,
      'categoria': i.isEven ? 'Bebidas' : null,
      'categoria_color': i.isEven ? '#38BDF8' : null,
    }
];
final _categorias = [
  {'categoria_id': 1, 'nombre': 'Bebidas', 'color': '#38BDF8', 'productos': 3},
  {'categoria_id': 2, 'nombre': 'Botanas y dulces de temporada', 'color': null, 'productos': 0},
];
final _estaciones = [
  {'estacion_id': 1, 'nombre': 'Caja principal', 'estacion_hash': 'est_7f9c2a4b8e1d6035a9c4e2b71f8d3062', 'activo': 1},
  {'estacion_id': 2, 'nombre': 'Bodega', 'estacion_hash': 'a' * 64, 'activo': 0},
];
final _caja = [
  {'movimiento_caja_id': 1, 'tipo': 'SALIDA', 'monto': '200.00', 'concepto': 'Retiro a bóveda', 'fecha': '2026-12-07 12:00:00'},
  {'movimiento_caja_id': 2, 'tipo': 'ENTRADA', 'monto': '100.00', 'concepto': 'Cambio', 'fecha': '2026-12-07 09:00:00'},
];
final _reporte = {
  'titulo': 'Ventas por día',
  'columnas': [
    {'field': 'fecha', 'header': 'Fecha', 'tipo': 'fecha'},
    {'field': 'ventas', 'header': 'Ventas', 'tipo': 'numero'},
    {'field': 'total', 'header': 'Total', 'tipo': 'moneda'},
    {'field': 'margen', 'header': 'Margen', 'tipo': 'porcentaje'},
  ],
  'filas': [
    {'fecha': '2026-12-07', 'ventas': 9, 'total': 1234.5, 'margen': 31.2},
    {'fecha': '2026-12-08', 'ventas': 3, 'total': -20, 'margen': 0},
  ],
  'totales': {'ventas': 12, 'total': 1214.5},
};
final _almacenes = [
  {'almacen_id': 1, 'nombre': 'Almacén General de Mercancía', 'ubicacion': 'Planta baja, pasillo B', 'es_venta': 1},
  {'almacen_id': 2, 'nombre': 'Bodega', 'ubicacion': null, 'es_venta': 0},
];
final _stock = [
  for (final p in _productos)
    for (final a in _almacenes)
      {
        'producto_id': p['producto_id'],
        'almacen_id': a['almacen_id'],
        'almacen': a['nombre'],
        'producto': p['nombre'],
        'codigo_barras': p['codigo_barras'],
        'stock_actual': '${p['stock']}',
      }
];
final _turno = {
  'turno_id': 12,
  'fecha_apertura': '2026-12-07 08:00:00',
  'monto_inicial': '500.00',
  'ventas_totales': '1234.50',
  'cantidad_ventas': 9,
  'monto_esperado': '1734.50',
  'efectivo_ventas': '1000.00',
  'tarjeta_ventas': '200.00',
  'transferencia_ventas': '34.50',
  'entradas_efectivo': '100.00',
  'salidas_efectivo': '200.00',
  'cantidad_canceladas': 1,
  'descuentos': '10.00',
  'utilidad': '400.00',
  'nombre_usuario': 'devd',
  'almacen': 'Almacén General de Mercancía',
};
final _historial = [
  for (var i = 1; i <= 3; i++)
    {
      ..._turno,
      'turno_id': i,
      'usuario': 'jaciel',
      'fecha_cierre': '2026-12-0$i 20:00:00',
      'monto_contado': '1700.00',
      'diferencia': ['-34.50', '0.00', '12.00'][i - 1],
    }
];
final _ventas = [
  for (var i = 1; i <= 4; i++)
    {
      'venta_id': 100 + i,
      'fecha': '2026-12-07 1$i:15:00',
      'total': '245.00',
      'pago_con': '500.00',
      'cambio': '255.00',
      'nombre_usuario': 'devd',
      'cajero': 'devd',
      'estado': i == 2 ? 'CANCELADA' : 'COMPLETADA',
      'descuento': i == 3 ? '10.00' : '0.00',
      'pagos': [
        {'metodo': 'EFECTIVO', 'monto': '200.00'},
        if (i == 3) {'metodo': 'TARJETA', 'monto': '45.00', 'referencia': '123456'},
      ],
      'articulos': 3,
      'detalles': [
        {'nombre_producto': 'Coca-Cola Sin Azúcar 600ml', 'cantidad': 2, 'precio_unitario': '17.50', 'subtotal': '35.00'},
      ],
    }
];
final _conceptos = [
  {'concepto_id': 1, 'nombre': 'Compra a proveedor', 'tipo': 'ENTRADA', 'es_traspaso': 0},
  {'concepto_id': 2, 'nombre': 'Traspaso entre almacenes', 'tipo': 'SALIDA', 'es_traspaso': 1},
];
final _movimientos = [
  for (var i = 1; i <= 3; i++)
    {
      'fecha': '2026-12-07 10:00:00',
      'producto': 'Coca-Cola Sin Azúcar 600ml retornable',
      'almacen': 'Almacén General de Mercancía',
      'almacen_id': 1,
      'tipo': i.isEven ? 'SALIDA' : 'ENTRADA',
      'concepto': 'Compra a proveedor',
      'cantidad': 24,
      'usuario': 'devd',
      'observaciones': i == 1 ? 'Llegó la mercancía con dos cajas dañadas' : null,
    }
];
final _usuarios = [
  {
    'usuario_id': 1,
    'nombre_usuario': 'devd',
    'uid': '4030861C',
    'foto_perfil': null,
    'permisos': ['USUARIOS', 'PRODUCTOS', 'VENTAS', 'ALMACENES', 'CONCEPTOS', 'MOVIMIENTOS'],
  },
  {'usuario_id': 2, 'nombre_usuario': 'jaciel', 'uid': null, 'foto_perfil': null, 'permisos': []},
];
final _dashboard = {
  'resumen': {
    'cantidad_ventas': 120,
    'total_vendido': '45210.50',
    'ventas_hoy_total': '1234.50',
    'ventas_hoy_cantidad': 9,
    'unidades_vendidas': 410,
    'total_cortes': 3,
    'total_vendido_cortes': '9000.00',
    'stock_total_almacenes': 1520,
    'utilidad_total': '15000.00',
    'utilidad_hoy': '400.00',
    'productos_stock_bajo': 2,
  },
  'stock_bajo': [
    {'producto_id': 1, 'nombre': 'Sabritas', 'stock': 3, 'stock_minimo': 5},
  ],
  'turno_activo': _turno,
  'anio_actual': 2026,
  'anios_disponibles': [2026, 2025],
  'ventas_por_mes': [
    for (final m in ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'])
      {'mes': m, 'total': '3500.00', 'cantidad': 10}
  ],
  'productos_mas_vendidos': [
    for (final p in _productos.take(5))
      {'nombre_producto': p['nombre'], 'total_ingresos': '1500.00', 'total_cantidad': 40}
  ],
  'ingresos_recientes': [
    {'nombre_usuario': 'devd', 'uid': '4030861C', 'autorizado': 1, 'created_at': '2026-12-07 08:00:00'},
    {'nombre_usuario': null, 'uid': 'FFAA0011', 'autorizado': 0, 'created_at': '2026-12-07 07:59:00'},
  ],
  'ventas_recientes': _ventas,
  'cortes_recientes': _historial,
};

Object? _dataset(String path) => switch (path) {
      'dashboard' => _dashboard,
      'producto/get' => _productos,
      'almacen/get' => _almacenes,
      'movimiento/stock' => _stock,
      'movimiento/get' => _movimientos,
      'movimiento/conceptos' || 'concepto/get' => _conceptos,
      'turno_caja/actual' => _turno,
      'turno_caja/historial' => _historial,
      'ventas/get' => _ventas,
      'usuario/get' => _usuarios,
      'categoria/get' => _categorias,
      'estacion/listar' => _estaciones,
      'turno_caja/movimientos' => _caja,
      _ when path.startsWith('reportes/') => _reporte,
      _ => null,
    };

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate; // síncrono: compatible con el reloj falso de los widget tests
  LocalDb.ruta = inMemoryDatabasePath;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Api.client = MockClient((req) async {
      final path = req.url.path.split('/api/').last;
      return http.Response.bytes(utf8.encode(jsonEncode({'status': 'ok', 'dataset': _dataset(path)})), 200);
    });
    Session.i.user = {
      'token': 'test',
      'nombre_usuario': 'devd',
      'uid': '4030861C',
      'permisos': [
        'USUARIOS', 'PRODUCTOS', 'VENTAS', 'ALMACENES', 'CONCEPTOS', 'MOVIMIENTOS', //
        'CANCELACIONES', 'REPORTES', 'ESTACIONES',
      ],
    };
  });

  for (final size in const [Size(360, 740), Size(393, 852), Size(768, 1024), Size(1024, 768), Size(1280, 800)]) {
    for (final m in menu) {
      testWidgets('${m.label} sin overflow a ${size.width.toInt()}px', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const App());
        router.go(m.path);
        await tester.pumpAndSettle();
        expect(find.text(m.label), findsWidgets);
        await tester.pumpWidget(const SizedBox()); // desmonta y cancela timers
      });
    }
  }

  testWidgets('sidebar se expande y colapsa sin overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const App());
    router.go('/usuarios');
    await tester.pumpAndSettle();
    for (final icono in [Icons.keyboard_double_arrow_right, Icons.keyboard_double_arrow_left]) {
      await tester.tap(find.byIcon(icono));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30)); // frames intermedios de la animación
      }
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
  });
}
