/// A typed message delivered through a [RealtimeChannel].
class RealtimeChannelMessage<T> {
  const RealtimeChannelMessage({
    required this.id,
    required this.payload,
    required this.receivedAt,
    this.metadata = const <String, Object?>{},
    Future<void> Function()? acknowledger,
  }) : _acknowledger = acknowledger;

  final String id;
  final T payload;
  final DateTime receivedAt;
  final Map<String, Object?> metadata;
  final Future<void> Function()? _acknowledger;

  /// Acknowledges the message after the consumer has durably processed it.
  ///
  /// Calling this method more than once is safe and does not emit another
  /// acknowledgement.
  Future<void> ack() async => await _acknowledger?.call();
}
