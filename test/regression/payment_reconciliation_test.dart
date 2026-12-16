// Razorpay popup / ambiguous outcomes: no false failure, no second checkout, late webhooks land.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/session/auth_state.dart';
import 'package:sevanest_customer/core/widgets/offline_banner.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_flow.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Signed extends AuthNotifier {
  @override
  AuthStatus build() => AuthStatus.authenticated;

  void end() => state = AuthStatus.unauthenticated;
}

/// The backend: one open payment per booking, and only `start` hands out the checkout.
class _Backend implements PaymentRepository {
  final status = <String, PaymentStatus>{};
  final startKeys = <String>[];
  final started = <String>[];
  var gets = 0;
  Object? startFails;
  Object? getFails;
  Object? verifyFails;
  String? reference; // the gateway's payment id on the view
  PaymentStatus verifyAnswer = PaymentStatus.succeeded;
  Completer<void>? getGate;

  Payment view(String id, {bool checkout = false}) {
    final booking = id.replaceFirst('pay_', 'bk_');
    final s = status[id] ?? PaymentStatus.pending;
    return Payment(
      id: id,
      bookingId: booking,
      status: s,
      amountMinor: 4900,
      gatewayReference: reference,
      checkout: checkout
          ? PaymentCheckout(
              gateway: 'razorpay',
              keyId: 'rzp_test_x',
              orderId: 'order_$id',
            )
          : null,
    );
  }

  @override
  Future<Payment> start(
    String bookingId, {
    required String idempotencyKey,
  }) async {
    startKeys.add(idempotencyKey);
    if (startFails != null) throw startFails!;
    started.add(bookingId);
    final id = bookingId.replaceFirst('bk_', 'pay_');
    return view(id, checkout: true);
  }

  @override
  Future<Payment> get(String id, {CancelToken? cancel}) async {
    gets++;
    if (getFails != null) throw getFails!;
    final answer = view(id);
    await getGate?.future;
    return answer;
  }

  @override
  Future<Payment> verify(
    String id, {
    required String providerPaymentId,
    required String signature,
    required String idempotencyKey,
  }) async {
    if (verifyFails != null) throw verifyFails!;
    status[id] = verifyAnswer;
    return view(id);
  }

  @override
  Future<PaymentPage> list({
    String? cursor,
    PaymentStatus? status,
    String? bookingId,
    bool refunded = false,
  }) async => const PaymentPage([], null);

  @override
  Future<Receipt> receipt(String id, {CancelToken? cancel}) =>
      throw UnimplementedError();
}

class _Sdk implements PaymentService {
  PaymentOutcome outcome = const PaymentSdkFailed('100');
  Completer<void>? gate;
  final orders = <String>[];
  int get calls => orders.length;

  @override
  Future<PaymentOutcome> pay(Payment payment) async {
    orders.add(payment.checkout!.orderId);
    await gate?.future;
    return outcome;
  }
}

class _Bookings extends Mock implements BookingRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Backend api;
  late _Sdk sdk;
  late _Bookings bookings;
  late StreamController<bool> online;
  late ProviderContainer c;

  PaymentFlow flow() => c.read(paymentFlowProvider.notifier);
  PaymentFlowState st() => c.read(paymentFlowProvider);

  void make({Duration delay = const Duration(hours: 1), int polls = 3}) {
    c = ProviderContainer(
      overrides: [
        authProvider.overrideWith(_Signed.new),
        paymentRepositoryProvider.overrideWithValue(api),
        paymentServiceProvider.overrideWithValue(sdk),
        bookingRepositoryProvider.overrideWithValue(bookings),
        paymentPollDelaysProvider.overrideWithValue(List.filled(polls, delay)),
        onlineProvider.overrideWith((ref) => online.stream),
      ],
    );
    addTearDown(c.dispose);
    c.read(paymentFlowProvider);
    c.listen(onlineProvider, (_, _) {});
  }

  Future<void> wait([int ms = 30]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<String?> stored() async =>
      (await SharedPreferences.getInstance()).getString('pending_payment_id');

  Future<void> openAndPay() async {
    await flow().open(bookingId: 'bk_1');
    await flow().pay();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = _Backend();
    sdk = _Sdk();
    bookings = _Bookings();
    online = StreamController<bool>.broadcast();
    addTearDown(online.close);
    when(() => bookings.get(any(), cancel: any(named: 'cancel'))).thenAnswer(
      (_) async => const Booking(id: 'bk_1', status: BookingStatus.confirmed),
    );
  });

  group('checkout closed as cancelled, money taken all the same', () {
    test('the payment is watched and turns to success without a tap', () async {
      sdk.outcome = const PaymentCancelled();
      make(delay: const Duration(milliseconds: 10));
      await openAndPay();
      expect(st().phase, PayPhase.ready);
      api.status['pay_1'] = PaymentStatus.succeeded; // the webhook lands
      for (var i = 0; i < 200 && st().phase != PayPhase.success; i++) {
        await wait(10);
      }
      expect(st().phase, PayPhase.success);
      expect(sdk.calls, 1);
      expect(await stored(), isNull);
    });

    test(
      'the next tap reads the status and opens no second checkout',
      () async {
        sdk.outcome = const PaymentCancelled();
        make();
        await openAndPay();
        api.status['pay_1'] = PaymentStatus.succeeded;
        await flow().pay();
        expect(st().phase, PayPhase.success);
        expect(sdk.calls, 1);
      },
    );

    test('watching is bounded and never changes a genuine cancel', () async {
      sdk.outcome = const PaymentCancelled();
      make(delay: const Duration(milliseconds: 5));
      await openAndPay();
      await wait(200);
      expect(api.gets, 4); // the read at cancel, then one per delay
      expect(st().phase, PayPhase.ready);
    });

    test('an attempt the gateway already shows is not offered again', () async {
      sdk.outcome = const PaymentCancelled();
      api.reference = 'pay_gateway';
      make();
      await openAndPay();
      expect(st().phase, PayPhase.pending);
      expect(st().canPayAgain, isFalse);
    });
  });

  group('unresolved payment', () {
    test('Pay again is not offered until it was checked again', () async {
      make();
      await openAndPay();
      expect(st().phase, PayPhase.pending);
      expect(st().canPayAgain, isFalse);
      api.getFails = const NetworkFailure(null, true);
      await flow().refresh(); // no answer: nothing was checked
      expect(st().canPayAgain, isFalse);
      api.getFails = null;
      await flow().refresh();
      expect(st().canPayAgain, isTrue);
    });

    test('the automatic checks count as checking', () async {
      make(delay: const Duration(milliseconds: 10));
      await openAndPay();
      for (var i = 0; i < 200 && !st().canPayAgain; i++) {
        await wait(10);
      }
      expect(st().canPayAgain, isTrue);
      expect(sdk.calls, 1);
    });

    test('502 on verify, then the webhook: success, one checkout', () async {
      sdk.outcome = const PaymentPaid('pay_x', 'sig');
      api.verifyFails = const ServerFailure();
      make(delay: const Duration(milliseconds: 10));
      await openAndPay();
      expect(st().phase, PayPhase.pending);
      expect(st().canPayAgain, isFalse);
      api.status['pay_1'] = PaymentStatus.succeeded;
      for (var i = 0; i < 200 && st().phase != PayPhase.success; i++) {
        await wait(10);
      }
      expect(st().phase, PayPhase.success);
      expect(sdk.calls, 1);
    });

    test('a 400 that is not a signature refusal is not "failed"', () async {
      sdk.outcome = const PaymentPaid('pay_x', 'sig');
      api.verifyFails = const ValidationFailure('x', {}, 'VALIDATION_ERROR');
      make();
      await openAndPay();
      expect(st().phase, PayPhase.pending);
      expect(st().canPayAgain, isFalse);
    });

    test('a refused signature with no readable status stays pending', () async {
      sdk.outcome = const PaymentPaid('pay_x', 'sig');
      api.verifyFails = const ValidationFailure(
        'x',
        {},
        'PAYMENT_VERIFICATION_FAILED',
      );
      api.getFails = const NetworkFailure(null, true);
      make();
      await openAndPay();
      expect(st().phase, PayPhase.pending);
    });
  });
}
