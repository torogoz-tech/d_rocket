import 'dart:convert';

import '../serializer/serializer.dart';
import 'sse_event.dart';
import 'websocket_message.dart';

/// Encodes and decodes the event envelope used by generated WebSocket APIs.
class RealtimeEventCodec {
  const RealtimeEventCodec._();

  static WebSocketMessage encode<T>(String event, T payload) {
    final dynamic encodedPayload = jsonDecode(Serializer.toJson<T>(payload));
    return WebSocketMessage.text(
      jsonEncode(<String, dynamic>{'event': event, 'payload': encodedPayload}),
    );
  }

  static bool matches(WebSocketMessage message, String event) {
    if (!message.isText || message.text == null) return false;
    try {
      final dynamic decoded = jsonDecode(message.text!);
      return decoded is Map && decoded['event'] == event;
    } on FormatException {
      return false;
    }
  }

  static bool matchesSse(SseEvent message, String event) {
    return (message.event ?? 'message') == event;
  }

  static T decode<T>(WebSocketMessage message) {
    if (!message.isText || message.text == null) {
      throw const FormatException(
          'Realtime event payload must be a text frame.');
    }
    final dynamic decoded = jsonDecode(message.text!);
    if (decoded is! Map || !decoded.containsKey('payload')) {
      throw const FormatException('Realtime event envelope has no payload.');
    }
    return Serializer.fromDynamic<T>(decoded['payload']);
  }

  static T decodeSse<T>(SseEvent message) {
    final dynamic decoded = jsonDecode(message.data);
    return Serializer.fromDynamic<T>(decoded);
  }
}
