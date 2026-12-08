import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

/// Pusher, mismo que laravel-echo en la web. Canales públicos por estación:
///  - rfid-login.{estacion_hash}       evento rfid.scanned
///  - sensor-presencia.{estacion_hash} evento sensor.presencia
class Realtime {
  static final _pusher = PusherChannelsFlutter.getInstance();
  static bool _ready = false;

  /// Estado de conexión del websocket ("Lector en línea" / "Conectando...").
  static final connected = ValueNotifier<bool>(false);

  /// El plugin solo existe en Android, iOS y web (no en Windows).
  static bool get supported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static Future<bool> listen(
      String channel, String event, void Function(Map<String, dynamic>) onData) async {
    if (!supported) return false;
    try {
      if (!_ready) {
        await _pusher.init(
          apiKey: 'aaaea1775d0b15871616',
          cluster: 'us2',
          onConnectionStateChange: (current, _) => connected.value = '$current'.toUpperCase() == 'CONNECTED',
        );
        await _pusher.connect();
        _ready = true;
      }
      await _pusher.subscribe(
        channelName: channel,
        onEvent: (dynamic e) {
          if (e is! PusherEvent || e.eventName != event) return;
          final d = e.data;
          onData(d is String ? jsonDecode(d) as Map<String, dynamic> : Map<String, dynamic>.from(d as Map));
        },
      );
      return true;
    } catch (e) {
      debugPrint('Pusher: $e');
      return false;
    }
  }

  static Future<void> leave(String channel) async {
    if (!_ready) return;
    try {
      await _pusher.unsubscribe(channelName: channel);
    } catch (_) {}
  }
}
