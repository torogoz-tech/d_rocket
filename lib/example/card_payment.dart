import 'package:d_rocket/d_rocket.dart';
import 'payment_method.dart';

part 'card_payment.d_rocket_serializer.g.dart';

@Serializable(discriminator: 'card')
class CardPayment extends PaymentMethod {
  const CardPayment({required this.last4});

  final String last4;
}
