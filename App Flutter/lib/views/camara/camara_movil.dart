import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

/// Abre la cámara del dispositivo. Devuelve (bytes, nombre) o null si se cancela.
Future<(Uint8List, String)?> tomarFoto(BuildContext context, {bool frontal = false, double maxWidth = 1000}) async {
  final f = await ImagePicker().pickImage(
    source: ImageSource.camera,
    preferredCameraDevice: frontal ? CameraDevice.front : CameraDevice.rear,
    maxWidth: maxWidth,
    imageQuality: 85,
  );
  if (f == null) return null;
  return (await f.readAsBytes(), f.name.contains('.') ? f.name : 'foto.jpg');
}
