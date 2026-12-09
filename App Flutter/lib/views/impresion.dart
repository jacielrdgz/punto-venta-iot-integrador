import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/formato.dart';
import '../data/api.dart';

/// Ticket de venta: el PDF lo genera el servidor (ventas/ticket/{id}), como en la web.
/// Printing abre el diálogo de impresión del sistema (Chrome o Android: impresora o "Guardar como PDF").
Future<void> imprimirTicketVenta(dynamic ventaId) async {
  final bytes = Uint8List.fromList(await Api.bytes('ventas/ticket/$ventaId'));
  await Printing.layoutPdf(name: 'ticket_$ventaId', onLayout: (_) async => bytes);
}

/// Comprobante de corte con los mismos datos que imprimirCorte de la web (rollo de 80 mm).
Future<void> imprimirCorte(Map c) => Printing.layoutPdf(
      name: 'corte_${c['turno_id']}',
      onLayout: (_) async => (await documentoCorte(c)).save(),
    );

Future<pw.Document> documentoCorte(Map c) async {
  final dif = num0(c['diferencia']);
  final estado = dif == 0 ? 'CUADRA' : (dif > 0 ? 'SOBRANTE' : 'FALTANTE');
  final ventas = int0(c['cantidad_ventas']);
  final prom = ventas > 0 ? num0(c['ventas_totales']) / ventas : 0;
  final fuente = pw.Font.courier(), negrita = pw.Font.courierBold();

  pw.Widget fila(String a, String b, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(a, style: pw.TextStyle(font: bold ? negrita : fuente))),
          pw.Text(b, style: pw.TextStyle(font: bold ? negrita : fuente)),
        ]),
      );
  pw.Widget centro(String t, {bool bold = false, double size = 9}) =>
      pw.Center(child: pw.Text(t, style: pw.TextStyle(font: bold ? negrita : fuente, fontSize: size)));
  final linea = pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 6),
    child: pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: .6),
  );

  return pw.Document()
    ..addPage(pw.Page(
      pageFormat: PdfPageFormat.roll80,
      theme: pw.ThemeData.withFont(base: fuente, bold: negrita).copyWith(defaultTextStyle: pw.TextStyle(font: fuente, fontSize: 9)),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        centro('CORTE DE CAJA', bold: true, size: 13),
        centro('Turno #${c['turno_id']}', bold: true),
        if (c['usuario'] != null) centro('Cajero: ${c['usuario']}'),
        if (c['almacen'] != null) centro('Almacén: ${c['almacen']}'),
        linea,
        fila('Apertura:', fecha(c['fecha_apertura'])),
        fila('Cierre:', fecha(c['fecha_cierre'])),
        fila('Ventas:', '$ventas'),
        fila('Ticket prom.:', money(prom)),
        linea,
        fila('Ventas totales', money(c['ventas_totales'])),
        fila(' Tarjeta', money(c['tarjeta_ventas'])),
        fila(' Transferencia', money(c['transferencia_ventas'])),
        fila(' Efectivo', money(c['efectivo_ventas'])),
        if (int0(c['cantidad_canceladas']) > 0) fila('Canceladas', '${c['cantidad_canceladas']}'),
        linea,
        fila('Fondo inicial', money(c['monto_inicial'])),
        fila('+ Ventas en efectivo', money(c['efectivo_ventas'])),
        fila('+ Entradas', money(c['entradas_efectivo'])),
        fila('- Salidas', money(c['salidas_efectivo'])),
        fila('Efectivo esperado', money(c['monto_esperado']), bold: true),
        fila('Efectivo contado', money(c['monto_contado']), bold: true),
        fila('Diferencia ($estado)', signedMoney(dif), bold: true),
        if ('${c['observaciones_cierre'] ?? ''}'.isNotEmpty) ...[
          linea,
          pw.Text('Notas: ${c['observaciones_cierre']}', style: const pw.TextStyle(fontSize: 8)),
        ],
        linea,
        centro('Comprobante de cierre de turno'),
      ]),
    ));
}
