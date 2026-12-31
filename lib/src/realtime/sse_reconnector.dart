import 'dart:async';

import '../identity/identity_session_manager.dart';
import '../identity/identity_status.dart';
import 'sse_connection.dart';
import 'sse_event.dart';
import 'sse_http_exception.dart';
import 'sse_reconnector_state.dart';
import 'realtime_envelope.dart';
import 'realtime_metrics.dart';

/// Auto-reconnecting SSE stream with authentication and cursor support.
class SseReconnector {
  SseReconnector({
    required this.factory,
    required this.url,
    this.headers,
    this.headersProvider,
    this.onUnauthorized,
    this.identity,
    Duration initialBackoff = const Duration(seconds: 1),
    int? maxAttempts = 5,
    this.maxBackoff = const Duration(seconds: 30),
    this.minimumServerRetry = Duration.zero,
    this.inactivityTimeout,
    this.manualAcknowledge = false,
    this.deduplicateEventIds = true,
    this.maxRememberedEventIds = 1024,
    this.bufferUntilListened = false,
    this.maxBufferedEvents = 256,
    this.onCursorChanged,
    this.metrics,
  })  : _initialBackoff = initialBackoff,
        _maxAttempts = maxAttempts,
        assert(maxAttempts == null || maxAttempts > 0),
        assert(maxRememberedEventIds > 0),
        assert(maxBufferedEvents > 0) {
    _events = StreamController<SseEvent>.broadcast(onListen: _onEventsListen);
    _identitySubscription = identity?.statuses.listen((IdentityStatus status) {
      if (status == IdentityStatus.loggedOut) unawaited(stop());
    });
  }

  final SseConnection Function() factory;
  final Uri url;
  final Map<String, String>? headers;
  final FutureOr<Map<String, String>> Function()? headersProvider;
  final FutureOr<bool> Function()? onUnauthorized;

  /// Optional coordinated identity session. Logout stops this stream.
  final IdentitySessionManager? identity;
  final Duration? inactivityTimeout;
  final bool manualAcknowledge;

  /// Suppresses repeated events with the same non-null SSE id.
  final bool deduplicateEventIds;

  /// Maximum number of event ids retained for duplicate detection.
  final int maxRememberedEventIds;
  final bool bufferUntilListened;
  final int maxBufferedEvents;
  final FutureOr<void> Function(String? lastEventId)? onCursorChanged;
  final RealtimeMetrics? metrics;
  final Duration _initialBackoff;
  final int? _maxAttempts;
  final Duration maxBackoff;
  final Duration minimumServerRetry;
  late final StreamController<SseEvent> _events;
  final StreamController<SseReconnectorState> _states =
      StreamController<SseReconnectorState>.broadcast();

  StreamSubscription<SseEvent>? _subscription;
  StreamSubscription<void>? _activitySubscription;
  Timer? _retryTimer;
  Timer? _inactivityTimer;
  SseConnection? _connection;
  String? _lastEventId;
  Duration? _serverRetry;
  int _attempt = 0;
  int _generation = 0;
  StreamSubscription<IdentityStatus>? _identitySubscription;
  bool _stopped = true;
  bool _disposed = false;
  bool _connected = false;
  SseReconnectorState _state = SseReconnectorState.stopped;
  int? _statusCode;
  final Set<String> _rememberedEventIds = <String>{};
  final List<SseEvent> _bufferedEvents = <SseEvent>[];
  bool _hasEventListener = false;

  Stream<SseEvent> get events => _events.stream;
  Stream<RealtimeEnvelope<SseEvent>> get envelopes => events.map(
        (SseEvent event) => RealtimeEnvelope<SseEvent>(
          transport: 'sse',
          payload: event,
          receivedAt: DateTime.now().toUtc(),
          eventId: event.id,
        ),
      );
  Stream<SseReconnectorState> get states => _states.stream;
  bool get isConnected => _connected;
  String? get lastEventId => _lastEventId;
  int? get statusCode => _statusCode;
  SseReconnectorState get state => _state;

  Future<void> start() async {
    if (_disposed || !_stopped) return;
    _stopped = false;
    _attempt = 0;
    _serverRetry = null;
    final int generation = ++_generation;
    await _connect(generation);
  }

  Future<void> stop() async {
    if (_disposed) return;
    _stopped = true;
    ++_generation;
    _retryTimer?.cancel();
    _retryTimer = null;
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    await _cancelConnection();
    _setState(SseReconnectorState.stopped);
  }

  /// Temporarily pauses delivery while preserving the resume cursor and
  /// duplicate-detection history. Call [resume] after the owner returns to the
  /// foreground.
  Future<void> pause() => stop();

  /// Resumes a paused connection with the preserved cursor.
  Future<void> resume() => start();

  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _identitySubscription?.cancel();
    _identitySubscription = null;
    await _events.close();
    await _states.close();
  }

  void clearLastEventId() => _setCursor(null);

  /// Clears the bounded duplicate-detection history.
  void clearRememberedEventIds() => _rememberedEventIds.clear();

  /// Commits an event id after its payload has been processed successfully.
  void acknowledge(SseEvent event) {
    if (event.id != null) {
      _setCursor(event.id);
      metrics?.recordAcknowledgement();
    }
  }

  void acknowledgeEventId(String id) {
    _setCursor(id);
    metrics?.recordAcknowledgement();
  }

  Future<void> _connect(int generation) async {
    if (!_isCurrent(generation)) return;
    _setState(SseReconnectorState.connecting);
    metrics?.recordAttempt();
    final SseConnection connection = factory();
    _connection = connection;
    try {
      final Map<String, String> resolvedHeaders = <String, String>{
        ...?headers,
        ...?await headersProvider?.call(),
        ...?await identity?.headers(),
      };
      if (!_isCurrent(generation)) {
        await connection.close();
        return;
      }
      final Stream<SseEvent> stream = connection.connect(
        url,
        headers: resolvedHeaders.isEmpty ? null : resolvedHeaders,
        lastEventId: _lastEventId,
      );
      await connection.ready;
      if (!_isCurrent(generation)) {
        await connection.close();
        return;
      }
      _statusCode = connection.statusCode;
      if (_statusCode != null && _statusCode != 200) {
        await _handleHttpFailure(connection, generation);
        return;
      }
      if (!connection.isReadyForEvents) {
        throw const FormatException('Expected text/event-stream');
      }
      _attempt = 0;
      _connected = true;
      metrics?.recordConnected();
      _setState(SseReconnectorState.connected);
      _armInactivityTimer(connection, generation);
      _activitySubscription = connection.activity.listen(
        (_) => _armInactivityTimer(connection, generation),
      );
      _subscription = stream.listen(
        (SseEvent event) => _onEvent(event, generation, connection),
        onError: (Object error, StackTrace stackTrace) {
          _onError(error, stackTrace, generation, connection);
        },
        onDone: () => _scheduleReconnect(connection, generation),
      );
    } catch (error, stackTrace) {
      metrics?.recordError();
      _events.addError(error, stackTrace);
      await _scheduleReconnect(connection, generation);
    }
  }

  Future<void> _handleHttpFailure(
    SseConnection connection,
    int generation,
  ) async {
    final int code = connection.statusCode!;
    final SseHttpException error = SseHttpException(code);
    _statusCode = code;
    if (code == 401 && onUnauthorized != null) {
      bool refreshed = false;
      try {
        refreshed = await onUnauthorized!.call();
      } catch (error, stackTrace) {
        _events.addError(error, stackTrace);
      }
      if (refreshed && _isCurrent(generation)) {
        await _scheduleReconnect(connection, generation);
        return;
      }
    }
    _events.addError(error, StackTrace.current);
    if (code == 403 || code == 401) {
      _stopped = true;
      ++_generation;
      _connected = false;
      _setState(SseReconnectorState.failed);
      await _cancelConnection();
      return;
    }
    await _scheduleReconnect(connection, generation);
  }

  void _onEvent(
    SseEvent event,
    int generation,
    SseConnection connection,
  ) {
    if (!_isCurrent(generation) || !identical(_connection, connection)) return;
    _armInactivityTimer(connection, generation);
    // In manual-acknowledge mode an event remains eligible for redelivery
    // until the consumer confirms it. Recording its id before acknowledgement
    // would drop the replayed event after a reconnect despite the preserved
    // Last-Event-ID cursor.
    if (deduplicateEventIds && !manualAcknowledge && event.id != null) {
      if (!_rememberedEventIds.add(event.id!)) return;
      while (_rememberedEventIds.length > maxRememberedEventIds) {
        _rememberedEventIds.remove(_rememberedEventIds.first);
      }
    }
    if (!manualAcknowledge && event.id != null) _setCursor(event.id);
    if (event.retry != null) _serverRetry = event.retry;
    if (bufferUntilListened && !_hasEventListener) {
      _bufferedEvents.add(event);
      if (_bufferedEvents.length > maxBufferedEvents) {
        _bufferedEvents.removeAt(0);
      }
    } else {
      _events.add(event);
    }
    metrics?.recordMessage();
  }

  void _onError(
    Object error,
    StackTrace stackTrace,
    int generation,
    SseConnection connection,
  ) {
    if (!_isCurrent(generation) || !identical(_connection, connection)) return;
    _connected = false;
    metrics?.recordError();
    _events.addError(error, stackTrace);
    unawaited(_scheduleReconnect(connection, generation));
  }

  Future<void> _scheduleReconnect(
    SseConnection connection,
    int generation,
  ) async {
    if (!_isCurrent(generation) || _retryTimer != null) return;
    _connected = false;
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    await _cancelConnection(closeOnly: connection);
    if (!_isCurrent(generation)) return;
    if (_maxAttempts != null && _attempt >= _maxAttempts) {
      _stopped = true;
      ++_generation;
      _setState(SseReconnectorState.failed);
      return;
    }
    _attempt++;
    metrics?.recordReconnect();
    final Duration requested = _serverRetry ?? _backoffFor(_attempt);
    final Duration delay =
        requested < minimumServerRetry ? minimumServerRetry : requested;
    _setState(SseReconnectorState.retrying);
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(_connect(generation));
    });
  }

  Duration _backoffFor(int attempt) {
    final int shift = (attempt - 1).clamp(0, 30);
    final Duration delay = _initialBackoff * (1 << shift);
    return delay > maxBackoff ? maxBackoff : delay;
  }

  void _armInactivityTimer(SseConnection connection, int generation) {
    final Duration? timeout = inactivityTimeout;
    if (timeout == null || timeout <= Duration.zero) return;
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(timeout, () {
      if (_isCurrent(generation) && identical(_connection, connection)) {
        unawaited(_scheduleReconnect(connection, generation));
      }
    });
  }

  Future<void> _cancelConnection({SseConnection? closeOnly}) async {
    final SseConnection? connection = closeOnly ?? _connection;
    await _subscription?.cancel();
    _subscription = null;
    await _activitySubscription?.cancel();
    _activitySubscription = null;
    if (identical(_connection, connection)) _connection = null;
    if (connection != null) await connection.close();
  }

  bool _isCurrent(int generation) =>
      !_disposed && !_stopped && generation == _generation;

  void _onEventsListen() {
    if (_hasEventListener) return;
    _hasEventListener = true;
    for (final SseEvent event in _bufferedEvents) {
      _events.add(event);
    }
    _bufferedEvents.clear();
  }

  void _setCursor(String? value) {
    if (_lastEventId == value) return;
    _lastEventId = value;
    final FutureOr<void> Function(String?)? callback = onCursorChanged;
    if (callback != null) unawaited(Future<void>.sync(() => callback(value)));
  }

  void _setState(SseReconnectorState value) {
    if (_state == value) return;
    _state = value;
    if (!_states.isClosed) _states.add(value);
  }
}
