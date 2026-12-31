import 'dart:async';

import 'package:d_rocket/d_rocket.dart';

/// A deterministic in-process SSE transport used by the platform benchmark.
class BenchmarkSseConnection implements SseConnection {
  final StreamController<SseEvent> controller =
      StreamController<SseEvent>.broadcast();

  @override
  Future<void> get ready => Future<void>.value();

  @override
  int? get statusCode => 200;

  @override
  bool get isReadyForEvents => true;

  @override
  Stream<void> get activity => const Stream<void>.empty();

  @override
  Stream<SseEvent> connect(
    Uri url, {
    Map<String, String>? headers,
    String? lastEventId,
  }) {
    return controller.stream;
  }

  @override
  Future<void> close() async {
    await controller.close();
  }
}
