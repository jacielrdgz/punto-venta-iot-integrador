import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Misma API que la app web (Laravel). Respuesta: {status, dataset, message}.
const apiUrl = 'https://punto-venta-esp32.duckdns.org/backend/api';
const fotosUrl = 'https://punto-venta-esp32.duckdns.org/pp';
const fotosProductosUrl = 'https://punto-venta-esp32.duckdns.org/productos';

/// Estación por defecto (la misma que usa la utilidad web). Se puede cambiar desde el engrane del login.
const estacionHashDefault = 'est_7f9c2a4b8e1d6035a9c4e2b71f8d3062';

const _mensajes = {
  'invalid_json': 'JSON inválido',
  'bad_request': 'Solicitud incorrecta',
  'wrong_user': 'Usuario o contraseña incorrectos',
  'username_in_use': 'Este nombre de usuario ya está en uso',
  'no_permission': 'No tienes los permisos para esta acción',
  'invalid': 'Sesión inválida',
  'no_auth': 'No autorizado',
  'error': 'Error interno del servidor',
  'offline': 'Sin conexión a internet',
};

class ApiException implements Exception {
  final String status;
  final String message;
  ApiException(this.status, String? msg)
      : message = (msg == null || msg.isEmpty) ? (_mensajes[status] ?? status) : msg;
  @override
  String toString() => message;
}

class Api {
  /// Reemplazable en tests (MockClient).
  static http.Client client = http.Client();

  static Future<dynamic> get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$apiUrl/$path').replace(queryParameters: query);
    return _handle(await _red(() => client.get(uri, headers: _headers())));
  }

  /// Archivo binario (p. ej. Excel de reportes). Errores del servidor llegan como JSON.
  static Future<List<int>> bytes(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$apiUrl/$path').replace(queryParameters: query);
    final res = await _red(() => client.get(uri, headers: _headers()..remove('Accept')));
    if (res.statusCode != 200 || (res.headers['content-type'] ?? '').contains('json')) _handle(res);
    return res.bodyBytes;
  }

  static Future<dynamic> post(String path, [Object? body]) async {
    return _handle(await _red(() => client.post(Uri.parse('$apiUrl/$path'), headers: _headers(), body: jsonEncode(body ?? {}))));
  }

  /// Fallos de red (sin internet, DNS, timeout) se convierten en ApiException('offline').
  static Future<http.Response> _red(Future<http.Response> Function() peticion) async {
    try {
      return await peticion().timeout(const Duration(seconds: 20));
    } on Exception catch (e) {
      debugPrint('Red: $e');
      throw ApiException('offline', null);
    }
  }

  /// Envío con archivo (FormData en la web). Los campos son texto; listas van como JSON.
  static Future<dynamic> multipart(String path, Map<String, String> fields, String fileField, List<int> bytes,
      String filename) async {
    final req = http.MultipartRequest('POST', Uri.parse('$apiUrl/$path'))
      ..headers.addAll(_headers()..remove('Content-Type'))
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes(fileField, bytes, filename: filename));
    return _handle(await _red(() async => http.Response.fromStream(await client.send(req))));
  }

  static Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (Session.i.token != null) 'Token': Session.i.token!,
      };

  static dynamic _handle(http.Response res) {
    Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('error', 'Respuesta inválida del servidor (${res.statusCode})');
    }
    final status = '${json['status']}';
    if (const {'ok', 'created', 'deleted'}.contains(status)) return json['dataset'];
    // Token vencido o reemplazado por otro login: se cierra la sesión local.
    if (status == 'invalid' || status == 'no_auth') Session.i.logout();
    throw ApiException(status, json['message']?.toString());
  }
}

/// Sesión guardada en el dispositivo (equivale a localStorage 'user' y 'estacion_hash').
class Session extends ChangeNotifier {
  static final i = Session._();
  Session._();

  Map<String, dynamic>? user;
  String estacionHash = '';

  bool get logged => user != null;
  String? get token => user?['token'] as String?;
  String get nombre => '${user?['nombre_usuario'] ?? ''}';
  List<String> get permisos => [for (final p in (user?['permisos'] as List? ?? [])) '$p'];
  bool can(String permiso) => permisos.contains(permiso);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('user');
    user = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    final guardado = prefs.getString('estacion_hash') ?? '';
    estacionHash = guardado.isEmpty ? estacionHashDefault : guardado;
  }

  Future<void> save(Map<String, dynamic> data) async {
    user = data;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user', jsonEncode(data));
    notifyListeners();
  }

  Future<void> setEstacion(String hash) async {
    // Quita comillas por si se copia tal cual desde la consola del navegador.
    estacionHash = hash.trim().replaceAll(RegExp(r'''^['"]|['"]$'''), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('estacion_hash', estacionHash);
    notifyListeners();
  }

  Future<void> logout() async {
    if (user == null) return;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user');
    notifyListeners();
  }
}
