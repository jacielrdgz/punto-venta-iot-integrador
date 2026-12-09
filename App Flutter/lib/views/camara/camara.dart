// Cámara: en Android/iOS la del sistema (image_picker); en Chrome, video en vivo (getUserMedia) como la web.
export 'camara_movil.dart' if (dart.library.js_interop) 'camara_web.dart';
