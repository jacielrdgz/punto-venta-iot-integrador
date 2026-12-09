import 'dart:typed_data';

import '../data/api.dart';
import '../data/repositories/usuarios_repository.dart';
import '../models/usuario_local.dart';
import 'base_view_model.dart';

typedef UsuariosData = ({List servidor, List<UsuarioLocal> locales});

/// Usuarios del servidor + histórico local (SQLite) de los creados desde la app.
class UsuariosViewModel extends AsyncViewModel<UsuariosData> {
  final UsuariosRepository repo;
  UsuariosViewModel([UsuariosRepository? repo]) : repo = repo ?? UsuariosRepository();

  static const permisosDisponibles = [
    'USUARIOS', 'VENTAS', 'PRODUCTOS', 'ALMACENES', 'CONCEPTOS', 'MOVIMIENTOS', //
    'CANCELACIONES', 'REPORTES', 'ESTACIONES',
  ];

  /// Nombres que muestra la web para cada permiso.
  static const etiquetasPermiso = {
    'USUARIOS': 'Usuarios', 'PRODUCTOS': 'Productos', 'VENTAS': 'Ventas', 'ALMACENES': 'Almacenes', //
    'CONCEPTOS': 'Conceptos', 'MOVIMIENTOS': 'Movimientos', 'CANCELACIONES': 'Cancelar ventas',
    'REPORTES': 'Reportes', 'ESTACIONES': 'Estaciones',
  };

  String vista = 'servidor'; // servidor | local

  @override
  Future<UsuariosData> fetch() async {
    final locales = await repo.locales();
    try {
      return (servidor: await repo.lista(), locales: locales);
    } on ApiException catch (e) {
      // Sin internet todavía se puede consultar el histórico local.
      if (e.status != 'offline') rethrow;
      vista = 'local';
      return (servidor: data?.servidor ?? const [], locales: locales);
    }
  }

  void cambiarVista(String v) {
    vista = v;
    notifyListeners();
  }

  int get pendientes => data!.locales.where((u) => u.estado == UsuarioLocal.pendiente).length;

  /// Alta (con cola offline) o edición (requiere internet).
  /// Devuelve false si el alta quedó guardada localmente para enviarse después.
  Future<bool> guardar({
    Map? existente,
    required String nombre,
    required String uid,
    required String password,
    required List<String> permisos,
    Uint8List? foto,
    String? fotoNombre,
  }) async {
    var enviado = true;
    if (existente == null) {
      enviado = await repo.crear(UsuarioLocal(
        nombreUsuario: nombre,
        uid: uid,
        password: password.isEmpty ? null : password,
        permisos: permisos,
        foto: foto,
        fotoNombre: fotoNombre,
        creadoEn: DateTime.now(),
      ));
    } else {
      final r = await repo.guardar(
        usuarioId: existente['usuario_id'],
        nombre: nombre,
        uid: uid,
        password: password,
        permisos: permisos,
        foto: foto,
        fotoNombre: fotoNombre,
      );
      // Si se editó al usuario en sesión, refleja nombre/foto en el header.
      final s = Session.i;
      if (s.nombre == '${existente['nombre_usuario']}') {
        await s.save({
          ...?s.user,
          'nombre_usuario': nombre,
          'uid': uid,
          'foto_perfil': r?['foto_perfil'] ?? existente['foto_perfil'],
        });
      }
    }
    await load();
    return enviado;
  }

  Future<void> eliminar(Map u) async {
    await repo.eliminar(u['usuario_id']);
    await load();
  }

  Future<void> eliminarLocal(UsuarioLocal u) async {
    await repo.eliminarLocal(u.id!);
    await load();
  }

  Future<int> reintentar(UsuarioLocal u) async {
    await repo.reintentar(u.id!);
    final n = await repo.sincronizar();
    await load();
    return n;
  }
}
