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
      ..cargarEstaciones();
  }

  Future<void> _login() => run(context, () => _vm.login(_usuario.text, _password.text));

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
    final configurar = _estado == 'configurar';
    final color = denegado ? C.rose500 : (configurar ? C.sky : C.emerald500);
    final titulo = autorizado
        ? 'Acceso concedido'
        : denegado
            ? 'Acceso denegado'
            : configurar
                ? 'Selecciona una estación'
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
                _selectorEstacion(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 48, 32, 48),
                  child: Column(children: [
                    _iconoEstado(autorizado, denegado, sinRfid, configurar),
                    const SizedBox(height: 32),
                    Text(titulo,
                        textAlign: TextAlign.center,
                        style: ts(24,
                            weight: FontWeight.w800,
                            color: denegado
                                ? C.rose
                                : autorizado
                                    ? C.emerald
                                    : (configurar ? const Color(0xFF7DD3FC) : Colors.white))),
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
                    if (_mostrarPassword) ...[const SizedBox(height: 24), _formPassword()],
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
                      child: Text('Autenticación exclusiva por tarjeta RFID',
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
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
        decoration: const BoxDecoration(color: C.panel, border: Border(bottom: BorderSide(color: C.border))),
        child: Row(children: [
          const Icon(Icons.lock_outline, size: 14, color: C.slate500),
          const SizedBox(width: 8),
          // shortcut: mantener presionado abre usuario/contraseña de respaldo (la web no lo muestra); quitar si no se necesita.
          Expanded(
            child: GestureDetector(
              onLongPress: () => setState(() => _mostrarPassword = !_mostrarPassword),
              child: Text('Terminal bloqueada', style: ts(12, color: C.slate400, weight: FontWeight.w600)),
            ),
          ),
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
        ]),
      );

  /// Selector de estación con "Recargar", como en el login web.
  Widget _selectorEstacion() {
    final hash = Session.i.estacionHash;
    final valor = _vm.estaciones.any((e) => e['estacion_hash'] == hash) ? hash : null;
    final bloqueado = _vm.cargandoEstaciones || _estado == 'autorizado' || _vm.estaciones.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('ESTACIÓN', style: ts(11, color: C.slate400, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: valor,
          key: ValueKey(valor),
          isExpanded: true,
          icon: _vm.cargandoEstaciones
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.keyboard_arrow_down, size: 18, color: C.slate500),
          hint: Text(_vm.cargandoEstaciones ? 'Cargando estaciones...' : 'Selecciona una estación',
              style: ts(14, color: C.slate500)),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.desktop_windows_outlined, size: 18, color: C.slate500),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          items: [
            for (final e in _vm.estaciones)
              DropdownMenuItem(
                value: '${e['estacion_hash']}',
                child: Text('${e['nombre']}', style: ts(14, weight: FontWeight.w500)),
              ),
          ],
          onChanged: bloqueado ? null : (h) => h == null ? null : _vm.configurarEstacion(h),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _vm.cargandoEstaciones ? null : _vm.cargarEstaciones,
            icon: const Icon(Icons.refresh, size: 14),
            label: Text('Recargar', style: ts(11, weight: FontWeight.w600)),
            style: TextButton.styleFrom(foregroundColor: C.slate500),
          ),
        ),
      ]),
    );
  }

  Widget _iconoEstado(bool autorizado, bool denegado, bool sinRfid, bool configurar) {
    final esperando = !autorizado && !denegado && !configurar;
    final ring = denegado
        ? C.rose500.withValues(alpha: .2)
        : configurar
            ? C.sky.withValues(alpha: .1)
            : C.emerald500.withValues(alpha: esperando ? .1 : .2);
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
                        : configurar
                            ? C.sky.withValues(alpha: .4)
                            : (sinRfid ? C.slate700 : C.emerald500.withValues(alpha: .4)),
              ),
              boxShadow: [
                BoxShadow(
                    color: (denegado ? C.rose500 : C.emerald500).withValues(alpha: esperando ? .1 : .3),
                    blurRadius: 24),
              ],
            ),
            child: Icon(
              autorizado
                  ? Icons.check
                  : denegado
                      ? Icons.close
                      : (configurar ? Icons.desktop_windows_outlined : Icons.badge_outlined),
              size: 36,
              color: autorizado
                  ? C.bg
                  : denegado
                      ? Colors.white
                      : configurar
                          ? C.sky
                          : (sinRfid ? C.slate500 : C.emerald),
            ),
          ),
        ),
      ]),
    );
  }

  /// Acceso alterno con usuario y contraseña (la API lo permite; útil en Windows o sin lector).
  Widget _formPassword() {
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
