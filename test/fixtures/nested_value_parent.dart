import 'package:d_rocket/d_rocket.dart';

import 'nested_value_child.dart';

part 'nested_value_parent.d_rocket_serializer.g.dart';

@Serializable(deepCopy: true)
class NestedValueParent {
  const NestedValueParent({
    required this.child,
    required this.children,
    this.nullableChild,
    this.nullableChildren,
  });

  final NestedValueChild child;
  final List<NestedValueChild> children;
  final NestedValueChild? nullableChild;
  final List<NestedValueChild>? nullableChildren;
}
