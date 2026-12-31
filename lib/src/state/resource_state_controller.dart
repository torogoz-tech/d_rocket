import 'resource_state.dart';

/// Common state owner contract consumed by framework-neutral and Flutter code.
///
/// Finite resources add `load`/`refresh`, while stream resources add
/// `start`/`stop`. Both expose the same current state, transition stream and
/// disposal guarantee through this contract.
abstract class ResourceStateController<T> {
  /// The latest accepted resource state.
  ResourceState<T> get state;

  /// Emits accepted state transitions in order.
  Stream<ResourceState<T>> get states;

  /// Releases the state stream and rejects later emissions.
  Future<void> dispose();
}
