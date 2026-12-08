import 'package:flutter/material.dart';

import '../viewmodels/ventas_view_model.dart';
import 'widgets.dart';

class VentasScreen extends StatelessWidget {
  const VentasScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<VentasViewModel>(
        create: VentasViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Ventas',
            badge: '${vm.data!.length} registradas',
            subtitle: 'Historial de ventas y detalle de recibos',
            actions: [PrimaryButton('Actualizar', icon: Icons.refresh, onPressed: vm.load)],
          ),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.receipt_long_outlined,
            emptyText: 'No hay ventas registradas',
            actions: (v) => [
              ActionIcon(Icons.visibility_outlined, tooltip: 'Ver detalle', onPressed: () => verDetalle(context, v)),
            ],
            cols: [
              Col('Folio', (v) => Pill('#${v['venta_id']}', square: true), flex: 1),
              Col('Fecha', (v) => Text(fecha(v['fecha']), style: ts(14, color: C.slate400))),
              Col('Artículos', (v) => Tag('${VentasViewModel.articulos(v)} uds.', mono: false)),
              Col('Total', (v) => Text(money(v['total']), style: ts(14, color: Colors.white, weight: FontWeight.w700))),
              Col('Pago con', (v) => Text(money(v['pago_con']), style: ts(14, color: C.slate400))),
              Col('Cambio', (v) => Text(money(v['cambio']), style: ts(14, color: C.emerald, weight: FontWeight.w600))),
            ],
          ),
        ]),
      );
}

void verDetalle(BuildContext context, Map venta) => showDialog<void>(
      context: context,
      builder: (c) => AppDialog(
        icon: Icons.receipt_long_outlined,
        title: 'Venta #${venta['venta_id']}',
        subtitle: fecha(venta['fecha']),
        maxWidth: 500,
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar'))],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
            child: Column(children: [
              _fila(['PRODUCTO', 'CANT.', 'P. UNIT', 'SUBTOTAL'], header: true),
              for (final d in venta['detalles'] as List? ?? [])
                _fila(['${d['nombre_producto']}', '${d['cantidad']}', money(d['precio_unitario']), money(d['subtotal'])]),
            ]),
          ),
          const SizedBox(height: 16),
          SummaryBox(
            rows: [
              ('Pago con', Text(money(venta['pago_con']), style: ts(14))),
              ('Cambio', Text(money(venta['cambio']), style: ts(14, color: C.emerald, weight: FontWeight.w600))),
            ],
            total: ('Total', Text(money(venta['total']), style: ts(16, color: C.emerald, weight: FontWeight.w700))),
          ),
        ]),
      ),
    );

Widget _fila(List<String> c, {bool header = false}) {
  TextStyle st(int i) => header
      ? ts(11, color: C.slate400, weight: FontWeight.w600)
      : ts(13, color: i == 0 ? C.slate200 : (i == 3 ? Colors.white : C.slate400), weight: i == 0 || i == 3 ? FontWeight.w600 : FontWeight.w400);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: header ? C.panel : null,
      border: const Border(bottom: BorderSide(color: C.border)),
    ),
    child: Row(children: [
      Expanded(flex: 4, child: Text(c[0], style: st(0))),
      Expanded(flex: 2, child: Text(c[1], textAlign: TextAlign.center, style: st(1))),
      Expanded(flex: 3, child: Text(c[2], textAlign: TextAlign.right, style: st(2))),
      Expanded(flex: 3, child: Text(c[3], textAlign: TextAlign.right, style: st(3))),
    ]),
  );
}
