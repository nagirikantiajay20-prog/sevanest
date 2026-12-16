// LIVE integration test for module 10: read-only requests to the deployed backend (not mocked).
//
//   Skipped unless SEVANEST_LIVE=1, with the backend test customer from the environment:
//
//     $env:SEVANEST_LIVE = '1'; $env:SEVANEST_TEST_MOBILE = '<number>'; $env:SEVANEST_TEST_OTP = '<otp>'
//     flutter test test/live/service_live_test.dart
//
//   It never calls `POST /ratings`: a rating cannot be edited or deleted by the customer, so a
//   test must not leave one behind.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/core/storage/device_id_store.dart';
import 'package:sevanest_customer/core/storage/secure_session_store.dart';
import 'package:sevanest_customer/features/active_service/data/attendance_repository_remote.dart';
import 'package:sevanest_customer/features/active_service/domain/attendance.dart';
import 'package:sevanest_customer/features/authentication/data/auth_repository_remote.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/ratings/data/rating_repository_remote.dart';
import 'package:sevanest_customer/features/replacement/data/replacement_repository_remote.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart'
    show istDate;
import 'package:uuid/uuid.dart';

import '../helpers/fakes.dart';

class _RandomDeviceId implements DeviceIdStore {
  final String id = const Uuid().v4();
  @override
  Future<String> get() async => id;
}

void main() {
  final env = Platform.environment;
  final live = env['SEVANEST_LIVE'] == '1';
  final mobile = env['SEVANEST_TEST_MOBILE'];
  final otp = env['SEVANEST_TEST_OTP'];
  final baseUrl = env['SEVANEST_API_BASE'] ?? AppConfig.dev.apiBaseUrl;

  test(
    'LIVE active service / history / rating: reads only',
    () async {
      final store = InMemorySessionStore();
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig(env: AppEnv.dev, apiBaseUrl: baseUrl, useMocks: false),
          ),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);
      final dio = container.read(dioProvider);
      final attendance = AttendanceRepositoryRemote(dio);
      final ratings = RatingRepositoryRemote(dio);
      const unknown = '00000000-0000-4000-8000-000000000000';

      // Anonymous calls are refused.
      await expectLater(
        attendance.page(unknown),
        throwsA(isA<UnauthorizedFailure>()),
      );
      await expectLater(ratings.mine(), throwsA(isA<UnauthorizedFailure>()));

      final auth = AuthRepositoryRemote(dio, _RandomDeviceId());
      await auth.requestOtp(mobile!);
      final tokens = await auth.verifyOtp(mobile, otp!);
      await store.write(access: tokens.access, refresh: tokens.refresh);

      // A customer token may read attendance (request 28: confirmed by the Swagger, not by data).
      await expectLater(
        attendance.page(unknown),
        throwsA(isA<NotFoundFailure>()),
      );
      await expectLater(
        attendance.summary(unknown, '2026-10'),
        throwsA(isA<NotFoundFailure>()),
      );
      // Not rated = null, never an error.
      expect(await ratings.forBooking(unknown), isNull);

      final mine = await ratings.mine();
      // ignore: avoid_print
      print('LIVE my ratings: ${mine.items.length}, next: ${mine.nextCursor}');
      for (final r in mine.items) {
        expect(r.bookingId, isNotEmpty);
        expect(r.score, greaterThanOrEqualTo(1));
      }

      final repo = BookingRepositoryRemote(dio);
      final bookings = <Booking>[];
      String? cursor;
      do {
        final batch = await repo.list(cursor: cursor);
        bookings.addAll(batch.items);
        cursor = batch.nextCursor;
      } while (cursor != null);
      // ignore: avoid_print
      print('LIVE bookings: ${bookings.map((b) => b.status.name).toList()}');

      const filter = HistoryFilter();
      final history = await repo.history(filter);
      final totals = await repo.historySummary(filter);
      expect(totals.totalServices, greaterThanOrEqualTo(0));
      expect(totals.distinctWorkers, greaterThanOrEqualTo(0));
      // ignore: avoid_print
      print(
        'LIVE history: ${history.items.length} rows, ${totals.totalServices} services',
      );
      // Read one real detail per state even when there is no running service.
      final seen = <BookingStatus>{};
      for (final item in bookings) {
        if (!seen.add(item.status)) continue;
        final detail = await repo.get(item.id);
        expect(detail.id, item.id);
        expect(detail.status, isNot(BookingStatus.unknown));
        if (detail.status == BookingStatus.cancelled ||
            detail.status == BookingStatus.newRequest) {
          expect(
            detail.canStart || detail.canComplete || detail.canReportException,
            isFalse,
          );
          expect(detail.actions, isNot(contains(BookingAction.replace)));
          expect(detail.actions, isNot(contains(BookingAction.rate)));
          expect(await ratings.forBooking(detail.id), isNull);
        }
        // ignore: avoid_print
        print(
          'LIVE detail: ${detail.status.name}, actions ${detail.actions.map((a) => a.name).toList()}',
        );
      }
      final service = bookings
          .where(
            (b) =>
                b.status == BookingStatus.active ||
                b.status == BookingStatus.completed ||
                b.status == BookingStatus.replacementRequested,
          )
          .firstOrNull;
      if (service == null) {
        // ignore: avoid_print
        print(
          'LIVE BLOCKED: no active, completed or replacement-requested service. Only inactive read checks are possible.',
        );
      }
      final sample =
          service ??
          bookings
              .where((b) => b.status == BookingStatus.cancelled)
              .firstOrNull;
      if (sample == null) return;
      final links = await ReplacementRepositoryRemote(dio).chain(sample.id);
      expect(links.map((e) => e.bookingId), contains(sample.id));
      expect(links.where((e) => e.current), hasLength(1));
      // ignore: avoid_print
      print(
        'LIVE replacement chain: ${links.length} links for ${sample.status.name}',
      );
      final page = await attendance.page(sample.id);
      // ignore: avoid_print
      print(
        'LIVE attendance of ${sample.status.name}: ${page.items.length} rows, '
        'statuses ${page.items.map((e) => e.status.name).toSet()}',
      );
      for (final e in page.items) {
        expect(e.date, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
        expect(e.status, isNot(AttendanceStatus.unknown));
        expect(e.recordedBy, isNotNull);
      }
      final now = istDate(DateTime.now());
      final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final summary = await attendance.summary(sample.id, month);
      // ignore: avoid_print
      print('LIVE monthly summary: ${summary.recorded} recorded');
      expect(summary.month, month);
      expect(
        summary.recorded,
        summary.present +
            summary.absent +
            summary.exception +
            summary.late +
            summary.leave,
      );
      // 404 (none) or a rating that belongs to this booking.
      if (service != null) {
        final r = await ratings.forBooking(service.id);
        if (r != null) expect(r.bookingId, service.id);
      }
    },
    skip: live && mobile != null && otp != null
        ? false
        : 'set SEVANEST_LIVE=1 and the test customer env vars',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
