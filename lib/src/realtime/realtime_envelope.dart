/// Transport-neutral envelope for a realtime payload.
class RealtimeEnvelope<T> {
  const RealtimeEnvelope({
    required this.transport,
    required this.payload,
    required this.receivedAt,
    this.eventId,
    this.metadata = const <String, Object?>{},
  });

  final String transport;
  final T payload;
  final DateTime receivedAt;
  final String? eventId;
  final Map<String, Object?> metadata;
}
