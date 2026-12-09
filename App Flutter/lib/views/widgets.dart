import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formato.dart';
import '../viewmodels/base_view_model.dart';

export '../core/formato.dart';

/// Paleta de la app web (Tailwind slate / emerald sobre #090D16).
class C {
  static const bg = Color(0xFF090D16);
  static const card = Color(0xFF111827);
  static const panel = Color(0xFF0F1624);
  static const hover = Color(0xFF151E31);
  static const border = Color(0xCC1E293B); // slate-800/80
  static const slate800 = Color(0xFF1E293B);
  static const slate700 = Color(0xFF334155);
  static const slate600 = Color(0xFF475569);
  static const slate500 = Color(0xFF64748B);
  static const slate400 = Color(0xFF94A3B8);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate100 = Color(0xFFF1F5F9);
  static const emerald = Color(0xFF34D399); // 400
  static const emerald500 = Color(0xFF10B981);
  static const emerald600 = Color(0xFF059669);
  static const rose = Color(0xFFFB7185);
  static const rose500 = Color(0xFFF43F5E);
  static const sky = Color(0xFF38BDF8);
  static const amber = Color(0xFFFBBF24);
  static const violet = Color(0xFFA78BFA);
}

TextStyle ts(double size, {Color color = C.slate200, FontWeight weight = FontWeight.w400, bool mono = false}) =>
    TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontFamily: mono ? 'monospace' : 'Roboto', // explícita: sin ella flutter_test (capturas) dibuja cajas
      fontFamilyFallback: const ['Segoe UI Symbol'], // flechas y símbolos que Roboto no trae
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Ancho a partir del cual se usa el layout de escritorio.
bool isWide(BuildContext context, [double w = 1024]) => MediaQuery.sizeOf(context).width >= w;

// ---------------------------------------------------------------- formatos

/// Color según diferencia de corte: 0 verde, sobrante azul, faltante rojo.
Color colorDiferencia(dynamic v) => num0(v) == 0 ? C.emerald : (num0(v) > 0 ? C.sky : C.rose);

// ---------------------------------------------------------------- feedback

void toast(BuildContext context, String msg, {bool error = false}) {
  final color = error ? C.rose : C.emerald;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: C.card,
    width: isWide(context, 600) ? 420 : null,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withValues(alpha: .4))),
    content: Row(children: [
      Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: color, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(msg, style: ts(13, color: C.slate100))),
    ]),
  ));
}

/// Ejecuta una acción de API mostrando el error en un toast. Devuelve true si salió bien.
Future<bool> run(BuildContext context, Future<void> Function() action, {String? ok}) async {
  try {
    await action();
    if (ok != null && context.mounted) toast(context, ok);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, '$e', error: true);
    return false;
  }
}

Future<bool> confirm(BuildContext context, String msg) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AppDialog(
      icon: Icons.warning_amber_rounded,
      color: C.amber,
      title: 'Confirmar',
      maxWidth: 400,
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.rose500),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Aceptar'),
        ),
      ],
      child: Text(msg, style: ts(14, color: C.slate300)),
    ),
  );
  return r ?? false;
}

/// Carga datos con un Future y muestra cargando / error con reintento / contenido.
/// Vista conectada a un ViewModel (MVVM): crea el ViewModel con Provider, lo carga,
/// muestra spinner/error y llama a [builder] cuando hay datos.
class VmView<V extends AsyncViewModel> extends StatelessWidget {
  final V Function() create;
  final Widget Function(BuildContext context, V vm) builder;
  const VmView({super.key, required this.create, required this.builder});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<V>(
        create: (_) => create()..load(),
        child: Consumer<V>(builder: (context, vm, _) {
          if (vm.data == null && vm.error == null) {
            return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
          }
          if (vm.data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off, size: 36, color: C.slate600),
                  const SizedBox(height: 12),
                  Text('${vm.error}', textAlign: TextAlign.center, style: ts(14, color: C.slate300)),
                  const SizedBox(height: 16),
                  FilledButton.icon(onPressed: vm.load, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
                ]),
              ),
            );
          }
          return builder(context, vm);
        }),
      );
}

// ---------------------------------------------------------------- piezas visuales

/// Tarjeta base: rounded-2xl border-slate-800/80 bg-[#111827].
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = C.card,
    this.borderColor = C.border,
    this.radius = 16,
  });
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 15, offset: Offset(0, 6))],
        ),
        child: child,
      );
}

/// Badge redondeado con color translúcido (bg-x-500/10 border-x-500/20).
class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final bool dot;
  final bool square;
  const Pill(this.text, {super.key, this.color = C.emerald, this.icon, this.dot = false, this.square = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(square ? 8 : 999),
          border: Border.all(color: color.withValues(alpha: .2)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 5)],
          Flexible(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, color: color, weight: FontWeight.w600)),
          ),
        ]),
      );
}

/// Chip oscuro (bg-[#090D16] border-slate-800), p. ej. códigos y folios.
class Tag extends StatelessWidget {
  final String text;
  final bool mono;
  final IconData? icon;
  final Color iconColor;
  final Color textColor;
  const Tag(this.text, {super.key, this.mono = true, this.icon, this.iconColor = C.emerald, this.textColor = C.slate300});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: C.slate800),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: iconColor), const SizedBox(width: 5)],
          Flexible(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, color: textColor, mono: mono, weight: FontWeight.w500)),
          ),
        ]),
      );
}

/// Texto gris en cursiva para valores vacíos ("Sin código").
class Muted extends StatelessWidget {
  final String text;
  const Muted(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Text(text, style: ts(12, color: C.slate500).copyWith(fontStyle: FontStyle.italic));
}

/// Cuadro de ícono con color (h-9 w-9 rounded-xl bg-x/10 border-x/20).
class IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBox(this.icon, {super.key, this.color = C.emerald, this.size = 36});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(size * .3),
          border: Border.all(color: color.withValues(alpha: .2)),
        ),
        child: Icon(icon, color: color, size: size * .45),
      );
}

/// Avatar con la inicial (o foto) en cuadro verde.
class LetterAvatar extends StatelessWidget {
  final String text;
  final String? imageUrl;
  final double size;
  final bool round;
  const LetterAvatar(this.text, {super.key, this.imageUrl, this.size = 36, this.round = false});
  @override
  Widget build(BuildContext context) {
    final letter = Text(text.isEmpty ? 'U' : text[0].toUpperCase(),
        style: ts(size * .38, color: C.emerald, weight: FontWeight.w700));
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: C.emerald500.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(round ? size : size * .3),
        border: Border.all(color: C.emerald500.withValues(alpha: .25)),
      ),
      child: imageUrl == null
          ? letter
          : Image.network(imageUrl!,
              width: size, height: size, fit: BoxFit.cover, webHtmlElementStrategy: WebHtmlElementStrategy.prefer, errorBuilder: (_, _, _) => letter),
    );
  }
}

/// Encabezado de módulo: título + contador + subtítulo + acciones (se acomoda en móvil).
class PageTitle extends StatelessWidget {
  final String title;
  final String? badge;
  final Color badgeColor;
  final String? subtitle;
  final List<Widget> actions;
  const PageTitle(this.title,
      {super.key, this.badge, this.badgeColor = C.emerald, this.subtitle, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(title, style: ts(isWide(context, 600) ? 24 : 20, color: Colors.white, weight: FontWeight.w700)),
        if (badge != null) Pill(badge!, color: badgeColor),
      ]),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(subtitle!, style: ts(14, color: C.slate400)),
      ],
    ]);
    if (actions.isEmpty) return info;
    if (!isWide(context, 700)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        info,
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ]);
    }
    return Row(children: [
      Expanded(child: info),
      const SizedBox(width: 16),
      // Varios botones: se acomodan en renglones en vez de desbordarse.
      Flexible(child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions)),
    ]);
  }
}

/// Botón principal verde (bg-emerald-600).
class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  const PrimaryButton(this.label, {super.key, this.icon, this.onPressed, this.loading = false});
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: loading ? null : onPressed,
        icon: loading
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Icon(icon, size: 18),
        label: Text(label),
      );
}

/// Botón de ícono redondo "text" (lápiz / basura).
class ActionIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final String? tooltip;
  const ActionIcon(this.icon, {super.key, this.onPressed, this.color = C.slate400, this.tooltip});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: color),
        style: IconButton.styleFrom(hoverColor: color.withValues(alpha: .1)),
      );
}

/// Selector tipo pestañas (inline-flex rounded-xl p-1).
class Segmented<T> extends StatelessWidget {
  final List<(T, String, IconData?)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool solid; // true: activo bg-emerald-600; false: activo emerald/15
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, this.solid = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: solid ? C.card : C.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.border),
        ),
        child: Wrap(spacing: 4, runSpacing: 4, children: [
          for (final (v, label, icon) in options)
            Material(
              color: v == value ? (solid ? C.emerald600 : C.emerald500.withValues(alpha: .15)) : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: v == value && !solid ? C.emerald500.withValues(alpha: .2) : Colors.transparent),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onChanged(v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[
                      Icon(icon, size: 14, color: v == value ? (solid ? Colors.white : C.emerald) : C.slate400),
                      const SizedBox(width: 6),
                    ],
                    Text(label,
                        style: ts(12,
                            weight: FontWeight.w600,
                            color: v == value ? (solid ? Colors.white : C.emerald) : C.slate400)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// Etiqueta de campo (uppercase tracking-wider text-xs).
class Field extends StatelessWidget {
  final String label;
  final bool optional;
  final Widget child;
  const Field(this.label, {super.key, required this.child, this.optional = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: label.toUpperCase(), style: ts(11, color: C.slate400, weight: FontWeight.w600).copyWith(letterSpacing: .8)),
            if (optional) TextSpan(text: '  (opcional)', style: ts(11, color: C.slate500)),
          ])),
          const SizedBox(height: 6),
          child,
        ]),
      );
}

/// Casilla dentro de tarjeta oscura con título y descripción (almacén POS, traspaso).
class CheckCard extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String title, description;
  const CheckCard({super.key, required this.value, required this.onChanged, required this.title, required this.description});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: C.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.slate800),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(14, weight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(description, style: ts(12, color: C.slate400)),
              ]),
            ),
          ]),
        ),
      );
}

/// Aviso ámbar (turno cerrado, sin almacén POS).
class WarnBanner extends StatelessWidget {
  final String title, text;
  final Widget? action;
  const WarnBanner(this.title, this.text, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.amber.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.amber.withValues(alpha: .3)),
        ),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: C.amber),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(TextSpan(style: ts(13, color: const Color(0xFFFCD34D)), children: [
              TextSpan(text: '$title ', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: text),
            ])),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ]),
      );
}

/// Caja de resumen oscura con filas etiqueta / valor (tickets, cortes).
class SummaryBox extends StatelessWidget {
  final List<(String, Widget)> rows;
  final (String, Widget)? total;
  const SummaryBox({super.key, required this.rows, this.total});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
        child: Column(children: [
          for (final (l, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [Expanded(child: Text(l, style: ts(13, color: C.slate400))), v]),
            ),
          if (total != null) ...[
            const Divider(height: 20),
            Row(children: [Expanded(child: Text(total!.$1, style: ts(14, color: C.slate200, weight: FontWeight.w700))), total!.$2]),
          ],
        ]),
      );
}

/// Diálogo con encabezado de ícono, título y subtítulo, como los Dialog de PrimeVue de la web.
class AppDialog extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final double maxWidth;
  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.color = C.emerald,
    this.subtitle,
    this.actions = const [],
    this.maxWidth = 440,
  });
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: C.card,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.slate800)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(children: [
                IconBox(icon, color: color, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ts(16, color: Colors.white, weight: FontWeight.w700)),
                    if (subtitle != null) Text(subtitle!, style: ts(12, color: C.slate400)),
                  ]),
                ),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: child),
            ),
            if (actions.isNotEmpty) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
              ),
            ],
          ]),
        ),
      );
}

/// Tarjeta de métrica del dashboard.
class StatTile extends StatelessWidget {
  final String label, value, caption;
  final IconData icon;
  final Color color;
  final Color valueColor;
  const StatTile(this.label, this.value, this.caption, this.icon,
      {super.key, this.color = C.emerald, this.valueColor = Colors.white});
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(label.toUpperCase(),
                  style: ts(11, color: C.slate400, weight: FontWeight.w600).copyWith(letterSpacing: .8)),
            ),
            IconBox(icon, color: color),
          ]),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: ts(24, color: valueColor, weight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          Text(caption, style: ts(12, color: C.slate500)),
        ]),
      );
}

/// Reparte hijos en columnas según el ancho (grid-cols-1 sm:2 lg:4).
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final int maxColumns;
  const ResponsiveGrid({super.key, required this.children, this.minItemWidth = 230, this.spacing = 16, this.maxColumns = 4});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = ((c.maxWidth + spacing) / (minItemWidth + spacing)).floor().clamp(1, maxColumns);
        final w = (c.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final child in children) SizedBox(width: w, child: child)],
        );
      });
}

// ---------------------------------------------------------------- tabla responsiva

class Col {
  final String label;
  final Widget Function(Map r) cell;
  final int flex;
  const Col(this.label, this.cell, {this.flex = 2});
}

/// Tabla tipo DataTable de PrimeVue: en escritorio filas con columnas, en móvil tarjetas.
/// Incluye paginación (5/10/20/50) cuando [paginate] es true.
class DataCard extends StatefulWidget {
  final List<Col> cols;
  final List rows;
  final IconData emptyIcon;
  final String emptyText;
  final List<Widget> Function(Map r)? actions;
  final bool paginate;
  final Widget? header;
  const DataCard({
    super.key,
    required this.cols,
    required this.rows,
    this.emptyIcon = Icons.inbox,
    this.emptyText = 'Sin registros',
    this.actions,
    this.paginate = true,
    this.header,
  });
  @override
  State<DataCard> createState() => _DataCardState();
}

class _DataCardState extends State<DataCard> {
  int _page = 0;
  int _size = 10;

  @override
  void didUpdateWidget(DataCard old) {
    super.didUpdateWidget(old);
    if (_page * _size >= widget.rows.length) _page = 0;
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.paginate ? widget.rows.skip(_page * _size).take(_size).toList() : widget.rows;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?widget.header,
        if (widget.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            child: Column(children: [
              Icon(widget.emptyIcon, size: 28, color: C.slate600),
              const SizedBox(height: 8),
              Text(widget.emptyText, textAlign: TextAlign.center, style: ts(14, color: C.slate500)),
            ]),
          )
        else
          LayoutBuilder(builder: (context, c) => c.maxWidth >= 720 ? _table(rows, c.maxWidth) : _cards(rows)),
        if (widget.paginate && widget.rows.length > 5) _paginator(),
      ]),
    );
  }

  Widget _table(List rows, double maxWidth) {
    final hasActions = widget.actions != null;
    final minWidth = widget.cols.fold<double>(0, (s, c) => s + c.flex * 70) + (hasActions ? 110 : 0);
    Widget line(List<Widget> cells, {bool header = false}) => Container(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: header ? 12 : 12),
          decoration: BoxDecoration(
            color: header ? C.panel : null,
            border: const Border(bottom: BorderSide(color: C.border)),
          ),
          child: Row(children: [
            for (var i = 0; i < widget.cols.length; i++)
              Expanded(flex: widget.cols[i].flex, child: Align(alignment: Alignment.centerLeft, child: cells[i])),
            if (hasActions) SizedBox(width: 110, child: cells.length > widget.cols.length ? cells.last : null),
          ]),
        );
    final table = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line([
        for (final c in widget.cols) Text(c.label, style: ts(13, color: C.slate300, weight: FontWeight.w600)),
        if (hasActions) Text('Acciones', style: ts(13, color: C.slate300, weight: FontWeight.w600)),
      ], header: true),
      for (final r in rows)
        line([
          for (final c in widget.cols) c.cell(r as Map),
          if (hasActions) Row(mainAxisSize: MainAxisSize.min, children: widget.actions!(r as Map)),
        ]),
    ]);
    if (maxWidth >= minWidth) return table;
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: minWidth, child: table));
  }

  Widget _cards(List rows) => Column(children: [
        for (final r in rows)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.border))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: widget.cols.first.cell(r as Map)),
                if (widget.actions != null) ...widget.actions!(r),
              ]),
              for (final c in widget.cols.skip(1))
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    SizedBox(width: 110, child: Text(c.label, style: ts(12, color: C.slate500))),
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: c.cell(r))),
                  ]),
                ),
            ]),
          ),
      ]);

  Widget _paginator() {
    final total = widget.rows.length;
    final pages = (total / _size).ceil();
    final from = _page * _size + 1;
    final to = ((_page + 1) * _size).clamp(0, total);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          IconButton(
            onPressed: _page > 0 ? () => setState(() => _page--) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text('$from–$to de $total', style: ts(13, color: C.slate400)),
          IconButton(
            onPressed: _page < pages - 1 ? () => setState(() => _page++) : null,
            icon: const Icon(Icons.chevron_right),
          ),
          DropdownButton<int>(
            value: _size,
            underline: const SizedBox(),
            dropdownColor: C.card,
            style: ts(13, color: C.slate300),
            items: [for (final s in [5, 10, 20, 50]) DropdownMenuItem(value: s, child: Text('$s / pág.'))],
            onChanged: (s) => setState(() {
              _size = s!;
              _page = 0;
            }),
          ),
        ],
      ),
    );
  }
}

/// Campo de búsqueda compacto de las barras de filtros.
class SearchBox extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final double width;
  const SearchBox({super.key, required this.hint, required this.onChanged, this.controller, this.width = 280});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: isWide(context, 600) ? width : double.infinity,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          style: ts(13),
          decoration: InputDecoration(
            isDense: true,
            fillColor: C.card,
            hintText: hint,
            prefixIcon: const Icon(Icons.search, size: 16, color: C.slate500),
          ),
        ),
      );
}

/// Select compacto de las barras de filtros.
class FilterSelect<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  const FilterSelect({super.key, required this.value, required this.options, required this.onChanged});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    // En móvil (y con ancho acotado) ocupa todo el ancho y recorta el texto en vez de desbordarse.
    final narrow = !isWide(context, 600) && box.hasBoundedWidth;
    return Container(
        width: narrow ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.slate800)),
        child: DropdownButton<T>(
          value: value,
          isExpanded: narrow,
          underline: const SizedBox(),
          isDense: false,
          dropdownColor: C.card,
          style: ts(13),
          items: [
            for (final (v, l) in options)
              DropdownMenuItem(value: v, child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => onChanged(v as T),
        ),
      );
  });
}

class ClearFiltersButton extends StatelessWidget {
  final VoidCallback onPressed;
  const ClearFiltersButton({super.key, required this.onPressed});
  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: C.slate800.withValues(alpha: .8),
          foregroundColor: C.slate300,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: const Icon(Icons.filter_alt_off, size: 16),
        label: Text('Limpiar', style: ts(12, color: C.slate300, weight: FontWeight.w500)),
      );
}

/// Contenedor de página con scroll, padding y ancho máximo (max-w-7xl).
class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    final pad = isWide(context, 640) ? 32.0 : 16.0;
    return ListView(
      padding: EdgeInsets.all(pad),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 24),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
