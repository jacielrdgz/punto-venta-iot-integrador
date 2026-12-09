import 'package:flutter_test/flutter_test.dart';
import 'package:punto_venta/viewmodels/pos_view_model.dart';

/// Reglas de cobro iguales a las del servidor (VentaController::calcularPagos).
void main() {
  PosViewModel vm() {
    final v = PosViewModel();
    v.data = (
      productos: [
        {'producto_id': 1, 'nombre': 'A', 'precio': '100.00', 'stock': 10}
      ],
      turno: {'turno_id': 1},
      almacen: {'almacen_id': 1, 'nombre': 'POS'},
    );
    v.agregar(v.data!.productos.first, 2); // subtotal 200
    return v;
  }

  test('efectivo con descuento', () {
    final v = vm()..setDescuento('20');
    expect(v.total, 180);
    v.setPago('150');
    expect(v.puedeCobrar, isFalse);
    v.setPago('200');
    expect(v.puedeCobrar, isTrue);
    expect(v.pagos, [
      {'metodo': 'EFECTIVO', 'monto': 200.0}
    ]);
  });

  test('descuento mayor al subtotal no se cobra', () {
    final v = vm()
      ..setMetodo('TARJETA')
      ..setDescuento('250');
    expect(v.errorCobro, contains('descuento'));
  });

  test('tarjeta cobra el total sin efectivo', () {
    final v = vm()
      ..setMetodo('TARJETA')
      ..setReferencia(' 9876 ');
    expect(v.puedeCobrar, isTrue);
    expect(v.pagos.single, {'metodo': 'TARJETA', 'monto': 200.0, 'referencia': '9876'});
  });

  test('mixto: tarjeta + efectivo que cubre el resto', () {
    final v = vm()
      ..setMetodo('MIXTO')
      ..setTarjeta('120');
    expect(v.efectivoRequerido, 80);
    v.setPago('50');
    expect(v.puedeCobrar, isFalse);
    v.setPago('100');
    expect(v.puedeCobrar, isTrue);
    v.setTarjeta('250');
    expect(v.puedeCobrar, isFalse);
  });
}
