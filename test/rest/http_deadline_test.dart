import 'dart:async';
import 'dart:io' as io;

import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '../support/controlled_download_http_client.dart';
import '../support/sse_ownership_transport.dart';

void main() {
  final timedOut = throwsA(isA<NetworkException>()
      .having((error) => error.cause, 'cause', isA<TimeoutException>()));
  const limit = Duration(milliseconds: 200);
  const guard = Duration(seconds: 3);
  const sample = RestRequest(
      method: 'GET', path: 'http://127.0.0.1/status', timeout: limit);
  Future<RestResponse<dynamic>> send(
          HttpPackageClient client, RestRequest request) =>
      client.execute(request, decoder: (value) => value).timeout(guard);

  for (final action in ['timeout', 'cancel', 'close']) {
    test('$action stops a stalled native sale POST before it can arrive',
        () async {
      final origin =
          await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0);
      addTearDown(() => origin.close(force: true));
      var received = 0;
      origin.listen((request) async {
        received++;
        await request.drain<void>();
        await request.response.close();
      });
      final opened = Completer<io.Socket>();
      final started = Completer<void>();
      var aborted = false;
      final transport = io.HttpClient()..findProxy = (_) => 'DIRECT';
      transport.connectionFactory = (uri, proxy, port) async {
        started.complete();
        return io.ConnectionTask.fromSocket(opened.future, () {
          aborted = true;
          if (!opened.isCompleted) {
            opened.completeError(const io.SocketException('cancelled'));
          }
        });
      };
      final client = io.HttpOverrides.runZoned(() => HttpPackageClient(),
          createHttpClient: (_) => transport);
      addTearDown(client.close);
      final token = CancelToken();
      final operation = send(
          client,
          RestRequest(
              method: 'POST',
              path: 'http://127.0.0.1:${origin.port}/sales',
              body: '{"totalCents":250}',
              timeout: action == 'timeout' ? limit : guard,
              cancelToken: token));
      final checked = expectLater(
          operation,
          action == 'timeout'
              ? timedOut
              : throwsA(isA<RequestCancelledException>()));
      await started.future.timeout(guard);
      if (action == 'cancel') token.cancel('signed out');
      if (action == 'close') await client.close();
      await checked;
      if (!opened.isCompleted) {
        opened.complete(await io.Socket.connect(origin.address, origin.port));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(received, 0,
          reason: 'An expired sale must never be dispatched later');
      expect(aborted, isTrue);
    });
  }

  test('a stalled body reaches the request deadline and releases the stream',
      () async {
    final body = StreamController<List<int>>();
    var cancelled = false;
    body.onCancel = () {
      cancelled = true;
    };
    final transport = ControlledDownloadHttpClient(stream: body.stream);
    final client = HttpPackageClient(client: transport);
    addTearDown(client.close);
    addTearDown(body.close);
    body.add([65]);
    await expectLater(send(client, sample), timedOut);
    expect(cancelled, isTrue);
    final request = transport.requests.single;
    expect(request, isA<http.Abortable>());
    await (request as http.Abortable).abortTrigger!.timeout(guard);
  });

  test('a stalled upload stops its producer and disposes a late response',
      () async {
    final pending = Completer<http.StreamedResponse>();
    final transport = SseOwnershipTransport(pendingResponse: pending);
    final client = HttpPackageClient(client: transport);
    final source = StreamController<List<int>>();
    final lateBody = StreamController<List<int>>();
    var cancelled = false;
    var discarded = false;
    source.onCancel = () {
      cancelled = true;
    };
    lateBody.onCancel = () {
      discarded = true;
    };
    addTearDown(client.close);
    await expectLater(
        send(
            client,
            sample.copyWith(
                method: 'POST',
                body: RestStreamingBody(chunks: source.stream))),
        timedOut);
    pending.complete(http.StreamedResponse(lateBody.stream, 200));
    await Future<void>.delayed(Duration.zero);
    await client.close();
    expect(transport.closed, isFalse);
    expect(cancelled, isTrue);
    expect(discarded, isTrue);
    await source.close();
    await lateBody.close();
  });

  test('an expired request never interrupts its neighbor or disables reuse',
      () async {
    final origin = await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0);
    addTearDown(() => origin.close(force: true));
    final gate = Completer<void>();
    final active = Completer<void>();
    final ports = <int>[];
    origin.listen((request) async {
      if (request.uri.path == '/slow') {
        active.complete();
        await gate.future;
      }
      if (request.uri.path == '/expire') {
        await gate.future;
      } else {
        ports.add(request.connectionInfo!.remotePort);
      }
      request.response.write('ok');
      await request.response.close();
    });
    final client = HttpPackageClient();
    addTearDown(client.close);
    RestRequest request(String path, Duration timeout) => RestRequest(
        method: 'GET',
        path: 'http://127.0.0.1:${origin.port}/$path',
        timeout: timeout);
    final slow = send(client, request('slow', guard));
    await active.future.timeout(guard);
    try {
      await expectLater(send(client, request('expire', limit)), timedOut);
    } finally {
      gate.complete();
    }
    expect((await slow).body, 'ok');
    expect((await send(client, request('next', guard))).body, 'ok');
    expect(ports, hasLength(2));
    expect(ports.last, ports.first);
  });

  test('configured default and explicit per-call timeout are independent',
      () async {
    final client = RestConfig(defaultTimeout: Duration.zero).httpClient;
    addTearDown(client.close);
    final origin = await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0);
    addTearDown(() => origin.close(force: true));
    var hits = 0;
    origin.listen((request) async {
      hits++;
      request.response.write('ok');
      await request.response.close();
    });
    final request = RestRequest(
        method: 'GET', path: 'http://127.0.0.1:${origin.port}/routes');
    await expectLater(
        client.execute(request, decoder: (value) => value), timedOut);
    final result = await client.execute(request.copyWith(timeout: guard),
        decoder: (value) => value);
    expect(result.body, 'ok');
    expect(hits, 1);
  });

  test('a cancelled upload never opens its source or the transport', () async {
    final transport =
        ControlledDownloadHttpClient(stream: const Stream.empty());
    final client = HttpPackageClient(client: transport);
    addTearDown(client.close);
    var listened = false;
    final source = StreamController<List<int>>(onListen: () {
      listened = true;
    });
    final token = CancelToken()..cancel('signed out');
    final request = sample.copyWith(
        method: 'POST',
        body: RestStreamingBody(chunks: source.stream),
        cancelToken: token);
    await expectLater(
        send(client, request), throwsA(isA<RequestCancelledException>()));
    expect(transport.requests, isEmpty);
    expect(listened, isFalse);
    source.close().ignore();
  });

  test('closing a borrowed transport wrapper cancels its own request only',
      () async {
    final body = StreamController<List<int>>();
    final start = Completer<void>();
    body.onListen = start.complete;
    final borrowed = ControlledDownloadHttpClient(stream: body.stream);
    final client = HttpPackageClient(client: borrowed);
    final pending = expectLater(send(client, sample.copyWith(timeout: guard)),
        throwsA(isA<RequestCancelledException>()));
    await start.future.timeout(guard);
    await client.close();
    await client.close();
    await pending;
    expect(body.hasListener, isFalse);
    await body.close();
    await expectLater(
        send(client, sample), throwsA(isA<RequestCancelledException>()));
    expect(borrowed.requests, hasLength(1));
  });

  test('shared cancel token remains usable across multiple calls', () async {
    final token = CancelToken();
    final transport = SseOwnershipTransport();
    final client = HttpPackageClient(client: transport);
    addTearDown(client.close);
    final request = sample.copyWith(cancelToken: token);
    expect((await send(client, request)).statusCode, 200);
    expect((await send(client, request)).statusCode, 200);
    token.cancel();
    await expectLater(
        send(client, request), throwsA(isA<RequestCancelledException>()));
    expect(transport.closed, isFalse);
  });
}
