import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Base de datos local SQLite (persistencia offline).
///
/// Tabla `usuarios_locales`: usuarios creados desde la app. Si no hay internet
/// quedan como 'pendiente' y se envían al servidor cuando vuelve la conexión.
/// Los registros se conservan como histórico (sincronizado / error).
class LocalDb {
  static const nombre = 'punto_venta.db';
  static const version = 1;

  /// Ruta de la base; los tests usan `inMemoryDatabasePath`.
  static String? ruta;
  static Database? _db;

  static Future<Database> get db async => _db ??= await _abrir();

  static Future<Database> _abrir() async {
    final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    final path = ruta ?? (kIsWeb ? nombre : '${await factory.getDatabasesPath()}/$nombre');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: version, onCreate: (db, _) => db.execute(esquema)),
    );
  }

  static const esquema = '''
    CREATE TABLE usuarios_locales (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      nombre_usuario  TEXT    NOT NULL,
      uid             TEXT    NOT NULL,
      password        TEXT,
      permisos        TEXT    NOT NULL DEFAULT '[]',
      foto            BLOB,
      foto_nombre     TEXT,
      estado          TEXT    NOT NULL DEFAULT 'pendiente',
      error           TEXT,
      creado_en       TEXT    NOT NULL,
      sincronizado_en TEXT
    )''';

  /// Solo para tests: cierra y olvida la conexión.
  static Future<void> cerrar() async {
    await _db?.close();
    _db = null;
  }
}
