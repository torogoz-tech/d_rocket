import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('finite and stream controllers share the state owner contract',
      () async {
    final ResourceController<String> finite = ResourceController<String>(
      loader: (_) async => 'value',
    );
    final StreamController<String> source =
        StreamController<String>.broadcast();
    final ResourceStateController<String> streaming =
        ResourceStreamController<String>(source: (_) => source.stream);

    expect(finite.state.status, ResourceStatus.idle);
    expect(streaming.state.status, ResourceStatus.idle);

    await finite.load();
    await (streaming as ResourceStreamController<String>).start();
    source.add('event');
    await Future<void>.delayed(Duration.zero);

    expect(finite.state.value, 'value');
    expect(streaming.state.value, 'event');

    await finite.dispose();
    await streaming.dispose();
    await source.close();
  });
}
