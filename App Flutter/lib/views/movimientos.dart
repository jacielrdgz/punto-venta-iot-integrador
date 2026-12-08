import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../viewmodels/movimientos_view_model.dart';
import 'widgets.dart';

/// Kardex de entradas, salidas, traspasos y existencias por almacén.
class MovimientosScreen extends StatefulWidget {
  const MovimientosScreen({super.key});
  @override
  State<MovimientosScreen> createState() => _MovimientosScreenState();
}

class _MovimientosScreenState extends State<MovimientosScreen> {
  final _buscar = TextEditingController();

  @override
  Widget build(BuildContext context) => VmView<MovimientosViewModel>(
        create: MovimientosViewModel.new,
        builder: (context, vm) {
          final d = vm.data!;
          final movs = vm.movimientos;
          final stock = vm.stock;
          final vista = vm.vista;

          return PageBody(children: [
            PageTitle(
              'Movimientos de Inventario',
              badge: '${vista == 'kardex' ? movs.length : stock.length} registros',
              subtitle: 'Kardex de entradas, salidas, traspasos y existencias por almacén',
              actions: [
                PrimaryButton('Nuevo movimiento', icon: Icons.add,
                    onPressed: () => showDialog<bool>(context: context, builder: (_) => _RegistrarDialog(vm: vm))),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                Segmented<String>(
                  solid: true,
                  value: vista,
                  onChanged: (v) => vm.filtrar(vista: v),
                  options: const [
                    ('kardex', 'Historial (Kardex)', Icons.history),
                    ('stock', 'Stock por Almacén', Icons.warehouse_outlined),
                  ],
                ),
                Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SearchBox(
                    controller: _buscar,
                    width: 230,
                    hint: vista == 'kardex' ? 'Buscar producto, concepto, nota...' : 'Buscar producto o código...',
                    onChanged: (v) => vm.filtrar(texto: v),
                  ),
                  FilterSelect<int?>(
                    value: vm.almacenId,
                    options: [(null, 'Todos los almacenes'), for (final a in d.almacenes) (int0(a['almacen_id']), '${a['nombre']}')],
                    onChanged: (v) => vm.filtrar(almacen: () => v),
                  ),
                  if (vista == 'kardex')
                    FilterSelect<String>(
                      value: vm.tipo,
                      options: const [('', 'Todos los tipos'), ('ENTRADA', 'Solo Entradas'), ('SALIDA', 'Solo Salidas')],
                      onChanged: (v) => vm.filtrar(tipo: v),
                    ),
                  if (vm.hayFiltros)
                    ClearFiltersButton(onPressed: () {
                      _buscar.clear();
                      vm.limpiarFiltros();
                    }),
                ]),
              ],
            ),
            if (vista == 'kardex')
              DataCard(
                key: const ValueKey('kardex'),
                rows: movs,
                emptyIcon: Icons.swap_horiz,
                emptyText: 'No hay movimientos que coincidan con el filtro',
                cols: [
                  Col('Fecha', (m) => Text(fecha(m['fecha']), style: ts(12, color: C.slate400))),
                  Col('Producto', (m) => Text('${m['producto']}', style: ts(14, weight: FontWeight.w500)), flex: 3),
                  Col('Almacén', (m) => _AlmacenChip('${m['almacen']}')),
                  Col('Concepto', (m) => Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Pill('${m['tipo']}', color: m['tipo'] == 'ENTRADA' ? C.emerald : C.rose),
                        Text('${m['concepto']}', style: ts(12, color: C.slate300)),
                      ]), flex: 3),
                  Col('Cantidad', (m) => Text('${m['tipo'] == 'ENTRADA' ? '+' : '-'}${m['cantidad']}',
                      style: ts(14, weight: FontWeight.w700, color: m['tipo'] == 'ENTRADA' ? C.emerald : C.rose)), flex: 1),
                  Col('Usuario', (m) => Text('${m['usuario']}', style: ts(12, color: C.slate400))),
                  Col('Observaciones', (m) => '${m['observaciones'] ?? ''}'.isEmpty
                      ? const Muted('Sin notas')
                      : Text('${m['observaciones']}', style: ts(12, color: C.slate300))),
                ],
              )
            else
              DataCard(
                key: const ValueKey('stock'),
                rows: stock,
                emptyIcon: Icons.inventory_2_outlined,
                emptyText: 'No hay existencias que coincidan con el filtro',
                cols: [
                  Col('Almacén', (s) => _AlmacenChip('${s['almacen']}')),
                  Col('Producto', (s) => Text('${s['producto']}', style: ts(14, weight: FontWeight.w500)), flex: 3),
                  Col('Código de Barras', (s) => '${s['codigo_barras'] ?? ''}'.isEmpty
                      ? const Muted('Sin código')
                      : Tag('${s['codigo_barras']}')),
                  Col('Stock Actual', (s) => Pill('${int0(s['stock_actual'])} uds.',
                      color: int0(s['stock_actual']) > 5 ? C.emerald : C.rose)),
                ],
              ),
          ]);
        },
      );
}

class _AlmacenChip extends StatelessWidget {
  final String nombre;
  const _AlmacenChip(this.nombre);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: C.slate800.withValues(alpha: .8),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.slate700.withValues(alpha: .7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.warehouse_outlined, size: 12, color: C.slate400),
          const SizedBox(width: 6),
          Flexible(child: Text(nombre, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w500))),
        ]),
      );
}

/// Registro de movimiento en tanda: catálogo a la izquierda, lista seleccionada a la derecha.
class _RegistrarDialog extends StatefulWidget {
  final MovimientosViewModel vm;
  const _RegistrarDialog({required this.vm});
  @override
  State<_RegistrarDialog> createState() => _RegistrarDialogState();
}

class _RegistrarDialogState extends State<_RegistrarDialog> {
  int? _concepto, _origen, _destino;
  final _obs = TextEditingController();
  final _buscar = TextEditingController();
  final _masiva = TextEditingController(text: '1');
  final List<Map<String, dynamic>> _items = []; // {producto_id, nombre, codigo_barras, cantidad}
  bool _saving = false;

  MovimientosData get _d => widget.vm.data!;
  bool get _esTraspaso => widget.vm.esTraspaso(_concepto);
  bool get _requiereStock => widget.vm.requiereStock(_concepto);
  int get _totalUnidades => _items.fold(0, (s, i) => s + (i['cantidad'] as int));
  int? _disponible(int productoId) => widget.vm.disponible(_origen, productoId);

  List get _filtrados {
    final q = _buscar.text.trim().toLowerCase();
    return _d.productos
        .where((p) => q.isEmpty || '${p['nombre']} ${p['codigo_barras'] ?? ''}'.toLowerCase().contains(q))
        .toList();
  }

  Map<String, dynamic> _nuevoItem(Map p) => {
        'producto_id': int0(p['producto_id']),
        'nombre': '${p['nombre']}',
        'codigo_barras': p['codigo_barras'],
        'cantidad': 1,
        'ctrl': TextEditingController(text: '1'),
      };

  void _setCantidad(Map<String, dynamic> item, int n) {
    item['cantidad'] = n < 1 ? 1 : n;
    (item['ctrl'] as TextEditingController).text = '${item['cantidad']}';
  }

  void _agregar(Map p) {
    final id = int0(p['producto_id']);
    final existente = _items.where((i) => i['producto_id'] == id).firstOrNull;
    setState(() {
      if (existente != null) {
        _setCantidad(existente, (existente['cantidad'] as int) + 1);
      } else {
        _items.add(_nuevoItem(p));
      }
    });
  }

  void _agregarTodos() {
    var omitidos = 0;
    setState(() {
      for (final p in _d.productos) {
        final id = int0(p['producto_id']);
        if (_items.any((i) => i['producto_id'] == id)) continue;
        if (_requiereStock && (_disponible(id) ?? 0) <= 0) {
          omitidos++;
          continue;
        }
        _items.add(_nuevoItem(p));
      }
    });
    if (omitidos > 0) toast(context, '$omitidos producto(s) omitidos por no tener stock en el origen');
  }

  void _enterBusqueda(String v) {
    final q = v.trim().toLowerCase();
    if (q.isEmpty) return;
    final exacto = _d.productos.where((p) => '${p['codigo_barras'] ?? ''}'.toLowerCase() == q).firstOrNull;
    final f = _filtrados;
    final p = exacto ?? (f.length == 1 ? f.first : null);
    if (p != null) {
      _agregar(p);
      _buscar.clear();
    }
  }

  Future<void> _registrar() async {
    setState(() => _saving = true);
    String? invalido;
    final ok = await run(context, () async {
      invalido = await widget.vm.registrar(
        conceptoId: _concepto,
        origen: _origen,
        destino: _destino,
        observaciones: _obs.text,
        items: [for (final i in _items) (productoId: i['producto_id'] as int, cantidad: i['cantidad'] as int)],
      );
    });
    if (!mounted) return;
    if (invalido != null) toast(context, invalido!, error: true);
    if (ok && invalido == null) {
      toast(context, 'Movimiento registrado');
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  Widget _select(String label, int? value, List items, String idKey, String Function(Map) text, ValueChanged<int?> onChanged,
          {String hint = 'Selecciona'}) =>
      Field(label,
          child: DropdownButtonFormField<int>(
            initialValue: value,
            isExpanded: true,
            dropdownColor: C.card,
            hint: Text(hint, style: ts(13, color: C.slate500)),
            style: ts(14),
            items: [for (final i in items) DropdownMenuItem(value: int0(i[idKey]), child: Text(text(i as Map)))],
            onChanged: onChanged,
          ));

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final campos = [
      _select('Concepto', _concepto, d.conceptos, 'concepto_id', (c) => '[${c['tipo']}] ${c['nombre']}',
          (v) => setState(() => _concepto = v), hint: 'Selecciona un concepto'),
      _select(_esTraspaso ? 'Almacén origen' : 'Almacén', _origen, d.almacenes, 'almacen_id', (a) => '${a['nombre']}',
          (v) => setState(() => _origen = v), hint: 'Selecciona almacén'),
      if (_esTraspaso)
        _select('Almacén destino', _destino, d.almacenes, 'almacen_id', (a) => '${a['nombre']}',
            (v) => setState(() => _destino = v), hint: 'Selecciona destino'),
      Field('Observaciones',
          optional: true,
          child: TextField(
            controller: _obs,
            maxLength: 255,
            decoration: const InputDecoration(hintText: 'Ej. Factura #402 o resurtido', counterText: ''),
          )),
    ];

    final catalogo = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _buscar,
            onChanged: (_) => setState(() {}),
            onSubmitted: _enterBusqueda,
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Buscar o escanear código (Enter)...',
              prefixIcon: Icon(Icons.search, size: 18, color: C.slate500),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: _agregarTodos,
          style: OutlinedButton.styleFrom(
            backgroundColor: C.slate800,
            foregroundColor: C.slate100,
            side: const BorderSide(color: C.slate700),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: const Icon(Icons.playlist_add_check, size: 18),
          label: const Text('Agregar todos', style: TextStyle(fontSize: 12)),
        ),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        height: wide ? 380 : 280,
        child: _filtrados.isEmpty
            ? Center(child: Text('No se encontraron productos con esa búsqueda', style: ts(12, color: C.slate500)))
            : GridView.extent(
                maxCrossAxisExtent: 320,
                mainAxisExtent: 64,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                children: [for (final p in _filtrados) _productoBtn(p as Map)],
              ),
      ),
    ]);

    final lista = Container(
      height: wide ? 432 : 340,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: const Color(0xFF0D1320),
          child: Row(children: [
            Expanded(
              child: Text('EN LISTA (${_items.length} · $_totalUnidades uds.)',
                  style: ts(11, color: C.slate300, weight: FontWeight.w600).copyWith(letterSpacing: .8)),
            ),
            if (_items.isNotEmpty)
              InkWell(
                onTap: () => setState(_items.clear),
                child: Text('Limpiar todo', style: ts(12, color: C.rose, weight: FontWeight.w500)),
              ),
          ]),
        ),
        if (_items.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF0B101B),
              border: Border(top: BorderSide(color: C.slate800), bottom: BorderSide(color: C.border)),
            ),
            child: Row(children: [
              Expanded(child: Text('Rellenar todos con:', style: ts(12, color: C.slate400))),
              SizedBox(width: 64, child: _cantidadInput(_masiva, (_) {})),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () {
                  final n = int.tryParse(_masiva.text) ?? 0;
                  if (n < 1) return;
                  setState(() {
                    for (final i in _items) {
                      _setCantidad(i, n);
                    }
                  });
                },
                style: TextButton.styleFrom(
                  foregroundColor: C.emerald,
                  backgroundColor: C.emerald600.withValues(alpha: .2),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: Size.zero,
                ),
                child: const Text('Aplicar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        Expanded(
          child: _items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.shopping_cart_outlined, size: 28, color: C.slate700),
                    const SizedBox(height: 8),
                    Text('Toca los productos, escanea un código o usa "Agregar todos"',
                        textAlign: TextAlign.center, style: ts(12, color: C.slate500)),
                  ]),
                )
              : ListView.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, color: C.border),
                  itemBuilder: (_, i) => _itemLista(i),
                ),
        ),
      ]),
    );

    return AppDialog(
      icon: Icons.swap_horiz,
      title: 'Registrar movimiento',
      subtitle: 'Escanea, toca los productos o carga el catálogo completo en una sola tanda',
      maxWidth: 1100,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        PrimaryButton('Registrar ($_totalUnidades uds.)', icon: Icons.check, loading: _saving, onPressed: _registrar),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, c) in campos.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(flex: (i == campos.length - 1 && !_esTraspaso) ? 2 : 1, child: c),
            ],
          ])
        else
          ...campos,
        const Divider(height: 1),
        const SizedBox(height: 16),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 7, child: catalogo),
            const SizedBox(width: 16),
            Expanded(flex: 5, child: lista),
          ])
        else ...[
          catalogo,
          const SizedBox(height: 16),
          lista,
        ],
      ]),
    );
  }

  Widget _productoBtn(Map p) {
    final disp = _disponible(int0(p['producto_id']));
    return Material(
      color: C.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.slate800)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        hoverColor: C.emerald500.withValues(alpha: .1),
        onTap: () => _agregar(p),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${p['nombre']}', overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w500)),
                const SizedBox(height: 2),
                Row(children: [
                  if ('${p['codigo_barras'] ?? ''}'.isNotEmpty)
                    Flexible(
                      child: Text('${p['codigo_barras']}  ',
                          overflow: TextOverflow.ellipsis, style: ts(11, color: C.slate500, mono: true)),
                    ),
                  if (disp != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: (disp > 0 ? C.emerald : C.rose).withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('Disp: $disp',
                          style: ts(10, color: disp > 0 ? C.emerald : C.rose, weight: FontWeight.w600)),
                    ),
                ]),
              ]),
            ),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: C.slate800.withValues(alpha: .8), borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.add, size: 14, color: C.slate400),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _cantidadInput(TextEditingController c, ValueChanged<String> onChanged) => TextField(
        controller: c,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: onChanged,
        style: ts(12, color: Colors.white, weight: FontWeight.w600),
        decoration: const InputDecoration(isDense: true, fillColor: C.card, contentPadding: EdgeInsets.symmetric(vertical: 8)),
      );

  Widget _itemLista(int index) {
    final item = _items[index];
    void ajustar(int delta) => setState(() => _setCantidad(item, (item['cantidad'] as int) + delta));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${item['nombre']}', overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w500)),
            if ('${item['codigo_barras'] ?? ''}'.isNotEmpty)
              Text('${item['codigo_barras']}', style: ts(10, color: C.slate500, mono: true)),
          ]),
        ),
        _miniBtn(Icons.remove, () => ajustar(-1)),
        const SizedBox(width: 6),
        SizedBox(
          width: 56,
          child: _cantidadInput(
            item['ctrl'] as TextEditingController,
            (v) => setState(() => item['cantidad'] = (int.tryParse(v) ?? 1).clamp(1, 1 << 30)),
          ),
        ),
        const SizedBox(width: 6),
        _miniBtn(Icons.add, () => ajustar(1)),
        ActionIcon(Icons.delete_outline, color: C.rose, onPressed: () => setState(() => _items.removeAt(index))),
      ]),
    );
  }

  Widget _miniBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: C.slate800, borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, size: 12, color: C.slate200),
        ),
      );
}
