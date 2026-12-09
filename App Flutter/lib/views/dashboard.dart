import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../viewmodels/dashboard_view_model.dart';
import 'widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<DashboardViewModel>(
        create: DashboardViewModel.new,
        builder: (context, vm) {
          final d = vm.data!;
          final r = vm.resumen;
          final turno = d['turno_activo'] as Map?;
          final meses = vm.meses;
          final cantidad = int0(r['cantidad_ventas']);
          final ticket = vm.ticketPromedio;
          final wide = isWide(context);

          final grafica = AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Ventas por año', style: ts(16, color: Colors.white, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text.rich(TextSpan(style: ts(12, color: C.slate400), children: [
                      TextSpan(text: 'Total ${d['anio_actual']}: '),
                      TextSpan(
                        text: money(vm.totalAnio),
                        style: const TextStyle(color: C.emerald, fontWeight: FontWeight.w600),
                      ),
                    ])),
                  ]),
                ),
                FilterSelect<int>(
                  value: int0(d['anio_actual']),
                  options: [for (final a in d['anios_disponibles'] as List) (int0(a), '$a')],
                  onChanged: vm.cambiarAnio,
                ),
              ]),
              const SizedBox(height: 24),
              SizedBox(height: 256, child: _GraficaMeses(meses)),
            ]),
          );

          final masVendidos = AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Más vendidos', style: ts(16, color: Colors.white, weight: FontWeight.w700)),
              Text('Top 5 productos', style: ts(12, color: C.slate400)),
              const SizedBox(height: 16),
              if ((d['productos_mas_vendidos'] as List).isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('Sin ventas registradas', style: ts(14, color: C.slate500))),
                ),
              for (final (i, p) in (d['productos_mas_vendidos'] as List).indexed) ...[
                if (i > 0) const Divider(height: 24, color: C.border),
                Row(children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? C.emerald500.withValues(alpha: .2) : C.slate800.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(8),
                      border: i == 0 ? Border.all(color: C.emerald500.withValues(alpha: .3)) : null,
                    ),
                    child: Text('#${i + 1}',
                        style: ts(12, weight: FontWeight.w700, color: i == 0 ? C.emerald : C.slate400)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${p['nombre_producto']}',
                          overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w500)),
                      Text(money(p['total_ingresos']), style: ts(12, color: C.slate500)),
                    ]),
                  ),
                  Pill('${int0(p['total_cantidad'])} uds.'),
                ]),
              ],
            ]),
          );

          return PageBody(children: [
            // Estado rápido de turno y stock
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: turno != null ? C.emerald : C.slate600, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text.rich(TextSpan(style: ts(13, color: C.slate400), children: [
                        TextSpan(
                          text: turno != null ? 'Turno #${turno['turno_id']} abierto' : 'Sin turno de caja abierto',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                        if (turno != null) ...[
                          TextSpan(text: '  · ${turno['nombre_usuario']} (${turno['almacen']}) · Ventas turno: '),
                          TextSpan(
                              text: money(turno['ventas_totales']),
                              style: const TextStyle(color: C.emerald, fontWeight: FontWeight.w700)),
                        ] else
                          TextSpan(
                              text:
                                  '  · ${r['total_cortes']} corte(s) cerrados (${money(r['total_vendido_cortes'])})'),
                      ])),
                    ),
                  ]),
                  Text.rich(TextSpan(style: ts(12, color: C.slate400), children: [
                    const TextSpan(text: 'Stock total en almacenes: '),
                    TextSpan(
                        text: '${r['stock_total_almacenes']} uds.',
                        style: const TextStyle(color: C.slate200, fontWeight: FontWeight.w600)),
                  ])),
                ],
              ),
            ),
            // Alerta de stock mínimo, igual que la web (solo si hay productos).
            if ((d['stock_bajo'] as List? ?? []).isNotEmpty) _alertaStockBajo(context, r, d['stock_bajo'] as List),
            ResponsiveGrid(children: [
              StatTile(
                  'Ventas totales',
                  money(r['total_vendido']),
                  r.containsKey('utilidad_total')
                      ? '$cantidad operaciones · Utilidad ${money(r['utilidad_total'])}'
                      : '$cantidad operaciones',
                  Icons.account_balance_wallet_outlined),
              StatTile('Ventas hoy', money(r['ventas_hoy_total']), '${r['ventas_hoy_cantidad']} ventas hoy',
                  Icons.calendar_today_outlined,
                  color: C.sky, valueColor: C.emerald),
              StatTile('Unidades vendidas', '${r['unidades_vendidas']}', 'Artículos en total',
                  Icons.shopping_bag_outlined,
                  color: C.violet),
              StatTile('Ticket promedio', money(ticket), 'Por venta', Icons.show_chart, color: C.amber),
            ]),
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 8, child: grafica),
                const SizedBox(width: 24),
                Expanded(flex: 4, child: masVendidos),
              ])
            else ...[
              grafica,
              masVendidos,
            ],
            _tablaRecientes(vm),
          ]);
        },
      );

  Widget _alertaStockBajo(BuildContext context, Map r, List productos) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: C.amber.withValues(alpha: .05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.amber.withValues(alpha: .3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.warning_amber_rounded, size: 18, color: C.amber),
                const SizedBox(width: 10),
                Flexible(
                  child: Text('${int0(r['productos_stock_bajo'])} producto(s) en o por debajo del stock mínimo',
                      style: ts(14, color: const Color(0xFFFCD34D), weight: FontWeight.w700)),
                ),
              ]),
              TextButton(
                onPressed: () => context.go('/reportes'),
                child: Text('Ver reporte completo →', style: ts(12, color: const Color(0xFFFCD34D), weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in productos)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: int0(p['stock']) <= 0 ? C.rose500.withValues(alpha: .1) : C.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: int0(p['stock']) <= 0 ? C.rose500.withValues(alpha: .3) : C.amber.withValues(alpha: .2)),
                ),
                child: Text.rich(TextSpan(style: ts(12, color: C.slate200, weight: FontWeight.w500), children: [
                  TextSpan(text: '${p['nombre']}: '),
                  TextSpan(text: '${int0(p['stock'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' / mín. ${int0(p['stock_minimo'])}', style: const TextStyle(color: C.slate500)),
                ])),
              ),
          ]),
        ]),
      );

  Widget _tablaRecientes(DashboardViewModel vm) {
    final d = vm.data!;
    final header = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.border))),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Segmented<String>(
            value: vm.tab,
            onChanged: vm.cambiarTab,
            options: const [('ingresos', 'Ingresos RFID', null), ('ventas', 'Ventas recientes', null), ('cortes', 'Cortes de caja', null)],
          ),
          Text('Últimos 10 registros', style: ts(12, color: C.slate500)),
        ],
      ),
    );
    final folio = (String v) => Tag(v);
    return switch (vm.tab) {
      'ingresos' => DataCard(
          key: const ValueKey('ingresos'),
          header: header,
          paginate: false,
          rows: d['ingresos_recientes'] as List? ?? [],
          emptyIcon: Icons.badge_outlined,
          emptyText: 'Sin ingresos registrados',
          cols: [
            Col('Usuario', (r) => r['nombre_usuario'] != null
                ? Text('${r['nombre_usuario']}', style: ts(14, weight: FontWeight.w500))
                : const Muted('Desconocido')),
            Col('UID', (r) => folio('${r['uid']}')),
            Col('Estado', (r) => bool0(r['autorizado'])
                ? const Pill('Autorizado')
                : const Pill('Denegado', color: C.rose)),
            Col('Fecha', (r) => Text(fecha(r['created_at']), style: ts(12, color: C.slate400))),
          ],
        ),
      'ventas' => DataCard(
          key: const ValueKey('ventas'),
          header: header,
          paginate: false,
          rows: d['ventas_recientes'] as List,
          emptyIcon: Icons.receipt_long_outlined,
          emptyText: 'Sin ventas registradas',
          cols: [
            Col('Folio', (r) => folio('#${r['venta_id']}'), flex: 1),
            Col('Cajero', (r) => Text('${r['nombre_usuario'] ?? 'Sistema'}', style: ts(14, weight: FontWeight.w500))),
            Col('Artículos', (r) => Text('${int0(r['articulos'])} uds.', style: ts(14, color: C.slate400))),
            Col('Total', (r) => Text(money(r['total']), style: ts(14, color: C.emerald, weight: FontWeight.w700))),
            Col('Fecha', (r) => Text(fecha(r['fecha']), style: ts(12, color: C.slate400))),
          ],
        ),
      _ => DataCard(
          key: const ValueKey('cortes'),
          header: header,
          paginate: false,
          rows: d['cortes_recientes'] as List,
          emptyIcon: Icons.inbox_outlined,
          emptyText: 'Aún no hay cortes de caja cerrados',
          cols: [
            Col('Turno', (r) => folio('#${r['turno_id']}'), flex: 1),
            Col('Cajero', (r) => Text('${r['nombre_usuario'] ?? 'Sistema'}', style: ts(14, weight: FontWeight.w500))),
            Col('Ventas', (r) => Text(money(r['ventas_totales']), style: ts(14, color: C.emerald, weight: FontWeight.w700))),
            Col('Contado', (r) => Text(money(r['monto_contado']), style: ts(14))),
            Col('Diferencia', (r) => Pill(signedMoney(r['diferencia']), color: colorDiferencia(r['diferencia']))),
            Col('Cierre', (r) => Text(fecha(r['fecha_cierre']), style: ts(12, color: C.slate400))),
          ],
        ),
    };
  }
}

class _GraficaMeses extends StatelessWidget {
  final List meses;
  const _GraficaMeses(this.meses);

  @override
  Widget build(BuildContext context) {
    final max = meses.fold<double>(0, (m, e) => num0(e['total']) > m ? num0(e['total']) : m);
    return BarChart(BarChartData(
      maxY: max == 0 ? 100 : max * 1.15,
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => const FlLine(color: C.slate800, strokeWidth: 1),
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => C.slate800,
          getTooltipItem: (group, _, rod, _) => BarTooltipItem(
            '${meses[group.x]['mes']}\n${money(rod.toY)}\n${meses[group.x]['cantidad']} ventas',
            ts(12, color: Colors.white),
          ),
        ),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 64,
            getTitlesWidget: (v, meta) => v == meta.max
                ? const SizedBox()
                : Text(money(v).replaceAll('.00', ''), style: ts(10, color: C.slate500)),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (v, _) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${meses[v.toInt()]['mes']}', style: ts(11, color: C.slate400)),
            ),
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < meses.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: num0(meses[i]['total']),
              color: C.emerald500.withValues(alpha: .85),
              width: 16,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ]),
      ],
    ));
  }
}
