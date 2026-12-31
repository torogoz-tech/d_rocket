import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  group('ResourceStreamController', () {
    test('emits connected values and stops without stale events', () async {
      final StreamController<int> source = StreamController<int>.broadcast();
      final ResourceStreamController<int> controller =
          ResourceStreamController<int>(source: (_) => source.stream);
      final List<ResourceStatus> statuses = <ResourceStatus>[];
      final StreamSubscription<ResourceState<int>> listener =
          controller.states.listen((ResourceState<int> state) {
        statuses.add(state.status);
      });

      await controller.start();
      source.add(7);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value, 7);
      expect(controller.state.status, ResourceStatus.connected);

      await controller.stop();
      source.add(8);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value, 7);
      expect(
          statuses,
          containsAllInOrder(<ResourceStatus>[
            ResourceStatus.connecting,
            ResourceStatus.connected,
            ResourceStatus.stopped,
          ]));

      await listener.cancel();
      await source.close();
      await controller.dispose();
    });

    test('start after stop creates a new subscription', () async {
      final StreamController<String> source =
          StreamController<String>.broadcast();
      final ResourceStreamController<String> controller =
          ResourceStreamController<String>(source: (_) => source.stream);

      await controller.start();
      await controller.stop();
      await controller.start();
      source.add('reconnected');
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.value, 'reconnected');
      expect(controller.state.status, ResourceStatus.connected);
      await source.close();
      await controller.dispose();
    });

    test('dispose cancels the source and closes the state stream', () async {
      final StreamController<int> source = StreamController<int>.broadcast();
      bool cancelled = false;
      final ResourceStreamController<int> controller =
          ResourceStreamController<int>(
        source: (ResourceCancellation token) {
          token.cancelled.whenComplete(() => cancelled = true);
          return source.stream;
        },
      );
      final Future<void> done = controller.states.drain<void>();

      await controller.start();
      await controller.dispose();

      expect(cancelled, isTrue);
      await done;
      expect(() => controller.start(), throwsStateError);
      await source.close();
    });
  });
}
