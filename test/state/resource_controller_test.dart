import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  group('ResourceController', () {
    test('loads and emits a typed lifecycle', () async {
      final List<ResourceStatus> statuses = <ResourceStatus>[];
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) async => 'ready',
      );
      final StreamSubscription<ResourceState<String>> subscription =
          controller.states.listen((ResourceState<String> state) {
        statuses.add(state.status);
      });

      final ResourceState<String> result = await controller.load();

      expect(result.status, ResourceStatus.data);
      expect(result.value, 'ready');
      expect(result.previousValue, isNull);
      expect(result.hasPreviousValue, isFalse);
      expect(statuses, <ResourceStatus>[
        ResourceStatus.loading,
        ResourceStatus.data,
      ]);
      await subscription.cancel();
      await controller.dispose();
    });

    test('single flight shares an in-flight load', () async {
      final Completer<String> completer = Completer<String>();
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) => completer.future,
      );

      final Future<ResourceState<String>> first = controller.load();
      final Future<ResourceState<String>> second = controller.load();
      expect(identical(first, second), isTrue);

      completer.complete('one');
      expect((await first).value, 'one');
      await controller.dispose();
    });

    test('a stale completion cannot overwrite a newer operation', () async {
      final List<Completer<String>> requests = <Completer<String>>[
        Completer<String>(),
        Completer<String>(),
      ];
      int index = 0;
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) => requests[index++].future,
        singleFlight: false,
      );

      final Future<ResourceState<String>> old = controller.load();
      final Future<ResourceState<String>> current = controller.refresh();
      requests[1].complete('new');
      await current;
      requests[0].complete('old');
      await old;

      expect(controller.state.value, 'new');
      expect(controller.state.status, ResourceStatus.data);
      await controller.dispose();
    });

    test('dispose prevents late completion and rejects new work', () async {
      final Completer<String> completer = Completer<String>();
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) => completer.future,
      );
      final Future<ResourceState<String>> pending = controller.load();

      await controller.dispose();
      completer.complete('late');

      final ResourceState<String> result = await pending;
      expect(result.status, ResourceStatus.disposed);
      expect(controller.state.status, ResourceStatus.disposed);
      expect(() => controller.load(), throwsStateError);
    });

    test('optimistic failure retains the previous value as an error state',
        () async {
      final ResourceController<int> controller = ResourceController<int>(
        loader: (_) async => 1,
        initialValue: 1,
      );

      final ResourceState<int> result = await controller.setOptimistic(
        2,
        () async => throw StateError('rejected'),
      );

      expect(result.status, ResourceStatus.error);
      expect(result.value, 1);
      expect(result.error, isA<StateError>());
      expect(result.previousValue, 2);
      expect(result.hasPreviousValue, isTrue);
      await controller.dispose();
    });

    test('successful refresh exposes the replaced value explicitly', () async {
      int value = 1;
      final ResourceController<int> controller = ResourceController<int>(
        initialValue: value,
        loader: (_) async => ++value,
      );

      final ResourceState<int> result = await controller.refresh();

      expect(result.value, 2);
      expect(result.previousValue, 1);
      expect(result.hasPreviousValue, isTrue);
      await controller.dispose();
    });

    test('nullable data distinguishes null from an absent value', () async {
      final ResourceController<String?> controller =
          ResourceController<String?>(
        loader: (_) async => null,
      );

      final ResourceState<String?> result = await controller.load();

      expect(result.value, isNull);
      expect(result.hasValue, isTrue);
      expect(result.hasPreviousValue, isFalse);
      await controller.dispose();
    });

    test('nullable initial data can explicitly be null', () async {
      final ResourceController<String?> controller =
          ResourceController<String?>(
        loader: (_) async => 'loaded',
        initialValue: null,
        hasInitialValue: true,
      );

      expect(controller.state.status, ResourceStatus.data);
      expect(controller.state.value, isNull);
      expect(controller.state.hasValue, isTrue);
      await controller.dispose();
    });

    test('invalidate emits stale even before the first value exists', () async {
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) async => 'loaded',
      );

      final ResourceState<String> result = await controller.invalidate();

      expect(result.status, ResourceStatus.stale);
      expect(result.hasValue, isFalse);
      expect(result.isStale, isTrue);
      await controller.dispose();
    });

    test('dispose signals cancellation to the active loader', () async {
      final Completer<void> started = Completer<void>();
      ResourceCancellation? cancellation;
      final ResourceController<String> controller = ResourceController<String>(
        loader: (ResourceCancellation token) async {
          cancellation = token;
          started.complete();
          await token.cancelled;
          token.throwIfCancelled();
          return 'never';
        },
      );
      final Future<ResourceState<String>> pending = controller.load();

      await started.future;
      await controller.dispose();

      expect(cancellation!.isCancelled, isTrue);
      expect((await pending).status, ResourceStatus.disposed);
    });

    test('cancel keeps the controller reusable', () async {
      final Completer<String> completer = Completer<String>();
      final ResourceController<String> controller = ResourceController<String>(
        loader: (_) => completer.future,
      );

      final Future<ResourceState<String>> pending = controller.load();
      final ResourceState<String> cancelled = await controller.cancel();

      expect(cancelled.status, ResourceStatus.cancelled);
      expect(controller.state.status, ResourceStatus.cancelled);
      completer.complete('late');
      expect((await pending).status, ResourceStatus.cancelled);
      await controller.dispose();
    });

    test('REST controller propagates cancellation to CancelToken', () async {
      final Completer<String> completer = Completer<String>();
      CancelToken? token;
      final RestResourceController<String> controller =
          RestResourceController<String>(
        loader: (CancelToken value) {
          token = value;
          return completer.future;
        },
      );

      controller.load();
      await Future<void>.delayed(Duration.zero);
      await controller.cancel();

      expect(token!.isCancelled, isTrue);
      await controller.dispose();
      completer.complete('late');
    });

    test('copyWith can clear nullable state fields explicitly', () {
      final ResourceState<String> state = ResourceState<String>(
        status: ResourceStatus.error,
        value: 'old',
        error: StateError('bad'),
      );

      final ResourceState<String> cleared = state.copyWith(
        value: null,
        error: null,
      );

      expect(cleared.value, isNull);
      expect(cleared.hasValue, isFalse);
      expect(cleared.error, isNull);
    });
  });
}
