import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  const DiagnosticPolicy policy = DiagnosticPolicy();

  test('redacts credentials in query strings', () {
    final Uri value = policy.redactUri(
      Uri.parse('https://example.test/items?access_token=secret&page=2'),
    );

    expect(value.toString(),
        'https://example.test/items?access_token=%3Credacted%3E&page=2');
  });

  test('redacts sensitive nested diagnostic metadata', () {
    final Object? value = policy.redactMetadata(<String, Object?>{
      'request': <String, Object?>{
        'token': 'secret',
        'count': 2,
      },
    });

    expect(value, <String, Object?>{
      'request': <String, Object?>{
        'token': '<redacted>',
        'count': 2,
      },
    });
  });
}
