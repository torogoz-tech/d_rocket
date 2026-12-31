import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('in-memory sync state clears when registered identity logs out',
      () async {
    final InMemorySyncStateStore store = InMemorySyncStateStore(
      initialClientId: 'user-a',
      initialWatermark: 42,
    );
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final IdentityLogoutRegistration registration =
        store.registerIdentityLogout(identity);

    await identity.logout();

    expect(await store.getClientIdAsync(), isNull);
    expect(await store.getWatermarkAsync(), 0);
    registration.dispose();
    await identity.dispose();
  });
}
