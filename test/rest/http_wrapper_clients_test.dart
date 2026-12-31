import 'dart:convert';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/request_capture_http_client.dart';
import '../support/cookie_http_client.dart';

void main() {
  test('CookieJar preserves scoped cookies across REST calls', () async {
    final CookieJar jar = CookieJar();
    jar.save(
      Uri.parse('https://example.test/api/login'),
      const <String>['session=abc; Path=/api; Secure'],
    );
    expect(
        jar.headerFor(Uri.parse('https://example.test/api/me')), 'session=abc');
    expect(jar.headerFor(Uri.parse('https://example.test/public')), isNull);
    expect(jar.headerFor(Uri.parse('http://example.test/api/me')), isNull);
    jar.clear();
    expect(jar.headerFor(Uri.parse('https://example.test/api/me')), isNull);
  });

  test('HttpPackageClient captures Set-Cookie and sends it on the next call',
      () async {
    final CookieHttpClient transport = CookieHttpClient();
    final CookieJar jar = CookieJar();
    await CookieJarInterceptor(jar).onResponse(
      RestResponse<dynamic>(
        statusCode: 200,
        headers: <String, String>{
          'set-cookie': 'session=direct; Path=/; Secure',
        },
        rawBody: '',
        request: RestRequest(
          method: 'GET',
          baseUrl: 'https://example.test',
          path: '/login',
        ),
      ),
    );
    expect(jar.headerFor(Uri.parse('https://example.test/profile')),
        'session=direct');
    jar.clear();
    final HttpPackageClient client = HttpPackageClient(
      client: transport,
      cookieJar: jar,
    );

    await client.execute(
      const RestRequest(
        method: 'GET',
        baseUrl: 'https://example.test',
        path: '/login',
      ),
      decoder: (dynamic value) => value,
    );
    await client.execute(
      const RestRequest(
        method: 'GET',
        baseUrl: 'https://example.test',
        path: '/profile',
      ),
      decoder: (dynamic value) => value,
    );

    expect(jar.headerFor(Uri.parse('https://example.test/profile')),
        'session=abc');
    expect(transport.requests[1].headers['Cookie'], 'session=abc');
    await client.close();
    expect(transport.wasClosed, isFalse);
  });

  test('GzipHttpClient compresses request bodies and marks the headers',
      () async {
    final RequestCaptureHttpClient inner = _capture();
    final GzipHttpClient client = GzipHttpClient(inner: inner);

    await client.execute(
      const RestRequest(
        method: 'POST',
        path: '/events',
        body: '{"ok":true}',
      ),
      decoder: (dynamic value) => value,
    );

    expect(inner.lastRequest!.headers['Content-Encoding'], 'gzip');
    expect(inner.lastRequest!.headers['Accept-Encoding'], 'gzip');
    expect(
      utf8.decode(GzipCodec.decode(inner.lastRequest!.body! as List<int>)),
      '{"ok":true}',
    );
  });

  test('HmacSignedHttpClient signs the resolved request', () async {
    final RequestCaptureHttpClient inner = _capture();
    final HmacSha256Signer signer = HmacSha256Signer(utf8.encode('secret'));
    final HmacSignedHttpClient client = HmacSignedHttpClient(
      inner: inner,
      signer: signer,
      clock: () => DateTime.utc(2026, 10, 8, 12),
    );

    await client.execute(
      const RestRequest(
        method: 'POST',
        baseUrl: 'https://example.test',
        path: '/events',
        body: '{"ok":true}',
      ),
      decoder: (dynamic value) => value,
    );

    final String timestamp =
        inner.lastRequest!.headers['X-Signature-Timestamp']!;
    final String expected = signer.signRequest(
      method: 'POST',
      url: 'https://example.test/events',
      body: utf8.encode('{"ok":true}'),
      timestamp: timestamp,
    );
    expect(inner.lastRequest!.headers['X-Signature'], expected);
  });

  test('EtagCacheHttpClient serves fresh GET responses from the cache',
      () async {
    final RequestCaptureHttpClient inner = _capture(
      headers: const <String, String>{'ETag': 'event-v1'},
    );
    final EtagCacheHttpClient client = EtagCacheHttpClient(
      inner: inner,
      maxAge: const Duration(hours: 1),
    );
    const RestRequest request = RestRequest(method: 'GET', path: '/events');

    await client.execute(request, decoder: (dynamic value) => value);
    await client.execute(request, decoder: (dynamic value) => value);

    expect(inner.calls, 1);
  });

  test('EtagCacheHttpClient clears on identity logout', () async {
    final RequestCaptureHttpClient inner = _capture(
      headers: const <String, String>{'ETag': 'event-v1'},
    );
    final IdentitySessionManager identity = IdentitySessionManager(
      session: IdentitySession(
        accessToken: 'token',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final EtagCacheHttpClient client = EtagCacheHttpClient(
      inner: inner,
      identity: identity,
    );
    const RestRequest request = RestRequest(method: 'GET', path: '/events');

    await client.execute(request, decoder: (dynamic value) => value);
    await identity.logout();
    await client.execute(request, decoder: (dynamic value) => value);

    expect(inner.calls, 2);
    await client.close();
    await identity.dispose();
  });
}

RequestCaptureHttpClient _capture({Map<String, String> headers = const {}}) {
  return RequestCaptureHttpClient(
    RestResponse<dynamic>(
      statusCode: 200,
      headers: headers,
      body: <String, Object?>{'ok': true},
      rawBody: '{"ok":true}',
      request: const RestRequest(method: 'GET', path: '/events'),
    ),
  );
}
