import 'dart:convert';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../fixtures/realtime_chat_event.dart';
import '../fixtures/realtime_client_fixture.dart';
import '../fixtures/realtime_message_event.dart';
import '../fixtures/realtime_sse_client_fixture.dart';

void main() {
  setUp(() {
    registerChatEventSerializer();
    registerMessageEventSerializer();
  });

  test('encodes and decodes a typed WebSocket event envelope', () {
    final WebSocketMessage message = RealtimeEventCodec.encode<ChatEvent>(
      'chat',
      const ChatEvent(text: 'hello'),
    );

    expect(jsonDecode(message.text!), <String, dynamic>{
      'event': 'chat',
      'payload': <String, dynamic>{'text': 'hello'},
    });
    expect(RealtimeEventCodec.matches(message, 'chat'), isTrue);
    expect(RealtimeEventCodec.matches(message, 'message'), isFalse);
    expect(
      RealtimeEventCodec.decode<ChatEvent>(message).text,
      'hello',
    );
  });

  test('decodes typed SSE data by its event name', () {
    const SseEvent event = SseEvent(
      event: 'message',
      data: '{"text":"from-sse"}',
    );

    expect(RealtimeEventCodec.matchesSse(event, 'message'), isTrue);
    expect(
      RealtimeEventCodec.decodeSse<MessageEvent>(event).text,
      'from-sse',
    );
  });

  test('generated typed clients compile with imported event models', () {
    final RealtimeClientFixture client =
        registerRealtimeClientFixtureWebSocketClient();
    final RealtimeSseClientFixture sse =
        registerRealtimeSseClientFixtureSseClient();

    expect(client, isA<IOWebSocketClient>());
    expect(sse, isA<HttpSseClient>());
    expect(client, isA<RealtimeClientFixture>());
    expect(sse, isA<RealtimeSseClientFixture>());

    final Future<void> Function(ChatEvent) sendChat = client.sendChat;
    final Stream<MessageEvent> Function() onMessage = client.onMessage;
    final Stream<MessageEvent> Function() onSseMessage = sse.onMessage;
    expect(sendChat, isA<Function>());
    expect(onMessage, isA<Function>());
    expect(onSseMessage, isA<Function>());
  });
}
