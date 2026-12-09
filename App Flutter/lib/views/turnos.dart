import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../viewmodels/turnos_view_model.dart';
import 'impresion.dart';
import 'widgets.dart';

/// Turno y corte de caja: turno actual o apertura, métricas acumuladas e historial de cortes.
class TurnosScreen extends StatelessWidget {
  const TurnosScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<TurnosViewModel>(
        create: TurnosViewModel.new,
        builder: (context, vm) {
          final (:turno, :historial, :caja) = vm.data!;
          final totalVendido = vm.totalVendido;
          final totalVentas = vm.totalVentas;
          final diferenciaNeta = vm.diferenciaNeta;
          final exactos = vm.exactos;
          final sobrantes = vm.sobrantes;
          final faltantes = vm.faltantes;

          return PageBody(children: [
            PageTitle(
              turno != null ? 'Turno #${turno['turno_id']} abierto' : 'Sin turno activo',
              subtitle: 'Control persistente de turno, efectivo esperado, cálculos y registro histórico de cortes',
              actions: [
                if (turno != null)
                  PrimaryButton('Realizar corte de caja', icon: Icons.lock_outline,
                      onPressed: () => showDialog<bool>(context: context, builder: (_) => _CorteDialog(vm: vm))),
              ],
            ),
            if (turno != null) _TurnoActual(turno: turno, vm: vm) else const _AbrirTurno(),
            // Movimientos de efectivo del turno: Fecha, Concepto, Usuario, Monto (como la web).
            if (turno != null && caja.isNotEmpty)
              DataCard(
                rows: caja,
                paginate: false,
                cols: [
                  Col('Fecha', (m) => Text(fecha(m['fecha']), style: ts(12, color: C.slate400))),
                  Col('Concepto', (m) => Text('${m['concepto']}', style: ts(14)), flex: 3),
                  Col('Usuario', (m) => Text('${m['usuario'] ?? ''}', style: ts(12, color: C.slate300))),
                  Col('Monto', (m) {
                    final entrada = m['tipo'] == 'ENTRADA';
                    return Text('${entrada ? '+' : '-'}${money(m['monto'])}',
                        style: ts(14, weight: FontWeight.w600, color: entrada ? C.emerald : C.rose));
                  }),
                ],
              ),
            ResponsiveGrid(children: [
              _Metrica('Total vendido en cortes', Icons.show_chart,
                  valor: Text(money(totalVendido), style: ts(18, color: C.emerald, weight: FontWeight.w700)),
                  nota: '$totalVentas ventas en ${historial.length} corte(s)'),
              _Metrica('Ticket promedio', Icons.sell_outlined,
                  valor: Text(money(totalVentas > 0 ? totalVendido / totalVentas : 0),
                      style: ts(18, color: C.slate100, weight: FontWeight.w700)),
                  nota: 'Por venta cerrada'),
              _Metrica('Diferencia neta', Icons.calculate_outlined,
                  valor: Text(signedMoney(diferenciaNeta),
                      style: ts(18,
                          weight: FontWeight.w700,
                          color: diferenciaNeta == 0 ? C.slate200 : colorDiferencia(diferenciaNeta))),
                  nota: 'Acumulado histórico'),
              _Metrica('Balance de cortes', Icons.check_box_outlined,
                  valor: Text.rich(TextSpan(style: ts(12, weight: FontWeight.w600), children: [
                    TextSpan(text: '$exactos exactos', style: const TextStyle(color: C.emerald)),
                    const TextSpan(text: '  ·  ', style: TextStyle(color: C.slate600)),
                    TextSpan(text: '$sobrantes sob.', style: const TextStyle(color: C.sky)),
                    const TextSpan(text: '  ·  ', style: TextStyle(color: C.slate600)),
                    TextSpan(text: '$faltantes falt.', style: const TextStyle(color: C.rose)),
                  ])),
                  nota: 'Estado de arqueos'),
            ]),
            DataCard(
              rows: historial,
              emptyIcon: Icons.inbox_outlined,
              emptyText: 'Aún no hay cortes de caja cerrados',
              // Columna Imprimir de la web: comprobante del corte.
              actions: (t) => [
                ActionIcon(Icons.print_outlined, tooltip: 'Imprimir corte', onPressed: () => run(context, () => imprimirCorte(t))),
              ],
              cols: [
                Col('Turno', (t) => Text('#${t['turno_id']}', style: ts(12, color: C.slate300, weight: FontWeight.w700, mono: true)),
                    flex: 1),
                Col('Cajero', (t) => Text('${t['usuario']}', style: ts(14))),
                Col('Cierre', (t) => Text(fecha(t['fecha_cierre']), style: ts(12, color: C.slate400))),
                Col('Inicial', (t) => Text(money(t['monto_inicial']), style: ts(12, color: C.slate300))),
                Col('Ventas', (t) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(money(t['ventas_totales']), style: ts(12, color: C.emerald, weight: FontWeight.w700)),
                      Text('${int0(t['cantidad_ventas'])} venta(s)', style: ts(10, color: C.slate500)),
                      if (num0(t['tarjeta_ventas']) > 0 || num0(t['transferencia_ventas']) > 0)
                        Text('Tarj. ${money(t['tarjeta_ventas'])} · Transf. ${money(t['transferencia_ventas'])}',
                            style: ts(10, color: C.slate500)),
                    ])),
                Col('Esperado', (t) => Text(money(t['monto_esperado']), style: ts(12, weight: FontWeight.w600))),
                Col('Contado', (t) => Text(money(t['monto_contado']), style: ts(12, color: Colors.white, weight: FontWeight.w600))),
                Col('Diferencia', (t) => Pill(signedMoney(t['diferencia']), color: colorDiferencia(t['diferencia']))),
              ],
            ),
          ]);
        },
      );
}

class _Metrica extends StatelessWidget {
  final String titulo, nota;
  final IconData icon;
  final Widget valor;
  const _Metrica(this.titulo, this.icon, {required this.valor, required this.nota});
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo.toUpperCase(),
                  style: ts(11, color: C.slate400, weight: FontWeight.w600).copyWith(letterSpacing: .8)),
              const SizedBox(height: 4),
              valor,
              const SizedBox(height: 2),
              Text(nota, style: ts(11, color: C.slate500)),
            ]),
          ),
          Icon(icon, size: 22, color: C.slate600),
        ]),
      );
}

class _TurnoActual extends StatelessWidget {
  final Map turno;
  final TurnosViewModel vm;
  const _TurnoActual({required this.turno, required this.vm});

  Widget _linea(String a, String b, {Color color = C.slate400}) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: ts(11, color: color))),
          Text(b, style: ts(11, color: color, weight: FontWeight.w600)),
        ]),
      );

  Widget _caja(String label, String valor,
          {Color color = C.slate200, bool destacado = false, List<Widget> extra = const []}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: destacado ? C.emerald500.withValues(alpha: .3) : C.slate800),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(),
              style: ts(11, color: destacado ? C.emerald : C.slate400, weight: FontWeight.w600).copyWith(letterSpacing: .8)),
          const SizedBox(height: 4),
          Text(valor, style: ts(destacado ? 24 : 20, color: color, weight: destacado ? FontWeight.w900 : FontWeight.w700)),
          if (extra.isNotEmpty) ...[const SizedBox(height: 8), ...extra],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final ventas = int0(turno['cantidad_ventas']);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.border))),
          child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 6, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: const BoxDecoration(color: C.emerald, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Text('Turno activo #${turno['turno_id']}', style: ts(14, color: Colors.white, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Flexible(child: Text('· Abierto el ${fecha(turno['fecha_apertura'])}', style: ts(12, color: C.slate400))),
            ]),
            Text(
              '$ventas venta(s) registrada(s)${ventas > 0 ? ' · Promedio ${money(num0(turno['ventas_totales']) / ventas)}' : ''}',
              style: ts(12, color: C.slate400),
            ),
          ]),
        ),
        // Mismas 4 cajas que la web: fondo, ventas (desglose por método), movimientos y esperado.
        ResponsiveGrid(minItemWidth: 200, maxColumns: 4, children: [
          _caja('Fondo inicial', money(turno['monto_inicial'])),
          _caja('Ventas del turno', money(turno['ventas_totales']), color: C.emerald, extra: [
            _linea('Efectivo', money(turno['efectivo_ventas'])),
            _linea('Tarjeta', money(turno['tarjeta_ventas'])),
            _linea('Transferencia', money(turno['transferencia_ventas'])),
            if (int0(turno['cantidad_canceladas']) > 0)
              _linea('Canceladas', '${int0(turno['cantidad_canceladas'])}', color: C.rose),
          ]),
          _caja('Movimientos de efectivo', money(num0(turno['entradas_efectivo']) - num0(turno['salidas_efectivo'])), extra: [
            _linea('Entradas', '+${money(turno['entradas_efectivo'])}', color: C.emerald),
            _linea('Salidas', '-${money(turno['salidas_efectivo'])}', color: C.rose),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (tipo, texto, icono) in const [
                ('ENTRADA', 'Entrada', Icons.add),
                ('SALIDA', 'Retiro / gasto', Icons.remove),
              ])
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
                  icon: Icon(icono, size: 14),
                  label: Text(texto, style: ts(12, weight: FontWeight.w600)),
                  onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _MovimientoCajaDialog(vm: vm, tipo: tipo, disponible: turno['monto_esperado'])),
                ),
            ]),
          ]),
          _caja('Efectivo esperado en caja', money(turno['monto_esperado']), color: Colors.white, destacado: true),
        ]),
      ]),
    );
  }
}

class _AbrirTurno extends StatefulWidget {
  const _AbrirTurno();
  @override
  State<_AbrirTurno> createState() => _AbrirTurnoState();
}

class _AbrirTurnoState extends State<_AbrirTurno> {
  final _monto = TextEditingController();
  bool _abriendo = false;

  Future<void> _abrir() async {
    final monto = double.tryParse(_monto.text);
    if (monto == null || monto < 0) return toast(context, 'Captura un fondo inicial válido', error: true);
    setState(() => _abriendo = true);
    final vm = context.read<TurnosViewModel>();
    await run(context, () => vm.abrir(monto), ok: 'Turno abierto');
    if (mounted) setState(() => _abriendo = false);
  }

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(24),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Abrir turno de caja', style: ts(16, color: Colors.white, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('Captura el fondo inicial en efectivo para habilitar el cobro en el punto de venta',
                  style: ts(12, color: C.slate400)),
              const SizedBox(height: 16),
              Field('Fondo inicial de caja',
                  child: TextField(
                    controller: _monto,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    onSubmitted: (_) => _abrir(),
                    decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
                  )),
              PrimaryButton('Abrir turno', icon: Icons.lock_open, loading: _abriendo, onPressed: _abrir),
            ]),
          ),
        ),
      );
}

class _CorteDialog extends StatefulWidget {
  final TurnosViewModel vm;
  const _CorteDialog({required this.vm});
  @override
  State<_CorteDialog> createState() => _CorteDialogState();
}

class _CorteDialogState extends State<_CorteDialog> {
  final _contado = TextEditingController();
  final _obs = TextEditingController();
  bool _cerrando = false;

  late final Map _turno = widget.vm.data!.turno!; // fijo: tras cerrar, el VM ya no tiene turno
  double get _esperado => num0(_turno['monto_esperado']);
  double get _montoContado => double.tryParse(_contado.text) ?? 0;

  void _setMonto(double v) => setState(() => _contado.text = v.toStringAsFixed(2));

  Future<void> _guardar() async {
    final monto = double.tryParse(_contado.text);
    if (monto == null || monto < 0) return toast(context, 'Captura el efectivo contado', error: true);
    setState(() => _cerrando = true);
    final ok = await run(context, () async {
      final diferencia = await widget.vm.cerrar(monto, _obs.text);
      if (mounted) toast(context, 'Turno cerrado. Diferencia: ${signedMoney(diferencia)}');
    });
    if (!mounted) return;
    ok ? Navigator.pop(context, true) : setState(() => _cerrando = false);
  }

  Widget _rapido(String label, VoidCallback onTap, {bool destacado = false}) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: Size.zero,
              backgroundColor: destacado ? C.emerald500.withValues(alpha: .1) : C.bg,
              foregroundColor: destacado ? C.emerald : C.slate300,
              side: BorderSide(color: destacado ? C.emerald500.withValues(alpha: .2) : C.slate800),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = _turno;
    final dif = _montoContado - _esperado;
    return AppDialog(
      icon: Icons.calculate_outlined,
      title: 'Corte de caja · Turno #${t['turno_id']}',
      subtitle: 'Captura el efectivo contado en caja',
      maxWidth: 460,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        PrimaryButton('Guardar corte', icon: Icons.check, loading: _cerrando, onPressed: _guardar),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SummaryBox(
          rows: [
            ('Fondo inicial', Text(money(t['monto_inicial']), style: ts(13, weight: FontWeight.w600))),
            if (t.containsKey('efectivo_ventas')) ...[
              (
                'Ventas en efectivo (${int0(t['cantidad_ventas'])})',
                Text('+${money(t['efectivo_ventas'])}', style: ts(13, color: C.emerald, weight: FontWeight.w600)),
              ),
              ('Entradas', Text('+${money(t['entradas_efectivo'])}', style: ts(13, color: C.emerald))),
              ('Salidas', Text('−${money(t['salidas_efectivo'])}', style: ts(13, color: C.rose))),
            ] else
              (
                'Ventas (${int0(t['cantidad_ventas'])})',
                Text('+${money(t['ventas_totales'])}', style: ts(13, color: C.emerald, weight: FontWeight.w600)),
              ),
          ],
          total: ('Efectivo esperado', Text(money(_esperado), style: ts(14, weight: FontWeight.w700))),
        ),
        const SizedBox(height: 16),
        Field('Efectivo contado en caja',
            child: Column(children: [
              TextField(
                controller: _contado,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              ),
              const SizedBox(height: 8),
              Row(children: [
                _rapido('Esperado', () => _setMonto(_esperado), destacado: true),
                for (final m in [50, 100, 200]) _rapido('+\$$m', () => _setMonto(_montoContado + m)),
              ]),
            ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
          child: Row(children: [
            Expanded(child: Text('Diferencia calculada', style: ts(12, color: C.slate400, weight: FontWeight.w500))),
            Text(signedMoney(dif), style: ts(14, color: colorDiferencia(dif), weight: FontWeight.w700)),
            const SizedBox(width: 4),
            Text('(${dif == 0 ? 'Cuadra' : dif > 0 ? 'Sobrante' : 'Faltante'})', style: ts(11, color: colorDiferencia(dif))),
          ]),
        ),
        Field('Observaciones',
            optional: true,
            child: TextField(
              controller: _obs,
              maxLength: 255,
              decoration: const InputDecoration(hintText: 'Ej. Entrega de valores o notas del turno', counterText: ''),
            )),
      ]),
    );
  }
}

/// Entrada o salida de efectivo durante el turno (retiros, cambio, pagos a proveedor...).
class _MovimientoCajaDialog extends StatefulWidget {
  final TurnosViewModel vm;
  final String tipo;
  final dynamic disponible;
  const _MovimientoCajaDialog({required this.vm, required this.tipo, this.disponible});
  @override
  State<_MovimientoCajaDialog> createState() => _MovimientoCajaDialogState();
}

class _MovimientoCajaDialogState extends State<_MovimientoCajaDialog> {
  final _monto = TextEditingController();
  final _concepto = TextEditingController();
  late final String _tipo = widget.tipo;
  bool _saving = false;

  Future<void> _guardar() async {
    final monto = double.tryParse(_monto.text) ?? 0;
    if (monto <= 0) return toast(context, 'Captura un monto mayor a 0', error: true);
    if (_concepto.text.trim().length < 3) return toast(context, 'Escribe el concepto (mínimo 3 caracteres)', error: true);
    setState(() => _saving = true);
    final ok = await run(context, () => widget.vm.movimientoCaja(_tipo, monto, _concepto.text),
        ok: _tipo == 'ENTRADA' ? 'Entrada registrada' : 'Salida registrada');
    if (!mounted) return;
    ok ? Navigator.pop(context) : setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        icon: _tipo == 'SALIDA' ? Icons.remove : Icons.add,
        title: _tipo == 'SALIDA' ? 'Retiro o gasto de efectivo' : 'Entrada de efectivo',
        subtitle: 'Disponible en caja: ${money(widget.disponible)}',
        maxWidth: 420,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          PrimaryButton('Registrar', icon: Icons.check, loading: _saving, onPressed: _guardar),
        ],
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Field('Monto',
              child: TextField(
                controller: _monto,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              )),
          Field('Motivo',
              child: TextField(
                controller: _concepto,
                maxLength: 150,
                decoration: const InputDecoration(hintText: 'Ej. Pago al proveedor de refrescos', counterText: ''),
              )),
        ]),
      );
}
