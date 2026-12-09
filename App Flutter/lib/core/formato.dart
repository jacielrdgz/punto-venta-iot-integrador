import 'package:intl/intl.dart';

/// Conversión y formato de datos de la API (sin dependencias de UI).
final _money = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

/// MySQL devuelve decimales como string ("12.50"): todo número pasa por aquí.
double num0(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int int0(dynamic v) => v is bool ? (v ? 1 : 0) : v is num ? v.toInt() : int.tryParse('$v') ?? 0;
bool bool0(dynamic v) => v == true || int0(v) == 1;
String money(dynamic v) => _money.format(num0(v));
String signedMoney(dynamic v) => '${num0(v) >= 0 ? '+' : ''}${money(v)}';

String fecha(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '${v ?? '-'}';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// dd/mm/aaaa de un filtro de fecha, o "—" si no hay.
String fechaCorta(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Nombre legible de un método de pago del servidor.
String metodoPago(dynamic m) => switch ('$m') {
      'EFECTIVO' => 'Efectivo',
      'TARJETA' => 'Tarjeta',
      'TRANSFERENCIA' => 'Transferencia',
      _ => '${m ?? ''}',
    };
