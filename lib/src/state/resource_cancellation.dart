import 'dart:async';

/// Cooperative cancellation signal supplied to a resource loader.
class ResourceCancellation {
  final Completer<void> _completer = Completer<void>();
  bool _isCancelled = false;

  bool get isCancelled => _isCancelled;

  Future<void> get cancelled => _completer.future;

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    _completer.complete();
  }

  void throwIfCancelled() {
    if (_isCancelled) throw const ResourceCancelledException();
  }
}

/// Error raised by a loader that observes [ResourceCancellation].
class ResourceCancelledException implements Exception {
  const ResourceCancelledException();

  @override
  String toString() => 'Resource operation was cancelled';
}
