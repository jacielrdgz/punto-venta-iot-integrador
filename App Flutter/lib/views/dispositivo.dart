import 'package:flutter/material.dart';

import '../viewmodels/dispositivo_view_model.dart';
import 'widgets.dart';

/// ESP32 en ThingsBoard: sensores en vivo y control del buzzer / LED amarillo.
class DispositivoScreen extends StatelessWidget {
  const DispositivoScreen({super.key});

  @override
  Widget build(BuildContext context) => VmView<DispositivoViewModel>(
        create: DispositivoViewModel.new,
        builder: (context, vm) {
          final t = vm.data!;
          final actualizado = t['ts'] == null ? null : DateTime.fromMillisecondsSinceEpoch(t['ts'] as int);
          final enLinea = actualizado != null && DateTime.now().difference(actualizado).inSeconds < 30;
          return PageBody(children: [
            PageTitle(
              'Dispositivo ESP32',
              badge: !vm.configurado ? 'Sin configurar' : (enLinea ? 'En línea' : 'Sin datos recientes'),
              badgeColor: enLinea ? C.emerald : C.slate400,
              subtitle: 'Sensores y actuadores vía ThingsBoard Cloud',
              actions: [
                if (vm.configurado)
                  ActionIcon(Icons.logout, tooltip: 'Desconectar ThingsBoard', onPressed: vm.olvidar),
              ],
            ),
            if (!vm.configurado)
              _Configurar(vm: vm)
            else ...[
              if (vm.error != null) WarnBanner('Sin conexión con ThingsBoard:', '${vm.error}'),
              ResponsiveGrid(children: [
                StatTile('Sesión en caja', t['sesion_activa'] == true ? 'Abierta' : 'Bloqueada',
                    t['uid'] == null ? 'Esperando tarjeta' : 'UID ${t['uid']}', Icons.lock_open,
                    color: t['sesion_activa'] == true ? C.emerald : C.rose),
                StatTile('Presencia', t['presente'] == true ? 'Cajero presente' : 'Ausente',
                    'Sensor ultrasónico HC-SR04', Icons.sensors,
                    color: t['presente'] == true ? C.emerald : C.amber),
                StatTile('Distancia', t['distancia_cm'] == null ? '—' : '${(t['distancia_cm'] as num).toStringAsFixed(1)} cm',
                    'Presente si ≤ 80 cm', Icons.straighten, color: C.sky),
                StatTile('Último evento', '${t['evento'] ?? '—'}',
                    actualizado == null ? 'Sin datos' : fecha(actualizado.toIso8601String()), Icons.history,
                    color: C.violet),
              ]),
              AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Actuadores', style: ts(16, color: Colors.white, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('El comando viaja App → ThingsBoard → ESP32 y el dispositivo confirma',
                      style: ts(12, color: C.slate400)),
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    PrimaryButton('Sonar buzzer', icon: Icons.volume_up_outlined, loading: vm.enviando,
                        onPressed: () => run(context, () => vm.buzzer(), ok: 'Buzzer activado')),
                    Container(
                      padding: const EdgeInsets.only(left: 16, right: 8),
                      decoration: BoxDecoration(
                          color: C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.lightbulb_outline, size: 18, color: t['led_amarillo'] == true ? C.amber : C.slate500),
                        const SizedBox(width: 8),
                        Text('LED amarillo', style: ts(13, weight: FontWeight.w600)),
                        Switch(
                          value: t['led_amarillo'] == true,
                          activeThumbColor: C.amber,
                          onChanged: vm.enviando ? null : (v) => run(context, () => vm.ledAmarillo(v)),
                        ),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ],
          ]);
        },
      );
}

class _Configurar extends StatefulWidget {
  final DispositivoViewModel vm;
  const _Configurar({required this.vm});
  @override
  State<_Configurar> createState() => _ConfigurarState();
}

class _ConfigurarState extends State<_Configurar> {
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  final _device = TextEditingController();
  bool _saving = false;

  Future<void> _guardar() async {
    if (_usuario.text.trim().isEmpty || _password.text.isEmpty || _device.text.trim().isEmpty) {
      return toast(context, 'Llena los tres campos', error: true);
    }
    setState(() => _saving = true);
    await run(context, () => widget.vm.configurar(_usuario.text.trim(), _password.text, _device.text),
        ok: 'ThingsBoard conectado');
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Conectar con ThingsBoard', style: ts(16, color: Colors.white, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('Cuenta de thingsboard.cloud y Device ID del ESP32 (Dispositivos → detalles → Copiar ID). '
                'La contraseña no se guarda.', style: ts(12, color: C.slate400)),
            const SizedBox(height: 16),
            Field('Correo de ThingsBoard',
                child: TextField(controller: _usuario, keyboardType: TextInputType.emailAddress)),
            Field('Contraseña', child: TextField(controller: _password, obscureText: true)),
            Field('Device ID',
                child: TextField(
                  controller: _device,
                  style: ts(13, mono: true),
                  decoration: const InputDecoration(hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx'),
                )),
            PrimaryButton('Conectar', icon: Icons.link, loading: _saving, onPressed: _guardar),
          ]),
        ),
      );
}
