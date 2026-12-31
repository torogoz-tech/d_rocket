import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'fake_sse_connection.dart';

void main() {
  test('publishes transport-neutral envelopes and metrics', () async {
    final RealtimeMetrics metrics = RealtimeMetrics();
    final FakeSseConnection connection = FakeSseConnection();
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () => connection,
      metrics: metrics,
    );
    final List<RealtimeEnvelope<SseEvent>> envelopes =
        <RealtimeEnvelope<SseEvent>>[];
    final StreamSubscription<RealtimeEnvelope<SseEvent>> subscription =
        reconnector.envelopes.listen(envelopes.add);

    await reconnector.start();
    connection.emit(const SseEvent(data: 'one', id: 'event-1'));
    await Future<void>.delayed(Duration.zero);

    expect(envelopes.single.transport, 'sse');
    expect(envelopes.single.payload.data, 'one');
    expect(metrics.connectionAttempts, 1);
    expect(metrics.successfulConnections, 1);
    expect(metrics.receivedMessages, 1);

    await subscription.cancel();
    await reconnector.dispose();
  });

  test('reconnects with Last-Event-ID and forwards events', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      initialBackoff: Duration.zero,
    );
    final List<SseEvent> events = <SseEvent>[];
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen(events.add);

    await reconnector.start();
    connections.first.emit(const SseEvent(data: 'one', id: 'event-1'));
    await Future<void>.delayed(Duration.zero);
    await connections.first.finish();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(connections, hasLength(2));
    expect(connections[1].connectedLastEventId, 'event-1');
    expect(events.single.data, 'one');

    await reconnector.stop();
    await subscription.cancel();
  });

  test('honors the server retry hint', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      initialBackoff: const Duration(seconds: 10),
      maxAttempts: 1,
    );
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {});

    await reconnector.start();
    connections.first.emit(
      const SseEvent(data: 'one', retry: Duration(milliseconds: 1)),
    );
    await Future<void>.delayed(Duration.zero);
    await connections.first.finish();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(connections, hasLength(2));
    await reconnector.stop();
    await subscription.cancel();
  });

  test('does not reset attempts when the stream closes before a response',
      () async {
    int connections = 0;
    final MockClient client = MockClient(
      (_) async => throw StateError('network unavailable'),
    );
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        connections++;
        return HttpSseClient(httpClient: client);
      },
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );

    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(connections, 2);
    expect(reconnector.state, SseReconnectorState.failed);
    await reconnector.dispose();
    client.close();
  });

  test('resolves headers before every connection attempt', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    int tokenVersion = 0;
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      headersProvider: () async {
        tokenVersion++;
        return <String, String>{'Authorization': 'Bearer token-$tokenVersion'};
      },
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );

    await reconnector.start();
    await connections.first.finish();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(connections, hasLength(2));
    expect(connections[0].connectedHeaders?['Authorization'], 'Bearer token-1');
    expect(connections[1].connectedHeaders?['Authorization'], 'Bearer token-2');
    await reconnector.dispose();
  });

  test('manual acknowledgement advances the resume cursor', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      manualAcknowledge: true,
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {});

    await reconnector.start();
    const SseEvent event = SseEvent(data: 'one', id: 'event-1');
    connections.first.emit(event);
    await Future<void>.delayed(Duration.zero);
    expect(reconnector.lastEventId, isNull);
    reconnector.acknowledge(event);
    await connections.first.finish();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(connections[1].connectedLastEventId, 'event-1');
    await reconnector.dispose();
    await subscription.cancel();
  });

  test('manual acknowledgement redelivers an unacknowledged event', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      manualAcknowledge: true,
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );
    final List<SseEvent> received = <SseEvent>[];
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen(received.add);

    await reconnector.start();
    const SseEvent event = SseEvent(data: 'retry-me', id: 'event-1');
    connections.first.emit(event);
    await Future<void>.delayed(Duration.zero);
    await connections.first.finish();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    connections[1].emit(event);
    await Future<void>.delayed(Duration.zero);

    expect(received.map((SseEvent value) => value.data), <String>[
      'retry-me',
      'retry-me',
    ]);
    expect(reconnector.lastEventId, isNull);
    await subscription.cancel();
    await reconnector.dispose();
  });

  test('stop prevents stale events and start creates a new generation',
      () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final List<SseEvent> received = <SseEvent>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
    );
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen(received.add);

    await reconnector.start();
    final FakeSseConnection first = connections.first;
    await reconnector.stop();
    first.emit(const SseEvent(data: 'stale'));
    await reconnector.start();
    connections.last.emit(const SseEvent(data: 'fresh'));
    await Future<void>.delayed(Duration.zero);

    expect(received.map((SseEvent event) => event.data), <String>['fresh']);
    expect(reconnector.state, SseReconnectorState.connected);
    await reconnector.dispose();
    await subscription.cancel();
  });

  test('pause and resume preserve the SSE resume cursor', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
    );
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {});

    await reconnector.start();
    connections.first.emit(const SseEvent(data: 'one', id: 'cursor-1'));
    await Future<void>.delayed(Duration.zero);
    await reconnector.pause();
    await reconnector.resume();

    expect(connections.last.connectedLastEventId, 'cursor-1');
    await subscription.cancel();
    await reconnector.dispose();
  });

  test('403 fails without retrying indefinitely', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connection.statusCode = 403;
        connections.add(connection);
        return connection;
      },
      initialBackoff: Duration.zero,
      maxAttempts: 5,
    );
    final List<Object> errors = <Object>[];
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {}, onError: errors.add);

    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(connections, hasLength(1));
    expect(reconnector.state, SseReconnectorState.failed);
    expect(errors.single, isA<SseHttpException>());
    await reconnector.dispose();
    await subscription.cancel();
  });

  test('401 can refresh authentication before retrying', () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    int refreshes = 0;
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      headersProvider: () async => <String, String>{
        'Authorization': 'Bearer $refreshes',
      },
      onUnauthorized: () async {
        refreshes++;
        return true;
      },
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connection.statusCode = connections.isEmpty ? 401 : 200;
        connections.add(connection);
        return connection;
      },
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );

    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(refreshes, 1);
    expect(connections, hasLength(2));
    expect(connections[1].connectedHeaders?['Authorization'], 'Bearer 1');
    expect(reconnector.state, SseReconnectorState.connected);
    await reconnector.dispose();
  });

  test('failed 401 refresh stops without another connection', () async {
    int connections = 0;
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        connections++;
        final FakeSseConnection connection = FakeSseConnection();
        connection.statusCode = 401;
        return connection;
      },
      onUnauthorized: () async => false,
      initialBackoff: Duration.zero,
    );

    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(connections, 1);
    expect(reconnector.state, SseReconnectorState.failed);
    await reconnector.dispose();
  });

  test('identity logout stops the active SSE connection', () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'active',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final FakeSseConnection connection = FakeSseConnection();
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () => connection,
      identity: identity,
    );

    await reconnector.start();
    await identity.logout();
    await Future<void>.delayed(Duration.zero);

    expect(connection.closed, isTrue);
    expect(reconnector.state, SseReconnectorState.stopped);
    await reconnector.dispose();
    await identity.dispose();
  });

  test('inactivity timeout reconnects but heartbeat activity keeps it alive',
      () async {
    final List<FakeSseConnection> connections = <FakeSseConnection>[];
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        final FakeSseConnection connection = FakeSseConnection();
        connections.add(connection);
        return connection;
      },
      inactivityTimeout: const Duration(milliseconds: 15),
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );

    await reconnector.start();
    final FakeSseConnection first = connections.first;
    await Future<void>.delayed(const Duration(milliseconds: 8));
    first.emitHeartbeat();
    await Future<void>.delayed(const Duration(milliseconds: 8));
    expect(connections, hasLength(1));
    for (var attempt = 0; attempt < 100 && connections.length < 2; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }

    expect(connections, hasLength(2));
    await reconnector.dispose();
  });

  test('dispose closes the public event stream', () async {
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: FakeSseConnection.new,
    );
    bool done = false;
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {}, onDone: () => done = true);

    await reconnector.dispose();
    await Future<void>.delayed(Duration.zero);

    expect(done, isTrue);
    await subscription.cancel();
  });

  test('suppresses duplicate SSE event ids within the bounded history',
      () async {
    final FakeSseConnection connection = FakeSseConnection();
    final SseReconnector reconnector = SseReconnector(
      factory: () => connection,
      url: Uri.parse('https://example.test/events'),
      initialBackoff: Duration.zero,
    );
    final List<SseEvent> received = <SseEvent>[];
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen(received.add);
    await reconnector.start();
    connection.emit(const SseEvent(id: 'same', data: 'first'));
    connection.emit(const SseEvent(id: 'same', data: 'duplicate'));
    await Future<void>.delayed(Duration.zero);

    expect(received.map((SseEvent event) => event.data), <String>['first']);
    await subscription.cancel();
    await reconnector.dispose();
  });
}
