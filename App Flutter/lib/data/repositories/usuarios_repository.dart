import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../../models/usuario_local.dart';
import '../api.dart';
import '../local_db.dart';

/// Usuarios: API del servidor + cola/histórico local en SQLite.
///
/// Crear un usuario sin internet lo guarda en `usuarios_locales` como 'pendiente';
/// [sincronizar] lo envía cuando vuelve la conexión. Todo usuario creado desde la
/// app queda en el histórico local con su estado.
class UsuariosRepository {
  Future<Database> get _db => LocalDb.db;

  Future<List> lista() async => await Api.get('usuario/get') as List;

  Future<void> eliminar(dynamic usuarioId) => Api.post('usuario/delete', {'usuario_id': usuarioId});

  /// Alta o edición en el servidor (con foto como multipart, igual que la web).
  Future<Map?> guardar({
    dynamic usuarioId,
    required String nombre,
    required String uid,
    String? password,
    required List<String> permisos,
    Uint8List? foto,
    String? fotoNombre,
  }) async {
    final fields = {
      if (usuarioId != null) 'usuario_id': '$usuarioId',
      'nombre_usuario': nombre,
      'uid': uid,
      if (password != null && password.isNotEmpty) 'password': password,
    };
    final r = foto == null
        ? await Api.post('usuario/post_or_put', {...fields, 'permisos': permisos})
        : await Api.multipart('usuario/post_or_put', {...fields, 'permisos': jsonEncode(permisos)}, 'foto_perfil', foto,
            fotoNombre ?? 'foto.jpg');
    return r is Map ? r : null;
  }

  /// Crea un usuario nuevo. Devuelve `true` si llegó al servidor y `false` si quedó
  /// en cola por falta de internet. Otros errores del servidor se propagan.
  Future<bool> crear(UsuarioLocal u) async {
    try {
      await _enviar(u);
      await (await _db).insert('usuarios_locales',
          _sinSecretos(u, UsuarioLocal.sincronizado, sincronizadoEn: DateTime.now()).toRow());
      return true;
    } on ApiException catch (e) {
      if (e.status != 'offline') rethrow;
      await (await _db).insert('usuarios_locales', u.toRow());
      return false;
    }
  }

  Future<void> _enviar(UsuarioLocal u) => guardar(
        nombre: u.nombreUsuario,
        uid: u.uid,
        password: u.password,
        permisos: u.permisos,
        foto: u.foto,
        fotoNombre: u.fotoNombre,
      );

  /// La contraseña solo se guarda mientras el registro está pendiente.
  UsuarioLocal _sinSecretos(UsuarioLocal u, String estado, {DateTime? sincronizadoEn, String? error}) => UsuarioLocal(
        id: u.id,
        nombreUsuario: u.nombreUsuario,
        uid: u.uid,
        password: estado == UsuarioLocal.sincronizado ? null : u.password,
        permisos: u.permisos,
        foto: u.foto,
        fotoNombre: u.fotoNombre,
        estado: estado,
        mensajeError: error,
        creadoEn: u.creadoEn,
        sincronizadoEn: sincronizadoEn,
      );

  /// Histórico local, más reciente primero.
  Future<List<UsuarioLocal>> locales() async =>
      [for (final r in await (await _db).query('usuarios_locales', orderBy: 'id DESC')) UsuarioLocal.fromRow(r)];

  Future<int> pendientes() async =>
      Sqflite.firstIntValue(await (await _db)
          .rawQuery("SELECT COUNT(*) FROM usuarios_locales WHERE estado = ?", [UsuarioLocal.pendiente])) ??
      0;

  Future<void> eliminarLocal(int id) async => (await _db).delete('usuarios_locales', where: 'id = ?', whereArgs: [id]);

  Future<void> reintentar(int id) async => (await _db).update(
      'usuarios_locales', {'estado': UsuarioLocal.pendiente, 'error': null}, where: 'id = ?', whereArgs: [id]);

  /// Envía los pendientes. Se detiene si no hay internet. Devuelve cuántos se enviaron.
  Future<int> sincronizar() async {
    final db = await _db;
    final filas = await db.query('usuarios_locales',
        where: 'estado = ?', whereArgs: [UsuarioLocal.pendiente], orderBy: 'id');
    var enviados = 0;
    for (final fila in filas) {
      final u = UsuarioLocal.fromRow(fila);
      try {
        await _enviar(u);
        await db.update('usuarios_locales', _sinSecretos(u, UsuarioLocal.sincronizado, sincronizadoEn: DateTime.now()).toRow(),
            where: 'id = ?', whereArgs: [u.id]);
        enviados++;
      } on ApiException catch (e) {
        if (e.status == 'offline' || e.status == 'invalid' || e.status == 'no_auth') break; // se reintenta luego
        await db.update('usuarios_locales', _sinSecretos(u, UsuarioLocal.error, error: e.message).toRow(),
            where: 'id = ?', whereArgs: [u.id]);
      }
    }
    return enviados;
  }
}
