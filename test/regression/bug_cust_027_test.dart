// BUG-CUST-027 (request an interview from the shortlist), plus the BUG-CUST-021 cases: the call
// explanation on a proposed time and scheduling from an existing booking.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/favourites/presentation/providers/favourites_providers.dart';
import 'package:sevanest_customer/features/interview_trial/data/interview_repository_remote.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/requirement_draft.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_mock.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_parts.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';
import '../helpers/favourites_repository_mock.dart';

Finder k(String key) => find.byKey(Key(key));

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await settle(t);
}

/// Records what would be sent.
class _Interviews implements InterviewRepository {
  final requests = <InterviewRequest>[];

  /// What an existing booking resolves to; null = it has no interview yet.
  String? openId;
  Object? lookupFails;
  Interview value = const Interview(
    id: 'iv1',
    status: InterviewStatus.requested,
    type: InterviewType.interview,
    workerId: 'cook-4',
  );

  @override
  Future<String?> interviewIdFor(
    String bookingId, {
    bool openOnly = false,
  }) async {
    if (lookupFails != null) throw lookupFails!;
    return openId;
  }

  @override
  Future<Interview> create(
    InterviewRequest request, {
    required String idempotencyKey,
  }) async {
    requests.add(request);
    return value;
  }

  @override
  Future<Interview> get(String id, {CancelToken? cancel}) async => value;

  @override
  Future<List<InterviewSlot>> slots(String workerId, DateTime date) async => [
    for (var h = 9; h < 18; h++) InterviewSlot(slotId(h * 60)),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [hasBookings] seeds the mock bookings (cook-2 scheduled, cook-3 matched, cook-5 completed).
Future<DiscoverEnv> launch(
  WidgetTester t,
  InterviewRepository interviews, {
  bool hasBookings = false,
}) => launchDiscover(
  t,
  height: 2000,
  overrides: <Override>[
    interviewRepositoryProvider.overrideWithValue(interviews),
    bookingRepositoryProvider.overrideWithValue(
      BookingRepositoryMock(
        () => MockApiState(returningUser: hasBookings),
        now: () => testNow,
      ),
    ),
    favouritesRepositoryProvider.overrideWithValue(
      FavouritesRepositoryMock(() => const MockApiState(returningUser: true)),
    ),
  ],
);

Future<void> open(WidgetTester t, DiscoverEnv env, String route) async {
  await env.go(route);
  await settle(t);
}

/// Tomorrow at 10:00 (the picker starts on the first free time, so OK is enough).
Future<void> pickTime(WidgetTester t) async {
  await tapKey(t, 'interview_date_1');
  final first = find
      .byWidgetPredicate((w) => '${w.key}'.contains('interview_slot_'))
      .first;
  await t.ensureVisible(first);
  await t.tap(first);
  await settle(t);
}

bool canSubmit(WidgetTester t) =>
    t
        .widget<FilledButton>(
          find.descendant(
            of: k('interview_submit_btn'),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  group('BUG-CUST-027 request an interview from the shortlist', () {
    testWidgets('card button: asks only what is missing, sends once', (
      t,
    ) async {
      final repo = _Interviews();
      final env = await launch(t, repo);
      await tapKey(t, 'nav_favourites');
      await tapKey(t, 'favs_request_interview_cook-5');
      expect(env.where, '/interviews/new');
      expect(find.text('Start a search first'), findsNothing);
      // The worker's only service and the default address are preselected.
      expect(k('interview_service_cook'), findsOneWidget);
      expect(k('interview_address_h1'), findsOneWidget);

      await pickTime(t);
      expect(canSubmit(t), isFalse); // type of work still missing
      await tapKey(t, 'interview_engagement_fullTime');
      await t.ensureVisible(k('interview_submit_btn'));
      await t.tap(k('interview_submit_btn'));
      await t.tap(k('interview_submit_btn'), warnIfMissed: false);
      await settle(t);

      final sent = repo.requests.single;
      expect(sent.workerId, 'cook-5');
      expect(sent.bookingId, isNull);
      expect(sent.requirement.serviceId, 'cook');
      expect(sent.requirement.engagement, EngagementType.fullTime);
      expect(sent.requirement.address?.id, 'h1');
      // The Find a worker draft is left alone.
      expect(env.container.read(requirementDraftProvider).isEmpty, isTrue);
    });

    testWidgets('profile from the shortlist opens that worker, one form', (
      t,
    ) async {
      final env = await launch(t, _Interviews());
      await tapKey(t, 'nav_favourites');
      // The identity row opens the profile; the card's middle is the interview button.
      await t.tap(
        find.descendant(
          of: k('worker_card_cook-5'),
          matching: find.byType(GlassAvatar),
        ),
      );
      await settle(t);
      expect(env.where, '/workers/cook-5');
      await t.ensureVisible(k('worker_request_interview_btn'));
      await t.tap(k('worker_request_interview_btn'));
      await t.tap(k('worker_request_interview_btn'), warnIfMissed: false);
      await settle(t);
      expect(env.where, '/interviews/new');
      // One Back returns to the profile: the second tap opened nothing.
      await t.binding.handlePopRoute();
      await settle(t);
      expect(env.where, '/workers/cook-5');
    });

    testWidgets('a leftover search for another service is not reused', (
      t,
    ) async {
      final repo = _Interviews();
      final env = await launch(t, repo);
      env.draftNotifier
        ..setService('driver')
        ..setEngagement(EngagementType.partTime)
        ..setAddress(testHome);
      await open(t, env, '/interviews/new?workerId=cook-4&from=shortlist');
      expect(k('interview_address_h1'), findsNothing); // the draft has one
      await tapKey(t, 'interview_engagement_fullTime');
      await pickTime(t);
      await tapKey(t, 'interview_submit_btn');
      expect(repo.requests.single.requirement.serviceId, 'cook');
    });

    testWidgets('an existing interview is opened, nothing new is sent', (
      t,
    ) async {
      final repo = _Interviews()..openId = 'iv_301';
      final env = await launch(t, repo, hasBookings: true);
      await open(t, env, '/workers/cook-2?from=shortlist');
      await tapKey(t, 'worker_request_interview_btn');
      expect(env.where, '/interviews/iv_301');
      expect(repo.requests, isEmpty);
    });

    testWidgets('a matched request without an interview is reused', (t) async {
      final repo = _Interviews();
      final env = await launch(t, repo, hasBookings: true);
      await open(t, env, '/workers/cook-3?from=shortlist');
      await tapKey(t, 'worker_request_interview_btn');
      expect(env.where, '/interviews/new');
      expect(k('interview_address_h1'), findsNothing);
      await pickTime(t);
      await tapKey(t, 'interview_submit_btn');
      expect(repo.requests.single.bookingId, 'iv_303');
      expect(repo.requests.single.workerId, 'cook-3');
    });

    testWidgets('when the lookup fails nothing is opened or sent', (t) async {
      final repo = _Interviews()..lookupFails = const NetworkFailure();
      final env = await launch(t, repo, hasBookings: true);
      await open(t, env, '/workers/cook-3?from=shortlist');
      await tapKey(t, 'worker_request_interview_btn');
      expect(env.where, '/workers/cook-3');
      expect(find.byType(SnackBar), findsOneWidget);
    });

    test('reusing a booking posts only the interview', () async {
      final paths = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          if (o.method == 'POST') paths.add(o.uri.path);
          return jsonBody(
            '{"id":"iv1","bookingId":"","type":"INTERVIEW","status":"REQUESTED"}',
            201,
          );
        });
      final repo = InterviewRepositoryRemote(
        dio,
        BookingRepositoryRemote(dio),
        WorkerSearchRepositoryMock(() => const MockApiState()),
        areaIdFor: (d) async => 'a1',
      );
      await repo.create(
        InterviewRequest(
          workerId: 'w1',
          type: InterviewType.interview,
          date: DateTime(2026, 10, 10),
          slot: '10:00',
          requirement: const RequirementDraft(),
          bookingId: 'bk_1',
        ),
        idempotencyKey: 'k1',
      );
      expect(paths, ['/interviews']);
    });
  });

  group('BUG-CUST-021', () {
    testWidgets('Schedule interview on a booking schedules that booking', (
      t,
    ) async {
      final repo = _Interviews();
      final env = await launch(t, repo, hasBookings: true);
      await open(t, env, '/bookings/iv_303');
      await tapKey(t, 'booking_schedule_btn');
      await pickTime(t);
      await tapKey(t, 'interview_submit_btn');
      expect(repo.requests.single.bookingId, 'iv_303');
    });

    testWidgets('a proposed time still says when calling opens', (t) async {
      final repo = _Interviews()
        ..value = const Interview(
          id: 'iv1',
          status: InterviewStatus.rescheduleProposed,
          type: InterviewType.interview,
          workerId: 'cook-4',
          workerPhone: '+919000000001',
        );
      final env = await launch(t, repo);
      await open(t, env, '/interviews/iv1');
      expect(k('interview_call_after_confirm'), findsOneWidget);
      expect(k('interview_call_btn'), findsNothing);
      expect(find.textContaining('+919000000001'), findsNothing);
    });
  });
}
