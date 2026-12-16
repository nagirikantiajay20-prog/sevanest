// BUG-R2-002 / R2-PAY-006, 007, 008: payment retry and recovery, with the deployed API's shapes.
// `POST /payments` answers CreatePaymentResponse (with `checkout`); `GET /payments/{id}` and
// `/verify` answer PaymentView, which has no `checkout` (docs/backend_openapi_2026-10-13.json).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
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
  bool payAgainShown() => st().canPayAgain; // what the screen's button follows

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

  Future<void> network(bool up) async {
    online.add(up);
    await wait();
  }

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

  group('R2-PAY-007: Pay again stays', () {
    test('across several polls that carry no checkout', () async {
      make(delay: const Duration(milliseconds: 10));
      await openAndPay();
      // Wait for the polls themselves: a loaded machine fires timers late.
      for (var i = 0; i < 200 && api.gets < 3; i++) {
        await wait(10);
      }
      expect(api.gets, greaterThanOrEqualTo(3));
      expect(payAgainShown(), isTrue);
      // Polling never creates or re-reads an order.
      expect(api.started, ['bk_1']);
    });

    test('after Check again, app resume and reconnect', () async {
      make();
      await openAndPay();
      await flow().refresh();
      expect(payAgainShown(), isTrue);
      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await wait();
      expect(payAgainShown(), isTrue);
      await network(false);
      await network(true);
      expect(payAgainShown(), isTrue);
    });

    test('after an app restart, from the booking', () async {
      SharedPreferences.setMockInitialValues({'pending_payment_id': 'pay_1'});
      make(delay: const Duration(milliseconds: 10));
      await flow().open(bookingId: 'bk_1');
      await wait(100);
      expect(payAgainShown(), isTrue);
    });

    test('after an app restart, from the payment id', () async {
      SharedPreferences.setMockInitialValues({'pending_payment_id': 'pay_1'});
      make(delay: const Duration(milliseconds: 10));
      await flow().open(paymentId: 'pay_1');
      await wait(100);
      expect(payAgainShown(), isTrue);
      expect(api.started, ['bk_1']); // the checkout is reacquired once
    });

    test('an open payment never taken to the checkout is payable', () async {
      make();
      await flow().open(paymentId: 'pay_1');
      expect(st().phase, PayPhase.ready);
      expect(st().payment!.canPay, isTrue);
    });

    test('Pay again reuses the same order', () async {
      make();
      await openAndPay();
      await flow().refresh(); // Pay again follows a status check
      flow().payAgain();
      await flow().pay();
      expect(sdk.orders, ['order_pay_1', 'order_pay_1']);
      expect(api.started, ['bk_1']);
    });

    test('a booking that is no longer payable gets no retry', () async {
      SharedPreferences.setMockInitialValues({'pending_payment_id': 'pay_1'});
      api.startFails = const ConflictFailure('no', 'BOOKING_NOT_PAYABLE');
      make();
      await flow().open(paymentId: 'pay_1');
      expect(st().phase, PayPhase.pending);
      expect(payAgainShown(), isFalse);
    });
  });

  group('R2-PAY-008: cancel and decline', () {
    test('cancelled checkout returns to the Pay button', () async {
      sdk.outcome = const PaymentCancelled();
      make();
      await openAndPay();
      expect(st().phase, PayPhase.ready);
      expect(st().payment!.canPay, isTrue);
      expect(st().notice, PayNotice.cancelled);
      expect(await stored(), isNull);
    });

    test('declined with the backend still PENDING offers Pay again', () async {
      make();
      await openAndPay();
      expect(st().phase, PayPhase.pending);
      expect(payAgainShown(), isFalse); // not before the status was checked
      await flow().refresh();
      expect(payAgainShown(), isTrue);
    });

    test('declined and FAILED by the backend: retry', () async {
      make();
      await flow().open(bookingId: 'bk_1');
      api.status['pay_1'] = PaymentStatus.failed;
      await flow().pay();
      expect(st().phase, PayPhase.failed);
      expect(await stored(), isNull);
    });
  });

  group('R2-PAY-006: offline', () {
    test('known offline: the checkout is not opened, nothing stored', () async {
      make();
      await flow().open(bookingId: 'bk_1');
      await network(false);
      await flow().pay();
      expect(sdk.calls, 0);
      expect(st().phase, PayPhase.ready);
      expect(st().notice, PayNotice.offline);
      expect(await stored(), isNull);

      await network(true);
      expect(sdk.calls, 0); // never opened by itself
      await flow().pay();
      expect(sdk.calls, 1);
    });

    test('connection lost inside the checkout: Pay again on return', () async {
      make();
      await flow().open(bookingId: 'bk_1');
      sdk.gate = Completer<void>();
      final paying = flow().pay();
      await wait();
      await network(false);
      api.getFails = const NetworkFailure();
      sdk.gate!.complete();
      await paying;
      expect(st().phase, PayPhase.pending);
      expect(st().offline, isTrue);

      api.getFails = null;
      await network(true);
      expect(st().offline, isFalse);
      expect(payAgainShown(), isTrue);
      expect(sdk.calls, 1);
    });
  });

  group('SDK success awaiting verification: never pay again', () {
    test('verification lost, then polls', () async {
      sdk.outcome = const PaymentPaid('pay_gw', 'sig');
      api.verifyFails = const NetworkFailure(null, true);
      make(delay: const Duration(milliseconds: 10));
      await openAndPay();
      await wait(100);
      expect(st().phase, PayPhase.pending);
      expect(payAgainShown(), isFalse);
      flow().payAgain();
      await flow().pay();
      expect(sdk.calls, 1);
    });

    test('screen reopened in the same run', () async {
      sdk.outcome = const PaymentPaid('pay_gw', 'sig');
      api.verifyAnswer = PaymentStatus.pending;
      make();
      await openAndPay();
      await flow().open(paymentId: 'pay_1');
      expect(st().phase, PayPhase.pending);
      expect(payAgainShown(), isFalse);
    });

    test('app restarted', () async {
      sdk.outcome = const PaymentPaid('pay_gw', 'sig');
      api.verifyAnswer = PaymentStatus.pending;
      make();
      await openAndPay();
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys()) {
        expect(prefs.get(k).toString(), isNot(contains('sig')));
      }
      make(); // a new run: memory is gone, the stored record stays
      await flow().open(bookingId: 'bk_1');
      expect(st().phase, PayPhase.pending);
      expect(payAgainShown(), isFalse);
    });
  });

  group('races and isolation', () {
    test('a late poll cannot overwrite a retry in progress', () async {
      make();
      await openAndPay();
      await flow().refresh(); // Pay again follows a status check
      api.getGate = Completer<void>();
      final late = flow().refresh(); // poll in flight
      await wait();
      flow().payAgain();
      sdk.gate = Completer<void>();
      final paying = flow().pay();
      await wait();
      api.getGate!.complete();
      await late;
      expect(st().phase, PayPhase.paying);
      api.getGate = null;
      sdk.gate!.complete();
      await paying;
      expect(sdk.calls, 2);
    });

    test('a late poll for one payment cannot show on another', () async {
      make();
      await openAndPay();
      api.getGate = Completer<void>();
      final late = flow().refresh();
      await wait();
      final other = flow().open(bookingId: 'bk_2');
      await other;
      api.getGate!.complete();
      await late;
      expect(st().payment!.id, 'pay_2');
      expect(st().payment!.checkout!.orderId, 'order_pay_2');
    });

    test(
      'after Pay again, a payment already settled is not paid again',
      () async {
        make();
        await openAndPay();
        await flow().refresh(); // unpaid at that moment
        api.status['pay_1'] = PaymentStatus.succeeded;
        flow().payAgain();
        await flow().pay();
        expect(sdk.calls, 1);
        expect(st().phase, PayPhase.success);
      },
    );

    test('rapid Pay again taps open one checkout', () async {
      make();
      await openAndPay();
      await flow().refresh();
      flow().payAgain();
      flow().payAgain();
      sdk.gate = Completer<void>();
      final taps = [flow().pay(), flow().pay(), flow().pay()];
      await wait();
      sdk.gate!.complete();
      await Future.wait(taps);
      expect(sdk.calls, 2);
    });

    test(
      'a poll finishing after the flow is disposed does not throw',
      () async {
        make(delay: const Duration(milliseconds: 1));
        await openAndPay();
        api.getGate = Completer<void>();
        final late = flow().refresh();
        await wait();
        c.invalidate(paymentFlowProvider);
        api.getGate!.complete();
        await late;
      },
    );

    test('a payment reported paid during logout is still remembered', () async {
      sdk.outcome = const PaymentPaid('pay_gw', 'sig');
      make();
      await flow().open(bookingId: 'bk_1');
      sdk.gate = Completer<void>();
      final paying = flow().pay();
      await wait();
      (c.read(authProvider.notifier) as _Signed).end();
      sdk.gate!.complete();
      await paying;
      final store = c.read(pendingPaymentStoreProvider);
      expect(await store.wasReportedPaid('pay_1'), isTrue);
    });

    test('signing out drops the checkout held in memory', () async {
      make();
      await openAndPay();
      (c.read(authProvider.notifier) as _Signed).end();
      await wait();
      expect(st().payment, isNull);
      expect(st().phase, PayPhase.loading);
    });
  });
}
