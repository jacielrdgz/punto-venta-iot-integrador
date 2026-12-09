// Genera capturas PNG de cada módulo en vista móvil (393x852 @3x) con los datos de ejemplo de layout_test.
// Uso: flutter test test/capturas_test.dart  -> salida en ../capturas_movil/
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punto_venta/data/api.dart';
import 'package:punto_venta/main.dart';
import 'package:punto_venta/views/shell.dart';

import 'layout_test.dart' as layout;

const _logico = Size(393, 852);
const _dpr = 3.0;
final _salida = Directory('../capturas_movil');

Future<void> _cargarFuentes() async {
  final sdk = Platform.environment['FLUTTER_ROOT']!;
  final dir = '$sdk/bin/cache/artifacts/material_fonts';
  Future<void> cargar(String familia, List<String> archivos) async {
    final loader = FontLoader(familia);
    for (final a in archivos) {
      final f = File(a.contains(':') ? a : '$dir/$a');
      if (f.existsSync()) loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
  }

  const roboto = ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf', 'roboto-light.ttf'];
  await cargar('Roboto', roboto);
  for (final f in ['FlutterTest', 'Ahem']) {
    await cargar(f, roboto); // familia por defecto de flutter_test (estilos sin fontFamily, p. ej. botones)
  }
  await cargar('Segoe UI Symbol', ['C:/Windows/Fonts/seguisym.ttf']); // flechas y símbolos
  await cargar('MaterialIcons', ['materialicons-regular.otf']);
  await cargar('monospace', ['C:/Windows/Fonts/consola.ttf', 'C:/Windows/Fonts/consolab.ttf']);
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final img = await layer.toImage(Offset.zero & (_logico * _dpr), pixelRatio: 1);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('${_salida.path}/$nombre.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  layout.main(); // registra setUp (API simulada, sesión) y sus tests de layout

  setUpAll(() async {
    _salida.createSync(recursive: true);
    await _cargarFuentes();
  });

  void enMovil(WidgetTester tester) {
    tester.view.physicalSize = _logico * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);
  }

  testWidgets('captura 00 Login', (tester) async {
    enMovil(tester);
    Session.i.user = null; // sin sesión: el router muestra el login
    await tester.pumpWidget(const App());
    router.go('/login');
    await tester.pump(const Duration(seconds: 2));
    await _capturar(tester, '00_Login');
    await tester.pumpWidget(const SizedBox());
  });

  for (final (i, m) in menu.indexed) {
    testWidgets('captura ${m.label}', (tester) async {
      enMovil(tester);
      await tester.pumpWidget(const App());
      router.go(m.path);
      await tester.pumpAndSettle();
      await _capturar(tester, '${(i + 1).toString().padLeft(2, '0')}_${m.label.replaceAll(' ', '_')}');
      if (i == 0) {
        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        await _capturar(tester, '00b_Menu_lateral');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
