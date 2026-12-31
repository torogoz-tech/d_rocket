import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  group('resource source adapters', () {
    test('projects a REST query cache into resource state', () async {
      final RestQueryCache cache = RestQueryCache();
      final RestQueryResourceController<int> controller =
          RestQueryResourceController<int>(
        cache: cache,
        key: 'account:1',
        tags: const <String>['account:1'],
        loader: () async => 42,
      );

      await controller.start();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.value, 42);
      expect(controller.state.status, ResourceStatus.connected);
      await controller.dispose();
    });

    test('projects an ORM watch stream and can restart it', () async {
      final StreamController<int> source = StreamController<int>.broadcast();
      final OrmResourceController<int> controller = OrmResourceController<int>(
        query: () => source.stream,
      );

      await controller.start();
      source.add(7);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value, 7);

      await controller.stop();
      await controller.start();
      source.add(8);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value, 8);

      await controller.dispose();
      await source.close();
    });

    test('projects realtime events without owning the transport', () async {
      final StreamController<String> source = StreamController<String>();
      final RealtimeResourceController<String> controller =
          RealtimeResourceController<String>(events: () => source.stream);

      await controller.start();
      source.add('event');
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value, 'event');

      await controller.dispose();
      await source.close();
    });
  });
}
