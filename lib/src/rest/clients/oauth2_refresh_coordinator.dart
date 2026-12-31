/// Coordinates concurrent OAuth2 refreshes into one operation.
class OAuth2RefreshCoordinator<T> {
  Future<T>? _active;

  /// Returns the active refresh or starts one when none is running.
  Future<T> refresh(Future<T> Function() operation) {
    final Future<T>? active = _active;
    if (active != null) return active;
    final Future<T> next = Future<T>.sync(operation);
    _active = next;
    next.then<void>(
      (_) {
        _clear(next);
      },
      onError: (Object _, StackTrace __) {
        _clear(next);
      },
    );
    return next;
  }

  void _clear(Future<T> completed) {
    if (identical(_active, completed)) {
      _active = null;
    }
  }
}
