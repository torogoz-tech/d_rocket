import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('parses Retry-After delta-seconds', () {
    final RestHttpException error = RestHttpException(
      statusCode: 429,
      request: const RestRequest(method: 'GET', path: '/orders'),
      responseHeaders: const <String, String>{'Retry-After': '120'},
    );

    expect(error.retryAfterDelay(now: DateTime.utc(2026, 11, 22)),
        const Duration(seconds: 120));
    expect(error.retryAfterDate, isNull);
  });

  test('parses Retry-After HTTP-date', () {
    final RestHttpException error = RestHttpException(
      statusCode: 503,
      request: const RestRequest(method: 'GET', path: '/orders'),
      responseHeaders: const <String, String>{
        'retry-after': 'Sun, 22 Nov 2026 00:02:00 GMT',
      },
    );

    expect(
      error.retryAfterDate,
      DateTime.utc(2026, 11, 22, 0, 2),
    );
    expect(
      error.retryAfterDelay(now: DateTime.utc(2026, 11, 22)),
      const Duration(minutes: 2),
    );
  });

  test('parses obsolete RFC 850 Retry-After HTTP-date', () {
    final RestHttpException error = RestHttpException(
      statusCode: 503,
      request: const RestRequest(method: 'GET', path: '/orders'),
      responseHeaders: const <String, String>{
        'retry-after': 'Sunday, 22-Nov-26 00:02:00 GMT',
      },
    );

    expect(error.retryAfterDate, DateTime.utc(2026, 11, 22, 0, 2));
  });

  test('parses asctime Retry-After HTTP-date', () {
    final RestHttpException error = RestHttpException(
      statusCode: 503,
      request: const RestRequest(method: 'GET', path: '/orders'),
      responseHeaders: const <String, String>{
        'retry-after': 'Sun Nov 22 00:02:00 2026',
      },
    );

    expect(error.retryAfterDate, DateTime.utc(2026, 11, 22, 0, 2));
  });

  test('ignores an invalid Retry-After value', () {
    final RestHttpException error = RestHttpException(
      statusCode: 503,
      request: const RestRequest(method: 'GET', path: '/orders'),
      responseHeaders: const <String, String>{'retry-after': 'later'},
    );

    expect(error.retryAfterDate, isNull);
    expect(error.retryAfterDelay(now: DateTime.utc(2026, 11, 22)), isNull);
  });
}
