import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/retry_after_http_client.dart';

void main() {
  test('uses Retry-After instead of the policy delay when retrying', () async {
    final RestRequest request =
        const RestRequest(method: 'GET', path: '/status');
    final RetryAfterHttpClient inner = RetryAfterHttpClient(<Object>[
      RestHttpException(
        statusCode: 429,
        request: request,
        responseHeaders: const <String, String>{'retry-after': '0'},
      ),
    ]);
    final RetryingHttpClient client = RetryingHttpClient(
      inner: inner,
      policy: ExponentialBackoffRetryPolicy(
        maxAttempts: 2,
        baseDelay: const Duration(seconds: 30),
        jitter: Duration.zero,
      ),
    );

    final RestResponse<dynamic> response = await client.execute(
      request,
      decoder: (Object? value) => value,
    );

    expect(response.statusCode, 200);
    expect(inner.calls, 2);
  });

  test('caps a server Retry-After delay when configured', () async {
    final RestRequest request =
        const RestRequest(method: 'GET', path: '/status');
    final RetryAfterHttpClient inner = RetryAfterHttpClient(<Object>[
      RestHttpException(
        statusCode: 503,
        request: request,
        responseHeaders: const <String, String>{'retry-after': '90'},
      ),
    ]);
    final RetryingHttpClient client = RetryingHttpClient(
      inner: inner,
      policy: ExponentialBackoffRetryPolicy(
        maxAttempts: 2,
        baseDelay: Duration.zero,
        jitter: Duration.zero,
      ),
      maxRetryAfter: const Duration(seconds: 1),
    );

    final Stopwatch stopwatch = Stopwatch()..start();
    await client.execute(request, decoder: (Object? value) => value);
    stopwatch.stop();

    expect(inner.calls, 2);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
