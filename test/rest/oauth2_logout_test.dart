import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/noop_http_client.dart';

void main() {
  test('logout clears cached and persisted OAuth credentials', () async {
    final InMemoryOAuth2TokenStore store = InMemoryOAuth2TokenStore(
      OAuth2Token.nonExpiring(accessToken: 'access', refreshToken: 'refresh'),
    );
    final OAuth2HttpClient client = OAuth2HttpClient(
      inner: NoopHttpClient(),
      store: store,
      refreshFn: (_) async => OAuth2Token.nonExpiring(
        accessToken: 'new',
        refreshToken: 'new-refresh',
      ),
    );

    await client.logout();
    expect(await store.read(), isNull);
    await client.close();
  });
}
