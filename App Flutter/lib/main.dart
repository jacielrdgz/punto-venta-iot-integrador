import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/api.dart';
import 'views/widgets.dart';
import 'views/login.dart';
import 'views/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Session.i.load();
  runApp(const App());
}

final router = GoRouter(
  refreshListenable: Session.i,
  // Mismo guard que el router de Vue: sin sesión -> login; sin permiso -> dashboard.
  redirect: (context, state) {
    final loc = state.matchedLocation;
    if (!Session.i.logged) return loc == '/login' ? null : '/login';
    if (loc == '/login') return '/';
    final item = menu.where((m) => m.path == loc).firstOrNull;
    if (item?.permiso != null && !Session.i.can(item!.permiso!)) return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    ShellRoute(
      builder: (context, state, child) => Shell(location: state.matchedLocation, child: child),
      routes: [for (final m in menu) GoRoute(path: m.path, builder: (_, _) => m.builder())],
    ),
  ],
);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Punto de Venta',
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: _theme(),
      );
}

/// Tema oscuro equivalente al de la web (PrimeVue Aura + Tailwind slate/emerald).
ThemeData _theme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: C.slate800),
  );
  final scheme = ColorScheme.fromSeed(seedColor: C.emerald500, brightness: Brightness.dark).copyWith(
    primary: C.emerald500,
    onPrimary: Colors.white,
    surface: C.card,
    onSurface: C.slate200,
    error: C.rose,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    canvasColor: C.card,
    dividerColor: C.slate800,
    dividerTheme: const DividerThemeData(color: C.slate800, space: 1),
    textTheme: ThemeData.dark().textTheme.apply(bodyColor: C.slate200, displayColor: Colors.white),
    iconTheme: const IconThemeData(color: C.slate400),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.bg,
      hintStyle: ts(13, color: C.slate500),
      labelStyle: ts(13, color: C.slate400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: C.emerald500, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.emerald600,
        foregroundColor: Colors.white,
        disabledBackgroundColor: C.slate800,
        disabledForegroundColor: C.slate500,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.slate400,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.emerald500 : null),
      side: const BorderSide(color: C.slate600, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: C.card),
    popupMenuTheme: const PopupMenuThemeData(color: C.card),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: C.slate800, borderRadius: BorderRadius.circular(6)),
      textStyle: ts(12, color: C.slate100),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.emerald500),
  );
}
