import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/api.dart';
import '../viewmodels/catalogos_view_model.dart';
import 'camara/camara.dart';
import 'widgets.dart';

String _txt(dynamic v) => '${v ?? ''}'.trim();
String? _nullIfEmpty(String v) => v.trim().isEmpty ? null : v.trim();

/// URL pública de la foto de un producto (misma regla que fotoProducto.js de la web).
String? fotoProductoUrl(dynamic foto) {
  final f = _txt(foto);
  if (f.isEmpty) return null;
  if (f.startsWith('http')) return f;
  return '$fotosProductosUrl/${f.split('#').first.replaceFirst(RegExp(r'^/?(storage/productos|productos|pp)/'), '')}';
}

/// Color '#RRGGBB' de una categoría (o gris si no tiene).
Color colorHex(dynamic hex) {
  final v = int.tryParse(_txt(hex).replaceFirst('#', ''), radix: 16);
  return v == null ? C.slate400 : Color(0xFF000000 | v);
}

/// Foto del producto o, si no tiene, avatar con su inicial.
Widget fotoOAvatar(Map p, {double size = 40}) {
  final url = fotoProductoUrl(p['foto']);
  if (url == null) return LetterAvatar(_txt(p['nombre']));
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    // El servidor no manda CORS en /productos: en Chrome se pinta como <img> HTML.
    child: Image.network(url, width: size, height: size, fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, _, _) => LetterAvatar(_txt(p['nombre']))),
  );
}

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
  final Future<void> Function(Map<String, dynamic> body)? guardar; // por defecto vm.guardar
  const _FormDialog({
    this.guardar,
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
    final ok = await run(context, () => (widget.guardar ?? widget.vm.guardar)(widget.body()), ok: 'Guardado correctamente');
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
              if (vm.data!.categorias.isNotEmpty)
                FilterSelect<int?>(
                  value: vm.categoriaId,
                  options: [
                    (null, 'Todas las categorías'),
                    for (final c in vm.data!.categorias) (int0(c['categoria_id']), '${c['nombre']}'),
                  ],
                  onChanged: (v) => vm.filtrar(categoria: () => v),
                ),
              FilterSelect<String>(
                value: vm.filtroStock,
                options: const [
                  ('', 'Cualquier stock'),
                  ('con_stock', 'Con existencias'),
                  ('bajo', 'Stock bajo (≤ mínimo)'),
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
                Col('Producto', (p) => Row(children: [
                      fotoOAvatar(p),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(_txt(p['nombre']), style: ts(14, weight: FontWeight.w500)),
                          if (_txt(p['categoria']).isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Pill(_txt(p['categoria']), color: colorHex(p['categoria_color'])),
                          ],
                        ]),
                      ),
                    ]), flex: 3),
                Col('Código de Barras',
                    (p) => _txt(p['codigo_barras']).isEmpty ? const Muted('Sin código') : Tag(_txt(p['codigo_barras']))),
                Col('Precio', (p) => Text(money(p['precio']), style: ts(14, color: C.emerald, weight: FontWeight.w700))),
                Col(vm.almacenId != null ? 'Stock (${vm.nombreAlmacen})' : 'Stock Total', (p) {
                  final s = vm.stockDe(p);
                  final desglose = desglosePor[int0(p['producto_id'])] ?? [];
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Pill('$s uds.', color: ProductosViewModel.esBajo(p, s) ? C.rose : C.emerald),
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
    final costo = TextEditingController(text: p == null ? '' : num0(p['costo']).toStringAsFixed(2));
    final minimo = TextEditingController(text: p == null ? '' : '${int0(p['stock_minimo'])}');
    var iva = p == null || p['iva_porcentaje'] == null ? 16 : int0(p['iva_porcentaje']);
    int? categoriaId = p?['categoria_id'] == null ? null : int0(p!['categoria_id']);
    Uint8List? foto;
    String? fotoNombre;
    final dinero = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.inventory_2_outlined,
        titulo: p == null ? 'Nuevo producto' : 'Editar producto',
        subtitulo: 'Datos generales, precio, costo e inventario',
        vm: vm,
        guardar: (body) => vm.guardarProducto(body, foto: foto, fotoNombre: fotoNombre),
        validar: () => nombre.text.trim().isEmpty
            ? 'El nombre es requerido'
            : (double.tryParse(precio.text) == null ? 'Captura un precio válido' : null),
        body: () => {
          if (p != null) 'producto_id': p['producto_id'],
          'nombre': nombre.text.trim(),
          'codigo_barras': _nullIfEmpty(codigo.text),
          'precio': double.parse(precio.text),
          'costo': double.tryParse(costo.text) ?? 0,
          'iva_porcentaje': iva,
          'stock_minimo': int.tryParse(minimo.text) ?? 0,
          'categoria_id': categoriaId,
        },
        campos: (setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (foto != null)
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(foto!, width: 56, height: 56, fit: BoxFit.cover))
            else if (p != null)
              fotoOAvatar(p, size: 56)
            else
              const IconBox(Icons.image_outlined, size: 56),
            const SizedBox(width: 12),
            for (final (origen, icono, texto) in const [
              (ImageSource.gallery, Icons.image_outlined, 'Archivo'),
              (ImageSource.camera, Icons.photo_camera_outlined, 'Cámara'),
            ])
              TextButton.icon(
                icon: Icon(icono, size: 18),
                label: Text(texto),
                onPressed: () async {
                  final (Uint8List, String)? r;
                  if (origen == ImageSource.camera) {
                    r = await tomarFoto(context);
                  } else {
                    final f = await ImagePicker().pickImage(source: origen, maxWidth: 1000, imageQuality: 85);
                    r = f == null ? null : (await f.readAsBytes(), f.name.contains('.') ? f.name : 'foto.jpg');
                  }
                  if (r == null || !mounted) return;
                  // El servidor acepta hasta 2 MB (jpg, png, webp).
                  if (r.$1.length > 2 * 1024 * 1024) return toast(context, 'La imagen supera 2 MB', error: true);
                  setState(() {
                    foto = r!.$1;
                    fotoNombre = r.$2;
                  });
                },
            ),
          ]),
          const SizedBox(height: 12),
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
          Field('Costo',
              optional: true,
              child: TextField(
                controller: costo,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: dinero,
                decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              )),
          Field('IVA incluido en el precio',
              child: Segmented<int>(
                value: iva,
                options: const [(16, '16 %', null), (8, '8 % (frontera)', null), (0, '0 % / exento', null)],
                onChanged: (v) => setState(() => iva = v),
              )),
          Field('Stock mínimo',
              optional: true,
              child: TextField(
                controller: minimo,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(hintText: 'Avisa cuando el stock llegue a este número'),
              )),
          if (vm.data!.categorias.isNotEmpty)
            Field('Categoría',
                optional: true,
                child: DropdownButtonFormField<int?>(
                  initialValue: categoriaId,
                  isExpanded: true,
                  dropdownColor: C.card,
                  style: ts(14),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sin categoría')),
                    for (final c in vm.data!.categorias)
                      DropdownMenuItem(value: int0(c['categoria_id']), child: Text('${c['nombre']}')),
                  ],
                  onChanged: (v) => setState(() => categoriaId = v),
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

// ================================================================ Categorías

const _coloresCategoria = ['#10B981', '#38BDF8', '#A78BFA', '#FBBF24', '#FB7185', '#F97316', '#94A3B8'];

class CategoriasScreen extends StatelessWidget {
  const CategoriasScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<CategoriasViewModel>(
        create: CategoriasViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Categorías',
            badge: '${vm.data!.length} registradas',
            subtitle: 'Agrupa los productos para filtrarlos en el punto de venta y en los reportes',
            actions: [PrimaryButton('Nueva categoría', icon: Icons.add, onPressed: () => _editar(context, vm, null))],
          ),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.sell_outlined,
            emptyText: 'No hay categorías registradas',
            actions: (c) => _acciones(() => _editar(context, vm, c), () => _eliminar(context, vm, c)),
            cols: [
              Col('Categoría', (c) => Pill(_txt(c['nombre']), color: colorHex(c['color'])), flex: 3),
              Col('Productos', (c) => Text('${int0(c['productos'])}', style: ts(14, color: C.slate300))),
            ],
          ),
        ]),
      );

  Future<void> _editar(BuildContext context, CategoriasViewModel vm, Map? c) async {
    final nombre = TextEditingController(text: _txt(c?['nombre']));
    var color = _txt(c?['color']).isEmpty ? _coloresCategoria.first : _txt(c?['color']).toUpperCase();
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.sell_outlined,
        titulo: c == null ? 'Nueva categoría' : 'Editar categoría',
        subtitulo: 'Nombre y color de la etiqueta',
        vm: vm,
        validar: () => nombre.text.trim().isEmpty ? 'El nombre es requerido' : null,
        body: () => {
          if (c != null) 'categoria_id': c['categoria_id'],
          'nombre': nombre.text.trim(),
          'color': color,
        },
        campos: (setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          Field('Nombre de la categoría',
              child: TextField(
                controller: nombre,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'Ej. Bebidas', counterText: ''),
              )),
          Field('Color',
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final hex in _coloresCategoria)
                  Semantics(
                    button: true,
                    selected: hex == color,
                    label: 'Color $hex',
                    child: InkWell(
                      onTap: () => setState(() => color = hex),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colorHex(hex),
                          shape: BoxShape.circle,
                          border: Border.all(color: hex == color ? Colors.white : Colors.transparent, width: 3),
                        ),
                      ),
                    ),
                  ),
              ])),
        ]),
      ),
    );
  }
}

// ================================================================ Estaciones

class EstacionesScreen extends StatelessWidget {
  const EstacionesScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<EstacionesViewModel>(
        create: EstacionesViewModel.new,
        builder: (context, vm) => PageBody(children: [
          PageTitle(
            'Estaciones',
            badge: '${vm.data!.length} registradas',
            subtitle: 'Cajas con lector RFID (ESP32). Cada estación se identifica con su hash.',
            actions: [PrimaryButton('Nueva estación', icon: Icons.add, onPressed: () => _editar(context, vm, null))],
          ),
          DataCard(
            rows: vm.data!,
            emptyIcon: Icons.wifi,
            emptyText: 'No hay estaciones registradas',
            actions: (e) => _acciones(() => _editar(context, vm, e), () => _eliminar(context, vm, e)),
            cols: [
              Col('Estación', _nombreConAvatar, flex: 2),
              Col('Hash para el ESP32', (e) => Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Tag(_txt(e['estacion_hash']))),
                    ActionIcon(Icons.copy, tooltip: 'Copiar hash', onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _txt(e['estacion_hash'])));
                      if (context.mounted) toast(context, 'Hash copiado');
                    }),
                  ]), flex: 3),
              Col('Estado', (e) => bool0(e['activo'])
                  ? const Pill('Activa')
                  : const Pill('Inactiva', color: C.slate400)),
            ],
          ),
        ]),
      );

  Future<void> _editar(BuildContext context, EstacionesViewModel vm, Map? e) async {
    final nombre = TextEditingController(text: _txt(e?['nombre']));
    var activo = e == null || bool0(e['activo']);
    var regenerar = false;
    await showDialog<bool>(
      context: context,
      builder: (_) => _FormDialog(
        icon: Icons.wifi,
        titulo: e == null ? 'Nueva estación' : 'Editar estación',
        subtitulo: e == null ? 'El hash se genera al guardar' : 'Nombre, estado y hash',
        vm: vm,
        validar: () => nombre.text.trim().isEmpty ? 'El nombre es requerido' : null,
        body: () => {
          if (e != null) 'estacion_id': e['estacion_id'],
          'nombre': nombre.text.trim(),
          'activo': activo,
          if (regenerar) 'regenerar_hash': true,
        },
        campos: (setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          Field('Nombre de la estación',
              child: TextField(
                controller: nombre,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'Ej. Caja 1', counterText: ''),
              )),
          CheckCard(
            value: activo,
            onChanged: (v) => setState(() => activo = v),
            title: 'Estación activa',
            description: 'Las estaciones inactivas no aparecen en el login',
          ),
          if (e != null) ...[
            const SizedBox(height: 12),
            CheckCard(
              value: regenerar,
              onChanged: (v) => setState(() => regenerar = v),
              title: 'Generar un hash nuevo',
              description: 'El lector con el hash anterior dejará de funcionar hasta reconfigurarlo',
            ),
          ],
        ]),
      ),
    );
  }
}
