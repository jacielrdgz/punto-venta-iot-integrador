import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/api.dart';
import '../models/usuario_local.dart';
import '../viewmodels/sincronizacion_view_model.dart';
import '../viewmodels/usuarios_view_model.dart';
import 'camara/camara.dart';
import 'widgets.dart';

String? fotoUrl(dynamic foto) {
  final f = '${foto ?? ''}';
  if (f.isEmpty) return null;
  if (f.startsWith('http')) return f;
  return '$fotosUrl/${f.replaceFirst(RegExp(r'^/?(storage/perfiles|pp)/'), '')}';
}

class UsuariosScreen extends StatelessWidget {
  const UsuariosScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<UsuariosViewModel>(
        create: UsuariosViewModel.new,
        builder: (context, vm) {
          final (:servidor, :locales) = vm.data!;
          return PageBody(children: [
            PageTitle(
              'Usuarios',
              badge: '${servidor.length} registrados',
              subtitle: 'Gestión de accesos RFID y permisos del sistema',
              actions: [
                if (vm.pendientes > 0)
                  OutlinedButton.icon(
                    onPressed: () => _sincronizar(context, vm),
                    icon: const Icon(Icons.sync, size: 16),
                    label: Text('Sincronizar (${vm.pendientes})'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: C.amber,
                      side: BorderSide(color: C.amber.withValues(alpha: .4)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                PrimaryButton('Nuevo usuario', icon: Icons.person_add_alt, onPressed: () => _editar(context, vm, null)),
              ],
            ),
            Segmented<String>(
              solid: true,
              value: vm.vista,
              onChanged: vm.cambiarVista,
              options: [
                ('servidor', 'Servidor', Icons.cloud_outlined),
                ('local', 'Histórico local (${locales.length})', Icons.storage_outlined),
              ],
            ),
            if (vm.vista == 'servidor') _tablaServidor(context, vm, servidor) else _tablaLocal(context, vm, locales),
          ]);
        },
      );

  Widget _tablaServidor(BuildContext context, UsuariosViewModel vm, List usuarios) => DataCard(
        key: const ValueKey('servidor'),
        rows: usuarios,
        emptyIcon: Icons.group_outlined,
        emptyText: 'No hay usuarios registrados',
        actions: (u) => [
          ActionIcon(Icons.edit_outlined, tooltip: 'Editar', onPressed: () => _editar(context, vm, u)),
          ActionIcon(Icons.delete_outline, tooltip: 'Eliminar', color: C.rose, onPressed: () => _eliminar(context, vm, u)),
        ],
        cols: [
          Col('Usuario', (u) => Row(children: [
                LetterAvatar('${u['nombre_usuario']}', imageUrl: fotoUrl(u['foto_perfil'])),
                const SizedBox(width: 12),
                Flexible(child: Text('${u['nombre_usuario']}', style: ts(14, color: C.slate200, weight: FontWeight.w500))),
              ]), flex: 3),
          Col('RFID UID', (u) => '${u['uid'] ?? ''}'.isEmpty
              ? const Muted('Sin asignar')
              : Tag('${u['uid']}', icon: Icons.badge_outlined)),
          Col('Permisos', (u) => _permisos(u['permisos'] as List? ?? []), flex: 4),
        ],
      );

  /// Usuarios creados desde esta app, guardados en SQLite (persisten al reiniciar).
  Widget _tablaLocal(BuildContext context, UsuariosViewModel vm, List<UsuarioLocal> locales) {
    final filas = [for (final u in locales) {'u': u}];
    UsuarioLocal de(Map r) => r['u'] as UsuarioLocal;
    return DataCard(
      key: const ValueKey('local'),
      rows: filas,
      emptyIcon: Icons.storage_outlined,
      emptyText: 'Aún no se han creado usuarios desde esta app',
      actions: (r) => [
        if (de(r).estado != UsuarioLocal.sincronizado)
          ActionIcon(Icons.sync, tooltip: 'Reintentar envío', onPressed: () => _reintentar(context, vm, de(r))),
        ActionIcon(Icons.delete_outline,
            tooltip: 'Quitar del histórico', color: C.rose, onPressed: () => _eliminarLocal(context, vm, de(r))),
      ],
      cols: [
        Col('Usuario', (r) {
          final u = de(r);
          return Row(children: [
            _AvatarBytes(u.nombreUsuario, u.foto),
            const SizedBox(width: 12),
            Flexible(child: Text(u.nombreUsuario, style: ts(14, color: C.slate200, weight: FontWeight.w500))),
          ]);
        }, flex: 3),
        Col('RFID UID', (r) => Tag(de(r).uid, icon: Icons.badge_outlined)),
        Col('Estado', (r) {
          final u = de(r);
          final (color, icono) = switch (u.estado) {
            UsuarioLocal.sincronizado => (C.emerald, Icons.cloud_done_outlined),
            UsuarioLocal.error => (C.rose, Icons.error_outline),
            _ => (C.amber, Icons.cloud_upload_outlined),
          };
          return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Pill(u.estado, color: color, icon: icono),
            if (u.mensajeError != null) ...[
              const SizedBox(height: 4),
              Text(u.mensajeError!, style: ts(11, color: C.rose)),
            ],
          ]);
        }, flex: 2),
        Col('Creado', (r) => Text(fecha(de(r).creadoEn.toIso8601String()), style: ts(12, color: C.slate400))),
        Col('Sincronizado', (r) {
          final f = de(r).sincronizadoEn;
          return f == null ? const Muted('—') : Text(fecha(f.toIso8601String()), style: ts(12, color: C.slate400));
        }),
      ],
    );
  }

  Widget _permisos(List p) {
    if (p.isEmpty) return const Muted('Sin permisos');
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final x in p)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: C.slate800.withValues(alpha: .8),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: C.slate700.withValues(alpha: .6)),
          ),
          child: Text('$x', style: ts(11, color: C.slate300, weight: FontWeight.w600)),
        ),
    ]);
  }

  Future<void> _sincronizar(BuildContext context, UsuariosViewModel vm) async {
    final n = await context.read<SincronizacionViewModel>().sincronizar();
    await vm.load();
    if (context.mounted) toast(context, n > 0 ? '$n usuario(s) enviados al servidor' : 'Sin conexión: se reintentará', error: n == 0);
  }

  Future<void> _reintentar(BuildContext context, UsuariosViewModel vm, UsuarioLocal u) async {
    final n = await vm.reintentar(u);
    if (context.mounted) toast(context, n > 0 ? 'Usuario enviado al servidor' : 'No se pudo enviar todavía', error: n == 0);
  }

  Future<void> _eliminarLocal(BuildContext context, UsuariosViewModel vm, UsuarioLocal u) async {
    final aviso = u.estado == UsuarioLocal.pendiente ? ' Aún no se ha enviado al servidor y se perderá.' : '';
    if (!await confirm(context, '¿Quitar "${u.nombreUsuario}" del histórico local?$aviso') || !context.mounted) return;
    await run(context, () => vm.eliminarLocal(u), ok: 'Registro local eliminado');
  }

  Future<void> _eliminar(BuildContext context, UsuariosViewModel vm, Map u) async {
    if (!await confirm(context, '¿Eliminar al usuario "${u['nombre_usuario']}"?') || !context.mounted) return;
    await run(context, () => vm.eliminar(u), ok: 'Usuario eliminado');
  }

  Future<void> _editar(BuildContext context, UsuariosViewModel vm, Map? u) async {
    final sync = context.read<SincronizacionViewModel>();
    await showDialog<bool>(context: context, builder: (_) => _UsuarioDialog(vm: vm, usuario: u));
    sync.actualizarContador();
  }
}

class _AvatarBytes extends StatelessWidget {
  final String nombre;
  final Uint8List? foto;
  const _AvatarBytes(this.nombre, this.foto);
  @override
  Widget build(BuildContext context) => foto == null
      ? LetterAvatar(nombre)
      : ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Image.memory(foto!, width: 36, height: 36, fit: BoxFit.cover),
        );
}

class _UsuarioDialog extends StatefulWidget {
  final UsuariosViewModel vm;
  final Map? usuario;
  const _UsuarioDialog({required this.vm, this.usuario});
  @override
  State<_UsuarioDialog> createState() => _UsuarioDialogState();
}

class _UsuarioDialogState extends State<_UsuarioDialog> {
  late final _nombre = TextEditingController(text: '${widget.usuario?['nombre_usuario'] ?? ''}');
  late final _uid = TextEditingController(text: '${widget.usuario?['uid'] ?? ''}');
  final _password = TextEditingController();
  late final Set<String> _sel = {for (final p in widget.usuario?['permisos'] as List? ?? []) '$p'};
  Uint8List? _foto;
  String _fotoNombre = '';
  bool _saving = false;

  /// Foto desde la cámara del teléfono o desde la galería.
  Future<void> _elegirFoto() async {
    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: C.card,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: C.emerald),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: C.emerald),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (origen == null) return;
    final (Uint8List, String)? r;
    if (origen == ImageSource.camera) {
      r = await tomarFoto(context, frontal: true, maxWidth: 800);
    } else {
      final f = await ImagePicker().pickImage(source: origen, maxWidth: 800, imageQuality: 85);
      r = f == null ? null : (await f.readAsBytes(), f.name.contains('.') ? f.name : 'foto.jpg');
    }
    if (r == null || !mounted) return;
    if (r.$1.length > 2 * 1024 * 1024) return toast(context, 'La imagen supera 2 MB', error: true);
    setState(() {
      _foto = r!.$1;
      _fotoNombre = r.$2;
    });
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty) return toast(context, 'El nombre de usuario es obligatorio', error: true);
    if (_uid.text.trim().isEmpty) return toast(context, 'El UID de la tarjeta es obligatorio', error: true);
    setState(() => _saving = true);
    var enviado = true;
    final ok = await run(context, () async {
      enviado = await widget.vm.guardar(
        existente: widget.usuario,
        nombre: _nombre.text.trim(),
        uid: _uid.text.trim().toUpperCase(),
        password: _password.text,
        permisos: _sel.toList(),
        foto: _foto,
        fotoNombre: _fotoNombre,
      );
    });
    if (!mounted) return;
    if (!ok) return setState(() => _saving = false);
    toast(context,
        enviado ? 'Usuario guardado correctamente' : 'Sin internet: usuario guardado en el dispositivo, se enviará al reconectar');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final url = fotoUrl(widget.usuario?['foto_perfil']);
    final inicial = _nombre.text.trim().isEmpty ? 'U' : _nombre.text.trim()[0].toUpperCase();
    final letra = Text(inicial, style: ts(18, color: C.emerald, weight: FontWeight.w700));
    return AppDialog(
      icon: Icons.badge_outlined,
      title: widget.usuario == null ? 'Nuevo usuario' : 'Editar usuario',
      subtitle: widget.usuario == null
          ? 'Si no hay internet se guarda en el dispositivo y se envía después'
          : 'Información básica, foto, tarjeta RFID y permisos',
      maxWidth: 440,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        PrimaryButton('Guardar', icon: Icons.check, loading: _saving, onPressed: _guardar),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            width: 56,
            height: 56,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: C.emerald500.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.emerald500.withValues(alpha: .2)),
            ),
            child: _foto != null
                ? Image.memory(_foto!, fit: BoxFit.cover, width: 56, height: 56)
                : url != null
                    ? Image.network(url,
                        fit: BoxFit.cover,
                        width: 56,
                        height: 56,
                        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                        errorBuilder: (_, _, _) => letra)
                    : letra,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OutlinedButton.icon(
                onPressed: _elegirFoto,
                icon: const Icon(Icons.photo_camera_outlined, size: 16),
                label: const Text('Tomar o elegir foto'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: C.slate300,
                  side: const BorderSide(color: C.slate700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 4),
              Text('JPG, PNG o WEBP (máx. 2 MB)', style: ts(11, color: C.slate500)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Field('Usuario',
            child: TextField(
              controller: _nombre,
              autofocus: widget.usuario == null,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Nombre de usuario'),
            )),
        Field('UID (Tarjeta RFID)',
            child: TextField(
              controller: _uid,
              maxLength: 100,
              textCapitalization: TextCapitalization.characters,
              style: ts(14, mono: true),
              decoration: const InputDecoration(hintText: 'Ej. A1B2C3D4', counterText: ''),
            )),
        Field(widget.usuario == null ? 'Contraseña' : 'Nueva contraseña',
            optional: true,
            child: TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(hintText: widget.usuario == null ? 'Para entrar sin tarjeta' : 'Dejar vacío para no cambiar'),
            )),
        Field('Permisos',
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in UsuariosViewModel.permisosDisponibles)
                FilterChip(
                  label: Text(UsuariosViewModel.etiquetasPermiso[p] ?? p, style: ts(11, weight: FontWeight.w600, color: _sel.contains(p) ? C.emerald : C.slate300)),
                  selected: _sel.contains(p),
                  showCheckmark: false,
                  backgroundColor: C.bg,
                  selectedColor: C.emerald500.withValues(alpha: .15),
                  side: BorderSide(color: _sel.contains(p) ? C.emerald500.withValues(alpha: .4) : C.slate800),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  onSelected: (v) => setState(() => v ? _sel.add(p) : _sel.remove(p)),
                ),
            ])),
      ]),
    );
  }
}
