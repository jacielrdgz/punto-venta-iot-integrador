import 'dart:convert';
import 'dart:typed_data';

/// Fila de la tabla SQLite `usuarios_locales` (usuario creado desde la app).
class UsuarioLocal {
  static const pendiente = 'pendiente', sincronizado = 'sincronizado', error = 'error';

  final int? id;
  final String nombreUsuario;
  final String uid;
  final String? password;
  final List<String> permisos;
  final Uint8List? foto;
  final String? fotoNombre;
  final String estado;
  final String? mensajeError;
  final DateTime creadoEn;
  final DateTime? sincronizadoEn;

  const UsuarioLocal({
    this.id,
    required this.nombreUsuario,
    required this.uid,
    this.password,
    this.permisos = const [],
    this.foto,
    this.fotoNombre,
    this.estado = pendiente,
    this.mensajeError,
    required this.creadoEn,
    this.sincronizadoEn,
  });

  factory UsuarioLocal.fromRow(Map<String, Object?> r) => UsuarioLocal(
        id: r['id'] as int?,
        nombreUsuario: r['nombre_usuario'] as String,
        uid: r['uid'] as String,
        password: r['password'] as String?,
        permisos: [for (final p in jsonDecode(r['permisos'] as String? ?? '[]') as List) '$p'],
        foto: r['foto'] as Uint8List?,
        fotoNombre: r['foto_nombre'] as String?,
        estado: r['estado'] as String,
        mensajeError: r['error'] as String?,
        creadoEn: DateTime.parse(r['creado_en'] as String),
        sincronizadoEn: r['sincronizado_en'] == null ? null : DateTime.parse(r['sincronizado_en'] as String),
      );

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'nombre_usuario': nombreUsuario,
        'uid': uid,
        'password': password,
        'permisos': jsonEncode(permisos),
        'foto': foto,
        'foto_nombre': fotoNombre,
        'estado': estado,
        'error': mensajeError,
        'creado_en': creadoEn.toIso8601String(),
        'sincronizado_en': sincronizadoEn?.toIso8601String(),
      };
}
