import 'package:d_rocket/d_rocket.dart';

class NullSafeAddress implements RecordLike {
  NullSafeAddress({required this.city});

  final String city;

  @override
  Object? readField(String name) => name == 'city' ? city : null;
}
