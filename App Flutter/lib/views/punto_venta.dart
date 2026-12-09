import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../viewmodels/pos_view_model.dart';
import 'catalogos.dart' show fotoProductoUrl;
import 'impresion.dart';
import 'widgets.dart';

class PuntoVentaScreen extends StatelessWidget {
  const PuntoVentaScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      VmView<PosViewModel>(create: PosViewModel.new, builder: (context, vm) => _Pos(vm: vm));
}

class _Pos extends StatefulWidget {
  final PosViewModel vm;
  const _Pos({required this.vm});
  @override
  State<_Pos> createState() => _PosState();
}

class _PosState extends State<_Pos> {
  static const _denominaciones = [50, 100, 200, 500];
  final _busqueda = TextEditingController();
  final _busquedaFocus = FocusNode();
  final _pago = TextEditingController();
  final _descuento = TextEditingController();
  final _tarjeta = TextEditingController();
  final _referencia = TextEditingController();
  final _carritoKey = GlobalKey();
  bool _saving = false;

  PosViewModel get vm => widget.vm;
  bool get _puedeCobrar => vm.puedeCobrar && !_saving;

  void _agregar(Map<String, dynamic> p, [int delta = 1]) {
    final error = vm.agregar(p, delta);
    if (error != null) toast(context, error, error: true);
  }

  /// Lector de código de barras tipo teclado: escribe el código y manda Enter.
  void _buscarPorCodigo(String codigo) {
    final p = vm.porCodigo(codigo);
    if (p != null) {
      _agregar(p);
      _busqueda.clear();
      vm.buscar('');
    }
    _busquedaFocus.requestFocus();
  }

  void _setPago(String texto) {
    _pago.text = texto;
    vm.setPago(texto);
  }

  void _limpiarCampos() {
    for (final c in [_pago, _descuento, _tarjeta, _referencia]) {
      c.clear();
    }
  }

  void _limpiar() {
    _limpiarCampos();
    vm.limpiar();
  }

  Future<void> _cobrar() async {
    if (!_puedeCobrar) {
      if (vm.carrito.isNotEmpty && vm.errorCobro != null) toast(context, vm.errorCobro!, error: true);
      return;
    }
    setState(() => _saving = true);
    Map? venta;
    await run(context, () async => venta = await vm.cobrar());
    if (!mounted) return;
    setState(() => _saving = false);
    if (venta == null) return;
    _limpiarCampos();
    await showDialog<void>(context: context, builder: (c) => _TicketDialog(venta: venta!));
    _busquedaFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final d = vm.data!;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): _busquedaFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.f9): _cobrar,
      },
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 1000;
        final avisos = [
          if (d.turno == null)
            WarnBanner('Turno cerrado:', 'Abre un turno en la vista de Turno y Corte de Caja antes de cobrar ventas.',
                action: TextButton(onPressed: () => context.go('/turnos'), child: const Text('Ir a Turnos'))),
          if (d.almacen == null)
            const WarnBanner('Sin almacén de ventas asignado:',
                'Marca un almacén como Almacén de ventas (POS) en el módulo de Almacenes para operar la caja.'),
        ];
        final body = wide
            ? PageBody(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ...avisos,
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 8, child: _catalogo()),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: _terminal()),
                  ]),
                ]),
              ])
            : PageBody(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...avisos, _catalogo()]),
                KeyedSubtree(key: _carritoKey, child: _terminal()),
                const SizedBox(height: 56),
              ]);
        if (wide || vm.carrito.isEmpty) return body;
        // En móvil: barra fija con el total que lleva a la orden.
        return Stack(children: [
          body,
          Positioned(left: 12, right: 12, bottom: 12, child: _barraMovil()),
        ]);
      }),
    );
  }

  Widget _barraMovil() => Material(
        color: C.emerald600,
        borderRadius: BorderRadius.circular(16),
        elevation: 8,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Scrollable.ensureVisible(_carritoKey.currentContext!,
              duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              const Icon(Icons.shopping_cart, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text('$vm.articulos artículos', style: ts(14, color: Colors.white, weight: FontWeight.w600))),
              Text(money(vm.total), style: ts(16, color: Colors.white, weight: FontWeight.w800)),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down, color: Colors.white),
            ]),
          ),
        ),
      );

  Widget _catalogo() {
    final d = vm.data!;
    final filtrados = vm.filtrados;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Buscador / escáner
      Container(
        decoration: const BoxDecoration(
          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 15, offset: Offset(0, 6))],
        ),
        child: TextField(
          controller: _busqueda,
          focusNode: _busquedaFocus,
          autofocus: true,
          onChanged: vm.buscar,
          onSubmitted: _buscarPorCodigo,
          style: ts(14, weight: FontWeight.w500, color: C.slate100),
          decoration: InputDecoration(
            fillColor: C.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 20),
            hintText: 'Escanear código de barras o buscar producto...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.slate800)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: C.emerald500.withValues(alpha: .7), width: 1.5)),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 16, right: 8),
              child: Icon(Icons.qr_code_scanner, color: C.slate500),
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_busqueda.text.isNotEmpty)
                  IconButton(
                    onPressed: () {
                      _busqueda.clear();
                      vm.buscar('');
                    },
                    icon: const Icon(Icons.close, size: 16),
                    style: IconButton.styleFrom(backgroundColor: C.slate800, minimumSize: const Size(28, 28)),
                  ),
                if (isWide(context, 640)) ...[const SizedBox(width: 6), const _Kbd('F2')],
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Segmented<String>(
            value: vm.filtro,
            onChanged: vm.cambiarFiltro,
            options: const [('todos', 'Todos', null), ('disponibles', 'Con stock', null), ('bajo', 'Stock bajo', null)],
          ),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (d.turno != null) Pill('Turno #${d.turno!['turno_id']}', color: C.sky, icon: Icons.schedule, square: true),
            if (d.almacen != null) Pill('${d.almacen!['nombre']}', icon: Icons.warehouse_outlined, square: true),
            Text('${filtrados.length} resultados', style: ts(12, color: C.slate500, weight: FontWeight.w500)),
          ]),
        ],
      ),
      const SizedBox(height: 20),
      if (filtrados.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
          decoration: BoxDecoration(
            color: C.card.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.slate800),
          ),
          child: Column(children: [
            const IconBox(Icons.inventory_2_outlined, color: C.slate500, size: 56),
            const SizedBox(height: 12),
            Text('Sin coincidencias', style: ts(14, color: C.slate300, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Prueba con otro término o revisa el filtro de stock',
                textAlign: TextAlign.center, style: ts(12, color: C.slate500)),
          ]),
        )
      else
        ResponsiveGrid(
          minItemWidth: 165,
          spacing: 14,
          children: [for (final p in filtrados) _productoCard(p)],
        ),
    ]);
  }

  Widget _fotoProducto(Map<String, dynamic> p) {
    final inicial = Center(
      child: Text('${p['nombre'] ?? ''}'.isEmpty ? '?' : '${p['nombre']}'[0].toUpperCase(),
          style: ts(36, color: C.emerald.withValues(alpha: .6), weight: FontWeight.w900)),
    );
    final url = fotoProductoUrl(p['foto']);
    if (url == null) return inicial;
    return Image.network(url,
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, _, _) => inicial);
  }

  Widget _productoCard(Map<String, dynamic> p) {
    final stock = p['stock'] as int;
    final enCarrito = vm.carrito[int0(p['producto_id'])] ?? 0;
    final deshabilitado = stock <= 0 || !vm.operable;
    final stockColor = stock > 5 ? C.emerald : (stock > 0 ? C.amber : C.rose);
    return Opacity(
      opacity: deshabilitado ? .4 : 1,
      child: Material(
        color: deshabilitado ? C.panel.withValues(alpha: .6) : (enCarrito > 0 ? C.emerald500.withValues(alpha: .1) : C.card),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: enCarrito > 0 && !deshabilitado ? C.emerald500.withValues(alpha: .6) : C.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          hoverColor: C.hover,
          onTap: deshabilitado ? null : () => _agregar(p),
          child: SizedBox(
            height: 250,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Foto 4:3 con stock y cantidad encima, como la tarjeta de la web.
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(color: C.panel, border: Border(bottom: BorderSide(color: C.border))),
                  child: Stack(fit: StackFit.expand, children: [
                    _fotoProducto(p),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: stock > 5 ? C.bg.withValues(alpha: .8) : stockColor.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: stock > 5 ? C.slate700 : stockColor.withValues(alpha: .3)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 6, height: 6, decoration: BoxDecoration(color: stockColor, shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Text('$stock',
                              style: ts(11, weight: FontWeight.w700, color: stock > 5 ? C.slate100 : stockColor)),
                        ]),
                      ),
                    ),
                    if (enCarrito > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(color: C.emerald500, borderRadius: BorderRadius.circular(8)),
                          child: Text('×$enCarrito', style: ts(12, color: C.bg, weight: FontWeight.w800)),
                        ),
                      ),
                  ]),
                ),
              ),
              Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 60,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['nombre']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(14, color: C.slate100, weight: FontWeight.w600)),
                  if ('${p['codigo_barras'] ?? ''}'.isNotEmpty)
                    Text('${p['codigo_barras']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, color: C.slate500, mono: true)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.border))),
                child: Row(children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(money(p['precio']), style: ts(18, color: Colors.white, weight: FontWeight.w900)),
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: enCarrito > 0 ? C.emerald500 : C.slate800.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.add, size: 14, color: enCarrito > 0 ? C.bg : C.slate400),
                  ),
                ]),
              ),
            ]),
          ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _terminal() {
    final d = vm.data!;
    final pago = vm.pagoCon;
    final diferencia = (pago ?? 0) - vm.efectivoRequerido;
    final dinero = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    Widget etiqueta(String t) =>
        Text(t, style: ts(11, color: C.slate400, weight: FontWeight.w700).copyWith(letterSpacing: 1));
    return AppCard(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: const BoxDecoration(color: C.panel, border: Border(bottom: BorderSide(color: C.border))),
          child: Row(children: [
            const IconBox(Icons.shopping_cart_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Terminal de Cobro', style: ts(14, color: Colors.white, weight: FontWeight.w700)),
                Text('${d.almacen != null ? '${d.almacen!['nombre']} · ' : ''}${vm.articulos} artículos en orden',
                    style: ts(11, color: C.slate400)),
              ]),
            ),
            if (vm.carrito.isNotEmpty)
              ActionIcon(Icons.delete_outline, tooltip: 'Vaciar orden', color: C.slate500, onPressed: _limpiar),
          ]),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 200, maxHeight: 320),
          child: vm.carrito.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const IconBox(Icons.qr_code_scanner, color: C.slate500, size: 48),
                    const SizedBox(height: 12),
                    Text('Orden vacía', style: ts(14, color: C.slate300, weight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Selecciona productos o escanea un código', style: ts(12, color: C.slate500)),
                  ]),
                )
              : ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
                  for (final e in vm.carrito.entries)
                    if (vm.producto(e.key) case final p?) _itemCarrito(p, e.value),
                ]),
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(color: C.panel, border: Border(top: BorderSide(color: C.border))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Text('TOTAL',
                    style: ts(11, color: C.slate400, weight: FontWeight.w700).copyWith(letterSpacing: 2)),
              ),
              Text(money(vm.total), style: ts(30, color: Colors.white, weight: FontWeight.w900)),
            ]),
            if (vm.descuento > 0)
              Align(
                alignment: Alignment.centerRight,
                child: Text('Subtotal ${money(vm.subtotal)} · Descuento −${money(vm.descuento)}',
                    style: ts(12, color: C.amber)),
              ),
            const SizedBox(height: 16),
            etiqueta('MÉTODO DE PAGO'),
            const SizedBox(height: 8),
            Segmented<String>(
              value: vm.metodo,
              options: const [
                ('EFECTIVO', 'Efectivo', Icons.payments_outlined),
                ('TARJETA', 'Tarjeta', Icons.credit_card),
                ('TRANSFERENCIA', 'Transferencia', Icons.swap_horiz),
                ('MIXTO', 'Mixto', Icons.call_split),
              ],
              onChanged: vm.setMetodo,
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _descuento,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: dinero,
                  onChanged: vm.setDescuento,
                  decoration: const InputDecoration(labelText: 'Descuento', prefixText: '\$ ', hintText: '0.00'),
                ),
              ),
              if (vm.metodo != 'EFECTIVO') ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _referencia,
                    maxLength: 100,
                    onChanged: vm.setReferencia,
                    decoration: InputDecoration(
                      labelText: vm.metodo == 'TRANSFERENCIA' ? 'Folio' : 'Autorización',
                      hintText: 'Opcional',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ]),
            if (vm.metodo == 'MIXTO') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _tarjeta,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: dinero,
                onChanged: vm.setTarjeta,
                decoration: const InputDecoration(labelText: 'Monto con tarjeta', prefixText: '\$ ', hintText: '0.00'),
              ),
            ],
            if (vm.usaEfectivo) ...[
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: etiqueta(vm.metodo == 'MIXTO'
                    ? 'EFECTIVO RECIBIDO (FALTAN ${money(vm.efectivoRequerido)})'
                    : 'EFECTIVO RECIBIDO'),
              ),
              if (vm.total > 0 && pago != null)
                Text(diferencia >= 0 ? 'Cambio: ${money(diferencia)}' : 'Faltan: ${money(-diferencia)}',
                    style: ts(12, weight: FontWeight.w700, color: diferencia >= 0 ? C.emerald : C.amber)),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _pago,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: dinero,
              onChanged: vm.setPago,
              onSubmitted: (_) => _cobrar(),
              style: ts(18, color: Colors.white, weight: FontWeight.w700),
              decoration: const InputDecoration(hintText: '\$0.00', prefixText: '\$ '),
            ),
            if (vm.total > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                _montoRapido('Exacto', vm.efectivoRequerido, destacado: true),
                for (final m in _denominaciones) _montoRapido('\$$m', m.toDouble()),
              ]),
            ],
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _puedeCobrar ? _cobrar : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _saving
                    ? const SizedBox(
                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_outline, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(_saving ? 'Procesando...' : 'Cobrar ${money(vm.total)}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
                if (_puedeCobrar && isWide(context, 640)) ...[const SizedBox(width: 8), const _Kbd('F9', dark: true)],
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _montoRapido(String label, double monto, {bool destacado = false}) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: OutlinedButton(
            onPressed: () => _setPago(monto.toStringAsFixed(2)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: Size.zero,
              backgroundColor: destacado ? C.emerald500.withValues(alpha: .1) : C.card,
              foregroundColor: destacado ? C.emerald : C.slate300,
              side: BorderSide(color: destacado ? C.emerald500.withValues(alpha: .2) : C.slate800),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: FittedBox(child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
          ),
        ),
      );

  Widget _itemCarrito(Map<String, dynamic> p, int cantidad) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: C.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.border),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['nombre']}',
                  overflow: TextOverflow.ellipsis, style: ts(12, color: C.slate200, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${money(p['precio'])} c/u', style: ts(11, color: C.slate500)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: C.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.slate800),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _btnCantidad(Icons.remove, () => _agregar(p, -1), C.rose),
              SizedBox(
                width: 28,
                child: Text('$cantidad',
                    textAlign: TextAlign.center, style: ts(12, color: Colors.white, weight: FontWeight.w700)),
              ),
              _btnCantidad(Icons.add, () => _agregar(p), C.emerald),
            ]),
          ),
          SizedBox(
            width: 84,
            child: Text(money(num0(p['precio']) * cantidad),
                textAlign: TextAlign.right, style: ts(14, color: C.emerald, weight: FontWeight.w700)),
          ),
        ]),
      );

  Widget _btnCantidad(IconData icon, VoidCallback onTap, Color hover) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        hoverColor: hover.withValues(alpha: .2),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(color: C.slate800.withValues(alpha: .6), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 12, color: C.slate400),
        ),
      );
}

class _Kbd extends StatelessWidget {
  final String text;
  final bool dark;
  const _Kbd(this.text, {this.dark = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: dark ? Colors.black.withValues(alpha: .2) : C.bg,
          borderRadius: BorderRadius.circular(dark ? 4 : 8),
          border: dark ? null : Border.all(color: C.slate800),
        ),
        child: Text(text, style: ts(10, color: dark ? Colors.white : C.slate400, weight: FontWeight.w600, mono: true)),
      );
}

class _TicketDialog extends StatelessWidget {
  final Map venta;
  const _TicketDialog({required this.venta});
  @override
  Widget build(BuildContext context) => AppDialog(
        icon: Icons.check_circle_outline,
        title: 'Venta registrada',
        subtitle: 'Folio #${venta['venta_id']}',
        maxWidth: 380,
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Imprimir ticket'),
            onPressed: () => run(context, () => imprimirTicketVenta(venta['venta_id'])),
          ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        ],
        child: SummaryBox(
          rows: [
            if (num0(venta['descuento']) > 0) ...[
              ('Subtotal', Text(money(venta['subtotal']), style: ts(14))),
              ('Descuento', Text('−${money(venta['descuento'])}', style: ts(14, color: C.amber))),
            ],
            ('Total', Text(money(venta['total']), style: ts(14, color: Colors.white, weight: FontWeight.w700))),
            for (final p in (venta['pagos'] as List? ?? []))
              (metodoPago(p['metodo']), Text(money(p['monto']), style: ts(14))),
            if ((venta['pagos'] as List? ?? []).isEmpty) ('Pago con', Text(money(venta['pago_con']), style: ts(14))),
          ],
          total: ('Cambio', Text(money(venta['cambio']), style: ts(16, color: C.emerald, weight: FontWeight.w700))),
        ),
      );
}
