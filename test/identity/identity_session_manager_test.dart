import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('shares one refresh and returns the current headers', () async {
    final IdentitySession initial = IdentitySession(
      accessToken: 'old',
      expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
    );
    final Completer<void> gate = Completer<void>();
    var refreshes = 0;
    final IdentitySessionManager manager = IdentitySessionManager(
      session: initial,
      refreshSession: (IdentitySession current) async {
        refreshes++;
        await gate.future;
        return IdentitySession(
          accessToken: 'new',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
      },
    );

    final Future<Map<String, String>> first = manager.headers();
    final Future<Map<String, String>> second = manager.headers();
    await Future<void>.delayed(Duration.zero);
    expect(refreshes, 1);
    gate.complete();

    expect((await first)['Authorization'], 'Bearer new');
    expect((await second)['Authorization'], 'Bearer new');
    expect(manager.status, IdentityStatus.authenticated);
    await manager.dispose();
  });

  test('unauthorized refresh failure logs out the session', () async {
    final IdentitySessionManager manager = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      refreshSession: (IdentitySession _) async => throw StateError('expired'),
    );

    expect(await manager.handleUnauthorized(), isFalse);
    expect(manager.session, isNull);
    expect(manager.status, IdentityStatus.loggedOut);
    await manager.dispose();
  });

  test('logout is observable and prevents old credentials', () async {
    var logoutCallbacks = 0;
    final IdentitySessionManager manager = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      onLogout: () => logoutCallbacks++,
    );
    final List<IdentityStatus> states = <IdentityStatus>[];
    final StreamSubscription<IdentityStatus> subscription =
        manager.statuses.listen(states.add);

    await manager.logout();

    expect(await manager.headers(), isEmpty);
    expect(states, contains(IdentityStatus.loggedOut));
    expect(logoutCallbacks, 1);
    await subscription.cancel();
    await manager.dispose();
  });

  test('logout awaits every registered participant and removes registrations',
      () async {
    final List<String> calls = <String>[];
    final IdentitySessionManager manager = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final IdentityLogoutRegistration first = manager.registerLogoutHandler(
      () async {
        await Future<void>.delayed(Duration.zero);
        calls.add('first');
      },
    );
    manager.registerLogoutHandler(() => calls.add('second'));

    await manager.logout();
    expect(calls, <String>['first', 'second']);

    first.dispose();
    calls.clear();
    await manager.logout();
    expect(calls, <String>['second']);
    await manager.dispose();
  });

  test('logout invalidates an in-flight refresh', () async {
    final Completer<IdentitySession> refresh = Completer<IdentitySession>();
    final IdentitySessionManager manager = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'old',
        expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
      ),
      refreshSession: (_) => refresh.future,
    );

    final Future<Map<String, String>> pending = manager.headers();
    await Future<void>.delayed(Duration.zero);
    await manager.logout();
    refresh.complete(
      IdentitySession(
        accessToken: 'new',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );

    await expectLater(pending, throwsStateError);
    expect(manager.session, isNull);
    expect(manager.status, IdentityStatus.loggedOut);
    expect(await manager.headers(), isEmpty);
    await manager.dispose();
  });

  test('concurrent logout calls run cleanup once', () async {
    var cleanups = 0;
    final IdentitySessionManager manager = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'secret',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      onLogout: () async {
        await Future<void>.delayed(Duration.zero);
        cleanups++;
      },
    );

    await Future.wait(<Future<void>>[manager.logout(), manager.logout()]);

    expect(cleanups, 1);
    await manager.dispose();
  });
}
