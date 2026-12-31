import 'package:d_rocket/d_rocket_registry.g.dart';
import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import 'package:d_rocket/example/card_payment.dart';
import 'package:d_rocket/example/cash_payment.dart';
import 'package:d_rocket/example/payment_method.dart';

void main() {
  setUpAll(initializeD);

  test('generated union matcher dispatches to the typed subtype callback', () {
    final PaymentMethod payment =
        Serializer.fromDynamic<PaymentMethod>(<String, dynamic>{
      'kind': 'card',
      'last4': '4242',
    });

    final String result = matchPaymentMethod<String>(
      payment,
      cardPayment: (CardPayment value) => 'card:${value.last4}',
      cashPayment: (CashPayment value) => 'cash:${value.reference}',
    );

    expect(result, 'card:4242');
  });

  test('generated union matcher handles every registered subtype', () {
    final PaymentMethod payment =
        Serializer.fromDynamic<PaymentMethod>(<String, dynamic>{
      'kind': 'cash',
      'reference': 'C-1',
    });

    expect(
      matchPaymentMethod<String>(
        payment,
        cardPayment: (CardPayment value) => value.last4,
        cashPayment: (CashPayment value) => value.reference,
      ),
      'C-1',
    );
  });
}
