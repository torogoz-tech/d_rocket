import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import 'fake_reconnecting_websocket.dart';
import 'fake_sse_connection.dart';

void main() {
  test('SSE and WebSocket complete lifecycle matrix is generation-safe',
      () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'active',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );

    final List<FakeReconnectingWebSocket> sockets =
        <FakeReconnectingWebSocket>[];
    final WebSocketReconnector webSocket = WebSocketReconnector(
      factory: () {
        final FakeReconnectingWebSocket socket = FakeReconnectingWebSocket();
        sockets.add(socket);
        return socket;
      },
      url: Uri.parse('wss://example.test/events'),
      identity: identity,
      messageId: (WebSocketMessage message) => message.text,
      initialBackoff: Duration.zero,
    );
    final List<WebSocketMessage> socketMessages = <WebSocketMessage>[];
    final StreamSubscription<WebSocketMessage> socketSubscription =
        webSocket.messages.listen(socketMessages.add);

    await webSocket.start();
    sockets.first.controller.add(WebSocketMessage.text('event-1'));
    sockets.first.controller.add(WebSocketMessage.text('event-1'));
    await Future<void>.delayed(Duration.zero);
    await webSocket.pause();
    await webSocket.resume();
    final FakeReconnectingWebSocket currentSocket = sockets.last;
    currentSocket.controller.add(WebSocketMessage.text('event-2'));
    await Future<void>.delayed(Duration.zero);
    await identity.logout();
    currentSocket.controller.add(WebSocketMessage.text('stale-after-logout'));
    await Future<void>.delayed(Duration.zero);

    expect(socketMessages.map((WebSocketMessage message) => message.text),
        <String>['event-1', 'event-2']);
    expect(webSocket.state, WebSocketReconnectorState.stopped);

    await identity.dispose();
    final IdentitySessionManager sseIdentity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'renewed',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final List<FakeSseConnection> sseConnections = <FakeSseConnection>[];
    final SseReconnector sse = SseReconnector(
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        sseConnections.add(connection);
        return connection;
      },
      url: Uri.parse('https://example.test/events'),
      deduplicateEventIds: true,
      identity: sseIdentity,
      initialBackoff: Duration.zero,
    );
    final List<SseEvent> sseEvents = <SseEvent>[];
    final StreamSubscription<SseEvent> sseSubscription =
        sse.events.listen(sseEvents.add);

    await sse.start();
    sseConnections.first.emit(const SseEvent(data: 'one', id: 'cursor-1'));
    sseConnections.first.emit(const SseEvent(data: 'one', id: 'cursor-1'));
    await Future<void>.delayed(Duration.zero);
    await sse.pause();
    await sse.resume();
    expect(sseConnections.last.connectedLastEventId, 'cursor-1');
    await sseIdentity.logout();
    sseConnections.last.emit(const SseEvent(data: 'stale', id: 'cursor-2'));
    await Future<void>.delayed(Duration.zero);

    expect(sseEvents.map((SseEvent event) => event.data), <String>['one']);
    expect(sse.state, SseReconnectorState.stopped);

    await socketSubscription.cancel();
    await sseSubscription.cancel();
    await webSocket.dispose();
    await sse.dispose();
    await sseIdentity.dispose();
  });
}
