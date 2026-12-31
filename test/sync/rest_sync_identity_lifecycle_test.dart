import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/cancel_aware_http_client.dart';

void main() {
  test('identity logout cancels an active REST sync operation', () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'active',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final Completer<void> requestStarted = Completer<void>();
    final CancelAwareHttpClient client = CancelAwareHttpClient(
      onExecute: (RestRequest request, CancelToken? token) async {
        requestStarted.complete();
        await token!.whenCancelled;
        throw RequestCancelledException(token.reason!);
      },
    );
    final RestSyncProvider provider = RestSyncProvider(
      baseUrl: 'https://example.test',
      client: client,
      identity: identity,
    );

    final Future<SyncEnvelope> pending = provider.syncAsync(
      const SyncEnvelope(clientId: 'client', since: 0, changes: <SyncChange>[]),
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

    await provider.close();
    await identity.dispose();
  });

  test('identity logout cancels REST sync while headers are loading', () async {
    final Completer<IdentitySession?> sessionLoad =
        Completer<IdentitySession?>();
    final IdentitySessionManager identity = IdentitySessionManager(
      loadSession: () => sessionLoad.future,
    );
    final CancelAwareHttpClient client = CancelAwareHttpClient(
      onExecute: (RestRequest request, CancelToken? token) async =>
          throw StateError('the request must not start after logout'),
    );
    final RestSyncProvider provider = RestSyncProvider(
      baseUrl: 'https://example.test',
      client: client,
      identity: identity,
    );

    final Future<SyncEnvelope> pending = provider.syncAsync(
      const SyncEnvelope(clientId: 'client', since: 0, changes: <SyncChange>[]),
    );
    await identity.logout();
    sessionLoad.complete(
      IdentitySession(
        accessToken: 'stale',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );

    await expectLater(pending, throwsA(isA<RequestCancelledException>()));
    await provider.close();
    await identity.dispose();
  });
}
