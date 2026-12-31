import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('shares one in-flight refresh between concurrent callers', () async {
    final OAuth2RefreshCoordinator<String> coordinator =
        OAuth2RefreshCoordinator<String>();
    final Completer<void> gate = Completer<void>();
    int calls = 0;

    Future<String> refresh() async {
      calls++;
      await gate.future;
      return 'token';
    }

    final Future<String> first = coordinator.refresh(refresh);
    final Future<String> second = coordinator.refresh(refresh);
    expect(identical(first, second), isTrue);
    gate.complete();
    expect(await Future.wait(<Future<String>>[first, second]), <String>[
      'token',
      'token',
    ]);
    expect(calls, 1);

    expect(await coordinator.refresh(() async => 'next'), 'next');
  });
}
