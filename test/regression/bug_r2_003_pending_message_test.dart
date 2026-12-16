// BUG-R2-003 / R2-PAY-012: "We're still confirming your last payment" must go once that payment is
// settled. Also BUG-R2-002 on screen (R2-PAY-006 / 007). Real app and router; `get` answers like
// PaymentView (no checkout).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/widgets/offline_banner.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/notifications/domain/push_service.dart';
import 'package:sevanest_customer/features/payment/data/payment_repository_mock.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';
import '../helpers/notification_fakes.dart';

const _bookingId = 'bk_2100'; // seeded in PENDING_PAYMENT
const _pendingText = "We're still confirming your last payment.";

class _Repo implements PaymentRepository {
  _Repo(this.inner);
  final PaymentRepositoryMock inner;

  /// The next `get` answers with what it saw now, only after this completes.
  Completer<void>? holdNextGet;

  Payment _view(Payment p) => Payment(
    id: p.id,
    bookingId: p.bookingId,
    status: p.status,
    amountMinor: p.amountMinor,
    receiptNumber: p.receiptNumber,
    paidAt: p.paidAt,
    createdAt: p.createdAt,
  );

  @override
  Future<Payment> start(String bookingId, {required String idempotencyKey}) =>
      inner.start(bookingId, idempotencyKey: idempotencyKey);

  @override
  Future<Payment> get(String id, {CancelToken? cancel}) async {
    final hold = holdNextGet;
    holdNextGet = null;
    final answer = _view(await inner.get(id));
    await hold?.future;
    return answer;
  }

  @override
  Future<Payment> verify(
    String id, {
    required String providerPaymentId,
    required String signature,
    required String idempotencyKey,
  }) async => _view(
    await inner.verify(
      id,
      providerPaymentId: providerPaymentId,
      signature: signature,
      idempotencyKey: idempotencyKey,
    ),
  );

  @override
  Future<PaymentPage> list({
    String? cursor,
    PaymentStatus? status,
    String? bookingId,
    bool refunded = false,
  }) => inner.list(
    cursor: cursor,
    status: status,
    bookingId: bookingId,
    refunded: refunded,
  );

  @override
  Future<Receipt> receipt(String id, {CancelToken? cancel}) =>
      inner.receipt(id);
}

class _Svc implements PaymentService {
  Completer<void>? gate;
  PaymentOutcome? outcome;
  var calls = 0;

  @override
  Future<PaymentOutcome> pay(Payment payment) async {
    calls++;
    await gate?.future;
    if (outcome != null) return outcome!;
    return PaymentPaid(
      '${PaymentRepositoryMock.fakeProviderPrefix}${payment.id}',
      'sig',
    );
  }
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}

void main() {
  late BookingRepositoryMock bookings;
  late _Repo repo;
  late _Svc svc;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    bookings = BookingRepositoryMock(
      () => const MockApiState(returningUser: true),
      now: () => testNow,
    );
    repo = _Repo(
      PaymentRepositoryMock(
        () => const MockApiState(returningUser: true),
        isPayable: bookings.isPayable,
        onPaid: bookings.markPaid,
        now: () => testNow,
      ),
    );
    svc = _Svc();
  });

  Future<DiscoverEnv> open(
    WidgetTester t,
    String route, {
    List<Duration> polls = const [],
    List<Override> extra = const [],
    PushService? push,
  }) async {
    final env = await launchDiscover(
      t,
      push: push,
      overrides: [
        bookingRepositoryProvider.overrideWithValue(bookings),
        paymentRepositoryProvider.overrideWithValue(repo),
        paymentServiceProvider.overrideWithValue(svc),
        paymentPollDelaysProvider.overrideWithValue(polls),
        ...extra,
      ],
    );
    await env.go(route);
    await settle(t);
    return env;
  }

  Finder k(String key) => find.byKey(Key(key));

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(k(key));
    await t.pump();
    await t.tap(k(key));
    await settle(t);
  }

  Future<void> resume(WidgetTester t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(t);
  }

  /// A payment whose checkout was opened before, so recovery looks at it.
  Future<Payment> stored(WidgetTester t) async {
    final p = (await t.runAsync(
      () => repo.inner.start(_bookingId, idempotencyKey: 'seed-key-0001'),
    ))!;
    SharedPreferences.setMockInitialValues({'pending_payment_id': p.id});
    return p;
  }

  Future<void> paidElsewhere(WidgetTester t, Payment p) => t.runAsync(
    () => repo.inner.verify(
      p.id,
      providerPaymentId: '${PaymentRepositoryMock.fakeProviderPrefix}x',
      signature: 's',
      idempotencyKey: 'seed-key-0002',
    ),
  );

  testWidgets('returning from the gateway onto the payment screen adds no '
      'pending message, on success or on the receipt', (t) async {
    final env = await open(t, '/bookings/$_bookingId');
    await tapKey(t, 'booking_pay_btn');
    svc.gate = Completer<void>();
    await t.ensureVisible(k('payment_pay_btn'));
    await t.tap(k('payment_pay_btn'));
    await t.pump();
    // The checkout activity closing resumes the app. The Pay button still spins, so pump.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text(_pendingText), findsNothing);
    svc.gate!.complete();
    await settle(t);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text(_pendingText), findsNothing);
    await tapKey(t, 'payment_receipt_btn');
    expect(env.where, startsWith('/transactions/'));
    expect(find.text(_pendingText), findsNothing);
  });

  testWidgets('a genuine pending message goes away once that payment is paid', (
    t,
  ) async {
    final p = await stored(t);
    final env = await open(t, '/home');
    expect(find.byType(SnackBar), findsOneWidget);
    await paidElsewhere(t, p);
    await env.go('/payments/${p.id}');
    await settle(t);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text(_pendingText), findsNothing);
  });

  testWidgets('recovery itself removes the message when it finds it settled', (
    t,
  ) async {
    final p = await stored(t);
    await open(t, '/home');
    expect(find.byType(SnackBar), findsOneWidget);
    await paidElsewhere(t, p);
    await resume(t);
    expect(find.text(_pendingText), findsNothing);
    expect(find.text('Your payment was received.'), findsOneWidget);
  });

  testWidgets('a slow recovery answer cannot show after the payment settled', (
    t,
  ) async {
    final p = await stored(t);
    final env = await open(t, '/home');
    ScaffoldMessenger.of(
      t.element(find.byType(Scaffold).first),
    ).removeCurrentSnackBar();
    await settle(t);
    final hold = repo.holdNextGet = Completer<void>();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(); // recovery's read is in flight, holding "pending"
    await paidElsewhere(t, p);
    await env.go('/payments/${p.id}');
    await settle(t);
    env.unawaitedPush('/transactions/${p.id}');
    await settle(t);
    hold.complete();
    await settle(t);
    expect(find.text(_pendingText), findsNothing);
  });

  testWidgets('R2-PAY-007: Pay again is still there after the polls', (
    t,
  ) async {
    svc.outcome = const PaymentSdkFailed('100');
    await open(
      t,
      '/payments/new?bookingId=$_bookingId',
      polls: List.filled(3, const Duration(seconds: 2)),
    );
    await tapKey(t, 'payment_pay_btn');
    await t.pump(const Duration(seconds: 30));
    await settle(t);
    expect(k('payment_pay_again_btn'), findsOneWidget);
    await tapKey(t, 'payment_refresh_btn');
    expect(k('payment_pay_again_btn'), findsOneWidget);
  });

  testWidgets('R2-PAY-006: Pay while offline says so and stays payable', (
    t,
  ) async {
    await open(
      t,
      '/payments/new?bookingId=$_bookingId',
      extra: [onlineProvider.overrideWith((ref) => Stream.value(false))],
    );
    await tapKey(t, 'payment_pay_btn');
    expect(svc.calls, 0);
    expect(k('payment_pay_btn'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('the Home and booking banners clear once it is paid', (t) async {
    final p = await stored(t);
    final env = await open(t, '/bookings/$_bookingId');
    expect(k('pending_payment_banner'), findsOneWidget);
    await paidElsewhere(t, p);
    await env.go('/payments/${p.id}');
    await settle(t);
    await tapKey(t, 'payment_view_booking_btn');
    expect(k('pending_payment_banner'), findsNothing);
    GoRouter.of(t.element(find.byType(Scaffold).first)).go('/home');
    await settle(t);
    expect(k('pending_payment_banner'), findsNothing);
  });

  testWidgets(
    'a connection drop keeps the app hosts, and the message still goes',
    (t) async {
      final online = StreamController<bool>.broadcast();
      addTearDown(online.close);
      final p = await stored(t);
      final push = FakePushService(state: PushPermission.granted);
      final env = await open(
        t,
        '/home',
        push: push,
        extra: [onlineProvider.overrideWith((ref) => online.stream)],
      );
      expect(find.byType(SnackBar), findsOneWidget);
      for (final up in [false, true]) {
        online.add(up);
        await settle(t);
      }
      expect(push.startCalls, 1); // not started again
      await paidElsewhere(t, p);
      await env.go('/payments/${p.id}');
      await settle(t);
      expect(find.text(_pendingText), findsNothing);
    },
  );

  testWidgets('an unrelated snackbar is left alone', (t) async {
    final p = await stored(t);
    final env = await open(t, '/home');
    final messenger = ScaffoldMessenger.of(
      t.element(find.byType(Scaffold).first),
    );
    messenger.removeCurrentSnackBar();
    await settle(t);
    messenger.showSnackBar(
      const SnackBar(content: Text('Unrelated'), duration: Duration(hours: 1)),
    );
    await settle(t);
    await paidElsewhere(t, p);
    env.unawaitedPush('/payments/${p.id}');
    await settle(t);
    expect(find.text('Unrelated'), findsWidgets);
  });
}
