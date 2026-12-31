/// Indicates that a sync operation was deliberately cancelled by its caller.
class SyncCancelledException implements Exception {
  /// Creates a sync cancellation exception.
  const SyncCancelledException(this.reason);

  /// The reason supplied to the cancellation token.
  final String reason;

  @override
  String toString() => 'SyncCancelledException: $reason';
}
