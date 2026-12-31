import 'dart:async';

import 'resource_cancellation.dart';
import 'resource_state.dart';
import 'resource_status.dart';
import 'resource_state_controller.dart';
import '../diagnostics/diagnostic_category.dart';
import '../diagnostics/diagnostic_event.dart';
import '../diagnostics/drocket_diagnostics.dart';

/// Owns a long-lived stream subscription and exposes its lifecycle safely.
class ResourceStreamController<T> extends ResourceStateController<T> {
  ResourceStreamController({
    required Stream<T> Function(ResourceCancellation cancellation) source,
    T? initialValue,
    bool hasInitialValue = false,
    DrocketDiagnostics? diagnostics,
  })  : _source = source,
        _diagnostics = diagnostics ?? DrocketDiagnostics.instance,
        _state = ResourceState<T>(
          status: hasInitialValue || initialValue != null
              ? ResourceStatus.connected
              : ResourceStatus.idle,
          value: initialValue,
          hasValue: hasInitialValue || initialValue != null,
        );

  final Stream<T> Function(ResourceCancellation cancellation) _source;
  final StreamController<ResourceState<T>> _states =
      StreamController<ResourceState<T>>.broadcast(sync: true);
  final DrocketDiagnostics _diagnostics;
  ResourceState<T> _state;
  StreamSubscription<T>? _subscription;
  ResourceCancellation? _cancellation;
  int _generation = 0;
  bool _disposed = false;

  @override
  ResourceState<T> get state => _state;

  @override
  Stream<ResourceState<T>> get states => _states.stream;

  /// Starts the stream. Repeated calls are idempotent while connected.
  Future<void> start() async {
    _ensureActive();
    if (_subscription != null) return;
    final int generation = ++_generation;
    final ResourceCancellation cancellation = ResourceCancellation();
    _cancellation = cancellation;
    _emit(
      ResourceState<T>(
        status: ResourceStatus.connecting,
        value: _state.value,
        hasValue: _state.hasValue,
        operationId: generation,
      ),
    );
    try {
      final Stream<T> stream = _source(cancellation);
      _subscription = stream.listen(
        (T value) {
          if (!_isCurrent(generation)) return;
          _emit(
            ResourceState<T>(
              status: ResourceStatus.connected,
              value: value,
              previousValue: _state.hasValue ? _state.value : null,
              hasValue: true,
              hasPreviousValue: _state.hasValue,
              operationId: generation,
            ),
          );
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!_isCurrent(generation)) return;
          _emit(
            ResourceState<T>(
              status: ResourceStatus.failed,
              value: _state.value,
              hasValue: _state.hasValue,
              error: error,
              stackTrace: stackTrace,
              operationId: generation,
            ),
          );
        },
        onDone: () {
          if (!_isCurrent(generation)) return;
          _subscription = null;
          _emit(
            ResourceState<T>(
              status: ResourceStatus.stopped,
              value: _state.value,
              hasValue: _state.hasValue,
              operationId: generation,
            ),
          );
        },
        cancelOnError: false,
      );
    } on Object catch (error, stackTrace) {
      if (!_isCurrent(generation)) return;
      _emit(
        ResourceState<T>(
          status: ResourceStatus.failed,
          value: _state.value,
          hasValue: _state.hasValue,
          error: error,
          stackTrace: stackTrace,
          operationId: generation,
        ),
      );
    }
  }

  /// Cancels the active subscription and allows a later [start].
  Future<void> stop() async {
    if (_disposed) return;
    _generation++;
    _cancellation?.cancel();
    _cancellation = null;
    final StreamSubscription<T>? subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    _emit(
      ResourceState<T>(
        status: ResourceStatus.stopped,
        value: _state.value,
        hasValue: _state.hasValue,
        operationId: _generation,
      ),
    );
  }

  /// Releases the stream and prevents any future start or emission.
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    _state = ResourceState<T>(
      status: ResourceStatus.disposed,
      value: _state.value,
      hasValue: _state.hasValue,
      operationId: _generation,
    );
    if (!_states.isClosed) {
      _states.add(_state);
      await _states.close();
    }
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  void _emit(ResourceState<T> next) {
    if (_disposed) return;
    _state = next;
    _diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.state,
        operation: 'resource.${next.status.name}',
        startedAt: DateTime.now(),
        success: next.status == ResourceStatus.connected,
        error: next.error?.toString(),
        metadata: <String, Object?>{
          if (next.operationId != null) 'operationId': next.operationId,
          'hasValue': next.hasValue,
        },
      ),
    );
    if (!_states.isClosed) _states.add(next);
  }

  void _ensureActive() {
    if (_disposed) {
      throw StateError('ResourceStreamController has been disposed');
    }
  }
}
