import 'dart:io';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('file-backed sync state is removed during identity logout', () async {
    final Directory directory = await Directory.systemTemp.createTemp(
      'd_rocket_identity_store_',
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
      expect(await File(path).exists(), isTrue);

      await identity.logout();

      expect(await File(path).exists(), isFalse);
      expect(await store.getClientIdAsync(), isNull);
      expect(await store.getWatermarkAsync(), 0);
    } finally {
      registration.dispose();
      await identity.dispose();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });
}
