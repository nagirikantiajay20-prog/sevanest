// BUG-CUST-014: "Others" - described, kept through reload, sent to staff without a worker.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_demo.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/authentication/data/auth_repository_demo.dart';
import 'package:sevanest_customer/features/interview_trial/data/interview_repository_over_bookings.dart';
import 'package:sevanest_customer/features/service_discovery/data/catalog_repository_mock.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/requirement_draft.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_remote.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  const described = RequirementDraft(
    serviceId: otherServiceId,
    address: testHome,
    description: '  Water the garden  ',
  );

  test('description: required, 500 max, no HTML', () {
    expect(isValidServiceDescription('  '), isFalse);
    expect(isValidServiceDescription('a' * 501), isFalse);
    expect(isValidServiceDescription('<b>'), isFalse);
    expect(isValidServiceDescription('a' * 500), isTrue);
  });

  test('description survives reload and edits, never a service switch', () {
    final d = described
        .withEngagement(EngagementType.oneTime)
        .withAddress(testHome)
        .withTiming(null)
        .withStartDate(DateTime(2026, 12))
        .withBudget(null);
    final back = RequirementDraft.fromJson(
      jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>,
    );
    expect(back.description, described.description);
    expect(d.withService(otherServiceId).description, described.description);
    expect(d.withService('cook').description, isNull);
  });

  test('POST body: OTHER sends the description; others keep their note', () {
    String? note(RequirementDraft d) =>
        InterviewRepositoryOverBookings.bookingRequest(
          d,
          areaId: 'a1',
          startDate: DateTime(2026, 12),
          from: '09:00',
          to: '18:00',
          note: 'review note',
        ).note;
    expect(note(described), 'Water the garden');
    // Stale custom text on a predefined service is ignored.
    expect(
      note(
        const RequirementDraft(
          serviceId: 'COOK',
          address: testHome,
          description: 'stale',
        ),
      ),
      'review note',
    );
  });

  test('search reads canRequestAdminMatching', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter(
        (o) async => jsonBody(
          '{"data":[],"meta":{"total":0},"canRequestAdminMatching":true}',
          200,
        ),
      );
    final page = await WorkerSearchRepositoryRemote(
      dio,
    ).search(const WorkerQuery(category: otherServiceId, areaId: 'a1'));
    expect(page.canRequestAdminMatching, isTrue);
  });

  test('demo addresses: deleting the default leaves none', () async {
    SharedPreferences.setMockInitialValues({demoMobileKey: '9000000000'});
    final repo = AddressRepositoryDemo();
    const input = AddressInput(
      line: 'a',
      area: 'Madhapur',
      city: 'Hyderabad',
      pincode: '500081',
    );
    final first = await repo.create(input);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await repo.create(input);
    await repo.delete(first.id);
    expect((await repo.list()).single.isDefault, isFalse);
  });

  testWidgets('Review -> Search -> staff request -> booking keeps the text', (
    t,
  ) async {
    final env = await launchDiscover(
      t,
      height: 1600,
      catalogRepository: FakeCatalogRepository(
        CatalogRepositoryMock.categories_,
      ),
    );
    final tomorrow = testNow.add(const Duration(days: 1));
    env.draftNotifier
      ..setService(otherServiceId)
      ..setDescription('Water the garden')
      ..setEngagement(EngagementType.partTime)
      ..setAddress(testHome)
      ..setTiming(
        const Timing(
          window: TimeWindow.morning,
          startMinutes: 480,
          endMinutes: 720,
          days: {1, 2, 3},
        ),
      )
      ..setStartDate(tomorrow)
      ..setBudget(const Budget(flexible: true, period: BudgetPeriod.monthly));
    await env.go('/discover/review');
    expect(find.text('Water the garden'), findsOneWidget);
    expect(find.byKey(const Key('discover_review_note')), findsNothing);
    await env.tapKey('discover_search_btn');
    expect(env.where, '/workers');
    await t.pump(const Duration(seconds: 2)); // mock latency
    await t.pumpAndSettle();
    await env.tapKey('results_request_staff_btn');
    await t.pump(const Duration(seconds: 2)); // mock latency
    await t.pumpAndSettle();
    expect(env.where, startsWith('/bookings/'));
    expect(find.text('Water the garden'), findsOneWidget);
    expect(env.container.read(requirementDraftProvider).isEmpty, isTrue);
  });

  testWidgets('step 1 needs a description; switching service drops it', (
    t,
  ) async {
    final env = await launchDiscover(
      height: 1600,
      t,
      catalogRepository: FakeCatalogRepository(
        CatalogRepositoryMock.categories_,
      ),
    );
    await env.go('/discover/category');
    bool canContinue() =>
        t
            .widget<FilledButton>(
              find.descendant(
                of: find.byKey(const Key('discover_next_btn')),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed !=
        null;
    const field = Key('discover_other_description');
    await env.tapKey('discover_category_tile_$otherServiceId');
    expect(canContinue(), isFalse);

    await t.ensureVisible(find.byKey(field));
    await t.enterText(find.byKey(field), 'Water the garden');
    await t.pumpAndSettle();
    expect(canContinue(), isTrue);
    expect(
      env.container.read(requirementDraftProvider).description,
      'Water the garden',
    );

    await env.tapKey('discover_category_tile_cook');
    expect(find.byKey(field), findsNothing);
    expect(env.container.read(requirementDraftProvider).description, isNull);
  });
}
