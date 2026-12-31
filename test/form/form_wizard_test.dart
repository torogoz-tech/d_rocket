import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  FormStep<Object?> step(String id, {required bool valid}) {
    final FormFieldState<String> field = FormFieldState<String>(
      validators: <FormValidator<String>>[
        if (!valid)
          (String? value) => const FormError(
                code: 'invalid',
                message: 'invalid',
              ),
      ],
    );
    field.setValue('value');
    return FormStep<Object?>(
      id: id,
      form: FormState<Object?>(
        fields: <String, FormFieldState<Object?>>{'value': field},
        builder: () => field.value,
      ),
    );
  }

  test('wizard validates, advances and completes in order', () async {
    final FormWizard wizard = FormWizard(
      steps: <FormStep<Object?>>[
        step('identity', valid: true),
        step('confirmation', valid: true),
      ],
    );

    expect(wizard.currentStep.id, 'identity');
    expect(await wizard.next(), isTrue);
    expect(wizard.currentStep.id, 'confirmation');
    expect(await wizard.next(), isTrue);
    expect(wizard.status, FormWizardStatus.completed);
    wizard.previous();
    expect(wizard.currentIndex, 0);
    await wizard.dispose();
  });

  test('wizard accepts steps backed by different model types', () async {
    final FormFieldState<String> accountField = FormFieldState<String>();
    final FormFieldState<int> amountField = FormFieldState<int>();
    accountField.setValue('account');
    amountField.setValue(10);
    final FormWizard wizard = FormWizard(
      steps: <FormStep<dynamic>>[
        FormStep<String>(
          id: 'account',
          form: FormState<String>(
            fields: <String, FormFieldState<Object?>>{'value': accountField},
            builder: () => accountField.value!,
          ),
        ),
        FormStep<int>(
          id: 'amount',
          form: FormState<int>(
            fields: <String, FormFieldState<Object?>>{'value': amountField},
            builder: () => amountField.value!,
          ),
        ),
      ],
    );

    expect(await wizard.validateAll(), isTrue);
    await wizard.dispose();
    await accountField.dispose();
    await amountField.dispose();
  });

  test('wizard stops at the first invalid step during validateAll', () async {
    final FormWizard wizard = FormWizard(
      steps: <FormStep<Object?>>[
        step('identity', valid: true),
        step('confirmation', valid: false),
      ],
    );

    expect(await wizard.validateAll(), isFalse);
    expect(wizard.currentStep.id, 'confirmation');
    expect(wizard.status, FormWizardStatus.failed);
    await wizard.dispose();
  });

  test('wizard publishes disposed before closing its status stream', () async {
    final FormWizard wizard = FormWizard(
      steps: <FormStep<dynamic>>[step('only', valid: true)],
    );
    final List<FormWizardStatus> statuses = <FormWizardStatus>[];
    final StreamSubscription<FormWizardStatus> subscription =
        wizard.statuses.listen(statuses.add);

    await wizard.dispose();

    expect(statuses, contains(FormWizardStatus.disposed));
    await subscription.cancel();
  });
}
