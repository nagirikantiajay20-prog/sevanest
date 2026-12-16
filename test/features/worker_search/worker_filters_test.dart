// Step 4.4 Filters: the sheet (apply / reset / close), the badge, and what reaches the search.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_remote.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';
import 'package:sevanest_customer/features/worker_search/presentation/providers/worker_search_providers.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/filter_sheet.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';

/// pumpAndSettle ignores the mock's latency timer, so wait it out explicitly.
Future<void> settle(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

void main() {
  test('WorkerFilters: count and equality', () {
    expect(const WorkerFilters().count, 0);
    const f = WorkerFilters(
      availability: AvailabilityFilter.morning,
      language: 'hi',
    );
    expect(f.count, 2);
    expect(
      f,
      const WorkerFilters(
        availability: AvailabilityFilter.morning,
        language: 'hi',
      ),
    );
    expect(
      const WorkerQuery(category: 'c', areaId: 'a'),
      isNot(const WorkerQuery(category: 'c', areaId: 'a', filters: f)),
    );
  });

  test('remote sends only the filters that are set', () async {
    final seen = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        seen.add(o);
        return jsonBody('{"data":[],"meta":{"total":0}}', 200);
      });
    final repo = WorkerSearchRepositoryRemote(dio);
    await repo.search(const WorkerQuery(category: 'C', areaId: 'a'));
    expect(seen.last.queryParameters.keys, isNot(contains('language')));
    expect(seen.last.queryParameters.keys, isNot(contains('availableFrom')));

    await repo.search(
      const WorkerQuery(
        category: 'C',
        areaId: 'a',
        filters: WorkerFilters(
          availability: AvailabilityFilter.afternoon,
          language: 'hi',
          minExperienceMonths: 36,
        ),
      ),
    );
    final q = seen.last.queryParameters;
    expect(q['availableFrom'], '12:00');
    expect(q['availableTo'], '17:00');
    expect(q['language'], 'hi');
    expect(q['minExperienceMonths'], 36);
  });

  test('weekdays and the monthly budget reach search and count', () async {
    final seen = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        seen.add(o);
        return jsonBody('{"total":0,"data":[],"meta":{"total":0}}', 200);
      });
    final repo = WorkerSearchRepositoryRemote(dio);
    const q = WorkerQuery(
      category: 'C',
      areaId: 'a',
      days: {7, 1, 3},
      budgetMax: 12000,
    );
    await repo.search(q);
    await repo.count(q.withFilters(const WorkerFilters(language: 'hi')));
    for (final o in seen) {
      expect(o.queryParameters['weekdays'], 'MON,WED,SUN');
      expect(o.queryParameters['budgetMaxMinor'], 1200000);
    }

    await repo.search(const WorkerQuery(category: 'C', areaId: 'a'));
    expect(seen.last.queryParameters.keys, isNot(contains('weekdays')));
    expect(seen.last.queryParameters.keys, isNot(contains('budgetMaxMinor')));
  });

  test('a changed day or budget is a new query; day order is not', () {
    const q = WorkerQuery(
      category: 'c',
      areaId: 'a',
      days: {1, 2},
      budgetMax: 9000,
    );
    const same = WorkerQuery(
      category: 'c',
      areaId: 'a',
      days: {2, 1},
      budgetMax: 9000,
    );
    expect(q, same);
    expect(q.hashCode, same.hashCode);
    expect(
      q,
      isNot(
        const WorkerQuery(
          category: 'c',
          areaId: 'a',
          days: {1},
          budgetMax: 9000,
        ),
      ),
    );
    expect(
      q,
      isNot(
        const WorkerQuery(
          category: 'c',
          areaId: 'a',
          days: {1, 2},
          budgetMax: 9500,
        ),
      ),
    );
  });

  test('only a real monthly ceiling filters the search', () {
    int? max(Budget b) => b.searchMax;
    const month = BudgetPeriod.monthly;
    expect(max(const Budget(min: 6000, max: 12000, period: month)), 12000);
    // A typed amount above the slider is still a ceiling; the open top is not.
    expect(max(const Budget(min: 6000, max: 60000, period: month)), 60000);
    expect(max(const Budget(min: 6000, max: 40000, period: month)), isNull);
    expect(max(const Budget(min: 9000, max: 1000, period: month)), isNull);
    expect(
      max(const Budget(min: 0, max: 12000, flexible: true, period: month)),
      isNull,
    );
    expect(
      max(const Budget(min: 100, max: 200, period: BudgetPeriod.hourly)),
      isNull,
    );
  });

  for (final (period, shown) in [
    (BudgetPeriod.hourly, findsOneWidget),
    (BudgetPeriod.monthly, findsNothing),
  ]) {
    testWidgets('results budget notice: ${period.name}', (t) async {
      final env = await launchDiscover(t);
      env.stepsOneToThree(EngagementType.fullTime);
      env.draftNotifier.setBudget(Budget(min: 100, max: 200, period: period));
      await env.go('/workers');
      await settle(t);
      expect(find.textContaining('hourly budget does not narrow'), shown);
    });
  }

  group('Filter sheet', () {
    Future<DiscoverEnv> open(WidgetTester t) async {
      final env = await launchDiscover(t);
      env.stepsOneToThree(EngagementType.fullTime);
      await env.go('/discover/review');
      await env.go('/workers');
      await settle(t);
      return env;
    }

    WorkerFilters filters(DiscoverEnv e) =>
        e.container.read(workerQueryProvider)!.filters;

    Future<void> tapKey(WidgetTester t, String key) async {
      await t.tap(find.byKey(Key(key)));
      await settle(t);
    }

    testWidgets('SRCH-08 Apply re-searches from page 1, requirement kept', (
      t,
    ) async {
      final env = await open(t);
      await t.drag(find.byType(ListView).last, const Offset(0, -20000));
      await settle(t);
      expect(
        env.container.read(workerSearchProvider).requireValue.items.length,
        greaterThan(20),
      );

      await tapKey(t, 'results_filter_btn');
      await tapKey(t, 'filter_language_ta');
      await tapKey(t, 'filter_experience_36');
      await tapKey(t, 'filter_apply_btn');

      final q = env.container.read(workerQueryProvider)!;
      expect(q.category, 'cook');
      expect(q.engagement, EngagementType.fullTime);
      expect(q.filters.language, 'ta');
      expect(q.filters.minExperienceMonths, 36);
      // List replaced by page 1 of the filtered search, and every row matches.
      final items = env.container.read(workerSearchProvider).requireValue.items;
      expect(items, isNotEmpty);
      expect(
        items.every(
          (w) => w.languages.contains('ta') && (w.experienceMonths ?? 0) >= 36,
        ),
        isTrue,
      );
      expect(find.byKey(const Key('results_filter_badge')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('results_filter_badge')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('SRCH-09 Reset clears the chips; Apply drops the badge', (
      t,
    ) async {
      final env = await open(t);
      await tapKey(t, 'results_filter_btn');
      await tapKey(t, 'filter_availability_morning');
      await tapKey(t, 'filter_apply_btn');
      expect(filters(env).count, 1);

      await tapKey(t, 'results_filter_btn');
      await tapKey(t, 'filter_reset_btn');
      await tapKey(t, 'filter_apply_btn');
      expect(filters(env).count, 0);
      expect(
        t
            .widget<Badge>(find.byKey(const Key('results_filter_badge')))
            .isLabelVisible,
        isFalse,
      );
    });

    testWidgets('Close discards unsaved edits', (t) async {
      final env = await open(t);
      await tapKey(t, 'results_filter_btn');
      await tapKey(t, 'filter_language_hi');
      await tapKey(t, 'filter_close_btn');
      expect(filters(env).count, 0);
      expect(find.byKey(const Key('filter_apply_btn')), findsNothing);
    });

    testWidgets('sheet reopens with the applied choices selected', (t) async {
      await open(t);
      await tapKey(t, 'results_filter_btn');
      await tapKey(t, 'filter_language_hi');
      await tapKey(t, 'filter_apply_btn');
      await tapKey(t, 'results_filter_btn');
      final chip = t.widget<FilterChoice>(
        find.byKey(const Key('filter_language_hi')),
      );
      expect(chip.selected, isTrue);
    });
  });
}
