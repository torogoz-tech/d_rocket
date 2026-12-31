import 'dart:async';

import 'realtime_presence_member.dart';
import 'realtime_presence_snapshot.dart';

/// Tracks presence for one realtime room without coupling to a protocol.
class RealtimePresenceTracker {
  RealtimePresenceTracker({
    required this.room,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _snapshots = StreamController<RealtimePresenceSnapshot>.broadcast();

  final String room;
  final DateTime Function() _clock;
  final StreamController<RealtimePresenceSnapshot> _snapshots;
  final Map<String, RealtimePresenceMember> _members =
      <String, RealtimePresenceMember>{};
  bool _closed = false;

  Stream<RealtimePresenceSnapshot> get snapshots => _snapshots.stream;
  RealtimePresenceSnapshot get snapshot => _createSnapshot();

  /// Adds or updates a member and emits the resulting snapshot.
  RealtimePresenceSnapshot upsert(
    String id, {
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    _ensureOpen();
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
    _members[id] = RealtimePresenceMember(
      id: id,
      metadata: Map<String, Object?>.unmodifiable(metadata),
      lastSeen: _clock(),
    );
    return _emit();
  }

  /// Removes a member and emits the resulting snapshot when it was present.
  RealtimePresenceSnapshot leave(String id) {
    _ensureOpen();
    _members.remove(id);
    return _emit();
  }

  /// Closes the tracker and releases its snapshot stream.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _members.clear();
    await _snapshots.close();
  }

  RealtimePresenceSnapshot _emit() {
    final RealtimePresenceSnapshot next = _createSnapshot();
    _snapshots.add(next);
    return next;
  }

  RealtimePresenceSnapshot _createSnapshot() {
    return RealtimePresenceSnapshot(
      room: room,
      members: List<RealtimePresenceMember>.unmodifiable(_members.values),
      changedAt: _clock(),
    );
  }

  void _ensureOpen() {
    if (_closed) throw StateError('Realtime presence tracker is closed.');
  }
}
