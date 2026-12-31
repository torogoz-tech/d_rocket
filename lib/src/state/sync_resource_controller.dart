import '../sync/sync_envelope.dart';
import '../sync/sync_provider.dart';
import '../rest/cancel_token.dart';
import 'resource_cancellation.dart';
import 'resource_controller.dart';

/// State controller for one offline-first synchronization cycle.
class SyncResourceController extends ResourceController<SyncEnvelope> {
  SyncResourceController({
    required SyncProvider provider,
    required SyncEnvelope Function() envelope,
    super.initialValue,
    super.hasInitialValue = false,
    super.singleFlight = true,
    super.clock,
    super.diagnostics,
  }) : super(
          loader: (ResourceCancellation cancellation) async {
            cancellation.throwIfCancelled();
            final CancelToken cancelToken = CancelToken();
            cancellation.cancelled.then<void>((_) {
              cancelToken.cancel('resource operation cancelled');
            });
            final SyncEnvelope result = await provider.syncAsync(
              envelope(),
              cancelToken: cancelToken,
            );
            cancellation.throwIfCancelled();
            return result;
          },
        );
}
