import 'package:flutter_test/flutter_test.dart';
import 'package:punto_venta/views/impresion.dart';

void main() {
  test('el comprobante de corte genera un PDF (con acentos y notas)', () async {
    final doc = await documentoCorte({
      'turno_id': 7, 'usuario': 'Ana', 'almacen': 'Almacén General',
      'fecha_apertura': '2026-12-09 08:00:00', 'fecha_cierre': '2026-12-09 20:00:00',
      'cantidad_ventas': 3, 'ventas_totales': '958.50', 'tarjeta_ventas': '100', 'transferencia_ventas': '0',
      'efectivo_ventas': '858.50', 'monto_inicial': '500', 'entradas_efectivo': '0', 'salidas_efectivo': '50',
      'monto_esperado': '1308.50', 'monto_contado': '1300', 'diferencia': '-8.50', 'observaciones_cierre': 'Faltó cambio',
    });
    final bytes = await doc.save();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
