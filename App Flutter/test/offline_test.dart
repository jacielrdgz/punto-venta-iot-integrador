import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:punto_venta/data/api.dart';
import 'package:punto_venta/data/local_db.dart';
import 'package:punto_venta/data/repositories/usuarios_repository.dart';
import 'package:punto_venta/models/usuario_local.dart';
import 'package:punto_venta/viewmodels/pos_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Servidor falso: `null` = sin internet; si no, responde con ese status.
String? servidor;
final enviados = <Map>[];

UsuarioLocal nuevo(String nombre) =>
    UsuarioLocal(nombreUsuario: nombre, uid: 'A1B2', password: 'secreta', permisos: ['VENTAS'], creadoEn: DateTime.now());

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pv_test');
    LocalDb.ruta = '${tmp.path}/test.db';
    servidor = 'ok';
    enviados.clear();
    Session.i.user = {'token': 't', 'nombre_usuario': 'devd', 'permisos': []};
    Api.client = MockClient((req) async {
      if (servidor == null) throw http.ClientException('sin red');
      enviados.add(jsonDecode(req.body) as Map);
      return http.Response(jsonEncode({'status': servidor, 'dataset': null, 'message': null}), 200);
    });
  });

  tearDown(() async {
    await LocalDb.cerrar();
    await tmp.delete(recursive: true);
  });

  test('sin internet el usuario queda pendiente en SQLite', () async {
    servidor = null;
    final repo = UsuariosRepository();
    expect(await repo.crear(nuevo('ana')), isFalse);
    expect(await repo.pendientes(), 1);
    final local = (await repo.locales()).single;
    expect(local.estado, UsuarioLocal.pendiente);
    expect(local.permisos, ['VENTAS']);
  });

  test('el histórico persiste al reiniciar la app', () async {
    servidor = null;
    await UsuariosRepository().crear(nuevo('ana'));
    await LocalDb.cerrar(); // simula cerrar la app
    expect((await UsuariosRepository().locales()).single.nombreUsuario, 'ana');
  });

  test('al volver la conexión se sincroniza y se borra la contraseña local', () async {
    servidor = null;
    final repo = UsuariosRepository();
    await repo.crear(nuevo('ana'));
    servidor = 'ok';
    expect(await repo.sincronizar(), 1);
    final local = (await repo.locales()).single;
    expect(local.estado, UsuarioLocal.sincronizado);
    expect(local.password, isNull);
    expect(local.sincronizadoEn, isNotNull);
    expect(enviados.last['nombre_usuario'], 'ana');
    expect(await repo.pendientes(), 0);
  });

  test('si el servidor rechaza, queda en error con el mensaje', () async {
    servidor = null;
    final repo = UsuariosRepository();
    await repo.crear(nuevo('ana'));
    servidor = 'username_in_use';
    expect(await repo.sincronizar(), 0);
    final local = (await repo.locales()).single;
    expect(local.estado, UsuarioLocal.error);
    expect(local.mensajeError, 'Este nombre de usuario ya está en uso');
  });

  test('con internet se envía directo y queda en el histórico', () async {
    final repo = UsuariosRepository();
    expect(await repo.crear(nuevo('ana')), isTrue);
    expect((await repo.locales()).single.estado, UsuarioLocal.sincronizado);
  });

  test('carrito del POS respeta stock y calcula total', () {
    final vm = PosViewModel()
      ..data = (
        productos: [
          {'producto_id': 1, 'nombre': 'Agua', 'precio': '10.50', 'stock': 2},
        ],
        turno: {'turno_id': 1},
        almacen: {'almacen_id': 1, 'nombre': 'General'},
      );
    final agua = vm.data!.productos.first;
    expect(vm.agregar(agua), isNull);
    expect(vm.agregar(agua), isNull);
    expect(vm.agregar(agua), contains('Stock máximo'));
    expect(vm.total, 21.0);
    vm.setPago('20');
    expect(vm.puedeCobrar, isFalse);
    vm.setPago('50');
    expect(vm.puedeCobrar, isTrue);
  });
}
