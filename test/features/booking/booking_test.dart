// Module 08: bookings list, detail (actions, timeline, resume), cancel sheet, confirm worker.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/domain/worker_change.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/account_providers.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}

/// The seeded booking mock with counters and failure hooks.
class _Spy implements BookingRepository {
  _Spy({bool returning = true})
    : inner = BookingRepositoryMock(
        () => MockApiState(returningUser: returning),
        now: () => testNow,
      );
  final BookingRepositoryMock inner;
  var getCalls = 0;
  var cancelCalls = 0;
  var confirmCalls = 0;
  var reopenCalls = 0;
  Object? reopenFails;
  Object? findFails;
  var loseFindAnswer = false;
  final findKeys = <String>[];
  WorkerChangeInput? lastInput;
  String? lastReason;
  DateTime? lastStart;
  Object? confirmFails;

  /// Confirm succeeds server-side but the answer is lost.
  bool loseConfirmAnswer = false;
  Object? cancelFails;
  Object? listFails;
  Completer<void>? gate;
  Booking? forced;

  @override
  Future<Booking> create(BookingRequest r, {required String idempotencyKey}) =>
      inner.create(r, idempotencyKey: idempotencyKey);

  @override
  Future<BookingPage> list({String? cursor}) async {
    final f = listFails;
    if (f != null) throw f;
    return inner.list(cursor: cursor);
  }

  @override
  Future<Booking> get(String id, {CancelToken? cancel}) async {
    getCalls++;
    return forced ?? await inner.get(id, cancel: cancel);
  }

  @override
  Future<Booking> schedule(String id, InterviewType type, DateTime at) =>
      inner.schedule(id, type, at);

  @override
  Future<Booking> interviewComplete(String id, {String? note}) =>
      inner.interviewComplete(id, note: note);

  @override
  Future<Booking> confirmWorker(String id, DateTime startDate) async {
    confirmCalls++;
    lastStart = startDate;
    await gate?.future;
    final f = confirmFails;
    if (f != null) throw f;
    final b = await inner.confirmWorker(id, startDate);
    if (loseConfirmAnswer) throw const NetworkFailure();
    return b;
  }

  @override
  Future<Booking> reopenMatching(String id) async {
    reopenCalls++;
    final f = reopenFails;
    if (f != null) throw f;
    return inner.reopenMatching(id);
  }

  @override
  Future<void> startService(String id, {required String idempotencyKey}) =>
      inner.startService(id, idempotencyKey: idempotencyKey);

  @override
  Future<void> completeService(String id, {required String idempotencyKey}) =>
      inner.completeService(id, idempotencyKey: idempotencyKey);

  @override
  Future<FindAnotherResult> findAnotherWorker(
    String id, {
    required WorkerChangeInput input,
    required String idempotencyKey,
  }) async {
    reopenCalls++;
    findKeys.add(idempotencyKey);
    lastInput = input;
    final f = findFails;
    if (f != null) throw f;
    final r = await inner.findAnotherWorker(
      id,
      input: input,
      idempotencyKey: idempotencyKey,
    );
    if (loseFindAnswer) throw const NetworkFailure(null, true);
    return r;
  }

  @override
  Future<Booking> rebook(String bookingId, {DateTime? startDate}) =>
      inner.rebook(bookingId, startDate: startDate);

  @override
  Future<BookingPage> history(HistoryFilter filter, {String? cursor}) =>
      inner.history(filter, cursor: cursor);

  @override
  Future<HistorySummary> historySummary(HistoryFilter filter) =>
      inner.historySummary(filter);

  @override
  Future<Booking> cancel(String id, String reason) async {
    cancelCalls++;
    lastReason = reason;
    final f = cancelFails;
    if (f != null) throw f;
    return inner.cancel(id, reason);
  }
}

void main() {
  dedupeTimelineTests();
  noopTimelineTests();
  Future<DiscoverEnv> open(
    WidgetTester t, {
    required String route,
    _Spy? spy,
    bool returning = true,
  }) async {
    final s = spy ?? _Spy(returning: returning);
    final env = await launchDiscover(
      t,
      overrides: [bookingRepositoryProvider.overrideWithValue(s)],
    );
    env.stepsOneToThree(EngagementType.fullTime);
    // Tall enough that worker-name cards don't push later ones out of the lazy list.
    t.view.physicalSize = const Size(1170, 3600);
    await env.go(route);
    await settle(t);
    return env;
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pump();
    await t.tap(find.byKey(Key(key)));
    await settle(t);
  }

  group('list (8.2)', () {
    testWidgets('Current shows live bookings, Past the finished ones', (
      t,
    ) async {
      final env = await open(t, route: '/home');
      await tapKey(t, 'nav_bookings');
      expect(env.where, '/bookings');
      expect(find.byKey(const Key('booking_card_bk_2048')), findsOneWidget);
      expect(find.byKey(const Key('booking_card_iv_301')), findsOneWidget);
      expect(
        find.byKey(const Key('booking_card_worker_bk_2048')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('booking_card_bk_1900')), findsNothing);
      await tapKey(t, 'bookings_tab_past');
      expect(find.byKey(const Key('booking_card_bk_1900')), findsOneWidget);
      expect(find.byKey(const Key('booking_card_bk_1800')), findsOneWidget);
      expect(find.byKey(const Key('booking_card_bk_2048')), findsNothing);
    });

    testWidgets('a card opens its booking', (t) async {
      final env = await open(t, route: '/home');
      await tapKey(t, 'nav_bookings');
      await tapKey(t, 'booking_card_bk_2048');
      expect(env.where, '/bookings/bk_2048');
    });

    testWidgets('pending payment shows Complete payment, which opens payment', (
      t,
    ) async {
      final env = await open(t, route: '/home');
      await tapKey(t, 'nav_bookings');
      expect(
        find.byKey(const Key('booking_card_pay_btn_bk_2100')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('booking_card_pay_btn_bk_2048')),
        findsNothing,
      );
      await tapKey(t, 'booking_card_pay_btn_bk_2100');
      expect(env.where, '/payments/new');
    });

    testWidgets('BOOK-13 empty Current: message and CTA', (t) async {
      final env = await open(t, route: '/home', returning: false);
      await tapKey(t, 'nav_bookings');
      expect(find.text('No current bookings'), findsOneWidget);
      await tapKey(t, 'bookings_empty_find_btn');
      expect(env.where, '/discover/category');
    });

    testWidgets('error shows Retry', (t) async {
      final spy = _Spy()..listFails = const ServerFailure();
      await open(t, route: '/home', spy: spy);
      await tapKey(t, 'nav_bookings');
      expect(find.byKey(const Key('error_retry_btn')), findsOneWidget);
      spy.listFails = null;
      await tapKey(t, 'error_retry_btn');
      expect(find.byKey(const Key('booking_card_bk_2048')), findsOneWidget);
    });
  });

  group('detail (8.3)', () {
    // BOOK-10: every state shows exactly the buttons its actions allow.
    const keys = {
      BookingAction.pay: 'booking_pay_btn',
      BookingAction.confirmWorker: 'booking_confirm_worker_btn',
      BookingAction.viewService: 'booking_view_service_btn',
      BookingAction.rate: 'booking_rate_btn',
      BookingAction.replace: 'booking_replace_btn',
      BookingAction.cancel: 'booking_cancel_btn',
      BookingAction.receipt: 'booking_receipt_btn',
    };
    final cases = {
      'bk_2100': BookingStatus.pendingPayment,
      'bk_2048': BookingStatus.active,
      'bk_1900': BookingStatus.completed,
      'bk_1800': BookingStatus.cancelled,
      'iv_302': BookingStatus.interviewTrialCompleted,
    };
    for (final c in cases.entries) {
      testWidgets('BOOK-10 ${c.value.name}: buttons match the actions', (
        t,
      ) async {
        await open(t, route: '/bookings/${c.key}');
        final allowed = derivedBookingActions(c.value);
        for (final e in keys.entries) {
          expect(
            find.byKey(Key(e.value)),
            allowed.contains(e.key) ? findsOneWidget : findsNothing,
            reason: '${c.value.name} / ${e.key.name}',
          );
        }
        expect(find.byKey(const Key('booking_support_btn')), findsOneWidget);
      });
    }

    testWidgets('service and receipt links are independent of mutations', (
      t,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'ACTIVE',
          'paymentId': 'pay_1900',
          'allowedActions': <String>[],
        });
      final env = await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.byKey(const Key('booking_view_service_btn')), findsOneWidget);
      expect(find.byKey(const Key('booking_replace_btn')), findsNothing);
      await tapKey(t, 'booking_receipt_btn');
      expect(env.where, '/transactions/pay_1900');
    });

    testWidgets(
      'Cancelled booking retains the refund receipt without claiming Paid',
      (t) async {
        final spy = _Spy()
          ..forced = Booking.fromJson({
            'id': 'bk_x',
            'status': 'CANCELLED',
            'paymentId': 'pay_1900',
            'allowedActions': <String>[],
          });
        final env = await open(t, route: '/bookings/bk_x', spy: spy);
        expect(find.text('Receipt available'), findsOneWidget);
        expect(find.text('Paid'), findsNothing);
        expect(find.byKey(const Key('booking_view_service_btn')), findsNothing);
        await tapKey(t, 'booking_receipt_btn');
        expect(env.where, '/transactions/pay_1900');
      },
    );

    test('explicit null paymentId suppresses the legacy receipt action', () {
      final booking = Booking.fromJson({
        'id': 'bk_x',
        'status': 'CONFIRMED',
        'paymentId': null,
      })!;
      expect(booking.canViewReceipt, isFalse);
    });

    testWidgets('a backend allowedActions list overrides the derived one', (
      t,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'ACTIVE',
          'allowedActions': ['rate'],
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.byKey(const Key('booking_rate_btn')), findsOneWidget);
      expect(find.byKey(const Key('booking_replace_btn')), findsNothing);
    });

    testWidgets('status chip and plain-language line', (t) async {
      await open(t, route: '/bookings/bk_2100');
      expect(find.text('Payment due'), findsWidgets);
      expect(
        find.text('Pay the booking fee to confirm this booking'),
        findsOneWidget,
      );
    });

    testWidgets('BOOK-15 unknown status renders as Updated', (t) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({'id': 'bk_x', 'status': 'BRAND_NEW'});
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.text('Updated'), findsWidgets);
      expect(find.text('Status updated'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('BOOK-11 timeline: backend events, unknown ones read Updated', (
      t,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'ACTIVE',
          'timeline': [
            {'status': 'NEW_REQUEST', 'at': '2026-10-01T10:00:00Z'},
            {'status': 'WHATEVER', 'at': '2026-10-02T10:00:00Z'},
            {'status': 'ACTIVE', 'at': '2026-10-03T10:00:00Z'},
          ],
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.text('Request received'), findsOneWidget);
      expect(find.text('Updated'), findsWidgets);
    });

    testWidgets('deployed timeline {from,to,at}; scheduled shows the time and '
        'only a reschedule button', (t) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'INTERVIEW_TRIAL_SCHEDULED',
          'workerId': 'w1',
          'scheduleType': 'INTERVIEW',
          'scheduledAt': '2026-11-03T10:00:00',
          'timeline': [
            {'from': null, 'to': 'NEW_REQUEST', 'at': '2026-10-01T10:00:00'},
            {
              'from': 'NEW_REQUEST',
              'to': 'MATCHED',
              'at': '2026-10-02T10:00:00',
            },
            {
              'from': 'MATCHED',
              'to': 'INTERVIEW_TRIAL_SCHEDULED',
              'at': '2026-10-03T10:00:00',
            },
          ],
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.text('Updated'), findsNothing);
      expect(find.text('Request received'), findsOneWidget);
      expect(find.byKey(const Key('booking_schedule_btn')), findsNothing);
      expect(find.byKey(const Key('booking_interview_btn')), findsOneWidget);
      expect(find.byKey(const Key('booking_reschedule_btn')), findsOneWidget);
    });

    testWidgets('no backend events: the happy path with the current step', (
      t,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'PENDING_PAYMENT',
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.text('Request received'), findsOneWidget);
      expect(find.text('Interview done'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    });

    testWidgets('worker card, support and pay open their screens', (t) async {
      final env = await open(t, route: '/bookings/bk_2100');
      await tapKey(t, 'booking_pay_btn');
      expect(env.where, '/payments/new');
      GoRouter.of(t.element(find.byType(Scaffold).first)).pop();
      await settle(t);
      expect(env.where, '/bookings/bk_2100');
      await tapKey(t, 'booking_support_btn');
      expect(env.where, '/support/new');
      GoRouter.of(t.element(find.byType(Scaffold).first)).pop();
      await settle(t);
      await tapKey(t, 'booking_worker_card');
      expect(env.where, '/workers/cook-8');
    });

    testWidgets('Confirm this worker opens the confirmation', (t) async {
      final env = await open(t, route: '/bookings/iv_302');
      await tapKey(t, 'booking_confirm_worker_btn');
      expect(env.where, '/bookings/confirm');
    });

    testWidgets(
      'interview done: Confirm, Find another and Cancel, no replacement',
      (t) async {
        await open(t, route: '/bookings/iv_302');
        expect(
          find.byKey(const Key('booking_confirm_worker_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('booking_reopen_matching_btn')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('booking_cancel_btn')), findsOneWidget);
        expect(find.byKey(const Key('booking_replace_btn')), findsNothing);
      },
    );

    testWidgets('a backend replace on a non-ACTIVE booking is not offered', (
      t,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': 'INTERVIEW_TRIAL_COMPLETED',
          'allowedActions': ['replace', 'confirm-worker', 'reopen-matching'],
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
      expect(find.byKey(const Key('booking_replace_btn')), findsNothing);
      expect(
        find.byKey(const Key('booking_reopen_matching_btn')),
        findsOneWidget,
      );
      final confirmed = Booking.fromJson({
        'id': 'b',
        'status': 'CONFIRMED',
        'allowedActions': ['replace'],
      })!;
      expect(confirmed.actions, isNot(contains(BookingAction.replace)));
      final active = Booking.fromJson({
        'id': 'b',
        'status': 'ACTIVE',
        'workerId': 'w1',
        'allowedActions': ['replace'],
      })!;
      expect(active.actions, contains(BookingAction.replace));
    });

    Future<void> pickReason(WidgetTester t, String code) async {
      await tapKey(t, 'booking_reopen_matching_btn');
      await tapKey(t, 'worker_change_reason_$code');
    }

    bool findEnabled(WidgetTester t) =>
        t
            .widget<FilledButton>(
              find.byKey(const Key('find_another_submit_btn')),
            )
            .onPressed !=
        null;

    testWidgets(
      'Find another: reason required, one request, original REPLACED, successor NEW_REQUEST',
      (t) async {
        final spy = _Spy();
        final env = await open(t, route: '/bookings/iv_302', spy: spy);
        await tapKey(t, 'booking_reopen_matching_btn');
        expect(spy.reopenCalls, 0);
        expect(findEnabled(t), isFalse); // no reason yet
        await tapKey(t, 'worker_change_reason_ATTENDANCE');
        expect(findEnabled(t), isTrue);
        await tapKey(t, 'find_another_submit_btn');
        expect(spy.reopenCalls, 1);
        expect(spy.lastInput?.reasonCode, 'ATTENDANCE');
        expect(spy.lastInput?.reason, isNull);
        expect(spy.lastInput?.notes, isNull);
        expect(env.where, '/bookings/bk_401');
        final original = (await t.runAsync(() => spy.inner.get('iv_302')))!;
        expect(original.status, BookingStatus.replaced);
        expect(original.workerId, 'cook-5'); // worker kept
        expect(
          original.timeline.map((e) => e.status),
          contains(BookingStatus.interviewTrialCompleted),
        ); // history kept
        final successor = (await t.runAsync(() => spy.inner.get('bk_401')))!;
        expect(successor.status, BookingStatus.newRequest);
        expect(successor.workerId, isNull);
        expect(successor.previousBookingId, 'iv_302');
      },
    );

    testWidgets('Find another: OTHER needs a description; text is trimmed', (
      t,
    ) async {
      final spy = _Spy();
      await open(t, route: '/bookings/iv_302', spy: spy);
      await pickReason(t, 'OTHER');
      expect(findEnabled(t), isFalse);
      await t.enterText(
        find.byKey(const Key('worker_change_reason_field')),
        '   ',
      );
      await t.pump();
      expect(findEnabled(t), isFalse);
      await t.enterText(
        find.byKey(const Key('worker_change_reason_field')),
        '  Left early  ',
      );
      await t.enterText(
        find.byKey(const Key('replacement_notes_field')),
        ' n ',
      );
      await t.pump();
      expect(findEnabled(t), isTrue);
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.lastInput?.reasonCode, 'OTHER');
      expect(spy.lastInput?.reason, 'Left early');
      expect(spy.lastInput?.notes, 'n');
    });

    testWidgets('Find another: cancelling the sheet sends nothing', (t) async {
      final spy = _Spy();
      final env = await open(t, route: '/bookings/iv_302', spy: spy);
      await tapKey(t, 'booking_reopen_matching_btn');
      await tapKey(t, 'find_another_cancel_btn');
      expect(spy.reopenCalls, 0);
      expect(env.where, '/bookings/iv_302');
    });

    testWidgets(
      'Find another: timeout is "not confirmed", stays, retry reuses the key',
      (t) async {
        final spy = _Spy()..findFails = const NetworkFailure(null, true);
        final env = await open(t, route: '/bookings/iv_302', spy: spy);
        await pickReason(t, 'ATTENDANCE');
        await tapKey(t, 'find_another_submit_btn');
        expect(find.textContaining("couldn't confirm"), findsOneWidget);
        expect(env.where, '/bookings/iv_302');
        spy.findFails = null;
        await tapKey(t, 'find_another_submit_btn');
        expect(spy.findKeys.length, 2);
        expect(spy.findKeys[0], spy.findKeys[1]);
        expect(env.where, '/bookings/bk_401');
      },
    );

    testWidgets('Find another: a changed form gets a new key', (t) async {
      final spy = _Spy()..findFails = const NetworkFailure(null, true);
      await open(t, route: '/bookings/iv_302', spy: spy);
      await pickReason(t, 'ATTENDANCE');
      await tapKey(t, 'find_another_submit_btn');
      spy.findFails = null;
      await tapKey(t, 'worker_change_reason_BEHAVIOUR');
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.findKeys[0], isNot(spy.findKeys[1]));
    });

    testWidgets('Find another: lost answer, server already replaced it', (
      t,
    ) async {
      final spy = _Spy()..loseFindAnswer = true;
      final env = await open(t, route: '/bookings/iv_302', spy: spy);
      await pickReason(t, 'ATTENDANCE');
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.reopenCalls, 1); // not resent blindly
      expect(find.byKey(const Key('find_another_submit_btn')), findsNothing);
      expect(env.where, startsWith('/bookings'));
    });

    testWidgets('Find another: REPLACEMENT_REASON_DISABLED clears the pick', (
      t,
    ) async {
      final spy = _Spy()
        ..findFails = const ValidationFailure(
          'x',
          {},
          'REPLACEMENT_REASON_DISABLED',
        );
      await open(t, route: '/bookings/iv_302', spy: spy);
      await pickReason(t, 'ATTENDANCE');
      await tapKey(t, 'find_another_submit_btn');
      expect(find.textContaining('no longer available'), findsOneWidget);
      expect(findEnabled(t), isFalse);
    });

    // Each refusal keeps the sheet open, shows one message and lets the customer retry.
    Future<_Spy> refused(WidgetTester t, Object failure) async {
      final spy = _Spy()..findFails = failure;
      await open(t, route: '/bookings/iv_302', spy: spy);
      await pickReason(t, 'ATTENDANCE');
      await tapKey(t, 'find_another_submit_btn');
      expect(find.byKey(const Key('find_another_error')), findsOneWidget);
      expect(find.byKey(const Key('find_another_submit_btn')), findsOneWidget);
      expect(findEnabled(t), isTrue); // sending flag reset, retry possible
      return spy;
    }

    testWidgets(
      'Find another: IDEMPOTENCY_KEY_REUSED says it changed, new key',
      (t) async {
        final spy = await refused(
          t,
          const ValidationFailure('x', {}, 'IDEMPOTENCY_KEY_REUSED'),
        );
        expect(
          find.textContaining('changed since it was first sent'),
          findsOneWidget,
        );
        spy.findFails = null;
        await tapKey(t, 'find_another_submit_btn');
        expect(spy.findKeys[0], isNot(spy.findKeys[1]));
      },
    );

    testWidgets('Find another: other 422 shows a safe message, new key', (
      t,
    ) async {
      final spy = await refused(
        t,
        const ValidationFailure('Please review the details', {}, 'OTHER_CODE'),
      );
      expect(find.text('Please review the details'), findsOneWidget);
      spy.findFails = null;
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.findKeys[0], isNot(spy.findKeys[1]));
    });

    testWidgets('Find another: IDEMPOTENCY_IN_PROGRESS waits, same key', (
      t,
    ) async {
      final spy = await refused(
        t,
        const ConflictFailure('x', 'IDEMPOTENCY_IN_PROGRESS'),
      );
      expect(find.textContaining('still being processed'), findsOneWidget);
      spy.findFails = null;
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.findKeys[0], spy.findKeys[1]);
    });

    testWidgets('Find another: offline says nothing was sent, same key', (
      t,
    ) async {
      final spy = await refused(t, const NetworkFailure(null, false, true));
      expect(find.textContaining('nothing was sent'), findsOneWidget);
      expect(find.textContaining("couldn't confirm"), findsNothing);
      spy.findFails = null;
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.findKeys[0], spy.findKeys[1]);
    });

    testWidgets(
      'Find another: unknown error is checked, then "not confirmed"',
      (t) async {
        final spy = await refused(t, const UnknownFailure());
        expect(find.textContaining("couldn't confirm"), findsOneWidget);
        spy.findFails = null;
        await tapKey(t, 'find_another_submit_btn');
        expect(spy.findKeys[0], spy.findKeys[1]);
      },
    );

    testWidgets('Find another: a server error shows the generic message', (
      t,
    ) async {
      await refused(t, const ServerFailure('RAW 500'));
      expect(find.text('RAW 500'), findsNothing);
      expect(find.textContaining('servers are having trouble'), findsOneWidget);
    });

    testWidgets('Find another: 409 INVALID_TRANSITION refreshes, no success', (
      t,
    ) async {
      final spy = _Spy()
        ..findFails = const ConflictFailure('x', 'INVALID_TRANSITION');
      await open(t, route: '/bookings/iv_302', spy: spy);
      final before = spy.getCalls;
      await pickReason(t, 'ATTENDANCE');
      await tapKey(t, 'find_another_submit_btn');
      expect(spy.getCalls, greaterThan(before));
      expect(find.byKey(const Key('find_another_error')), findsOneWidget);
    });

    testWidgets('BOOK-14 refetches when the app resumes', (t) async {
      final spy = _Spy();
      await open(t, route: '/bookings/bk_2100', spy: spy);
      final before = spy.getCalls;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(t);
      expect(spy.getCalls, greaterThan(before));
    });

    testWidgets('unknown booking shows the error with Retry', (t) async {
      await open(t, route: '/bookings/nope');
      expect(find.byKey(const Key('error_retry_btn')), findsOneWidget);
    });
  });

  group('cancel sheet (8.4)', () {
    testWidgets('BOOK-12 reason required; confirm calls the API once', (
      t,
    ) async {
      final spy = _Spy();
      await open(t, route: '/bookings/bk_2100', spy: spy);
      await tapKey(t, 'booking_cancel_btn');
      final confirm = find.byKey(const Key('cancel_confirm_btn'));
      expect(t.widget<FilledButton>(confirm).onPressed, isNull);
      await tapKey(t, 'cancel_reason_1');
      await t.enterText(find.byKey(const Key('cancel_note_field')), 'Moving');
      await t.pump();
      await tapKey(t, 'cancel_confirm_btn');
      expect(spy.cancelCalls, 1);
      expect(spy.lastReason, 'My plans changed: Moving');
      expect(find.byKey(const Key('cancel_confirm_btn')), findsNothing);
      expect(find.text('Cancellation requested'), findsOneWidget);
      expect(find.text('Cancelled'), findsWidgets); // detail refetched
      expect(find.byKey(const Key('booking_cancel_btn')), findsNothing);
    });

    testWidgets('Keep booking closes the sheet and changes nothing', (t) async {
      final spy = _Spy();
      await open(t, route: '/bookings/bk_2100', spy: spy);
      await tapKey(t, 'booking_cancel_btn');
      await tapKey(t, 'cancel_dismiss_btn');
      expect(spy.cancelCalls, 0);
      expect(find.byKey(const Key('booking_cancel_btn')), findsOneWidget);
    });

    testWidgets('a failure stays in the sheet with the reason kept', (t) async {
      final spy = _Spy()..cancelFails = const ServerFailure();
      await open(t, route: '/bookings/bk_2100', spy: spy);
      await tapKey(t, 'booking_cancel_btn');
      await tapKey(t, 'cancel_reason_0');
      await tapKey(t, 'cancel_confirm_btn');
      expect(find.byKey(const Key('cancel_error')), findsOneWidget);
      expect(find.byKey(const Key('cancel_confirm_btn')), findsOneWidget);
      spy.cancelFails = null;
      await tapKey(t, 'cancel_confirm_btn');
      expect(find.byKey(const Key('cancel_confirm_btn')), findsNothing);
      expect(spy.cancelCalls, 2);
    });
  });

  group('screen links with the live action list (R2-SVC-001)', () {
    // The values `CustomerBookingView.allowedActions` can hold (docs/openapi.json).
    Future<void> detail(
      WidgetTester t,
      String status,
      List<String> allowed,
    ) async {
      final spy = _Spy()
        ..forced = Booking.fromJson({
          'id': 'bk_x',
          'status': status,
          'allowedActions': allowed,
        });
      await open(t, route: '/bookings/bk_x', spy: spy);
    }

    Finder k(String key) => find.byKey(Key(key));

    testWidgets('ACTIVE offers View service and Receipt', (t) async {
      await detail(t, 'ACTIVE', ['report-attendance-exception']);
      expect(k('booking_view_service_btn'), findsOneWidget);
      expect(k('booking_receipt_btn'), findsOneWidget);
      expect(k('booking_replace_btn'), findsNothing);
    });

    testWidgets('CONFIRMED offers Receipt and is not treated as active', (
      t,
    ) async {
      await detail(t, 'CONFIRMED', ['cancel']);
      expect(k('booking_receipt_btn'), findsOneWidget);
      expect(k('booking_cancel_btn'), findsOneWidget);
      expect(k('booking_view_service_btn'), findsNothing);
    });

    testWidgets('CANCELLED offers neither', (t) async {
      await detail(t, 'CANCELLED', []);
      expect(k('booking_receipt_btn'), findsNothing);
      expect(k('booking_view_service_btn'), findsNothing);
    });
  });

  group('cancel: refresh and policy (R2-PAY-021)', () {
    Future<void> attempt(WidgetTester t) async {
      await tapKey(t, 'booking_cancel_btn');
      await tapKey(t, 'cancel_reason_0');
      await tapKey(t, 'cancel_confirm_btn');
    }

    testWidgets('an accepted cancel re-reads payments and transactions', (
      t,
    ) async {
      final env = await open(t, route: '/bookings/bk_2100');
      var payment = 0;
      var list = 0;
      final a = env.container.listen(
        paymentProvider('pay_1900'),
        (_, n) => n is AsyncLoading || n.isRefreshing ? payment++ : null,
      );
      final b = env.container.listen(
        transactionListProvider,
        (_, n) => n is AsyncLoading || n.isRefreshing ? list++ : null,
      );
      addTearDown(a.close);
      addTearDown(b.close);
      await settle(t);
      payment = 0;
      list = 0;
      await attempt(t);
      expect(payment, greaterThan(0));
      expect(list, greaterThan(0));
    });

    testWidgets('a lost answer re-reads the booking once the sheet closes', (
      t,
    ) async {
      final spy = _Spy()..cancelFails = const NetworkFailure(null, true);
      await open(t, route: '/bookings/bk_2100', spy: spy);
      final before = spy.getCalls;
      await attempt(t);
      await tapKey(t, 'cancel_dismiss_btn');
      expect(spy.getCalls, greaterThan(before));
      expect(find.text('Cancellation requested'), findsNothing);
    });

    testWidgets('no policy link until the backend has policy text', (t) async {
      await open(t, route: '/bookings/bk_2100');
      await tapKey(t, 'booking_cancel_btn');
      expect(find.byKey(const Key('cancel_policy_btn')), findsNothing);
      expect(
        find.text(
          'Cancellation and refund policy information is currently unavailable.',
        ),
        findsOneWidget,
      );
      // Cancelling does not depend on the policy.
      expect(find.byKey(const Key('cancel_confirm_btn')), findsOneWidget);
    });

    testWidgets('a valid policy URL shows a link that opens it', (t) async {
      final opened = <String>[];
      final env = await launchDiscover(
        t,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(_Spy()),
          openInAppBrowserProvider.overrideWithValue((url) async {
            opened.add(url);
            return true;
          }),
          accountConfigProvider.overrideWith(
            (ref) async => AccountConfig(
              policy: PolicyConfig.from({
                'cancellationUrl': 'https://example.test/cancel',
                'refundUrl': 'not a url',
              }),
            ),
          ),
        ],
      );
      t.view.physicalSize = const Size(1170, 3600);
      await env.go('/bookings/bk_2100');
      await settle(t);
      await tapKey(t, 'booking_cancel_btn');
      await tapKey(t, 'cancel_policy_btn');
      expect(find.text('Read more'), findsOneWidget);
      await t.tap(find.text('Read more'));
      expect(opened, ['https://example.test/cancel']);
    });

    testWidgets('the backend policy is one tap away on the sheet', (t) async {
      final env = await launchDiscover(
        t,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(_Spy()),
          accountConfigProvider.overrideWith(
            (ref) async => const AccountConfig(
              policy: PolicyConfig(refundText: 'Backend refund text'),
            ),
          ),
        ],
      );
      t.view.physicalSize = const Size(1170, 3600);
      await env.go('/bookings/bk_2100');
      await settle(t);
      await tapKey(t, 'booking_cancel_btn');
      await tapKey(t, 'cancel_policy_btn');
      expect(find.text('Backend refund text'), findsOneWidget);
      // No cancellation text configured: said so, nothing made up.
      expect(
        find.text('This information is currently unavailable.'),
        findsOneWidget,
      );
      expect(find.text('Read more'), findsNothing);
    });
  });

  group('confirm worker (8.1)', () {
    const route = '/bookings/confirm?interviewId=iv_302';

    testWidgets('shows the worker, requirement, start date and the fee note', (
      t,
    ) async {
      await open(t, route: route);
      expect(find.byKey(const Key('confirm_worker_card')), findsOneWidget);
      expect(find.byKey(const Key('confirm_start_date_btn')), findsOneWidget);
      expect(find.byKey(const Key('confirm_fee_note')), findsOneWidget);
      // No backend fee served: no invented amount, only the note.
      expect(find.text('₹500'), findsNothing);
      expect(find.text('₹90'), findsNothing);
      expect(find.byKey(const Key('confirm_total')), findsNothing);
    });

    testWidgets('the backend fee is shown as is, with no invented tax', (
      t,
    ) async {
      final env = await launchDiscover(
        t,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(_Spy()),
          bookingFeeProvider.overrideWith((ref, id) async => 30000),
        ],
      );
      env.stepsOneToThree(EngagementType.fullTime);
      t.view.physicalSize = const Size(1170, 3600);
      await env.go(route);
      await settle(t);
      expect(find.text('₹300'), findsWidgets);
      expect(find.text('₹90'), findsNothing);
      expect(find.text('₹500'), findsNothing);
      expect(find.byKey(const Key('confirm_fee_note')), findsOneWidget);
      expect(
        find.text('Taxes, if any, are confirmed on the payment step.'),
        findsOneWidget,
      );
    });

    testWidgets('BOOK-02 Confirm is disabled while the booking loads', (
      t,
    ) async {
      final env = await launchDiscover(
        t,
        overrides: [bookingRepositoryProvider.overrideWithValue(_Spy())],
      );
      // Not `go`: it settles, which can outlast the 300 ms mock latency.
      env.unawaitedPush(route);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      final b = find.descendant(
        of: find.byKey(const Key('confirm_pay_btn')),
        matching: find.byType(FilledButton),
      );
      expect(t.widget<FilledButton>(b).onPressed, isNull);
      await settle(t);
      expect(t.widget<FilledButton>(b).onPressed, isNotNull);
    });

    testWidgets(
      'BOOK-03 Confirm moves it to payment due and opens the booking',
      (t) async {
        final spy = _Spy();
        final env = await open(t, route: route, spy: spy);
        await tapKey(t, 'confirm_pay_btn');
        await tapKey(t, 'confirm_continue_btn');
        expect(spy.confirmCalls, 1);
        expect(env.where, '/bookings/iv_302');
        expect(find.byKey(const Key('booking_pay_btn')), findsOneWidget);
        // Back from here does not return to the confirmation.
        GoRouter.of(t.element(find.byType(Scaffold).first)).pop();
        await settle(t);
        expect(env.where, isNot('/bookings/confirm'));
      },
    );

    testWidgets('the chosen start date is sent', (t) async {
      final spy = _Spy();
      await open(t, route: route, spy: spy);
      await tapKey(t, 'confirm_start_date_btn');
      await t.tap(find.text('OK'));
      await settle(t);
      await tapKey(t, 'confirm_pay_btn');
      await tapKey(t, 'confirm_continue_btn');
      expect(spy.lastStart, isNotNull);
      expect(spy.lastStart!.isBefore(DateTime(2026, 10, 9)), isFalse);
    });

    testWidgets('BOOK-04 double tap confirms once', (t) async {
      final spy = _Spy()..gate = Completer();
      await open(t, route: route, spy: spy);
      final btn = find.byKey(const Key('confirm_pay_btn'));
      await t.tap(btn);
      await t.pump();
      await t.tap(btn, warnIfMissed: false);
      await t.pump();
      expect(spy.confirmCalls, 1);
      spy.gate!.complete();
      await settle(t);
      expect(spy.confirmCalls, 1);
    });

    testWidgets('BOOK-06 worker no longer eligible: dialog, Find another', (
      t,
    ) async {
      final spy = _Spy()
        ..confirmFails = const ValidationFailure(
          'gone',
          {},
          'WORKER_NOT_ELIGIBLE',
        );
      final env = await open(t, route: route, spy: spy);
      await tapKey(t, 'confirm_pay_btn');
      expect(find.text('This worker is no longer available'), findsOneWidget);
      await tapKey(t, 'confirm_find_another_btn');
      expect(env.where, '/workers');
    });

    testWidgets(
      'BOOK-07 lost answer: finds the confirmed booking and goes on',
      (t) async {
        final spy = _Spy()..loseConfirmAnswer = true;
        final env = await open(t, route: route, spy: spy);
        await tapKey(t, 'confirm_pay_btn');
        await tapKey(t, 'confirm_continue_btn');
        expect(find.byKey(const Key('confirm_error')), findsNothing);
        expect(env.where, '/bookings/iv_302');
      },
    );

    testWidgets('a real network failure shows the error and stays', (t) async {
      final spy = _Spy()..confirmFails = const NetworkFailure();
      final env = await open(t, route: route, spy: spy);
      await tapKey(t, 'confirm_pay_btn');
      expect(find.byKey(const Key('confirm_error')), findsOneWidget);
      expect(env.where, '/bookings/confirm');
    });

    testWidgets('not confirmable any more (409): says so', (t) async {
      final spy = _Spy()
        ..confirmFails = const ConflictFailure('x', 'INVALID_TRANSITION');
      await open(t, route: route, spy: spy);
      await tapKey(t, 'confirm_pay_btn');
      expect(
        find.text("This booking can't be confirmed right now."),
        findsOneWidget,
      );
    });

    testWidgets('Edit requirement opens the review screen', (t) async {
      final env = await open(t, route: route);
      await tapKey(t, 'confirm_edit_req_btn');
      expect(env.where, '/discover/review');
    });

    testWidgets('BOOK-16 Flow E: interview -> confirm -> booking -> payment', (
      t,
    ) async {
      final env = await open(t, route: '/interviews/iv_302');
      await tapKey(t, 'interview_confirm_worker_btn');
      expect(env.where, '/bookings/confirm');
      await tapKey(t, 'confirm_pay_btn');
      await tapKey(t, 'confirm_continue_btn');
      expect(env.where, '/bookings/iv_302');
      await tapKey(t, 'booking_pay_btn');
      expect(env.where, '/payments/new');
      // Back from payment returns to the booking, not the confirmation.
      GoRouter.of(t.element(find.byType(Scaffold).first)).pop();
      await settle(t);
      expect(env.where, '/bookings/iv_302');
    });
  });
}

void dedupeTimelineTests() {
  group('dedupeTimeline', () {
    BookingTimelineEntry e(BookingStatus s, int day, [String? n]) =>
        BookingTimelineEntry(s, DateTime(2026, 11, day), n);

    test('collapses consecutive repeats into the newest', () {
      final out = dedupeTimeline([
        e(BookingStatus.newRequest, 1),
        e(BookingStatus.matched, 2, 'first'),
        e(BookingStatus.matched, 3),
        e(BookingStatus.interviewTrialScheduled, 4),
        e(BookingStatus.interviewTrialScheduled, 5),
      ]);
      expect(out.map((x) => x.status), [
        BookingStatus.newRequest,
        BookingStatus.matched,
        BookingStatus.interviewTrialScheduled,
      ]);
      expect(out[1].at, DateTime(2026, 11, 3));
      expect(out[1].note, 'first');
      expect(out[2].at, DateTime(2026, 11, 5));
    });

    test('keeps a real re-match after other stages', () {
      final out = dedupeTimeline([
        e(BookingStatus.matched, 1),
        e(BookingStatus.interviewTrialCompleted, 2),
        e(BookingStatus.matched, 3),
      ]);
      expect(out, hasLength(3));
    });
  });
}

void noopTimelineTests() {
  test('timeline drops from == to audit rows', () {
    final b = Booking.fromJson({
      'id': 'b1',
      'status': 'INTERVIEW_TRIAL_SCHEDULED',
      'timeline': [
        {'from': null, 'to': 'MATCHED', 'at': '2026-11-01T10:00:00Z'},
        {
          'from': 'MATCHED',
          'to': 'INTERVIEW_TRIAL_SCHEDULED',
          'at': '2026-11-02T10:00:00Z',
        },
        {
          'from': 'INTERVIEW_TRIAL_SCHEDULED',
          'to': 'INTERVIEW_TRIAL_SCHEDULED',
          'note': 'accepted the proposed time',
          'at': '2026-11-03T10:00:00Z',
        },
      ],
    })!;
    expect(b.timeline.map((e) => e.status), [
      BookingStatus.matched,
      BookingStatus.interviewTrialScheduled,
    ]);
    expect(
      b.timeline.last.at,
      DateTime.parse('2026-11-02T10:00:00Z').toLocal(),
    );
  });
  test('ACCEPTED interview reads as scheduled', () {
    expect(interviewStatusFrom('ACCEPTED'), InterviewStatus.scheduled);
  });
}
