import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// En Android/iOS el archivo se ofrece en Compartir (guardar en Descargas, Drive, abrir en Excel...).
Future<void> guardarArchivo(List<int> bytes, String nombre) => SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(Uint8List.fromList(bytes), name: nombre)],
      fileNameOverrides: [nombre],
    ));
