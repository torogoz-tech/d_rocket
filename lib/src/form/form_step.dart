import 'form_state.dart';

/// One framework-neutral step in a multi-step form.
class FormStep<T> {
  const FormStep({
    required this.id,
    required this.form,
    this.title,
  });

  final String id;
  final FormState<T> form;
  final String? title;
}
