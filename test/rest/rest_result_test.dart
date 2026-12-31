import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('captures a successful typed operation without throwing', () async {
    final RestResult<int> result =
        await RestResult.capture<int>(() async => 42);

    expect(result.isSuccess, isTrue);
    expect(result.value, 42);
    expect(result.error, isNull);
  });

  test('preserves a successful nullable null value', () async {
    final RestResult<String?> result =
        await RestResult.capture<String?>(() async => null);

    expect(result.isSuccess, isTrue);
    expect(result.hasValue, isTrue);
    expect(result.requireValue(), isNull);
  });

  test('captures a REST exception and preserves its typed details', () async {
    final RestRequest request = RestRequest(
      method: 'GET',
      path: '/items',
      baseUrl: 'https://example.test',
    );
    final RestHttpException exception = RestHttpException(
      statusCode: 422,
      request: request,
      errorBody: <String, Object?>{
        'title': 'Validation failed',
        'errors': <String, Object?>{
          'name': <String>['Required']
        },
      },
    );

    final RestResult<int> result =
        await RestResult.capture<int>(() async => throw exception);

    expect(result.isSuccess, isFalse);
    expect(result.value, isNull);
    expect(result.error, same(exception));
    expect(result.problem?.validationErrors['name'], <String>['Required']);
  });

  test('normalizes an unexpected operation failure to NetworkException',
      () async {
    final RestResult<String> result = await RestResult.capture<String>(
      () async => throw StateError('socket closed'),
    );

    expect(result.isSuccess, isFalse);
    expect(result.error, isA<NetworkException>());
    expect(result.error!.message, contains('socket closed'));
  });
}
