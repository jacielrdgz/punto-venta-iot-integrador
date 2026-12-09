import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../viewmodels/reportes_view_model.dart';
import 'widgets.dart';

class ReportesScreen extends StatelessWidget {
  const ReportesScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<ReportesViewModel>(
        create: ReportesViewModel.new,
        builder: (context, vm) {
          final r = vm.data!.reporte;
          final columnas = [for (final c in (r?['columnas'] as List? ?? [])) c as Map];
          final totales = r?['totales'] as Map? ?? {};
          Future<void> elegir(bool inicio) async {
            final d = await showDatePicker(
              context: context,
              initialDate: inicio ? vm.desde : vm.hasta,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (d != null) inicio ? vm.cambiar(desde: d) : vm.cambiar(hasta: d);
          }

          return PageBody(children: [
            PageTitle('Reportes',
                badge: r == null ? null : '${(r['filas'] as List? ?? []).length} filas',
                subtitle: 'Ventas, utilidad, cortes de caja, kardex e inventario bajo mínimo'),
            Segmented<String>(
              value: vm.tipo,
              options: [for (final (id, label) in ReportesViewModel.tipos) (id, label, null)],
              onChanged: (t) => vm.cambiar(tipo: t),
            ),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (vm.usaFechas) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.event, size: 16),
                  label: Text('Desde ${ReportesViewModel.dia(vm.desde)}'),
                  onPressed: () => elegir(true),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event, size: 16),
                  label: Text('Hasta ${ReportesViewModel.dia(vm.hasta)}'),
                  onPressed: () => elegir(false),
                ),
              ],
              if (vm.tipo == 'kardex') ...[
                FilterSelect<int?>(
                  value: vm.productoId,
                  options: [
                    (null, 'Selecciona un producto'),
                    for (final p in vm.data!.productos) (int0(p['producto_id']), '${p['nombre']}'),
                  ],
                  onChanged: (v) => vm.cambiar(producto: () => v),
                ),
                FilterSelect<int?>(
                  value: vm.almacenId,
                  options: [
                    (null, 'Todos los almacenes'),
                    for (final a in vm.data!.almacenes) (int0(a['almacen_id']), '${a['nombre']}'),
                  ],
                  onChanged: (v) => vm.cambiar(almacen: () => v),
                ),
              ],
              if (vm.loading) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
            if (vm.error != null) WarnBanner('No se pudo generar el reporte.', '${vm.error}'),
            if (!vm.listo)
              const WarnBanner('Kardex:', 'selecciona un producto para ver sus movimientos.')
            else if (r != null) ...[
              if (totales.isNotEmpty)
                SummaryBox(rows: [
                  for (final c in columnas)
                    if (totales.containsKey(c['field']))
                      ('${c['header']}',
                          Text(ReportesViewModel.formato(totales[c['field']], '${c['tipo']}'),
                              style: ts(14, color: C.slate200, weight: FontWeight.w600))),
                ]),
              DataCard(
                rows: r['filas'] as List? ?? [],
                emptyIcon: Icons.bar_chart,
                emptyText: 'Sin datos para este periodo',
                cols: [
                  for (final c in columnas)
                    Col('${c['header']}', (f) {
                      final v = f[c['field']];
                      final t = '${c['tipo']}';
                      final negativo = t == 'moneda' && num0(v) < 0;
                      return Text(ReportesViewModel.formato(v, t),
                          style: ts(13, color: negativo ? C.rose : C.slate300, mono: t == 'moneda' || t == 'numero'));
                    }),
                ],
              ),
            ],
          ]);
        },
      );
}
