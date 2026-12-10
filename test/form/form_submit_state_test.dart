import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('submit exposes submitting, success and failure states', () async {
    final FormState<String> form = FormState<String>(
      fields: <String, FormFieldState<Object?>>{
        'name': FormFieldState<Object?>(initialValue: 'Ada'),
      },
      builder: () => 'Ada',
    );
    final List<FormSubmitState> states = <FormSubmitState>[];
    final StreamSubscription<FormSubmitState> subscription =
        form.submitStates.listen(states.add);

    expect(await form.submit((String value) async {}), isTrue);
    expect(form.submitState, FormSubmitState.success);
    expect(states, <FormSubmitState>[
      FormSubmitState.submitting,
      FormSubmitState.success,
    ]);

    expect(
        await form.submit((String value) async {
          throw StateError('network');
        }),
        isFalse);
    expect(form.submitState, FormSubmitState.failure);
    expect(form.submitError, isA<StateError>());

    await subscription.cancel();
    await form.dispose();
  });
}
