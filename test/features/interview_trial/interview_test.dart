// Module 07: interviews are states of a booking. Statuses, the booking-backed repositories,
// request form, detail actions, list, Flow D.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/interview_trial/data/interview_repository_over_bookings.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/legal/legal_consent.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_mock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';
import '../../helpers/notification_fakes.dart';

/// Chained mock calls each need their own wait: pumpAndSettle ignores the latency timers.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}

/// The booking-backed interview repository on the seeded booking mock, with counters and failure
/// hooks.
class _Spy implements InterviewRepository {
  _Spy({bool returning = true})
    : inner = InterviewRepositoryOverBookings(
        BookingRepositoryMock(
          () => MockApiState(returningUser: returning),
          now: () => testNow,
        ),
        WorkerSearchRepositoryMock(
          () => const MockApiState(returningUser: true),
        ),
        areaIdFor: (d) async => d.address!.area,
        now: () => testNow,
      );
  final InterviewRepositoryOverBookings inner;
  final keys = <String>[];
  var createCalls = 0;
  InterviewRequest? lastRequest;
  var cancelCalls = 0;
  var completeCalls = 0;
  var getCalls = 0;

  /// The cancel is refused or its answer lost.
  Object? cancelFails;
  Object? createFails;

  /// Fails the first create with this, then behaves.
  Object? createFailsOnce;

  /// Create succeeds server-side but the answer is lost (network error).
  bool loseAnswer = false;
  bool awaitingReply = false;
  int slotCalls = 0;
  bool noSlots = false;
  Completer<void>? slotGate;
  bool failSlots = false;
  Completer<void>? gate;
  Interview? forced;

  /// Once a create was attempted, availability reads return this instead.
  List<InterviewSlot>? slotsAfterCreate;

  @override
  Future<String?> interviewIdFor(String bookingId, {bool openOnly = false}) =>
      inner.interviewIdFor(bookingId, openOnly: openOnly);

  @override
  Future<Interview> create(
    InterviewRequest r, {
    required String idempotencyKey,
  }) async {
    createCalls++;
    lastRequest = r;
    keys.add(idempotencyKey);
    await gate?.future;
    final once = createFailsOnce;
    if (once != null) {
      createFailsOnce = null;
      throw once;
    }
    final f = createFails;
    if (f != null) throw f;
    final made = await inner.create(r, idempotencyKey: idempotencyKey);
    if (loseAnswer) throw const NetworkFailure();
    // The dev backend starts at REQUESTED, while the seeded booking mock
    // schedules immediately. Exercise both receipts with the same selection.
    if (awaitingReply) {
      forced = Interview(
        id: made.id,
        bookingId: made.bookingId,
        workerId: r.workerId,
        type: r.type,
        status: InterviewStatus.requested,
        slot: r.slot,
        date: r.date,
      );
      return forced!;
    }
    return made;
  }

  @override
  Future<Interview> reschedule(
    String id,
    DateTime date,
    String slot, {
    required String idempotencyKey,
  }) => inner.reschedule(id, date, slot, idempotencyKey: idempotencyKey);

  @override
  Future<InterviewPage> list({String? cursor}) => inner.list(cursor: cursor);

  @override
  Future<Interview> get(String id, {CancelToken? cancel}) async {
    getCalls++;
    return forced ?? await inner.get(id, cancel: cancel);
  }

  @override
  Future<Interview> cancel(String id, {String? reason}) async {
    cancelCalls++;
    final f = cancelFails;
    if (f != null) throw f;
    return inner.cancel(id, reason: reason);
  }

  @override
  Future<Interview> complete(String id) {
    completeCalls++;
    return inner.complete(id);
  }

  @override
  Future<Interview> answerProposal(String id, {required bool accept}) =>
      inner.answerProposal(id, accept: accept);

  @override
  Future<List<InterviewSlot>> slots(String workerId, DateTime date) async {
    slotCalls++;
    await slotGate?.future;
    if (failSlots) throw const NetworkFailure();
    if (noSlots) return [];
    if (createCalls > 0 && slotsAfterCreate != null) return slotsAfterCreate!;
    return inner.slots(workerId, date);
  }
}

void main() {
  group('status, actions, parsing', () {
    test('INT-01 every known status maps; unknown and null are neutral', () {
      expect(interviewStatusFrom('REQUESTED'), InterviewStatus.requested);
      expect(interviewStatusFrom('CONFIRMED'), InterviewStatus.scheduled);
      expect(
        interviewStatusFrom('RESCHEDULE_PROPOSED'),
        InterviewStatus.rescheduleProposed,
      );
      expect(interviewStatusFrom('COMPLETED'), InterviewStatus.completed);
      expect(interviewStatusFrom('CANCELLED'), InterviewStatus.cancelled);
      expect(interviewStatusFrom('DECLINED'), InterviewStatus.declined);
      // Not backend interview statuses any more.
      expect(interviewStatusFrom('SCHEDULED'), InterviewStatus.unknown);
      expect(interviewStatusFrom('NOT_A_FIT'), InterviewStatus.unknown);
      expect(interviewStatusFrom('SOMETHING_NEW'), InterviewStatus.unknown);
      expect(interviewStatusFrom(null), InterviewStatus.unknown);
      expect(interviewStatusFrom(7), InterviewStatus.unknown);
    });

    test('allowedActions: known kept, unknown ignored, bad shape empty', () {
      expect(
        interviewActionsFrom([
          'cancel',
          'RESCHEDULE',
          'accept-proposal',
          'reject-proposal',
          'teleport',
        ]),
        {
          InterviewAction.cancel,
          InterviewAction.reschedule,
          InterviewAction.acceptProposal,
          InterviewAction.rejectProposal,
        },
      );
      expect(interviewActionsFrom(null), isEmpty);
      expect(interviewActionsFrom('cancel'), isEmpty);
    });

    test('Interview.fromJson tolerates a bare minimum', () {
      final i = Interview.fromJson({'id': 'x'})!;
      expect(i.status, InterviewStatus.unknown);
      expect(i.actions, isEmpty);
      expect(i.date, isNull);
      expect(i.worker, isNull);
      expect(Interview.fromJson({'status': 'REQUESTED'}), isNull);
    });

    test('slot helpers', () {
      expect(parseSlot('17:30'), 1050);
      expect(parseSlot('9:05'), 545);
      expect(parseSlot('25:00'), isNull);
      expect(parseSlot('nope'), isNull);
      expect(slotId(545), '09:05');
    });
  });

  group('booking-backed repositories (deployed Swagger)', () {
    test(
      'POST /bookings sends the key and money in paise; schedule posts the time',
      () async {
        final seen = <RequestOptions>[];
        final dio = Dio(BaseOptions(baseUrl: 'http://x'))
          ..httpClientAdapter = FakeAdapter((o) async {
            seen.add(o);
            return jsonBody(
              '{"id":"bk1","status":"MATCHED","workerId":"w1","category":{"code":"COOK","name":"Cook"},'
              '"scheduleType":"TRIAL","scheduledAt":"2026-10-12T04:30:00.000Z"}',
              o.method == 'POST' && o.path == '/bookings' ? 201 : 200,
            );
          });
        final repo = BookingRepositoryRemote(dio);
        final b = await repo.create(
          BookingRequest(
            category: 'COOK',
            areaId: 'a1',
            addressId: 'ad1',
            startDate: DateTime(2026, 11, 1),
            workerId: 'w1',
            engagement: EngagementType.partTime,
            availableFrom: '09:00',
            availableTo: '13:00',
            budgetMin: 6000,
            budgetMax: 10000,
            budgetPeriod: BudgetPeriod.monthly,
            note: 'hi',
          ),
          idempotencyKey: 'k-1',
        );
        final o = seen.single;
        expect(o.path, '/bookings');
        expect(o.headers['Idempotency-Key'], 'k-1');
        final body = o.data as Map;
        expect(body['category'], 'COOK');
        expect(body['areaId'], 'a1');
        expect(body['startDate'], '2026-11-01');
        expect(body['engagement'], 'PART_TIME');
        expect(body['budgetMinMinor'], 600000);
        expect(body['budgetMaxMinor'], 1000000);
        expect(body['budgetPeriod'], 'MONTH');
        expect(body['requirementNote'], 'hi');
        expect(b.status, BookingStatus.matched);

        await repo.schedule(
          'bk1',
          InterviewType.trial,
          DateTime.utc(2026, 10, 12, 4, 30),
        );
        final post = seen.firstWhere((r) => r.path == '/bookings/bk1/schedule');
        expect((post.data as Map)['scheduleType'], 'TRIAL');
        expect((post.data as Map)['scheduledAt'], '2026-10-12T04:30:00.000Z');
        expect(seen.last.method, 'GET'); // re-read afterwards
      },
    );

    test(
      'actions hit /bookings/{id}/{action}; cancel carries the reason',
      () async {
        final seen = <RequestOptions>[];
        final dio = Dio(BaseOptions(baseUrl: 'http://x'))
          ..httpClientAdapter = FakeAdapter((o) async {
            seen.add(o);
            return jsonBody('{"id":"bk1","status":"CANCELLED"}', 200);
          });
        final repo = BookingRepositoryRemote(dio);
        await repo.cancel('bk1', 'Plans changed');
        await repo.confirmWorker('bk1', DateTime(2026, 11, 1));
        await repo.reopenMatching('bk1');
        await repo.interviewComplete('bk1');
        final posts = seen.where((r) => r.method == 'POST').toList();
        expect(posts.map((r) => r.path), [
          '/bookings/bk1/cancel',
          '/bookings/bk1/confirm-worker',
          '/bookings/bk1/reopen-matching',
          '/bookings/bk1/interview-complete',
        ]);
        expect((posts[0].data as Map)['reason'], 'Plans changed');
        expect((posts[1].data as Map)['startDate'], '2026-11-01');
      },
    );

    test('list pages by number; a 404 is a NotFoundFailure', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          if (o.path == '/bookings/nope') {
            return jsonBody('{"code":"NOT_FOUND"}', 404);
          }
          return jsonBody(
            '{"data":[{"id":"a","status":"ACTIVE"},{"id":"b","status":"WEIRD"}],"meta":{"total":45}}',
            200,
          );
        });
      final repo = BookingRepositoryRemote(dio);
      final page = await repo.list();
      expect(page.items.map((e) => e.status), [
        BookingStatus.active,
        BookingStatus.unknown,
      ]);
      expect(page.nextCursor, '2');
      expect((await repo.list(cursor: '3')).nextCursor, isNull);
      await expectLater(repo.get('nope'), throwsA(isA<NotFoundFailure>()));
    });

    test('a 409 keeps the backend error code', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter(
          (o) async => jsonBody(
            '{"code":"DUPLICATE_BOOKING","message":"already open"}',
            409,
          ),
        );
      await expectLater(
        BookingRepositoryRemote(dio).create(
          BookingRequest(
            category: 'COOK',
            areaId: 'a1',
            addressId: 'ad1',
            startDate: DateTime(2026, 11, 1),
          ),
          idempotencyKey: 'k',
        ),
        throwsA(
          isA<ConflictFailure>().having(
            (e) => e.code,
            'code',
            'DUPLICATE_BOOKING',
          ),
        ),
      );
    });

    test('booking status mapper and derived actions', () {
      expect(
        bookingStatusFrom('INTERVIEW_TRIAL_SCHEDULED'),
        BookingStatus.interviewTrialScheduled,
      );
      expect(bookingStatusFrom('nonsense'), BookingStatus.unknown);
      expect(
        derivedBookingActions(BookingStatus.pendingPayment),
        contains(BookingAction.pay),
      );
      expect(derivedBookingActions(BookingStatus.cancelled), isEmpty);
      // A backend-supplied list always wins.
      final b = Booking.fromJson({
        'id': 'x',
        'status': 'ACTIVE',
        'paymentId': null,
        'allowedActions': ['cancel', 'bogus'],
      })!;
      expect(b.actions, {BookingAction.cancel});
    });
  });

  test(
    'slots: hourly in the worker window, today needs only a future start',
    () {
      final later = generateInterviewSlots(
        date: DateTime(2026, 10, 10),
        now: DateTime(2026, 10, 9, 10, 30),
        windowStart: '08:00',
        windowEnd: '18:00',
      );
      expect(later.first.id, '08:00');
      expect(later.last.id, '17:00');
      final today = generateInterviewSlots(
        date: DateTime(2026, 10, 9),
        now: DateTime(2026, 10, 9, 10, 30),
        windowStart: '08:00',
        windowEnd: '18:00',
      );
      expect(
        today.first.id,
        '11:00',
      ); // no minimum notice: the next start after 10:30
      final noWindow = generateInterviewSlots(
        date: DateTime(2026, 10, 10),
        now: DateTime(2026, 10, 9),
      );
      expect(noWindow.first.id, '09:00');
    },
  );

  test('only listed starts on future dates or later today are available', () {
    const slots = [
      InterviewSlot('09:00'),
      InterviewSlot('10:00'),
      InterviewSlot('14:00'),
    ];
    final day = DateTime(2026, 10, 10);
    final now = DateTime(2026, 10, 9, 10, 30);
    expect(isOfferedSlot('09:25', day, now, slots), isFalse);
    expect(isOfferedSlot('10:00', day, now, slots), isTrue);
    expect(isOfferedSlot('10:00', now, now, slots), isFalse);
    expect(isOfferedSlot('14:00', DateTime(2026, 10, 8), now, slots), isFalse);
    expect(isOfferedSlot('14:00', day, now, []), isFalse);
    expect(istInstant(day, '00:15'), DateTime.utc(2026, 10, 9, 18, 45));
    expect(
      indiaWallTime(istInstant(day, '00:15')),
      DateTime(2026, 10, 10, 0, 15),
    );
  });

  group('screens', () {
    // cook-4 is not in the seeded bookings, so a request for it is not a duplicate.
    const newRoute = '/interviews/new?workerId=cook-4';

    Future<DiscoverEnv> open(
      WidgetTester t, {
      required String route,
      _Spy? spy,
      bool returning = true,
      FakePushService? push,
    }) async {
      final s = spy ?? _Spy(returning: returning);
      final env = await launchDiscover(
        t,
        push: push,
        overrides: [interviewRepositoryProvider.overrideWithValue(s)],
      );
      env.stepsOneToThree(EngagementType.fullTime);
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

    Future<void> pickTime(WidgetTester t, String hhmm) =>
        tapKey(t, 'interview_slot_$hhmm');

    /// Picks tomorrow (second chip of the date strip) and a slot.
    Future<void> pickDateAndSlot(
      WidgetTester t, {
      String slot = '10:00',
    }) async {
      await tapKey(t, 'interview_date_1');
      await pickTime(t, slot);
    }

    /// Text inside the status chip (the progress bar repeats the stage names).
    Finder chipText(String text) => find.descendant(
      of: find.byKey(const Key('interview_status_chip')),
      matching: find.text(text),
    );

    /// The "Request sent" card's button: opens the new request.
    Future<void> viewRequest(WidgetTester t) =>
        tapKey(t, 'interview_view_request_btn');

    bool submitEnabled(WidgetTester t) {
      final b = find.descendant(
        of: find.byKey(const Key('interview_submit_btn')),
        matching: find.byType(FilledButton),
      );
      return t.widget<FilledButton>(b).onPressed != null;
    }

    group('request form', () {
      testWidgets('Back cannot leave while the request is being sent', (
        t,
      ) async {
        final spy = _Spy()..gate = Completer();
        final env = await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        await t.ensureVisible(find.byKey(const Key('interview_submit_btn')));
        await t.tap(find.byKey(const Key('interview_submit_btn')));
        for (var i = 0; i < 30 && spy.createCalls == 0; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.binding.handlePopRoute();
        await t.pump(const Duration(milliseconds: 500));
        expect(env.where, '/interviews/new');
        expect(
          find.byKey(const Key('interview_discard_confirm_btn')),
          findsNothing,
        );
        spy.gate!.complete();
        await settle(t);
        expect(find.text('Request sent'), findsOneWidget);
      });

      testWidgets('returning to the app reads the day again', (t) async {
        final spy = _Spy();
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        spy.noSlots = true;
        for (final s in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          t.binding.handleAppLifecycleStateChanged(s);
        }
        await settle(t);
        expect(spy.slotCalls, 2);
        expect(submitEnabled(t), isFalse);
        expect(find.byKey(const Key('interview_no_slots')), findsOneWidget);
      });

      testWidgets('a search for a service this worker does not offer asks', (
        t,
      ) async {
        final spy = _Spy();
        // The draft is a cook search; this worker is a driver.
        await open(t, route: '/interviews/new?workerId=driver-4', spy: spy);
        expect(
          find.byKey(const Key('interview_service_driver')),
          findsOneWidget,
        );
      });

      testWidgets(
        'INT-02 Submit stays disabled until date and slot are chosen',
        (t) async {
          await open(t, route: newRoute);
          expect(submitEnabled(t), isFalse);
          expect(
            find.text('Choose a date above to see the free times.'),
            findsOneWidget,
          );
          await tapKey(t, 'interview_date_1');
          expect(submitEnabled(t), isFalse); // date alone is not enough
          await pickTime(t, '10:00');
          expect(submitEnabled(t), isTrue);
        },
      );

      testWidgets(
        'only offered starts appear and changing day clears the selection',
        (t) async {
          await open(t, route: newRoute);
          await pickDateAndSlot(t);
          expect(find.byKey(const Key('interview_slot_10:25')), findsNothing);
          await tapKey(t, 'interview_date_2');
          expect(submitEnabled(t), isFalse);
        },
      );

      testWidgets('today does not show a past start', (t) async {
        await open(t, route: newRoute);
        await tapKey(t, 'interview_date_0');
        expect(find.byKey(const Key('interview_slot_09:00')), findsNothing);
        expect(submitEnabled(t), isFalse);
      });

      testWidgets('empty day and slot error with retry do not enable submit', (
        t,
      ) async {
        final spy = _Spy()..noSlots = true;
        await open(t, route: newRoute, spy: spy);
        await tapKey(t, 'interview_date_1');
        expect(find.byKey(const Key('interview_no_slots')), findsOneWidget);
        expect(submitEnabled(t), isFalse);
        spy
          ..noSlots = false
          ..failSlots = true;
        await tapKey(t, 'interview_date_2');
        expect(submitEnabled(t), isFalse);
        spy.failSlots = false;
        await tapKey(t, 'error_retry_btn');
        await pickTime(t, '14:00');
        expect(submitEnabled(t), isTrue);
      });

      testWidgets('an in-flight slot read shows progress and blocks submit', (
        t,
      ) async {
        final spy = _Spy()..slotGate = Completer();
        await open(t, route: newRoute, spy: spy);
        final date = find.byKey(const Key('interview_date_1'));
        await t.ensureVisible(date);
        await t.tap(date);
        await t.pump();
        expect(find.byType(LinearProgressIndicator), findsWidgets);
        expect(submitEnabled(t), isFalse);
        spy.slotGate!.complete();
        await settle(t);
        expect(find.byKey(const Key('interview_slot_10:00')), findsOneWidget);
      });

      testWidgets('a start that passed while the form was open is refused', (
        t,
      ) async {
        addTearDown(() => testNowMoved = null);
        final spy = _Spy();
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        testNowMoved = testNow.add(const Duration(days: 2));
        await tapKey(t, 'interview_submit_btn');
        expect(spy.createCalls, 0);
        expect(find.byKey(const Key('interview_error')), findsOneWidget);
        expect(submitEnabled(t), isFalse);
      });

      testWidgets('last-minute availability change stops both writes', (
        t,
      ) async {
        final spy = _Spy();
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        spy.noSlots = true;
        await tapKey(t, 'interview_submit_btn');
        expect(spy.createCalls, 0);
        expect(spy.slotCalls, 2);
        expect(submitEnabled(t), isFalse);
        expect(find.byKey(const Key('interview_no_slots')), findsOneWidget);
      });

      testWidgets('an in-progress request is not reported as a taken slot', (
        t,
      ) async {
        final spy = _Spy()
          ..createFails = const ConflictFailure(
            null,
            'IDEMPOTENCY_IN_PROGRESS',
          );
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        expect(find.byKey(const Key('interview_error')), findsOneWidget);
        expect(
          find.text('That time is no longer available. Pick another.'),
          findsNothing,
        );
        expect(spy.slotCalls, 2);
      });

      testWidgets('rapid taps before consent completes trigger one check', (
        t,
      ) async {
        final gate = Completer<bool>();
        var calls = 0;
        final spy = _Spy();
        final env = await launchDiscover(
          t,
          overrides: [
            interviewRepositoryProvider.overrideWithValue(spy),
            legalConsentProvider.overrideWithValue((_) {
              calls++;
              return gate.future;
            }),
          ],
        );
        env.stepsOneToThree(EngagementType.fullTime);
        await env.go(newRoute);
        await settle(t);
        await pickDateAndSlot(t);
        final btn = find.byKey(const Key('interview_submit_btn'));
        await t.tap(btn);
        await t.tap(btn);
        await t.pump();
        expect(calls, 1);
        expect(spy.createCalls, 0);
        gate.complete(false);
        await settle(t);
        expect(submitEnabled(t), isTrue);
      });

      testWidgets('trial type is sent with the chosen time', (t) async {
        final spy = _Spy();
        await open(t, route: newRoute, spy: spy);
        await tapKey(t, 'interview_type_trial');
        await pickDateAndSlot(t, slot: '14:00');
        await tapKey(t, 'interview_submit_btn');
        expect(spy.createCalls, 1);
        expect(spy.lastRequest?.type, InterviewType.trial);
        expect(spy.lastRequest?.slot, '14:00');
      });

      testWidgets('INT-11 the date strip runs from today to 13 days on', (
        t,
      ) async {
        await open(t, route: newRoute);
        // Today is 9 Oct 2026 in these tests: no earlier chip, 14 chips in all.
        expect(find.text('Today'), findsOneWidget);
        await t.scrollUntilVisible(
          find.byKey(const Key('interview_date_13')),
          200,
          scrollable: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.horizontal,
          ),
        );
        expect(find.byKey(const Key('interview_date_13')), findsOneWidget);
        expect(find.byKey(const Key('interview_date_14')), findsNothing);
      });

      testWidgets(
        'the first request asks the OS for notifications once, no custom dialog',
        (t) async {
          SharedPreferences.setMockInitialValues({});
          final push = FakePushService();
          await open(t, route: newRoute, push: push);
          await pickDateAndSlot(t);
          await tapKey(t, 'interview_submit_btn');
          await viewRequest(t);
          expect(find.byKey(const Key('notif_prompt')), findsNothing);
          expect(
            push.requestCalls,
            1,
          ); // however many places ask, the OS is asked once
        },
      );

      testWidgets('INT-03 success replaces the form with the detail', (
        t,
      ) async {
        final spy = _Spy();
        final env = await open(t, route: newRoute, spy: spy);
        await tapKey(t, 'interview_note_field');
        await t.enterText(
          find.byKey(const Key('interview_note_field')),
          'Mornings',
        );
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        // The card confirms the request; View request opens it.
        expect(find.text('Request sent'), findsOneWidget);
        expect(env.where, '/interviews/new');
        await viewRequest(t);
        expect(env.where, '/interviews/iv_401');
        expect(find.byKey(const Key('interview_status_chip')), findsOneWidget);
        // The booking was created and scheduled in one go.
        expect(chipText('Scheduled'), findsOneWidget);
        GoRouter.of(t.element(find.byType(Scaffold).first)).pop();
        await settle(t);
        expect(env.where, isNot(contains('/interviews/new')));
      });

      testWidgets('REQUESTED receipt and detail wait for the worker', (
        t,
      ) async {
        final spy = _Spy()..awaitingReply = true;
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        expect(find.text('Request sent'), findsOneWidget);
        expect(find.text('Waiting for reply'), findsOneWidget);
        expect(find.text('Scheduled'), findsNothing);
        await viewRequest(t);
        expect(chipText('Requested'), findsOneWidget);
        expect(chipText('Scheduled'), findsNothing);
      });

      testWidgets('INT-04 double tap sends one request', (t) async {
        final spy = _Spy()..gate = Completer();
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        final btn = find.byKey(const Key('interview_submit_btn'));
        await t.ensureVisible(btn);
        await t.tap(btn);
        await t.pump();
        await t.tap(btn, warnIfMissed: false);
        // The availability is re-read first, so the request reaches the repository a moment later.
        for (var i = 0; i < 30 && spy.createCalls == 0; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.tap(btn, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 100));
        expect(spy.createCalls, 1);
        spy.gate!.complete();
        await settle(t);
        expect(spy.createCalls, 1);
      });

      for (final code in ['SLOT_TAKEN', 'INTERVIEW_CONFLICT']) {
        testWidgets('INT-05 $code: message, choices kept, still on the form', (
          t,
        ) async {
          final spy = _Spy()..createFailsOnce = ConflictFailure('taken', code);
          final env = await open(t, route: newRoute, spy: spy);
          await pickDateAndSlot(t, slot: '17:00');
          await tapKey(t, 'interview_submit_btn');
          expect(find.byKey(const Key('interview_error')), findsOneWidget);
          expect(
            find.text('That time is no longer available. Pick another.'),
            findsOneWidget,
          );
          expect(env.where, '/interviews/new');
          // Require an explicit new choice even if a stale refresh repeats this start.
          expect(submitEnabled(t), isFalse);
          expect(spy.slotCalls, 3);
          await pickTime(t, '16:00');
          await tapKey(t, 'interview_submit_btn');
          await viewRequest(t);
          expect(env.where, startsWith('/interviews/iv_'));
        });
      }

      testWidgets('IT-028 a 409 that is not about the time keeps its reason', (
        t,
      ) async {
        const reason = 'This booking already has an open interview';
        final spy = _Spy()
          ..createFailsOnce = const ConflictFailure(
            reason,
            'INVALID_INTERVIEW_STATE',
          );
        final env = await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t, slot: '17:00');
        await tapKey(t, 'interview_submit_btn');
        expect(find.text(reason), findsOneWidget);
        expect(
          find.text('That time is no longer available. Pick another.'),
          findsNothing,
        );
        expect(env.where, '/interviews/new');
        expect(submitEnabled(t), isTrue);
      });

      testWidgets('IT-028 an unknown 409 with no reason gets neutral copy', (
        t,
      ) async {
        final spy = _Spy()
          ..createFailsOnce = const ConflictFailure(null, 'SOMETHING_NEW');
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t, slot: '17:00');
        await tapKey(t, 'interview_submit_btn');
        expect(
          find.text('Something went wrong. Please try again.'),
          findsOneWidget,
        );
        expect(submitEnabled(t), isTrue);
      });

      testWidgets('IT-028 a 409 after the time left the list: slot message', (
        t,
      ) async {
        final spy = _Spy()
          ..createFailsOnce = const ConflictFailure('x', 'WORKER_UNAVAILABLE')
          ..slotsAfterCreate = const [InterviewSlot('09:00')];
        await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t, slot: '17:00');
        await tapKey(t, 'interview_submit_btn');
        expect(
          find.text('That time is no longer available. Pick another.'),
          findsOneWidget,
        );
      });

      testWidgets('an open request with this worker already exists', (t) async {
        // cook-2 already has the seeded booking iv_301.
        final env = await open(t, route: '/interviews/new?workerId=cook-2');
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        expect(
          find.text('You already have an open request with this worker.'),
          findsOneWidget,
        );
        expect(env.where, '/interviews/new');
        expect(submitEnabled(t), isTrue); // choices kept
      });

      testWidgets(
        'unknown outcome without repository confirmation stays on form',
        (t) async {
          final spy = _Spy()..loseAnswer = true;
          final env = await open(t, route: newRoute, spy: spy);
          await pickDateAndSlot(t);
          await tapKey(t, 'interview_submit_btn');
          expect(spy.createCalls, 1);
          expect(find.text('Request sent'), findsNothing);
          expect(env.where, '/interviews/new');
        },
      );

      testWidgets('a real network failure shows the error and stays', (
        t,
      ) async {
        final spy = _Spy()..createFails = const NetworkFailure();
        final env = await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        expect(find.byKey(const Key('interview_error')), findsOneWidget);
        expect(env.where, '/interviews/new');
        // Retry reuses the same key.
        await tapKey(t, 'interview_submit_btn');
        expect(spy.keys.toSet().length, 1);
        expect(spy.createCalls, 2);
      });

      testWidgets('worker gone: dialog, Find another goes to the results', (
        t,
      ) async {
        final spy = _Spy()..createFails = const NotFoundFailure();
        final env = await open(t, route: newRoute, spy: spy);
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        await tapKey(t, 'interview_find_another_btn');
        expect(env.where, '/workers');
      });

      testWidgets('Back with choices asks before discarding', (t) async {
        final env = await open(t, route: newRoute);
        await pickDateAndSlot(t);
        await tapKey(t, 'app_back_btn');
        expect(
          find.byKey(const Key('interview_discard_confirm_btn')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('dialog_cancel_btn')));
        await settle(t);
        expect(env.where, '/interviews/new');
        await tapKey(t, 'app_back_btn');
        await t.tap(find.byKey(const Key('interview_discard_confirm_btn')));
        await settle(t);
        expect(env.where, isNot('/interviews/new'));
      });

      testWidgets('type can be switched to Trial and is sent', (t) async {
        final env = await open(t, route: newRoute);
        await tapKey(t, 'interview_type_trial');
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        await viewRequest(t);
        expect(find.text('Trial'), findsWidgets); // shown on the detail
        expect(env.where, '/interviews/iv_401');
      });
    });

    group('detail', () {
      testWidgets('INT-07 scheduled: exactly the allowed actions', (t) async {
        await open(t, route: '/interviews/iv_301');
        expect(find.byKey(const Key('interview_cancel_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('interview_reschedule_btn')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('interview_complete_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('interview_confirm_worker_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('interview_reject_worker_btn')),
          findsNothing,
        );
        expect(find.byKey(const Key('interview_support_btn')), findsOneWidget);
      });

      testWidgets('completed: confirm and not-a-fit, not "interview done"', (
        t,
      ) async {
        await open(t, route: '/interviews/iv_302');
        expect(
          find.text('Decide whether to confirm this worker'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('interview_confirm_worker_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('interview_reject_worker_btn')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('interview_complete_btn')), findsNothing);
      });

      testWidgets(
        'matched (not scheduled yet): the button reads Choose a time',
        (t) async {
          await open(t, route: '/interviews/iv_303');
          expect(find.text('Choose a time'), findsOneWidget);
        },
      );

      testWidgets('Interview done moves it on to the decision', (t) async {
        final spy = _Spy();
        await open(t, route: '/interviews/iv_301', spy: spy);
        await tapKey(t, 'interview_complete_btn');
        expect(spy.completeCalls, 1);
        expect(
          find.byKey(const Key('interview_confirm_worker_btn')),
          findsOneWidget,
        );
      });

      testWidgets('INT-08 Cancel: dialog, one call, status refetched', (
        t,
      ) async {
        final spy = _Spy();
        await open(t, route: '/interviews/iv_303', spy: spy);
        await tapKey(t, 'interview_cancel_btn');
        await t.tap(find.byKey(const Key('interview_cancel_confirm_btn')));
        await settle(t);
        expect(spy.cancelCalls, 1);
        expect(find.text('Cancelled'), findsOneWidget);
        expect(find.byKey(const Key('interview_cancel_btn')), findsNothing);
      });

      testWidgets('a cancel with a lost answer reads the interview again', (
        t,
      ) async {
        final spy = _Spy()..cancelFails = const NetworkFailure(null, true);
        await open(t, route: '/interviews/iv_303', spy: spy);
        final reads = spy.getCalls;
        await tapKey(t, 'interview_cancel_btn');
        await t.tap(find.byKey(const Key('interview_cancel_confirm_btn')));
        await settle(t);
        expect(spy.cancelCalls, 1);
        expect(spy.getCalls, greaterThan(reads));
        expect(find.text('Cancelled'), findsNothing);
        expect(find.byKey(const Key('interview_cancel_btn')), findsOneWidget);
      });

      testWidgets('Keep request leaves it alone', (t) async {
        final spy = _Spy();
        await open(t, route: '/interviews/iv_303', spy: spy);
        await tapKey(t, 'interview_cancel_btn');
        await t.tap(find.byKey(const Key('dialog_cancel_btn')));
        await settle(t);
        expect(spy.cancelCalls, 0);
      });

      testWidgets('INT-09 Confirm worker opens the booking confirmation', (
        t,
      ) async {
        final env = await open(t, route: '/interviews/iv_302');
        await tapKey(t, 'interview_confirm_worker_btn');
        expect(env.where, '/bookings/confirm');
        expect(find.byKey(const Key('confirm_pay_btn')), findsOneWidget);
      });

      /// Interview detail and the reason sheet on one booking mock.
      Future<DiscoverEnv> openDecision(WidgetTester t, _Spy spy) async {
        final env = await launchDiscover(
          t,
          overrides: [
            interviewRepositoryProvider.overrideWithValue(spy),
            bookingRepositoryProvider.overrideWithValue(spy.inner.bookings),
          ],
        );
        await env.go('/interviews/iv_302');
        await settle(t);
        return env;
      }

      // After a completed interview the backend refuses reopen-matching without a reason.
      testWidgets(
        'INT-10 Not a fit asks for a reason, then opens the successor',
        (t) async {
          final spy = _Spy();
          final env = await openDecision(t, spy);
          await tapKey(t, 'interview_reject_worker_btn');
          final submit = find.byKey(const Key('find_another_submit_btn'));
          expect(t.widget<FilledButton>(submit).onPressed, isNull);
          await tapKey(t, 'worker_change_reason_MISMATCH');
          await tapKey(t, 'find_another_submit_btn');
          final original = (await t.runAsync(
            () => spy.inner.bookings.get('iv_302'),
          ))!;
          expect(original.status, BookingStatus.replaced);
          expect(env.where, startsWith('/bookings/'));
          expect(env.where, isNot('/bookings/iv_302'));
        },
      );

      testWidgets('Not a fit, then Cancel, changes nothing', (t) async {
        final spy = _Spy();
        final env = await openDecision(t, spy);
        await tapKey(t, 'interview_reject_worker_btn');
        await tapKey(t, 'find_another_cancel_btn');
        final original = (await t.runAsync(
          () => spy.inner.bookings.get('iv_302'),
        ))!;
        expect(original.status, BookingStatus.interviewTrialCompleted);
        expect(env.where, '/interviews/iv_302');
        expect(
          find.byKey(const Key('interview_reject_worker_btn')),
          findsOneWidget,
        );
      });

      testWidgets('INT-12 an unknown status renders neutrally', (t) async {
        final spy = _Spy()
          ..forced = const Interview(
            id: 'iv_x',
            status: InterviewStatus.unknown,
            type: InterviewType.interview,
            workerId: 'cook-2',
          );
        await open(t, route: '/interviews/iv_x', spy: spy);
        expect(find.text('Updated'), findsOneWidget);
        expect(find.text('Status updated'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('worker card opens the worker profile', (t) async {
        final env = await open(t, route: '/interviews/iv_301');
        await tapKey(t, 'interview_worker_card');
        expect(env.where, '/workers/cook-2');
      });

      testWidgets('Contact support passes the interview id', (t) async {
        final env = await open(t, route: '/interviews/iv_301');
        await tapKey(t, 'interview_support_btn');
        expect(env.where, '/support/new');
      });

      testWidgets('Reschedule moves the time and returns to the detail', (
        t,
      ) async {
        final env = await open(t, route: '/interviews/iv_301');
        await tapKey(t, 'interview_reschedule_btn');
        expect(env.where, '/interviews/new');
        expect(find.byKey(const Key('interview_type_segment')), findsNothing);
        await pickDateAndSlot(t, slot: '12:00');
        await tapKey(t, 'interview_submit_btn');
        expect(env.where, '/interviews/iv_301');
        expect(chipText('Scheduled'), findsOneWidget);
      });

      testWidgets('unknown interview id shows the error with Retry', (t) async {
        await open(t, route: '/interviews/nope');
        expect(find.byKey(const Key('error_retry_btn')), findsOneWidget);
      });
    });

    group('list', () {
      testWidgets('shows only interview-stage bookings and opens one', (
        t,
      ) async {
        final env = await open(t, route: '/interviews');
        expect(find.byKey(const Key('interview_card_iv_301')), findsOneWidget);
        expect(find.byKey(const Key('interview_card_iv_302')), findsOneWidget);
        expect(find.byKey(const Key('interview_card_iv_303')), findsOneWidget);
        // Later stages live on the Bookings tab.
        expect(find.byKey(const Key('interview_card_bk_2100')), findsNothing);
        expect(find.byKey(const Key('interview_card_bk_2048')), findsNothing);
        await tapKey(t, 'interview_card_iv_302');
        expect(env.where, '/interviews/iv_302');
      });

      testWidgets('empty: message and a Find a worker button', (t) async {
        final env = await open(t, route: '/interviews', returning: false);
        expect(find.text('No interviews yet'), findsOneWidget);
        await tapKey(t, 'interviews_empty_find_btn');
        expect(env.where, '/discover/category');
      });

      testWidgets('reachable from the Account tab', (t) async {
        final env = await launchDiscover(
          t,
          overrides: [interviewRepositoryProvider.overrideWithValue(_Spy())],
        );
        await env.tapKey('nav_account');
        await env.tapKey('account_interviews_btn');
        expect(env.where, '/interviews');
        await settle(t); // let the list request finish
      });
    });

    testWidgets(
      'Home through service search, profile and slot to request detail',
      (t) async {
        final spy = _Spy();
        final env = await launchDiscover(
          t,
          overrides: [interviewRepositoryProvider.overrideWithValue(spy)],
        );
        await env.tapKey('home_find_worker_btn');
        await env.search('cook');
        await env.tapKey('discover_category_tile_cook');
        await env.tapKey('discover_next_btn');
        await env.tapKey('discover_engagement_partTime');
        await env.tapKey('discover_next_btn');
        await env.tapKey('discover_next_btn');
        await env.tapKey('discover_window_morning');
        await env.tapKey('discover_next_btn');
        await env.tapKey('discover_shortcut_tomorrow');
        await env.tapKey('discover_next_btn');
        await env.tapKey('discover_next_btn');
        expect(env.where, '/discover/review');
        await tapKey(t, 'discover_search_btn');
        expect(env.where, '/workers');
        await t.scrollUntilVisible(
          find.byKey(const Key('worker_card_cook-4')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tapKey(t, 'worker_card_cook-4');
        expect(env.where, '/workers/cook-4');
        await tapKey(t, 'worker_request_interview_btn');
        await pickDateAndSlot(t);
        await tapKey(t, 'interview_submit_btn');
        expect(spy.createCalls, 1);
        expect(spy.lastRequest?.workerId, 'cook-4');
        expect(spy.lastRequest?.requirement.timing?.hours, (
          from: '08:00',
          to: '12:00',
        ));
        expect(find.text('Request sent'), findsOneWidget);
        await viewRequest(t);
        expect(env.where, '/interviews/iv_401');
        expect(chipText('Scheduled'), findsOneWidget);
      },
    );

    testWidgets('Flow D: worker profile -> request -> date/time -> detail', (
      t,
    ) async {
      final env = await open(t, route: '/workers/cook-4');
      env.draftNotifier
        ..setTiming(initialTiming(TimingVariant.fullTime))
        ..setStartDate(DateTime(2026, 10, 10))
        ..setBudget(const Budget(period: BudgetPeriod.monthly, flexible: true));
      await tapKey(t, 'worker_request_interview_btn');
      expect(env.where, '/interviews/new');
      await pickDateAndSlot(t);
      await tapKey(t, 'interview_submit_btn');
      await viewRequest(t);
      expect(env.where, '/interviews/iv_401');
      expect(chipText('Scheduled'), findsOneWidget);
    });
  });
}
