import 'dart:async';

import 'identity_session.dart';
import 'identity_logout_registration.dart';
import 'identity_status.dart';

/// Supplies, refreshes and clears credentials for all data transports.
///
/// Refreshes are single-flight: concurrent callers share the same refresh
/// operation. The manager deliberately returns headers rather than exposing a
/// transport-specific client, so SSE, WebSocket, REST and sync can use it.
class IdentitySessionManager {
  IdentitySessionManager({
    IdentitySession? session,
    this.loadSession,
    this.refreshSession,
    this.extraHeaders,
    this.onLogout,
  }) : _session = session {
    _status = session == null
        ? IdentityStatus.anonymous
        : IdentityStatus.authenticated;
  }

  final Future<IdentitySession?> Function()? loadSession;
  final Future<IdentitySession> Function(IdentitySession current)?
      refreshSession;
  final Map<String, String> Function(IdentitySession session)? extraHeaders;

  /// Called after credentials are cleared so owners can stop their transports.
  final FutureOr<void> Function()? onLogout;
  final StreamController<IdentityStatus> _statuses =
      StreamController<IdentityStatus>.broadcast(sync: true);
  Future<IdentitySession>? _refreshing;
  Future<void>? _logoutInFlight;
  int _lifecycleGeneration = 0;
  int _nextLogoutHandlerId = 0;
  final Map<int, FutureOr<void> Function()> _logoutHandlers =
      <int, FutureOr<void> Function()>{};
  IdentitySession? _session;
  IdentityStatus _status = IdentityStatus.anonymous;
  bool _disposed = false;

  IdentitySession? get session => _session;
  IdentityStatus get status => _status;
  Stream<IdentityStatus> get statuses => _statuses.stream;

  /// Registers an application-owned participant in logout cleanup.
  ///
  /// The callback is awaited after the credentials are cleared. It can stop
  /// an application-owned queue, cancel a transport, clear a cache or release
  /// another sensitive in-memory resource. Every registered callback is run
  /// even when a different callback fails.
  IdentityLogoutRegistration registerLogoutHandler(
    FutureOr<void> Function() handler,
  ) {
    _ensureActive();
    final int id = ++_nextLogoutHandlerId;
    _logoutHandlers[id] = handler;
    return IdentityLogoutRegistration.create(() {
      _logoutHandlers.remove(id);
    });
  }

  /// Returns current auth headers, loading the session once when necessary.
  Future<Map<String, String>> headers() async {
    _ensureActive();
    IdentitySession? current = _session;
    if (current == null && loadSession != null) {
      current = await loadSession!();
      _session = current;
      if (current != null) _setStatus(IdentityStatus.authenticated);
    }
    if (current == null) return <String, String>{};
    if (current.isExpired()) current = await refresh();
    return <String, String>{
      'Authorization': current.authorizationHeader,
      if (extraHeaders != null) ...extraHeaders!(current),
    };
  }

  /// Refreshes credentials once and exposes the failure to every waiter.
  Future<IdentitySession> refresh() {
    _ensureActive();
    final Future<IdentitySession>? active = _refreshing;
    if (active != null) return active;
    final IdentitySession? current = _session;
    if (current == null || refreshSession == null) {
      _setStatus(IdentityStatus.expired);
      return Future<IdentitySession>.error(
        StateError('No refreshable identity session is available.'),
      );
    }
    _setStatus(IdentityStatus.refreshing);
    final int generation = _lifecycleGeneration;
    final Future<IdentitySession> next = Future<IdentitySession>.sync(
      () => refreshSession!(current),
    ).then<IdentitySession>((IdentitySession value) {
      if (_disposed || generation != _lifecycleGeneration) {
        throw StateError('Identity refresh was invalidated by logout.');
      }
      return value;
    });
    _refreshing = next;
    next.then<void>(
      (IdentitySession value) {
        if (_disposed || generation != _lifecycleGeneration) {
          _clearRefresh(next);
          return;
        }
        _session = value;
        _setStatus(IdentityStatus.authenticated);
        _clearRefresh(next);
      },
      onError: (Object error, StackTrace stack) {
        if (!_disposed && generation == _lifecycleGeneration) {
          _setStatus(IdentityStatus.failed);
        }
        _clearRefresh(next);
      },
    );
    return next;
  }

  /// Handles an authentication challenge. Returns false when the session must
  /// be considered unusable and the caller should stop retrying.
  Future<bool> handleUnauthorized() async {
    if (_disposed || refreshSession == null || _session == null) {
      _setStatus(IdentityStatus.expired);
      return false;
    }
    try {
      await refresh();
      return true;
    } on Object {
      await logout();
      return false;
    }
  }

  /// Clears credentials and emits a terminal authenticated-session transition.
  Future<void> logout() {
    if (_disposed) return Future<void>.value();
    final Future<void>? active = _logoutInFlight;
    if (active != null) return active;
    final Future<void> operation = _performLogout();
    _logoutInFlight = operation;
    operation.then<void>(
      (_) {
        if (identical(_logoutInFlight, operation)) _logoutInFlight = null;
      },
      onError: (Object _, StackTrace __) {
        if (identical(_logoutInFlight, operation)) _logoutInFlight = null;
      },
    );
    return operation;
  }

  Future<void> _performLogout() async {
    ++_lifecycleGeneration;
    _refreshing = null;
    _session = null;
    _setStatus(IdentityStatus.loggedOut);
    Object? firstError;
    StackTrace? firstStackTrace;
    final List<FutureOr<void> Function()> handlers =
        <FutureOr<void> Function()>[
      ..._logoutHandlers.values,
      if (onLogout != null) onLogout!,
    ];
    for (final FutureOr<void> Function() handler in handlers) {
      try {
        await handler();
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    ++_lifecycleGeneration;
    _session = null;
    _logoutHandlers.clear();
    _setStatus(IdentityStatus.disposed);
    await _statuses.close();
  }

  void _clearRefresh(Future<IdentitySession> completed) {
    if (identical(_refreshing, completed)) _refreshing = null;
  }

  void _setStatus(IdentityStatus value) {
    _status = value;
    if (!_statuses.isClosed) _statuses.add(value);
  }

  void _ensureActive() {
    if (_disposed) throw StateError('IdentitySessionManager is disposed.');
  }
}
