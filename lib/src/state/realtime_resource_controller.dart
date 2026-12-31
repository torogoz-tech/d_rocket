import 'resource_stream_controller.dart';

/// Projects an SSE or WebSocket event stream into the resource state contract.
class RealtimeResourceController<T> extends ResourceStreamController<T> {
  RealtimeResourceController({
    required Stream<T> Function() events,
    super.initialValue,
    super.hasInitialValue = false,
    super.diagnostics,
  }) : super(source: (_) => events());
}
