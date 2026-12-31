import 'dart:async';

import '../form/form_state.dart';
import 'resource_cancellation.dart';
import 'resource_controller.dart';

/// Coordinates form submission with the common resource state contract.
class FormResourceController<T> extends ResourceController<T> {
  FormResourceController({
    required FormState<T> form,
    required FutureOr<void> Function(T model) submit,
    super.initialValue,
    super.hasInitialValue = false,
    super.singleFlight = true,
    super.clock,
    super.diagnostics,
  }) : super(
          loader: (ResourceCancellation cancellation) async {
            cancellation.throwIfCancelled();
            final bool accepted = await form.submit((T model) async {
              cancellation.throwIfCancelled();
              await submit(model);
            });
            if (!accepted) {
              throw form.submitError ??
                  StateError('Form submission was rejected');
            }
            cancellation.throwIfCancelled();
            return form.build();
          },
        );
}
