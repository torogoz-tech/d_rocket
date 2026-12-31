import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/cancel_aware_http_client.dart';
import '../support/noop_http_client.dart';

void main() {
  test('injects current identity headers and refreshes once after 401',
      () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      refreshSession: (IdentitySession _) async => IdentitySession(
        accessToken: 'new',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final List<RestRequest> requests = <RestRequest>[];
    final NoopHttpClient inner = NoopHttpClient(
      onExecute: (RestRequest request) async {
        requests.add(request);
        return RestResponse<dynamic>(
          statusCode: requests.length == 1 ? 401 : 200,
          headers: const <String, String>{},
          rawBody: '{}',
          request: request,
        );
      },
    );
    final IdentityHttpClient client =
        IdentityHttpClient(inner: inner, identity: identity);

    final RestResponse<dynamic> response = await client.execute(
      const RestRequest(method: 'GET', path: '/account'),
      decoder: (Object? value) => value,
    );

    expect(response.statusCode, 200);
    expect(
        requests.map((RestRequest request) => request.headers['Authorization']),
        <String?>['Bearer old', 'Bearer new']);
    await identity.dispose();
  });

  test('logout cancels active requests owned by the identity client', () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'active',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final Completer<void> requestStarted = Completer<void>();
    final CancelAwareHttpClient inner = CancelAwareHttpClient(
      onExecute: (RestRequest request, CancelToken? token) async {
        requestStarted.complete();
        await token!.whenCancelled;
        throw RequestCancelledException(token.reason!);
      },
    );
    final IdentityHttpClient client =
        IdentityHttpClient(inner: inner, identity: identity);

    final Future<RestResponse<dynamic>> pending = client.execute(
      const RestRequest(method: 'GET', path: '/account'),
      decoder: (Object? value) => value,
    );
    final Future<void> cancellationExpectation = expectLater(
      pending,
      throwsA(isA<RequestCancelledException>().having(
        (RequestCancelledException error) => error.reason,
        'reason',
        'identity session logged out',
      )),
    );
    await requestStarted.future;
    await identity.logout();
    await cancellationExpectation;

    await client.close();
    await identity.dispose();
  });
}
