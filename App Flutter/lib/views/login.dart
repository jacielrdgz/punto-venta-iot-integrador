import 'package:flutter/material.dart';

import '../data/api.dart';
import '../viewmodels/login_view_model.dart';
import 'widgets.dart';

/// Login por tarjeta RFID (evento Pusher enviado por el ESP32) o por usuario y contraseña.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  final _vm = LoginViewModel();

  String get _estado => _vm.estado;
  String get _mensaje => _vm.mensaje;
  bool get _loading => _vm.loading;

  @override
  void initState() {
    super.initState();
    _vm
      ..addListener(() => setState(() {}))
      ..escucharRfid();
  }

  Future<void> _login() => run(context, () => _vm.login(_usuario.text, _password.text));

  Future<void> _simularTarjeta() async {
    if (Session.i.estacionHash.isEmpty) {
      return toast(context, 'Primero configura el estacion_hash (engrane)', error: true);
    }
    final uid = TextEditingController();
    final token = TextEditingController(text: LoginViewModel.loginUidToken);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        icon: Icons.badge_outlined,
        title: 'Simular tarjeta RFID',
        subtitle: 'Hace el mismo POST /login_uid que la placa ESP32',
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Pasar tarjeta')),
        ],
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Field('UID de la tarjeta', child: TextField(controller: uid, style: ts(14, mono: true))),
          Field('LOGIN_UID_TOKEN', child: TextField(controller: token, obscureText: true)),
        ]),
      ),
    );
    if (ok != true || !mounted || uid.text.trim().isEmpty || token.text.isEmpty) return;
    await run(context, () => _vm.simularTarjeta(uid.text.trim(), token.text));
  }

  Future<void> _configurarEstacion() async {
    final ctrl = TextEditingController(text: Session.i.estacionHash);
    final hash = await showDialog<String>(
      context: context,
      builder: (c) => AppDialog(
        icon: Icons.settings_outlined,
        title: 'Estación',
        subtitle: 'Hash de la estación (caja) que escucha el lector RFID',
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Guardar')),
        ],
        child: Field('estacion_hash', child: TextField(controller: ctrl, style: ts(14, mono: true))),
      ),
    );
    if (hash != null) await _vm.configurarEstacion(hash);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  bool _mostrarPassword = false;

  @override
  Widget build(BuildContext context) {
    final denegado = _estado == 'denegado';
    final autorizado = _estado == 'autorizado';
    final sinRfid = _estado == 'sin_rfid';
    final color = denegado ? C.rose500 : C.emerald500;
    final titulo = autorizado
        ? 'Acceso concedido'
        : denegado
            ? 'Acceso denegado'
            : sinRfid
                ? 'Lector no disponible'
                : 'Esperando autorización';

    return Scaffold(
      body: Stack(alignment: Alignment.center, children: [
        // Resplandor de fondo (blur verde / rojo).
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          width: 520,
          height: 520,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color.withValues(alpha: .22), color.withValues(alpha: 0)]),
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: C.card.withValues(alpha: .95),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: C.slate800),
                boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 50, offset: Offset(0, 25))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _barraSuperior(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 48, 32, 40),
                  child: Column(children: [
                    _iconoEstado(autorizado, denegado, sinRfid),
                    const SizedBox(height: 32),
                    Text(titulo,
                        textAlign: TextAlign.center,
                        style: ts(24,
                            weight: FontWeight.w800,
                            color: denegado ? C.rose : (autorizado ? C.emerald : Colors.white))),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Text(_mensaje,
                          textAlign: TextAlign.center,
                          style: ts(14,
                              weight: FontWeight.w500,
                              color: denegado
                                  ? const Color(0xE6FDA4AF)
                                  : (autorizado ? const Color(0xE66EE7B7) : C.slate400))),
                    ),
                    const SizedBox(height: 24),
                    _formPassword(),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: const BoxDecoration(
                    color: Color(0xCC0F1624),
                    border: Border(top: BorderSide(color: C.border)),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.shield_outlined, size: 14, color: C.emerald500),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('Autenticación por tarjeta RFID',
                          style: ts(12, color: C.slate500, weight: FontWeight.w500)),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _barraSuperior() => Container(
        padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
        decoration: const BoxDecoration(color: C.panel, border: Border(bottom: BorderSide(color: C.border))),
        child: Row(children: [
          const Icon(Icons.lock_outline, size: 14, color: C.slate500),
          const SizedBox(width: 8),
          Expanded(child: Text('Terminal bloqueada', style: ts(12, color: C.slate400, weight: FontWeight.w600))),
          Flexible(
            child: ValueListenableBuilder<bool>(
              valueListenable: _vm.conectado,
              builder: (_, conectado, _) {
                final on = conectado && _estado != 'sin_rfid';
                return Pill(on ? 'Lector en línea' : (_estado == 'sin_rfid' ? 'Sin lector' : 'Conectando...'),
                    color: on ? C.emerald : C.amber, dot: true);
              },
            ),
          ),
          const SizedBox(width: 4),
          ActionIcon(Icons.badge_outlined, tooltip: 'Simular tarjeta RFID', onPressed: _simularTarjeta),
          ActionIcon(Icons.settings_outlined, tooltip: 'Configurar estación', onPressed: _configurarEstacion),
        ]),
      );

  Widget _iconoEstado(bool autorizado, bool denegado, bool sinRfid) {
    final esperando = !autorizado && !denegado;
    final ring = denegado ? C.rose500.withValues(alpha: .2) : C.emerald500.withValues(alpha: esperando ? .1 : .2);
    return SizedBox(
      width: 128,
      height: 128,
      child: Stack(alignment: Alignment.center, children: [
        if (esperando && !sinRfid) const _Ping(),
        Container(width: 112, height: 112, decoration: BoxDecoration(color: ring, shape: BoxShape.circle)),
        AnimatedScale(
          scale: autorizado ? 1.05 : 1,
          duration: const Duration(milliseconds: 300),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: autorizado ? C.emerald500 : (denegado ? C.rose500 : C.panel),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                width: 2,
                color: autorizado
                    ? C.emerald
                    : denegado
                        ? C.rose
                        : (sinRfid ? C.slate700 : C.emerald500.withValues(alpha: .4)),
              ),
              boxShadow: [
                BoxShadow(
                    color: (denegado ? C.rose500 : C.emerald500).withValues(alpha: esperando ? .1 : .3),
                    blurRadius: 24),
              ],
            ),
            child: Icon(
              autorizado ? Icons.check : (denegado ? Icons.close : Icons.badge_outlined),
              size: 36,
              color: autorizado ? C.bg : (denegado ? Colors.white : (sinRfid ? C.slate500 : C.emerald)),
            ),
          ),
        ),
      ]),
    );
  }

  /// Acceso alterno con usuario y contraseña (la API lo permite; útil en Windows o sin lector).
  Widget _formPassword() {
    if (!_mostrarPassword) {
      return TextButton.icon(
        onPressed: () => setState(() => _mostrarPassword = true),
        icon: const Icon(Icons.key_outlined, size: 16),
        label: const Text('Entrar con usuario y contraseña'),
      );
    }
    return Column(children: [
      const Divider(height: 24),
      TextField(
        controller: _usuario,
        decoration: const InputDecoration(hintText: 'Usuario', prefixIcon: Icon(Icons.person_outline, size: 18)),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: true,
        onSubmitted: (_) => _login(),
        decoration: const InputDecoration(hintText: 'Contraseña', prefixIcon: Icon(Icons.lock_outline, size: 18)),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: PrimaryButton('Iniciar sesión', icon: Icons.login, loading: _loading, onPressed: _login),
      ),
    ]);
  }
}

/// Anillo que pulsa (animate-ping) mientras espera la tarjeta.
class _Ping extends StatefulWidget {
  const _Ping();
  @override
  State<_Ping> createState() => _PingState();
}

class _PingState extends State<_Ping> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Transform.scale(
          scale: 1 + _c.value * .5,
          child: Opacity(
            opacity: (1 - _c.value) * .6,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(color: C.emerald500.withValues(alpha: .25), shape: BoxShape.circle),
            ),
          ),
        ),
      );
}
