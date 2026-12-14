// LIVE: worker search -> profile -> slots -> interview request against the dev backend, using the
// app's own providers and repositories (nothing mocked).
//
//   Skipped unless SEVANEST_LIVE=1 with the approved test customer:
//
//     $env:SEVANEST_LIVE = '1'; $env:SEVANEST_TEST_MOBILE = '<number>'; $env:SEVANEST_TEST_OTP = '<otp>'
//     flutter test test/live/worker_interview_live_test.dart
//
//   Read-only unless SEVANEST_CREATE_TEST_INTERVIEW=1, which makes one request with a worker who
//   has no open one, reschedules it, and cancels the request and its booking again.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/core/storage/device_id_store.dart';
import 'package:sevanest_customer/core/storage/secure_session_store.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/authentication/data/auth_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/catalog_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/worker_profile/presentation/providers/worker_profile_providers.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';
import 'package:sevanest_customer/features/worker_search/presentation/providers/worker_search_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../helpers/fakes.dart';

class _TestDevice implements DeviceIdStore {
  final id = const Uuid().v4();
  @override
  Future<String> get() async => id;
}

void main() {
  final env = Platform.environment;
  final mobile = env['SEVANEST_TEST_MOBILE'];
  final otp = env['SEVANEST_TEST_OTP'];
  test(
    'LIVE dev search, profile, slots and interview request',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = InMemorySessionStore();
      final c = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig(
              env: AppEnv.dev,
              apiBaseUrl: env['SEVANEST_API_BASE'] ?? AppConfig.dev.apiBaseUrl,
              useMocks: false,
            ),
          ),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(c.dispose);
      final auth = AuthRepositoryRemote(c.read(dioProvider), _TestDevice());
      await auth.requestOtp(mobile!);
      final tokens = await auth.verifyOtp(mobile, otp!);
      await store.write(access: tokens.access, refresh: tokens.refresh);

      c.listen(categoriesProvider, (_, _) {});
      c.listen(addressesProvider, (_, _) {});
      final service = (await c.read(
        categoriesProvider.future,
      )).firstWhere((s) => s.id == 'HOUSE_MAID');
      final address = (await c.read(
        addressesProvider.future,
      )).firstWhere((a) => a.isServiceable == true);
      final now = indiaWallTime(DateTime.now());
      DateTime day(int plus) => DateTime(now.year, now.month, now.day + plus);
      c.read(requirementDraftProvider.notifier)
        ..setService(service.id)
        ..setEngagement(EngagementType.fullTime)
        ..setAddress(address)
        ..setTiming(initialTiming(TimingVariant.fullTime))
        ..setStartDate(day(2))
        ..setBudget(const Budget(period: BudgetPeriod.monthly, flexible: true));

      // Search and count carry the same filters.
      c.listen(workerFiltersProvider, (_, _) {});
      c.listen(workerSearchProvider, (_, _) {});
      final matches = await c.read(workerSearchProvider.future);
      final query = c.read(workerQueryProvider)!;
      expect(query.areaId, isNot(address.area));
      expect(query.hours, (from: '08:00', to: '16:00'));
      c.listen(workerCountProvider(query), (_, _) {});
      final count = await c.read(workerCountProvider(query).future);
      expect(matches.items, isNotEmpty);
      expect(count, greaterThanOrEqualTo(matches.items.length));
      final search = c.read(workerSearchRepositoryProvider);
      expect(
        await search.count(
          query.withFilters(const WorkerFilters(minExperienceMonths: 600)),
        ),
        0,
      );

      // A worker without an open request, so none is duplicated.
      final bookings = c.read(bookingRepositoryProvider);
      final taken = {
        for (final b in (await bookings.list()).items)
          if (b.status != BookingStatus.cancelled) b.workerId,
      };
      final card = matches.items.firstWhere((w) => !taken.contains(w.id));
      c.listen(workerDetailProvider(card.id), (_, _) {});
      final worker = await c.read(workerDetailProvider(card.id).future);
      expect(worker.id, card.id);
      expect(worker.verified && worker.canRequestInterview, isTrue);

      final repo = c.read(interviewRepositoryProvider);
      final today = await repo.slots(worker.id, day(0));
      final offered = await repo.slots(worker.id, day(1));
      await repo.slots(worker.id, day(13));
      await expectLater(
        repo.slots(worker.id, day(14)),
        throwsA(isA<AppFailure>()),
      );
      expect(offered, isNotEmpty);
      final soon = today
          .where((s) => isFutureStart(day(0), s.startMinutes, now))
          .map((s) => s.startMinutes - now.hour * 60 - now.minute)
          .firstOrNull;
      // ignore: avoid_print
      print(
        'matches $count; starts today ${today.length} (first in ${soon ?? '-'} min), '
        'tomorrow ${offered.length}',
      );
      if (env['SEVANEST_CREATE_TEST_INTERVIEW'] != '1') return;

      // The last start of the day lies outside the 08:00-16:00 requirement: only a booking made
      // with forInterview accepts it.
      final slot = offered.last.id;
      final request = InterviewRequest(
        workerId: worker.id,
        type: InterviewType.interview,
        date: day(1),
        slot: slot,
        requirement: c.read(requirementDraftProvider),
        note: 'SevaNest dev QA test request',
      );
      final key = 'iv-qa-${const Uuid().v4()}';
      final made = await repo.create(request, idempotencyKey: key);
      try {
        final again = await repo.create(request, idempotencyKey: key);
        expect(again.id, made.id, reason: 'a retry is the same request');
        final detail = await repo.get(made.id);
        expect(detail.bookingId, made.bookingId);
        expect(detail.workerId, worker.id);
        expect(detail.date, day(1));
        expect(detail.slot, slot);
        expect(detail.status, InterviewStatus.requested);
        expect((await repo.list()).items.any((i) => i.id == made.id), isTrue);
        final other = offered[offered.length - 2].id;
        final moved = await repo.reschedule(
          made.id,
          day(1),
          other,
          idempotencyKey: key,
        );
        expect(moved.slot, other);
        // ignore: avoid_print
        print(
          'requested $slot, moved to $other, actions '
          '${detail.actions.map((a) => a.name).join(',')}',
        );
      } finally {
        final cancelled = await repo.cancel(made.id, reason: 'QA test done');
        await bookings.cancel(made.bookingId, 'QA test done');
        expect(cancelled.status, InterviewStatus.cancelled);
        // ignore: avoid_print
        print('cancelled the QA request and its booking');
      }
    },
    skip: env['SEVANEST_LIVE'] != '1' || mobile == null || otp == null,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
