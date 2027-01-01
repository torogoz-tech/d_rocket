import 'package:d_rocket/d_rocket.dart';

void main() {
  final ResourceState<String> state = ResourceState<String>(
    status: ResourceStatus.idle,
  );
  if (state.status != ResourceStatus.idle) {
    throw StateError('d_rocket WASM smoke test failed');
  }
}
