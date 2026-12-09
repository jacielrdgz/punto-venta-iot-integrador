import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../data/api.dart';
import '../viewmodels/sesion_view_model.dart';
import '../viewmodels/sincronizacion_view_model.dart';
import 'widgets.dart';
import 'catalogos.dart';
import 'dashboard.dart';
import 'dispositivo.dart';
import 'movimientos.dart';
import 'punto_venta.dart';
import 'reportes.dart';
import 'turnos.dart';
import 'usuarios.dart';
import 'ventas.dart';

class MenuItem {
  final String path, label;
  final IconData icon;
  final String? permiso; // null = solo requiere sesión
  final Widget Function() builder;
  const MenuItem(this.path, this.label, this.icon, this.permiso, this.builder);
}

final menu = <MenuItem>[
  MenuItem(
    '/',
    'Dashboard',
    Icons.home_outlined,
    null,
    () => const DashboardScreen(),
  ),
  MenuItem(
    '/puntoVenta',
    'Punto de Venta',
    Icons.attach_money,
    'VENTAS',
    () => const PuntoVentaScreen(),
  ),
  MenuItem(
    '/turnos',
    'Turnos',
    Icons.schedule,
    'VENTAS',
    () => const TurnosScreen(),
  ),
  MenuItem(
    '/productos',
    'Productos',
    Icons.inventory_2_outlined,
    'PRODUCTOS',
    () => const ProductosScreen(),
  ),
  MenuItem(
    '/categorias',
    'Categorías',
    Icons.category_outlined,
    'PRODUCTOS',
    () => const CategoriasScreen(),
  ),
  MenuItem(
    '/movimientos',
    'Movimientos',
    Icons.send_outlined,
    'MOVIMIENTOS',
    () => const MovimientosScreen(),
  ),
  MenuItem(
    '/ventas',
    'Ventas',
    Icons.shopping_cart_outlined,
    'VENTAS',
    () => const VentasScreen(),
  ),
  MenuItem(
    '/reportes',
    'Reportes',
    Icons.bar_chart,
    'REPORTES',
    () => const ReportesScreen(),
  ),
  MenuItem(
    '/almacenes',
    'Almacenes',
    Icons.inbox_outlined,
    'ALMACENES',
    () => const AlmacenesScreen(),
  ),
  MenuItem(
    '/conceptos',
    'Conceptos',
    Icons.menu_book_outlined,
    'CONCEPTOS',
    () => const ConceptosScreen(),
  ),
  MenuItem(
    '/usuarios',
    'Usuarios',
    Icons.people_outline,
    'USUARIOS',
    () => const UsuariosScreen(),
  ),
  MenuItem(
    '/estaciones',
    'Estaciones',
    Icons.router_outlined,
    'ESTACIONES',
    () => const EstacionesScreen(),
  ),
  MenuItem('/dispositivo', 'Dispositivo', Icons.sensors, null, () => const DispositivoScreen()),
];

/// Layout principal (igual a PrincipalLayout.vue): sidebar colapsable + header.
/// En pantallas angostas el menú va en un Drawer. Además cierra la sesión por
/// inactividad (20 min) o ausencia en la estación (sensor de presencia del ESP32).
class Shell extends StatefulWidget {
  final String location;
  final Widget child;
  const Shell({super.key, required this.location, required this.child});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _sesion = SesionViewModel();
  final _sync = SincronizacionViewModel();
  bool _collapsed = true;

  @override
  void initState() {
    super.initState();
    _sesion
      ..addListener(_avisarCierre)
      ..iniciar();
    _sync.iniciar(); // envía usuarios guardados sin internet
  }

  void _avisarCierre() {
    if (_sesion.motivoCierre != null && mounted)
      toast(context, _sesion.motivoCierre!, error: true);
  }

  @override
  void dispose() {
    _sesion.dispose();
    _sync.dispose();
    super.dispose();
  }

  List<MenuItem> get _items => menu
      .where((m) => m.permiso == null || Session.i.can(m.permiso!))
      .toList();

  Widget _nav({required bool collapsed, required bool closeDrawer}) => Column(
    children: [
      Container(
        height: 80,
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 20),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        child: Row(
          mainAxisAlignment: collapsed
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [C.emerald500, Color(0xFF047857)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99022C22),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.shopping_cart,
                color: Colors.white,
                size: 20,
              ),
            ),
            if (!collapsed) ...[
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Ventas',
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: ts(18, color: Colors.white, weight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
          children: [
            for (final m in _items) _navButton(m, collapsed, closeDrawer),
          ],
        ),
      ),
      if (closeDrawer)
        Padding(
          padding: const EdgeInsets.all(12),
          child: _navTile(
            Icons.logout,
            'Cerrar sesión',
            false,
            false,
            Session.i.logout,
            danger: true,
          ),
        )
      else
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: C.border)),
          ),
          child: Tooltip(
            message: collapsed ? 'Expandir menú' : 'Colapsar menú',
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _collapsed = !_collapsed),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: Icon(
                    collapsed
                        ? Icons.keyboard_double_arrow_right
                        : Icons.keyboard_double_arrow_left,
                    color: C.slate500,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _navButton(MenuItem m, bool collapsed, bool closeDrawer) {
    final active = m.path == widget.location;
    final tile = _navTile(m.icon, m.label, active, collapsed, () {
      if (closeDrawer) Navigator.pop(context);
      context.go(m.path);
    });
    return collapsed
        ? Tooltip(message: m.label, preferBelow: false, child: tile)
        : tile;
  }

  Widget _navTile(
    IconData icon,
    String label,
    bool active,
    bool collapsed,
    VoidCallback onTap, {
    bool danger = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: active ? C.emerald500.withValues(alpha: .1) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active
              ? C.emerald500.withValues(alpha: .2)
              : Colors.transparent,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        hoverColor: C.slate800.withValues(alpha: .6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 20,
                color: danger ? C.rose : (active ? C.emerald : C.slate500),
              ),
              if (!collapsed) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    label,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: ts(
                      14,
                      weight: FontWeight.w500,
                      color: danger
                          ? C.rose
                          : (active ? C.emerald : C.slate400),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _header(bool wide) {
    final title =
        menu.where((m) => m.path == widget.location).firstOrNull?.label ??
        'Panel';
    final user = Session.i.user ?? {};
    final uid = '${user['uid'] ?? ''}';
    final foto = fotoUrl(user['foto_perfil']);
    return Container(
      height: wide ? 80 : 64,
      padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 8),
      decoration: const BoxDecoration(
        color: Color(0xCC0F1624),
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      child: Row(
        children: [
          if (!wide)
            Builder(
              builder: (c) => IconButton(
                onPressed: () => Scaffold.of(c).openDrawer(),
                icon: const Icon(Icons.menu),
              ),
            ),
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: ts(
                wide ? 20 : 18,
                color: Colors.white,
                weight: FontWeight.w700,
              ),
            ),
          ),
          if (isWide(context, 640))
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Session.i.nombre,
                  style: ts(14, color: C.slate100, weight: FontWeight.w600),
                ),
                if (uid.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: C.emerald500.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: C.emerald500.withValues(alpha: .2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          size: 11,
                          color: C.emerald,
                        ),
                        const SizedBox(width: 4),
                        Text(uid, style: ts(11, color: C.emerald, mono: true)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(width: 12),
          LetterAvatar(Session.i.nombre, imageUrl: foto, size: 36, round: true),
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            color: C.slate800,
          ),
          Tooltip(
            message: 'Cerrar sesión',
            child: IconButton(
              onPressed: Session.i.logout,
              icon: const Icon(Icons.logout, size: 18),
              style: IconButton.styleFrom(
                hoverColor: C.rose.withValues(alpha: .1),
                foregroundColor: C.slate400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return ChangeNotifierProvider.value(
      value: _sync,
      child: Listener(
        // Cualquier toque o movimiento cuenta como actividad.
        onPointerDown: (_) => _sesion.actividad(),
        onPointerHover: (_) => _sesion.actividad(),
        child: Scaffold(
          drawer: wide
              ? null
              : Drawer(
                  width: 270,
                  backgroundColor: C.panel,
                  shape: const RoundedRectangleBorder(),
                  child: SafeArea(
                    child: _nav(collapsed: false, closeDrawer: true),
                  ),
                ),
          body: SafeArea(
            // Ventana casi en 0 px (p. ej. al redimensionar DevTools): no dibuja para evitar overflow.
            child: LayoutBuilder(
              builder: (context, box) {
                if (box.maxHeight < 120 || box.maxWidth < 120)
                  return const SizedBox.shrink();
                return Row(
                  children: [
                    if (wide)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        width: _collapsed ? 80 : 260,
                        decoration: const BoxDecoration(
                          color: C.panel,
                          border: Border(right: BorderSide(color: C.border)),
                        ),
                        // Las etiquetas aparecen solo cuando ya hay ancho real (evita overflow durante la animación).
                        child: ClipRect(
                          child: LayoutBuilder(
                            builder: (_, box) => _nav(
                              collapsed: _collapsed || box.maxWidth < 200,
                              closeDrawer: false,
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        children: [
                          _header(wide),
                          Expanded(child: widget.child),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
