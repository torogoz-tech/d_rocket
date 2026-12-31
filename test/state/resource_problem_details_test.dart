import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('resource state preserves RFC 9457 problem and field paths', () async {
    final ResourceController<String> controller = ResourceController<String>(
      loader: (_) async => throw RestHttpException(
        statusCode: 422,
        request: RestRequest(
          method: 'POST',
          path: '/accounts',
          baseUrl: 'https://example.test',
        ),
        errorBody: <String, Object?>{
          'type': 'https://example.test/problems/validation',
          'title': 'Validation failed',
          'status': 422,
          'detail': 'The request is invalid.',
          'errors': <String, Object?>{
            'email': <String>['Already registered'],
          },
        },
      ),
    );

    final ResourceState<String> state = await controller.load();

    expect(state.status, ResourceStatus.error);
    expect(state.problem?.status, 422);
    expect(state.problem?.title, 'Validation failed');
    expect(state.fieldErrors['email'], <String>['Already registered']);
    expect(state.error, isA<RestHttpException>());
    await controller.dispose();
  });
}
