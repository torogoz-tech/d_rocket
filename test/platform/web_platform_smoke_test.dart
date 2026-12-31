import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import 'web_http_client.dart';
import 'web_platform_model.dart';

void main() {
  test('web-safe layers support serialization, REST, forms and state',
      () async {
    final Map<String, Object?> payload = <String, Object?>{
      'id': 'web-1',
      'name': 'Web proof',
    };
    final PlatformWebModel model = PlatformWebModel.fromJson(payload);

    expect(model.toJson(), payload);

    final WebHttpClient http = WebHttpClient(payload);
    final PlatformWebModel response = await invokeRequest<PlatformWebModel>(
      const RestRequest(method: 'GET', path: '/items/web-1'),
      (dynamic value) => PlatformWebModel.fromJson(
        Map<String, Object?>.from(value as Map),
      ),
      client: http,
    );
    expect(response.id, 'web-1');

    final FormState<PlatformWebModel> form = FormState<PlatformWebModel>(
      fields: <String, FormFieldState<Object?>>{
        'name': FormFieldState<Object?>(initialValue: model.name),
      },
      builder: () => model,
    );
    form.applyFieldErrors(<String, List<String>>{
      'name': <String>['The name is required.'],
    });
    expect(form.isValid, isFalse);

    final ResourceController<PlatformWebModel> resource =
        ResourceController<PlatformWebModel>(
      loader: (_) async => response,
    );
    await resource.load();
    expect(resource.state.status, ResourceStatus.data);
    await resource.dispose();
    await form.dispose();
    await http.close();
  });
}
