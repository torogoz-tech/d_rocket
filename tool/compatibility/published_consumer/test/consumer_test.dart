import 'package:test/test.dart';

import '../lib/consumer.dart';
import '../lib/consumer_event.dart';
import '../lib/consumer_form.dart';
import '../lib/consumer_realtime.dart';

void main() {
  test('published consumer can use runtime and generated model', () {
    const PublishedConsumerModel model = PublishedConsumerModel(name: 'ok');
    expect(model.name, 'ok');
    expect(model.toJson(), <String, Object?>{'name': 'ok'});
    expect(model.copyWith(name: 'next').name, 'next');
  });

  test('published consumer fixture exercises the coordinated package graph',
      () {
    expect(PublishedConsumerModel(name: 'graph').toJson()['name'], 'graph');
  });

  test('published consumer can build a generated form without custom controls',
      () {
    final ConsumerLoginForm form = ConsumerLoginForm(
      initialEmail: 'user@example.com',
      initialPassword: 'secret',
    );

    expect(form.validate(), isTrue);
    expect(form.build().email, 'user@example.com');
  });

  test('published consumer exposes typed realtime methods', () {
    final ConsumerEvents client = registerConsumerEventsSseClient();

    expect(client.onConsumerEvent, isNotNull);
    expect(const ConsumerEventEvent(message: 'ok').toJson()['message'], 'ok');
  });
}
