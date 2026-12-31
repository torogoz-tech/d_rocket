import '../rest/cancel_token.dart';
import 'resource_cancellation.dart';
import 'resource_controller.dart';

/// Resource controller that propagates lifecycle cancellation to HTTP.
class RestResourceController<T> extends ResourceController<T> {
  RestResourceController({
    required Future<T> Function(CancelToken cancelToken) loader,
    super.initialValue,
    super.hasInitialValue = false,
    super.singleFlight = true,
    super.clock,
    super.diagnostics,
  }) : super(
          loader: (ResourceCancellation cancellation) {
            final CancelToken token = CancelToken();
            cancellation.cancelled.then<void>((_) => token.cancel());
            return loader(token);
          },
        );
}
