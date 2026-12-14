// R2-PAY-022: every answer of the Razorpay plugin must end the checkout. A test double of the
// plugin's method channel stands in for the native SDK; nothing here reaches a gateway.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/payment/data/payment_services.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';

const _payment = Payment(
  id: 'p1',
  bookingId: 'b1',
  status: PaymentStatus.pending,
  amountMinor: 49900,
  checkout: PaymentCheckout(
    gateway: 'razorpay',
    orderId: 'order_test',
    keyId: 'rzp_test_dummy',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('razorpay_flutter');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<PaymentOutcome> payWith(Map<String, Object?> reply) {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'open' ? reply : null,
    );
    return RazorpayPaymentService()
        .pay(_payment)
        .timeout(const Duration(seconds: 2));
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('success carries the gateway id and signature', () async {
    final out = await payWith({
      'type': 0,
      'data': {'razorpay_payment_id': 'pay_1', 'razorpay_signature': 'sig'},
    });
    expect(out, isA<PaymentPaid>());
    expect((out as PaymentPaid).providerPaymentId, 'pay_1');
  });

  test('a success without a signature is not success', () async {
    final out = await payWith({
      'type': 0,
      'data': {'razorpay_payment_id': 'pay_1'},
    });
    expect(out, isA<PaymentSdkFailed>());
  });

  test('back press is cancelled, a network error is failed', () async {
    expect(
      await payWith({
        'type': 1,
        'data': {'code': 2, 'message': 'cancelled'},
      }),
      isA<PaymentCancelled>(),
    );
    expect(
      await payWith({
        'type': 1,
        'data': {'code': 0, 'message': 'network'},
      }),
      isA<PaymentSdkFailed>(),
    );
  });

  test('an external wallet ends the checkout, never as paid', () async {
    final out = await payWith({
      'type': 2,
      'data': {'external_wallet': 'paytm'},
    });
    expect(out, isA<PaymentSdkFailed>());
  });
}
