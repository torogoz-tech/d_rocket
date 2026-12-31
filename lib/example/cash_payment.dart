import 'package:d_rocket/d_rocket.dart';
import 'payment_method.dart';

part 'cash_payment.d_rocket_serializer.g.dart';

@Serializable(discriminator: 'cash')
class CashPayment extends PaymentMethod {
  const CashPayment({required this.reference});

  final String reference;
}
