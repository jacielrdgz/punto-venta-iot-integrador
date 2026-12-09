import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Descarga los bytes como archivo (igual que descargarArchivo de la web).
Future<void> guardarArchivo(List<int> bytes, String nombre) async {
  final url = web.URL.createObjectURL(web.Blob([Uint8List.fromList(bytes).toJS].toJS));
  web.HTMLAnchorElement()
    ..href = url
    ..download = nombre
    ..click();
  web.URL.revokeObjectURL(url);
}
