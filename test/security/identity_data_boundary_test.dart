import 'dart:async';
import 'dart:io';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('logout clears tenant-scoped in-memory state', () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final MultiTenantSyncStateStore<List<String>> store =
        MultiTenantSyncStateStore<List<String>>(
      (_) => <String>[],
      identity: identity,
    );

    try {
      store.storeFor(const TenantId('tenant-a')).add('sensitive-row');
      store.storeFor(const TenantId('tenant-b')).add('other-row');
      expect(store.tenantCount, 2);

      await identity.logout();

      expect(store.tenantCount, 0);
    } finally {
      await store.dispose();
      await identity.dispose();
    }
  });

  test('logout clears a late REST cache response', () async {
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final RestQueryCache cache = RestQueryCache(identity: identity);
    final Completer<String> response = Completer<String>();
    final Stream<String> stream = cache.watch<String>(
      key: 'GET /private',
      tags: const <String>['private'],
      loader: () => response.future,
    );
    final Future<List<String>> values = stream.toList();

    try {
      await Future<void>.delayed(Duration.zero);
      await identity.logout();
      response.complete('must-not-survive-logout');
      await Future<void>.delayed(Duration.zero);

      expect(cache.entryCount, 0);
      await expectLater(values, completes);
    } finally {
      await cache.dispose();
      await identity.dispose();
    }
  });

  test('logout removes file-backed sync identity state', () async {
    final Directory directory = await Directory.systemTemp.createTemp(
      'd_rocket_security_boundary_',
    );
    final String path = '${directory.path}/sync-state.json';
    final FileSyncStateStore store = FileSyncStateStore(path);
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final IdentityLogoutRegistration registration =
        store.registerIdentityLogout(identity);

    try {
      await store.setClientIdAsync('user-a');
      await store.setWatermarkAsync(42);
      await identity.logout();

      expect(await File(path).exists(), isFalse);
      expect(await store.getClientIdAsync(), isNull);
    } finally {
      registration.dispose();
      await identity.dispose();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('tenant stores do not share state between tenant keys', () async {
    final MultiTenantSyncStateStore<List<String>> store =
        MultiTenantSyncStateStore<List<String>>((_) => <String>[]);
    final List<String> tenantA = store.storeFor(const TenantId('tenant-a'));
    final List<String> tenantB = store.storeFor(const TenantId('tenant-b'));

    tenantA.add('only-a');

    expect(tenantA, <String>['only-a']);
    expect(tenantB, isEmpty);
    await store.dispose();
  });
}
