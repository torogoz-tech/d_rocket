import 'dart:async';

import 'resource_cancellation.dart';
import 'resource_state.dart';
import 'resource_status.dart';
import 'resource_state_controller.dart';
import '../diagnostics/diagnostic_category.dart';
import '../diagnostics/diagnostic_event.dart';
import '../diagnostics/drocket_diagnostics.dart';
import '../rest/error.dart';
import '../rest/rest_problem_details.dart';

/// Owns the lifecycle and ordering guarantees for one data resource.
class ResourceController<T> extends ResourceStateController<T> {
  ResourceController({
    required Future<T> Function(ResourceCancellation cancellation) loader,
    T? initialValue,
    bool hasInitialValue = false,
    this.singleFlight = true,
    DateTime Function()? clock,
    DrocketDiagnostics? diagnostics,
  })  : _loader = loader,
        _clock = clock ?? DateTime.now,
        _diagnostics = diagnostics ?? DrocketDiagnostics.instance,
        _state = ResourceState<T>(
          status: hasInitialValue || initialValue != null
              ? ResourceStatus.data
              : ResourceStatus.idle,
          value: initialValue,
          hasValue: hasInitialValue || initialValue != null,
          isStale: false,
        );

  final Future<T> Function(ResourceCancellation cancellation) _loader;
  final DateTime Function() _clock;
  final DrocketDiagnostics _diagnostics;
  final StreamController<ResourceState<T>> _states =
      StreamController<ResourceState<T>>.broadcast(sync: true);
  final bool singleFlight;
  ResourceState<T> _state;
  Future<ResourceState<T>>? _activeOperation;
  ResourceCancellation? _activeCancellation;
  int _generation = 0;
  bool _disposed = false;

  /// The latest state, without triggering a load.
  @override
  ResourceState<T> get state => _state;

  /// Emits each accepted state transition.
  @override
  Stream<ResourceState<T>> get states => _states.stream;

  /// Loads the resource, rejecting stale completions from older operations.
  Future<ResourceState<T>> load() => _run(ResourceStatus.loading);

  /// Refreshes the resource while preserving the last value when available.
  Future<ResourceState<T>> refresh() => _run(ResourceStatus.refreshing);

  /// Retries the current loader after an error.
  Future<ResourceState<T>> retry() => _run(ResourceStatus.loading);

  /// Cancels the active operation and keeps the controller reusable.
  Future<ResourceState<T>> cancel() async {
    _ensureActive();
    _generation++;
    _activeCancellation?.cancel();
    _activeCancellation = null;
    final ResourceState<T> next = ResourceState<T>(
      status: ResourceStatus.cancelled,
      value: _state.value,
      hasValue: _state.hasValue,
      operationId: _generation,
      completedAt: _clock(),
    );
    _activeOperation = null;
    _emit(next);
    return next;
  }

  /// Marks the current value stale and optionally starts a refresh.
  Future<ResourceState<T>> invalidate({bool reload = false}) async {
    _ensureActive();
    _emit(
      ResourceState<T>(
        status: ResourceStatus.stale,
        value: _state.value,
        previousValue: _state.previousValue,
        hasValue: _state.hasValue,
        hasPreviousValue: _state.hasPreviousValue,
        operationId: _state.operationId,
        completedAt: _state.completedAt,
        retryCount: _state.retryCount,
        isStale: true,
      ),
    );
    return reload ? refresh() : _state;
  }

  /// Applies an optimistic value and rolls it back if [operation] fails.
  Future<ResourceState<T>> setOptimistic(
    T value,
    Future<T> Function() operation,
  ) async {
    _ensureActive();
    final int generation = ++_generation;
    _activeCancellation?.cancel();
    _activeCancellation = null;
    final T? previous = _state.value;
    _emit(
      ResourceState<T>(
        status: ResourceStatus.submitting,
        value: value,
        previousValue: previous,
        hasValue: true,
        hasPreviousValue: _state.hasValue,
        operationId: generation,
        startedAt: _clock(),
      ),
    );
    try {
      final T committed = await operation();
      if (!_isCurrent(generation)) return _state;
      final ResourceState<T> next = ResourceState<T>(
        status: ResourceStatus.data,
        value: committed,
        previousValue: value,
        hasValue: true,
        hasPreviousValue: true,
        operationId: generation,
        completedAt: _clock(),
      );
      _emit(next);
      return next;
    } on Object catch (error, stackTrace) {
      if (!_isCurrent(generation)) return _state;
      final ResourceState<T> next = ResourceState<T>(
        status: ResourceStatus.error,
        value: previous,
        previousValue: value,
        hasValue: _state.hasValue,
        hasPreviousValue: true,
        error: error,
        stackTrace: stackTrace,
        operationId: generation,
        completedAt: _clock(),
      );
      _emit(next);
      return next;
    }
  }

  /// Stops future emissions and releases the state stream.
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _activeCancellation?.cancel();
    _activeCancellation = null;
    _activeOperation = null;
    _state = ResourceState<T>(
      status: ResourceStatus.disposed,
      value: _state.value,
      hasValue: _state.hasValue,
      completedAt: _clock(),
      isStale: _state.isStale,
    );
    if (!_states.isClosed) {
      _states.add(_state);
      await _states.close();
    }
  }

  Future<ResourceState<T>> _run(ResourceStatus runningStatus) {
    _ensureActive();
    if (singleFlight && _activeOperation != null) return _activeOperation!;
    final int generation = ++_generation;
    _activeCancellation?.cancel();
    final ResourceCancellation cancellation = ResourceCancellation();
    _activeCancellation = cancellation;
    final DateTime startedAt = _clock();
    final ResourceState<T> running = ResourceState<T>(
      status: runningStatus,
      value: _state.value,
      previousValue: _state.previousValue,
      hasValue: _state.hasValue,
      hasPreviousValue: _state.hasPreviousValue,
      operationId: generation,
      startedAt: startedAt,
      retryCount:
          _state.retryCount + (runningStatus == ResourceStatus.loading ? 1 : 0),
      isStale: runningStatus == ResourceStatus.refreshing || _state.isStale,
    );
    _emit(running);
    final Future<ResourceState<T>> operation = _complete(
      generation,
      startedAt,
      runningStatus,
      cancellation,
    );
    _activeOperation = operation;
    operation.whenComplete(() {
      if (identical(_activeOperation, operation)) _activeOperation = null;
    });
    return operation;
  }

  Future<ResourceState<T>> _complete(
    int generation,
    DateTime startedAt,
    ResourceStatus runningStatus,
    ResourceCancellation cancellation,
  ) async {
    try {
      final T value = await _loader(cancellation);
      if (!_isCurrent(generation)) return _state;
      final ResourceState<T> next = ResourceState<T>(
        status: ResourceStatus.data,
        value: value,
        previousValue: _state.hasValue ? _state.value : null,
        hasValue: true,
        hasPreviousValue: _state.hasValue,
        operationId: generation,
        startedAt: startedAt,
        completedAt: _clock(),
      );
      _emit(next);
      return next;
    } on Object catch (error, stackTrace) {
      if (!_isCurrent(generation)) return _state;
      final ResourceState<T> next = ResourceState<T>(
        status: ResourceStatus.error,
        value: _state.value,
        previousValue: _state.hasValue ? _state.value : null,
        hasValue: _state.hasValue,
        hasPreviousValue: _state.hasValue,
        error: error,
        stackTrace: stackTrace,
        operationId: generation,
        startedAt: startedAt,
        completedAt: _clock(),
        retryCount: _state.retryCount,
        isStale: runningStatus == ResourceStatus.refreshing || _state.isStale,
        problem: _problemFor(error),
        fieldErrors: _fieldErrorsFor(error),
      );
      _emit(next);
      return next;
    }
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  RestProblemDetails? _problemFor(Object error) {
    return error is RestHttpException ? error.problem : null;
  }

  Map<String, List<String>> _fieldErrorsFor(Object error) {
    final RestProblemDetails? problem = _problemFor(error);
    return problem?.validationErrors ?? const <String, List<String>>{};
  }

  void _emit(ResourceState<T> next) {
    if (_disposed) return;
    _state = next;
    _recordTransition(next);
    if (!_states.isClosed) _states.add(next);
  }

  void _recordTransition(ResourceState<T> state) {
    _diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.state,
        operation: 'resource.${state.status.name}',
        startedAt: state.startedAt ?? _clock(),
        finishedAt: state.completedAt,
        success: state.status == ResourceStatus.data,
        error: state.error?.toString(),
        metadata: <String, Object?>{
          if (state.operationId != null) 'operationId': state.operationId,
          'hasValue': state.hasValue,
          'stale': state.isStale,
          'retryCount': state.retryCount,
        },
      ),
    );
  }

  void _ensureActive() {
    if (_disposed) throw StateError('ResourceController has been disposed');
  }
}
