import 'dart:async';

import '../../identity/identity_session_manager.dart';
import '../../identity/identity_status.dart';
import '../cancel_token.dart';
import '../client/http_client.dart';
import '../decoder.dart';
import '../rest_request.dart';
import '../rest_response.dart';

/// Adds coordinated identity headers to REST requests.
///
/// The wrapper retries one request after a successful 401 refresh. It does
/// not retry non-authentication failures and never owns the session manager.
class IdentityHttpClient implements HttpClient {
  IdentityHttpClient({required this.inner, required this.identity}) {
    _identitySubscription = identity.statuses.listen((IdentityStatus status) {
      if (status == IdentityStatus.loggedOut) {
        _cancelActive('identity session logged out');
      }
    });
  }

  final HttpClient inner;
  final IdentitySessionManager identity;
  final Set<CancelToken> _activeTokens = <CancelToken>{};
  StreamSubscription<IdentityStatus>? _identitySubscription;
  bool _closed = false;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    if (_closed) {
      throw StateError('IdentityHttpClient is closed.');
    }

    final CancelToken requestToken = CancelToken();
    final CancelToken? callerToken = cancelToken ?? request.cancelToken;
    _activeTokens.add(requestToken);
    if (callerToken != null) {
      callerToken.whenCancelled.then<void>(requestToken.cancel);
      if (callerToken.isCancelled) {
        requestToken.cancel(callerToken.reason ?? 'cancelled');
      }
    }

    try {
      RestResponse<dynamic> response = await _executeWithHeaders(
        request,
        decoder: decoder,
        cancelToken: requestToken,
      );
      if (response.statusCode != 401) return response;
      if (!await identity.handleUnauthorized()) return response;
      response = await _executeWithHeaders(
        request,
        decoder: decoder,
        cancelToken: requestToken,
      );
      return response;
    } finally {
      _activeTokens.remove(requestToken);
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cancelActive('identity HTTP client closed');
    await _identitySubscription?.cancel();
    await inner.close();
  }

  void _cancelActive(String reason) {
    for (final CancelToken token in List<CancelToken>.of(_activeTokens)) {
      token.cancel(reason);
    }
  }

  Future<RestResponse<dynamic>> _executeWithHeaders(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    required CancelToken? cancelToken,
  }) async {
    final Map<String, String> headers = <String, String>{
      ...request.headers,
      ...await identity.headers(),
    };
    if (cancelToken?.isCancelled ?? false) {
      throw RequestCancelledException(cancelToken!.reason ?? 'cancelled');
    }
    return inner.execute(
      request.copyWith(headers: headers),
      decoder: decoder,
      cancelToken: cancelToken,
    );
  }
}
