import 'resource_stream_controller.dart';

/// Projects an ORM `watch()` stream into the common resource state contract.
class OrmResourceController<T> extends ResourceStreamController<T> {
  OrmResourceController({
    required Stream<T> Function() query,
    super.initialValue,
    super.hasInitialValue = false,
    super.diagnostics,
  }) : super(source: (_) => query());
}
