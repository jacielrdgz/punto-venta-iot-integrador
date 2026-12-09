import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punto_venta/views/login.dart';
import 'package:punto_venta/views/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('números de MySQL llegan como string', () {
    expect(num0('12.50'), 12.5);
    expect(num0(3), 3.0);
    expect(num0(null), 0);
    expect(int0('7'), 7);
    expect(money('1234.5'), contains('1,234.50'));
  });

  test('fecha acepta ISO y formato MySQL', () {
    expect(fecha('2025-06-05 22:04:37'), '05/06/2025 22:04');
    expect(fecha(null), '-');
  });

  testWidgets('login igual al web: selector de estación y solo RFID', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump();
    expect(find.text('ESTACIÓN'), findsOneWidget);
    expect(find.text('Recargar'), findsOneWidget);
    expect(find.text('Autenticación exclusiva por tarjeta RFID'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsNothing);
  });
}
