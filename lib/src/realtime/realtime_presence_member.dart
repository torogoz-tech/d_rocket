/// A member currently observed in a realtime presence room.
class RealtimePresenceMember {
  const RealtimePresenceMember({
    required this.id,
    this.metadata = const <String, Object?>{},
    this.lastSeen,
  });

  final String id;
  final Map<String, Object?> metadata;
  final DateTime? lastSeen;
}
