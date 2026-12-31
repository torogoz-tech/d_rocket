import 'null_safe_address.dart';
import 'package:d_rocket/d_rocket.dart';

class NullSafePerson implements RecordLike {
  NullSafePerson({required this.address});

  final NullSafeAddress? address;

  @override
  Object? readField(String name) => name == 'address' ? address : null;
}
