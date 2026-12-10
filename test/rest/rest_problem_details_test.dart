import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('exposes typed RFC 7807 fields and validation messages', () {
    final RestProblemDetails problem = RestProblemDetails.fromJson(
      <String, Object?>{
        'type': 'https://example.test/validation',
        'title': 'Validation failed',
        'status': 422,
        'detail': 'The request is invalid',
        'instance': '/orders/1',
        'code': 'validation.failed',
        'traceId': 'trace-body',
        'errors': <String, Object?>{
          'email': <String>['Invalid email'],
          'name': 'Required',
        },
      },
    );

    expect(problem.status, 422);
    expect(problem.title, 'Validation failed');
    expect(problem.code, 'validation.failed');
    expect(problem.traceId, 'trace-body');
    expect(problem.validationErrors['email'], <String>['Invalid email']);
    expect(problem.validationErrors['name'], <String>['Required']);
    expect(problem.extensions['errors'], isNotNull);
  });

  test('preserves the existing raw problemDetails API', () {
    final Map<String, dynamic> body = <String, dynamic>{'detail': 'Nope'};
    final RestHttpException error = RestHttpException(
      statusCode: 400,
      request: const RestRequest(method: 'GET', path: '/items'),
      responseHeaders: const <String, String>{
        'x-trace-id': 'trace-header',
        'x-request-id': 'request-header',
      },
      errorBody: body,
    );

    expect(error.problemDetails, same(body));
    expect(error.problem.detail, 'Nope');
    expect(error.traceId, 'trace-header');
    expect(error.requestId, 'request-header');
  });

  test('parses RFC 9457 multiple problem objects without data loss', () {
    final List<RestProblemDetails> problems = RestProblemDetails.listFromJson(
      <Object?>[
        <String, Object?>{
          'type': 'https://example.test/invalid-name',
          'title': 'Invalid name',
          'status': 422,
        },
        <String, Object?>{
          'type': 'https://example.test/invalid-email',
          'title': 'Invalid email',
          'status': 422,
        },
      ],
    );

    expect(problems, hasLength(2));
    expect(problems[0].type, 'https://example.test/invalid-name');
    expect(problems[1].type, 'https://example.test/invalid-email');
  });

  test('exposes RFC 9457 problems from an HTTP exception', () {
    final RestHttpException error = RestHttpException(
      statusCode: 422,
      request: const RestRequest(method: 'POST', path: '/orders'),
      errorBody: <Object?>[
        <String, Object?>{'title': 'First problem'},
        <String, Object?>{'title': 'Second problem'},
      ],
    );

    expect(error.problems, hasLength(2));
    expect(error.problem.title, 'First problem');
  });

  test('reports a diagnostic for a malformed problem payload', () {
    final RestHttpException error = RestHttpException(
      statusCode: 500,
      request: const RestRequest(method: 'GET', path: '/orders'),
      errorBody: <Object?>['not a problem object'],
    );

    expect(error.problemDiagnostic, isNotNull);
    expect(error.problemDetails, isNull);
  });
}
