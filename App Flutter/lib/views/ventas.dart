import 'package:flutter/material.dart';

import '../data/api.dart';
import '../viewmodels/ventas_view_model.dart';
import 'impresion.dart';
import 'widgets.dart';

class VentasScreen extends StatelessWidget {
  const VentasScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<VentasViewModel>(
        create: VentasViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Ventas',
            badge: '${vm.resumen.completadas} completadas · ${money(vm.resumen.total)}'
                '${vm.resumen.canceladas > 0 ? ' · ${vm.resumen.canceladas} canceladas' : ''}',
            subtitle: 'Historial de ventas, cancelaciones y reimpresión de tickets',
            actions: [PrimaryButton('Actualizar', icon: Icons.refresh, onPressed: vm.load)],
          ),
          // Filtros como la web: Desde, Hasta, Estado + Filtrar / Hoy / Limpiar.
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final inicio in [true, false])
              OutlinedButton.icon(
                icon: const Icon(Icons.event, size: 16),
                label: Text('${inicio ? 'Desde' : 'Hasta'} ${fechaCorta(inicio ? vm.desde : vm.hasta)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: (inicio ? vm.desde : vm.hasta) ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) inicio ? vm.fechas(desde: d) : vm.fechas(hasta: d);
                },
              ),
            FilterSelect<String?>(
              value: vm.estado,
              options: const [(null, 'Todas'), ('COMPLETADA', 'Completadas'), ('CANCELADA', 'Canceladas')],
              onChanged: vm.filtrar,
            ),
            PrimaryButton('Filtrar', icon: Icons.filter_alt_outlined, onPressed: vm.load),
            TextButton(onPressed: vm.hoy, child: const Text('Hoy')),
            TextButton(onPressed: vm.limpiar, child: const Text('Limpiar')),
          ]),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.receipt_long_outlined,
            emptyText: 'No hay ventas registradas',
            actions: (v) => [
              ActionIcon(Icons.visibility_outlined, tooltip: 'Ver detalle', onPressed: () => verDetalle(context, v)),
              if (Session.i.can('CANCELACIONES') && !VentasViewModel.cancelada(v) && v['turno_estado'] != 'CERRADO')
                ActionIcon(Icons.block, tooltip: 'Cancelar venta', color: C.rose, onPressed: () => _cancelar(context, vm, v)),
            ],
            cols: [
              Col('Folio', (v) => Pill('#${v['venta_id']}', square: true), flex: 1),
              Col('Fecha', (v) => Text(fecha(v['fecha']), style: ts(14, color: C.slate400))),
              Col('Artículos', (v) => Tag('${VentasViewModel.articulos(v)} uds.', mono: false)),
              Col('Total', (v) {
                final cancelada = VentasViewModel.cancelada(v);
                return Text(money(v['total']),
                    style: ts(14, color: cancelada ? C.slate500 : Colors.white, weight: FontWeight.w700)
                        .copyWith(decoration: cancelada ? TextDecoration.lineThrough : null));
              }),
              Col('Pago', (v) => Text(
                  {for (final p in (v['pagos'] as List? ?? [])) metodoPago(p['metodo'])}.join(' + ').ifEmpty(money(v['pago_con'])),
                  style: ts(14, color: C.slate400))),
              Col('Estado', (v) => VentasViewModel.cancelada(v)
                  ? const Pill('Cancelada', color: C.rose)
                  : const Pill('Completada'), flex: 1),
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
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Imprimir ticket'),
            onPressed: () => run(c, () => imprimirTicketVenta(venta['venta_id'])),
          ),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar')),
        ],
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
          if (VentasViewModel.cancelada(venta))
            WarnBanner('Cancelada${venta['cancelado_por_nombre'] == null ? '' : ' por ${venta['cancelado_por_nombre']}'}:',
                '${venta['motivo_cancelacion'] ?? ''}'),
          SummaryBox(
            rows: [
              if (num0(venta['descuento']) > 0)
                ('Descuento', Text('−${money(venta['descuento'])}', style: ts(14, color: C.amber))),
              if (num0(venta['impuestos']) > 0) ('IVA incluido', Text(money(venta['impuestos']), style: ts(14))),
              for (final p in (venta['pagos'] as List? ?? []))
                ('${metodoPago(p['metodo'])}${p['referencia'] == null ? '' : ' (${p['referencia']})'}',
                    Text(money(p['monto']), style: ts(14))),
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

extension on String {
  String ifEmpty(String otro) => isEmpty ? otro : this;
}

Future<void> _cancelar(BuildContext context, VentasViewModel vm, Map venta) async {
  final motivo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AppDialog(
      icon: Icons.block,
      title: 'Cancelar venta #${venta['venta_id']}',
      subtitle: 'El stock regresa al almacén. Solo ventas del turno abierto.',
      maxWidth: 420,
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Volver')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.rose),
          onPressed: () {
            if (motivo.text.trim().length < 3) return toast(c, 'Escribe el motivo (mínimo 3 caracteres)', error: true);
            Navigator.pop(c, true);
          },
          child: const Text('Cancelar venta'),
        ),
      ],
      child: Field('Motivo',
          child: TextField(
            controller: motivo,
            autofocus: true,
            maxLength: 255,
            decoration: const InputDecoration(hintText: 'Ej. Cobro duplicado, el cliente devolvió el producto', counterText: ''),
          )),
    ),
  );
  if (ok != true || !context.mounted) return;
  await run(context, () => vm.cancelar(venta, motivo.text), ok: 'Venta cancelada');
}
