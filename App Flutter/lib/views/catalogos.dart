import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../viewmodels/catalogos_view_model.dart';
import 'widgets.dart';

String _txt(dynamic v) => '${v ?? ''}'.trim();
String? _nullIfEmpty(String v) => v.trim().isEmpty ? null : v.trim();

Future<void> _eliminar(BuildContext context, CatalogoViewModel vm, Map r) async {
  if (!await confirm(context, '¿Eliminar "${r['nombre']}"?') || !context.mounted) return;
  await run(context, () => vm.eliminar(r), ok: 'Elemento eliminado correctamente');
}

List<Widget> _acciones(VoidCallback editar, VoidCallback eliminar) => [
      ActionIcon(Icons.edit_outlined, tooltip: 'Editar', onPressed: editar),
      ActionIcon(Icons.delete_outline, tooltip: 'Eliminar', color: C.rose, onPressed: eliminar),
    ];

Widget _nombreConAvatar(Map r) => Row(children: [
      LetterAvatar(_txt(r['nombre'])),
      const SizedBox(width: 12),
      Flexible(child: Text(_txt(r['nombre']), style: ts(14, weight: FontWeight.w500))),
    ]);

/// Diálogo de alta/edición común: guarda con el ViewModel del catálogo.
class _FormDialog extends StatefulWidget {
  final IconData icon;
  final String titulo, subtitulo;
  final CatalogoViewModel vm;
  final Map<String, dynamic> Function() body;
  final String? Function() validar;
  final Widget Function(StateSetter setState) campos;
  const _FormDialog({
    required this.icon,
    required this.titulo,
    required this.subtitulo,
    required this.vm,
    required this.body,
    required this.validar,
    required this.campos,
  });
  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  bool _saving = false;

  Future<void> _guardar() async {
    final error = widget.validar();
    if (error != null) return toast(context, error, error: true);
    setState(() => _saving = true);
    final ok = await run(context, () => widget.vm.guardar(widget.body()), ok: 'Guardado correctamente');
    if (!mounted) return;
    ok ? Navigator.pop(context, true) : setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        icon: widget.icon,
        title: widget.titulo,
        subtitle: widget.subtitulo,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          PrimaryButton('Guardar', icon: Icons.check, loading: _saving, onPressed: _guardar),
        ],
        child: widget.campos(setState),
      );
}

// ================================================================ Productos

class ProductosScreen extends StatefulWidget {
  const ProductosScreen({super.key});
  @override
  State<ProductosScreen> createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  final _buscar = TextEditingController();

  @override
  Widget build(BuildContext context) => VmView<ProductosViewModel>(
        create: ProductosViewModel.new,
        builder: (context, vm) {
          final almacenes = vm.data!.almacenes;
          final desglosePor = vm.desglose;
          final filtrados = vm.filtrados;
          return PageBody(children: [
            PageTitle(
              'Productos',
              badge: '${filtrados.length} registrados',
              subtitle: 'Gestión de catálogo e inventario por almacén',
              actions: [PrimaryButton('Nuevo producto', icon: Icons.add, onPressed: () => _editar(vm, null))],
            ),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SearchBox(
                controller: _buscar,
                hint: 'Buscar por nombre o código de barras...',
                onChanged: (v) => vm.filtrar(texto: v),
              ),
              FilterSelect<int?>(
                value: vm.almacenId,
                options: [(null, 'Todos los almacenes'), for (final a in almacenes) (int0(a['almacen_id']), '${a['nombre']}')],
                onChanged: (v) => vm.filtrar(almacen: () => v),
              ),
              FilterSelect<String>(
                value: vm.filtroStock,
                options: const [
                  ('', 'Cualquier stock'),
                  ('con_stock', 'Con existencias'),
                  ('bajo', 'Stock bajo (1 - 5)'),
                  ('sin_stock', 'Sin stock (0)'),
                ],
                onChanged: (v) => vm.filtrar(stock: v),
              ),
              if (vm.hayFiltros)
                ClearFiltersButton(
                  onPressed: () {
                    _buscar.clear();
                    vm.limpiarFiltros();
                  },
                ),
            ]),
            DataCard(
              rows: filtrados,
              emptyIcon: Icons.inventory_2_outlined,
              emptyText: 'No hay productos que coincidan con el filtro',
              actions: (p) => _acciones(() => _editar(vm, p), () => _eliminar(context, vm, p)),
              cols: [
                Col('Producto', _nombreConAvatar, flex: 3),
                Col('Código de Barras',
                    (p) => _txt(p['codigo_barras']).isEmpty ? const Muted('Sin código') : Tag(_txt(p['codigo_barras']))),
                Col('Precio', (p) => Text(money(p['precio']), style: ts(14, color: C.emerald, weight: FontWeight.w700))),
                Col(vm.almacenId != null ? 'Stock (${vm.nombreAlmacen})' : 'Stock Total', (p) {
                  final s = vm.stockDe(p);
                  final desglose = desglosePor[int0(p['producto_id'])] ?? [];
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Pill('$s uds.', color: s > 5 ? C.emerald : C.rose),
                    if (vm.almacenId == null && desglose.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 4, runSpacing: 4, children: [
                        for (final d in desglose)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: C.bg, borderRadius: BorderRadius.circular(6), border: Border.all(color: C.slate800)),
                            child: Text.rich(TextSpan(style: ts(10, color: C.slate400, weight: FontWeight.w500), children: [
                              TextSpan(text: '${d['almacen']}: '),
                              TextSpan(
                                  text: '${int0(d['stock_actual'])}',
                                  style: const TextStyle(color: C.slate200, fontWeight: FontWeight.w700)),
                            ])),
                          ),
                      ]),
                    ],
                  ]);
                }, flex: 3),
              ],
            ),
          ]);
        },
      );

  Future<void> _editar(ProductosViewModel vm, Map? p) async {
    final nombre = TextEditingController(text: _txt(p?['nombre']));
    final codigo = TextEditingController(text: _txt(p?['codigo_barras']));
    final precio = TextEditingController(text: p == null ? '' : num0(p['precio']).toStringAsFixed(2));
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.inventory_2_outlined,
        titulo: p == null ? 'Nuevo producto' : 'Editar producto',
        subtitulo: 'Datos generales y precio',
        vm: vm,
        validar: () => nombre.text.trim().isEmpty
            ? 'El nombre es requerido'
            : (double.tryParse(precio.text) == null ? 'Captura un precio válido' : null),
        body: () => {
          if (p != null) 'producto_id': p['producto_id'],
          'nombre': nombre.text.trim(),
          'codigo_barras': _nullIfEmpty(codigo.text),
          'precio': double.parse(precio.text),
        },
        campos: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
          Field('Nombre del producto',
              child: TextField(controller: nombre, autofocus: true, decoration: const InputDecoration(hintText: 'Ej. Coca-Cola 600ml'))),
          Field('Código de barras',
              optional: true,
              child: TextField(
                controller: codigo,
                maxLength: 100,
                style: ts(14, mono: true),
                decoration: const InputDecoration(hintText: '7501055300075', counterText: ''),
              )),
          Field('Precio',
              child: TextField(
                controller: precio,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              )),
        ]),
      ),
    );
  }
}

// ================================================================ Almacenes

class AlmacenesScreen extends StatelessWidget {
  const AlmacenesScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<AlmacenesViewModel>(
        create: AlmacenesViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Almacenes',
            badge: '${vm.data!.length} registrados',
            subtitle: 'Gestión de almacenes, ubicaciones y almacén asignado a punto de venta',
            actions: [PrimaryButton('Nuevo almacén', icon: Icons.add, onPressed: () => _editar(context, vm, null))],
          ),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.business_outlined,
            emptyText: 'No hay almacenes registrados',
            actions: (a) =>
                _acciones(() => _editar(context, vm, a), () => _eliminar(context, vm, a)),
            cols: [
              Col('Almacén', _nombreConAvatar, flex: 3),
              Col('Ubicación', (a) => _txt(a['ubicacion']).isEmpty
                  ? const Muted('Sin ubicación')
                  : Text(_txt(a['ubicacion']), style: ts(14, color: C.slate300))),
              Col('Punto de Venta', (a) => bool0(a['es_venta'])
                  ? const Pill('Almacén de ventas', icon: Icons.shopping_bag_outlined)
                  : Text('—', style: ts(12, color: C.slate500))),
            ],
          ),
        ]),
      );

  Future<void> _editar(BuildContext context, AlmacenesViewModel vm, Map? a) async {
    final nombre = TextEditingController(text: _txt(a?['nombre']));
    final ubicacion = TextEditingController(text: _txt(a?['ubicacion']));
    var esVenta = bool0(a?['es_venta']);
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.business_outlined,
        titulo: a == null ? 'Nuevo almacén' : 'Editar almacén',
        subtitulo: 'Nombre, ubicación física y rol en caja',
        vm: vm,
        validar: () => nombre.text.trim().isEmpty ? 'El nombre es requerido' : null,
        body: () => {
          if (a != null) 'almacen_id': a['almacen_id'],
          'nombre': nombre.text.trim(),
          'ubicacion': _nullIfEmpty(ubicacion.text),
          'es_venta': esVenta,
        },
        campos: (setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          Field('Nombre del almacén',
              child: TextField(
                controller: nombre,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'Ej. Almacén General', counterText: ''),
              )),
          Field('Ubicación',
              optional: true,
              child: TextField(
                controller: ubicacion,
                maxLength: 200,
                decoration: const InputDecoration(hintText: 'Ej. Planta baja, pasillo B', counterText: ''),
              )),
          CheckCard(
            value: esVenta,
            onChanged: (v) => setState(() => esVenta = v),
            title: 'Usar como almacén de ventas (POS)',
            description: 'Solo puede haber uno activo; si eliges este, se desmarcará cualquier otro.',
          ),
        ]),
      ),
    );
  }
}

// ================================================================ Conceptos

class ConceptosScreen extends StatelessWidget {
  const ConceptosScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<ConceptosViewModel>(
        create: ConceptosViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Conceptos de Movimiento',
            badge: '${vm.data!.length} registrados',
            subtitle: 'Catálogo de entradas, salidas y traspasos de inventario',
            actions: [PrimaryButton('Nuevo concepto', icon: Icons.add, onPressed: () => _editar(context, vm, null))],
          ),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.sell_outlined,
            emptyText: 'No hay conceptos registrados',
            actions: (c) =>
                _acciones(() => _editar(context, vm, c), () => _eliminar(context, vm, c)),
            cols: [
              Col('Concepto', _nombreConAvatar, flex: 3),
              Col('Tipo', (c) => Pill('${c['tipo']}', color: c['tipo'] == 'ENTRADA' ? C.emerald : C.rose)),
              Col('Traspaso', (c) => bool0(c['es_traspaso']) ? const Pill('Sí', color: C.sky) : const Pill('No', color: C.slate400)),
            ],
          ),
        ]),
      );

  Future<void> _editar(BuildContext context, ConceptosViewModel vm, Map? c) async {
    final nombre = TextEditingController(text: _txt(c?['nombre']));
    var tipo = '${c?['tipo'] ?? 'ENTRADA'}';
    var traspaso = bool0(c?['es_traspaso']);
    Widget tipoBtn(String valor, IconData icon, Color color, StateSetter setState) => Expanded(
          child: OutlinedButton.icon(
            onPressed: () => setState(() => tipo = valor),
            icon: Icon(icon, size: 14),
            label: Text(valor, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: tipo == valor ? color.withValues(alpha: .15) : C.bg,
              foregroundColor: tipo == valor ? color : C.slate400,
              side: BorderSide(color: tipo == valor ? color.withValues(alpha: .4) : C.slate800),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        );
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.sell_outlined,
        titulo: c == null ? 'Nuevo concepto' : 'Editar concepto',
        subtitulo: 'Tipo de movimiento y comportamiento',
        vm: vm,
        validar: () => nombre.text.trim().isEmpty ? 'El nombre es requerido' : null,
        body: () => {
          if (c != null) 'concepto_id': c['concepto_id'],
          'nombre': nombre.text.trim(),
          'tipo': tipo,
          'es_traspaso': traspaso,
        },
        campos: (setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          Field('Nombre del concepto',
              child: TextField(
                controller: nombre,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'Ej. Compra a proveedor', counterText: ''),
              )),
          Field('Tipo de movimiento',
              child: Row(children: [
                tipoBtn('ENTRADA', Icons.south_west, C.emerald, setState),
                const SizedBox(width: 12),
                tipoBtn('SALIDA', Icons.north_east, C.rose, setState),
              ])),
          CheckCard(
            value: traspaso,
            onChanged: (v) => setState(() => traspaso = v),
            title: 'Es traspaso entre almacenes',
            description: 'Genera movimiento en almacén origen y destino',
          ),
        ]),
      ),
    );
  }
}
