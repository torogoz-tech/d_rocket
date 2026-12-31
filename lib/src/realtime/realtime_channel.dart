import 'dart:async';

import 'realtime_channel_message.dart';

/// A transport-neutral typed channel or room.
///
/// Transport adapters can map [publish] and [deliver] to a WebSocket, SSE,
/// broker or another realtime protocol. Authorization is evaluated for every
/// operation, so a caller can refresh or revoke access without recreating the
/// channel. Messages remain pending until the consumer acknowledges the
/// [RealtimeChannelMessage].
class RealtimeChannel<T> {
  RealtimeChannel({
    required this.name,
    this.capacity = 100,
    FutureOr<bool> Function(String operation)? authorize,
    DateTime Function()? clock,
  })  : assert(capacity > 0),
        _authorize = authorize,
        _clock = clock ?? DateTime.now,
        _messages = StreamController<RealtimeChannelMessage<T>>.broadcast();

  final String name;
  final int capacity;
  final FutureOr<bool> Function(String operation)? _authorize;
  final DateTime Function() _clock;
  final StreamController<RealtimeChannelMessage<T>> _messages;
  final Map<String, RealtimeChannelMessage<T>> _pending =
      <String, RealtimeChannelMessage<T>>{};
  bool _closed = false;

  Stream<RealtimeChannelMessage<T>> get messages => _messages.stream;
  int get pendingCount => _pending.length;
  bool get isClosed => _closed;

  /// Publishes a payload to the channel after authorization.
  Future<RealtimeChannelMessage<T>> publish(
    T payload, {
    required String id,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) async {
    return _deliver(
      payload,
      id: id,
      metadata: metadata,
      operation: 'publish',
    );
  }

  /// Delivers a payload received from a transport to local consumers.
  Future<RealtimeChannelMessage<T>> deliver(
    T payload, {
    required String id,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) async {
    return _deliver(
      payload,
      id: id,
      metadata: metadata,
      operation: 'deliver',
    );
  }

  /// Returns whether [id] is still awaiting consumer acknowledgement.
  bool isPending(String id) => _pending.containsKey(id);

  /// Closes the channel and rejects future operations.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pending.clear();
    await _messages.close();
  }

  Future<RealtimeChannelMessage<T>> _deliver(
    T payload, {
    required String id,
    required Map<String, Object?> metadata,
    required String operation,
  }) async {
    _ensureOpen();
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
    if (_pending.containsKey(id)) {
      throw ArgumentError.value(id, 'id', 'is already pending');
    }
    if (_pending.length >= capacity) {
      throw StateError('Realtime channel capacity has been reached.');
    }
    final bool authorized = await (_authorize?.call(operation) ?? true);
    if (!authorized) {
      throw StateError('Realtime channel operation is not authorized.');
    }
    late final RealtimeChannelMessage<T> message;
    bool acknowledged = false;
    Future<void> acknowledge() async {
      if (acknowledged) return;
      acknowledged = true;
      _pending.remove(id);
    }

    message = RealtimeChannelMessage<T>(
      id: id,
      payload: payload,
      receivedAt: _clock(),
      metadata: Map<String, Object?>.unmodifiable(metadata),
      acknowledger: acknowledge,
    );
    _pending[id] = message;
    _messages.add(message);
    return message;
  }

  void _ensureOpen() {
    if (_closed) throw StateError('Realtime channel is closed.');
  }
}
