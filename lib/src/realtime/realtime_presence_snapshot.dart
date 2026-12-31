import 'realtime_presence_member.dart';

/// Immutable presence state for a realtime room.
class RealtimePresenceSnapshot {
  const RealtimePresenceSnapshot({
    required this.room,
    required this.members,
    required this.changedAt,
  });

  final String room;
  final List<RealtimePresenceMember> members;
  final DateTime changedAt;
}
