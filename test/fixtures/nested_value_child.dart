import 'package:d_rocket/d_rocket.dart';

part 'nested_value_child.d_rocket_serializer.g.dart';

@Serializable()
class NestedValueChild {
  const NestedValueChild({required this.name});

  final String name;
}
