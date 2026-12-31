import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

class _FakeSyncProvider implements SyncProvider {
  int calls = 0;
  CancelToken? lastCancelToken;

  @override
  Future<SyncEnvelope> syncAsync(
    SyncEnvelope envelope, {
    CancelToken? cancelToken,
  }) async {
    calls++;
    lastCancelToken = cancelToken;
    return envelope;
  }

  @override
  Future<int> currentWatermarkAsync({CancelToken? cancelToken}) async => 1;
}

void main() {
  test('resource adapters preserve explicit nullable initial state', () async {
    final RestResourceController<String?> controller =
        RestResourceController<String?>(
      loader: (_) async => 'loaded',
      initialValue: null,
      hasInitialValue: true,
    );

    expect(controller.state.status, ResourceStatus.data);
    expect(controller.state.hasValue, isTrue);
    await controller.dispose();
  });

  test('sync controller uses the shared state contract', () async {
    final _FakeSyncProvider provider = _FakeSyncProvider();
    final SyncEnvelope envelope = const SyncEnvelope(
      clientId: 'client',
      since: 0,
      changes: <SyncChange>[],
    );
    final SyncResourceController controller = SyncResourceController(
      provider: provider,
      envelope: () => envelope,
    );

    final ResourceState<SyncEnvelope> state = await controller.load();

    expect(state.status, ResourceStatus.data);
    expect(state.value, envelope);
    expect(provider.calls, 1);
    expect(provider.lastCancelToken, isNotNull);
    await controller.dispose();
  });

  test('sync controller propagates cancellation to the provider', () async {
    final Completer<void> started = Completer<void>();
    final _CancelableSyncProvider provider = _CancelableSyncProvider(started);
    final SyncResourceController controller = SyncResourceController(
      provider: provider,
      envelope: () => const SyncEnvelope(
        clientId: 'client',
        since: 0,
        changes: <SyncChange>[],
      ),
    );

    final Future<ResourceState<SyncEnvelope>> pending = controller.load();
    await started.future;
    await controller.cancel();

    expect(provider.cancelToken!.isCancelled, isTrue);
    expect((await pending).status, ResourceStatus.cancelled);
    await controller.dispose();
  });

  test('form submission uses one resource lifecycle', () async {
    final FormFieldState<String> field = FormFieldState<String>(
      initialValue: 'value',
    );
    final FormState<String> form = FormState<String>(
      fields: <String, FormFieldState<Object?>>{'value': field},
      builder: () => field.value!,
    );
    bool submitted = false;
    final FormResourceController<String> controller =
        FormResourceController<String>(
      form: form,
      submit: (String value) async {
        submitted = value == 'value';
      },
    );

    final ResourceState<String> state = await controller.load();

    expect(state.status, ResourceStatus.data);
    expect(submitted, isTrue);
    await controller.dispose();
  });

  test('stream adapter can consume a database or realtime watch source',
      () async {
    final StreamController<int> source = StreamController<int>.broadcast();
    final ResourceStreamController<int> controller =
        ResourceStreamController<int>(source: (_) => source.stream);

    await controller.start();
    source.add(10);
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, 10);
    expect(controller.state.status, ResourceStatus.connected);
    await controller.dispose();
    await source.close();
  });
}

class _CancelableSyncProvider implements SyncProvider {
  _CancelableSyncProvider(this.started);

  final Completer<void> started;
  CancelToken? cancelToken;

  @override
  Future<SyncEnvelope> syncAsync(
    SyncEnvelope envelope, {
    CancelToken? cancelToken,
  }) async {
    this.cancelToken = cancelToken;
    started.complete();
    await cancelToken!.whenCancelled;
    throw RequestCancelledException(cancelToken.reason ?? 'cancelled');
  }

  @override
  Future<int> currentWatermarkAsync({CancelToken? cancelToken}) async => 0;
}
