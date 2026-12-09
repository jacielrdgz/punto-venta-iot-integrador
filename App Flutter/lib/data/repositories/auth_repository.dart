import '../api.dart';

/// Inicio de sesión con usuario/contraseña o con tarjeta RFID.
class AuthRepository {
  Future<Map<String, dynamic>> login(String usuario, String password) async =>
      Map<String, dynamic>.from(await Api.post('login', {'usuario': usuario, 'password': password}) as Map);

  /// Estaciones activas (endpoint público, igual que el selector del login web).
  Future<List> estaciones() async => await Api.get('estaciones') as List;

  Future<Map<String, dynamic>> loginUid(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await Api.post('login_uid', body) as Map);
}
