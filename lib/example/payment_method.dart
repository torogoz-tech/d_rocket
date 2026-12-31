import 'package:d_rocket/d_rocket.dart';

@SerializableUnion(typeField: 'kind')
abstract class PaymentMethod {
  const PaymentMethod();
}
