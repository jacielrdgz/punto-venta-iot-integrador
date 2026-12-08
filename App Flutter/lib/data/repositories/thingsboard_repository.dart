import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';

/// ThingsBoard Cloud (API REST): telemetría del ESP32 y comandos RPC al actuador.
///
/// Se inicia sesión una vez con la cuenta de ThingsBoard; solo se guardan en el
/// dispositivo el JWT, el refresh token y el ID del dispositivo (nunca la contraseña).
class ThingsBoardRepository {
  static const host = 'https://thingsboard.cloud';
  static const llaves = ['distancia_cm', 'presente', 'sesion_activa', 'led_amarillo', 'evento', 'uid', 'rssi'];

  String? _token, _refresh, deviceId;

  bool get configurado => _token != null && deviceId != null;

  Future<void> cargar() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString('tb_token');
    _refresh = p.getString('tb_refresh');
    deviceId = p.getString('tb_device_id');
  }

  Future<void> configurar({required String usuario, required String password, required String deviceId}) async {
    final r = await _enviar(() => Api.client.post(Uri.parse('$host/api/auth/login'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode({'username': usuario, 'password': password})));
    if (r.statusCode != 200) throw ApiException('error', 'Usuario o contraseña de ThingsBoard incorrectos');
    final j = jsonDecode(r.body) as Map;
    await _guardar(j['token'] as String, j['refreshToken'] as String, deviceId.trim());
  }

  Future<void> olvidar() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['tb_token', 'tb_refresh', 'tb_device_id']) {
      await p.remove(k);
    }
    _token = _refresh = deviceId = null;
  }

  /// Últimos valores de telemetría: {llave: valor}.
  Future<Map<String, dynamic>> telemetria() async {
    final r = await _autorizado((h) => Api.client.get(
        Uri.parse('$host/api/plugins/telemetry/DEVICE/$deviceId/values/timeseries?keys=${llaves.join(',')}'),
        headers: h));
    final j = jsonDecode(r.body) as Map;
    return {
      for (final e in j.entries)
        if ((e.value as List).isNotEmpty) e.key as String: _valor((e.value as List).first['value']),
      if (j.isNotEmpty)
        'ts': j.values.map((v) => (v as List).isEmpty ? 0 : v.first['ts'] as int).reduce((a, b) => a > b ? a : b),
    };
  }

  /// Comando al ESP32 (RPC de dos vías); devuelve la respuesta del dispositivo.
  Future<dynamic> rpc(String metodo, Object params) async {
    final r = await _autorizado((h) => Api.client.post(Uri.parse('$host/api/rpc/twoway/$deviceId'),
        headers: {...h, 'Content-Type': 'application/json'},
        body: jsonEncode({'method': metodo, 'params': params, 'timeout': 8000})));
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  // ---------------------------------------------------------------- internos

  static dynamic _valor(dynamic v) => switch ('$v') { 'true' => true, 'false' => false, _ => num.tryParse('$v') ?? v };

  Future<void> _guardar(String token, String refresh, String device) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('tb_token', token);
    await p.setString('tb_refresh', refresh);
    await p.setString('tb_device_id', device);
    _token = token;
    _refresh = refresh;
    deviceId = device;
  }

  /// Petición con JWT; si expiró (401) lo renueva con el refresh token y reintenta.
  Future<http.Response> _autorizado(Future<http.Response> Function(Map<String, String>) peticion) async {
    if (!configurado) throw ApiException('error', 'Configura ThingsBoard primero');
    var r = await _enviar(() => peticion({'X-Authorization': 'Bearer $_token'}));
    if (r.statusCode == 401 && _refresh != null) {
      final t = await _enviar(() => Api.client.post(Uri.parse('$host/api/auth/token'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode({'refreshToken': _refresh})));
      if (t.statusCode != 200) {
        await olvidar();
        throw ApiException('error', 'La sesión de ThingsBoard expiró; vuelve a configurarlo');
      }
      final j = jsonDecode(t.body) as Map;
      await _guardar(j['token'] as String, j['refreshToken'] as String, deviceId!);
      r = await _enviar(() => peticion({'X-Authorization': 'Bearer $_token'}));
    }
    if (r.statusCode == 408 || r.statusCode == 504) {
      throw ApiException('error', 'El ESP32 no respondió (¿está encendido y conectado?)');
    }
    if (r.statusCode >= 400) throw ApiException('error', 'ThingsBoard respondió ${r.statusCode}');
    return r;
  }

  Future<http.Response> _enviar(Future<http.Response> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 15));
    } on Exception {
      throw ApiException('offline', null);
    }
  }
}
