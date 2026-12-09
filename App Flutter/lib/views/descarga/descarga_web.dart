import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const descargaDisponible = true;

/// Descarga los bytes como archivo (igual que descargarArchivo de la web).
void guardarArchivo(List<int> bytes, String nombre) {
  final url = web.URL.createObjectURL(web.Blob([Uint8List.fromList(bytes).toJS].toJS));
  web.HTMLAnchorElement()
    ..href = url
    ..download = nombre
    ..click();
  web.URL.revokeObjectURL(url);
}
