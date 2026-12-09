import 'package:flutter_test/flutter_test.dart';
import 'package:punto_venta/viewmodels/reportes_view_model.dart';

void main() {
  test('formato de celdas de reportes', () {
    expect(ReportesViewModel.formato(1234.5, 'moneda'), contains('1,234.50'));
    expect(ReportesViewModel.formato('7', 'numero'), '7');
    expect(ReportesViewModel.formato(12.345, 'porcentaje'), '12.35 %');
    expect(ReportesViewModel.formato('2026-12-08', 'fecha'), '2026-12-08');
    expect(ReportesViewModel.formato(null, 'fecha'), '—');
    expect(ReportesViewModel.formato(null, 'texto'), '');
    expect(ReportesViewModel.dia(DateTime(2026, 3, 4)), '2026-03-04');
  });
}
