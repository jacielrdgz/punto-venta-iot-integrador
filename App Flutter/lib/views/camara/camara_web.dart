import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../widgets.dart';

/// En Chrome image_picker solo abre archivos: se muestra la cámara en vivo y se captura un cuadro.
Future<(Uint8List, String)?> tomarFoto(BuildContext context, {bool frontal = false, double maxWidth = 1000}) async {
  final web.MediaStream stream;
  try {
    stream = await web.window.navigator.mediaDevices
        .getUserMedia(web.MediaStreamConstraints(video: {'facingMode': frontal ? 'user' : 'environment'}.jsify()!))
        .toDart;
  } catch (_) {
    if (context.mounted) toast(context, 'No se pudo abrir la cámara (permiso denegado o sin cámara)', error: true);
    return null;
  }
  final video = web.HTMLVideoElement()
    ..autoplay = true
    ..muted = true
    ..srcObject = stream
    ..setAttribute('playsinline', 'true');
  video.style
    ..width = '100%'
    ..height = '100%'
    ..objectFit = 'cover';
  final viewType = 'camara-${DateTime.now().microsecondsSinceEpoch}';
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) => video);
  try {
    if (!context.mounted) return null;
    return await showDialog<(Uint8List, String)>(
      context: context,
      builder: (c) => AppDialog(
        icon: Icons.photo_camera_outlined,
        title: 'Capturar foto',
        maxWidth: 520,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar')),
          PrimaryButton('Tomar foto', icon: Icons.check, onPressed: () {
            if (video.videoWidth == 0) return;
            Navigator.pop(c, (_capturar(video, maxWidth), 'foto.jpg'));
          }),
        ],
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(aspectRatio: 4 / 3, child: HtmlElementView(viewType: viewType)),
        ),
      ),
    );
  } finally {
    for (final t in stream.getTracks().toDart) {
      t.stop();
    }
  }
}

/// Cuadro actual del video como JPEG, escalado a maxWidth.
Uint8List _capturar(web.HTMLVideoElement v, double maxWidth) {
  final escala = v.videoWidth > maxWidth ? maxWidth / v.videoWidth : 1.0;
  final canvas = web.HTMLCanvasElement()
    ..width = (v.videoWidth * escala).round()
    ..height = (v.videoHeight * escala).round();
  (canvas.getContext('2d')! as web.CanvasRenderingContext2D)
      .drawImage(v, 0, 0, canvas.width.toDouble(), canvas.height.toDouble());
  return base64Decode(canvas.toDataURL('image/jpeg', 0.85.toJS).split(',').last);
}
