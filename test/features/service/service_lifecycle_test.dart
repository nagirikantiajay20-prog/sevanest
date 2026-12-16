import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/service_transition.dart';
import 'package:sevanest_customer/features/home/data/home_repository_remote.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/notifications/domain/notification.dart';
import 'package:sevanest_customer/features/notifications/domain/push_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';
import '../../helpers/notification_fakes.dart';

void main() {
  final writes = <RequestOptions>[];
  var failPost = false;
  var rejectEarly = false;
  var applyPost = true;
  var denied = false;
  var status = 'CONFIRMED';
  var date = '2026-10-09';
  final requests = <String>[];
  late FakePushService push;
  const alert = 'Worker unavailable';
  const message =
      'The matched worker is not available. We will find another worker for you.';
  Finder k(String key) => find.byKey(Key(key));
  Map<String, dynamic> data(String id) => {
    'id': id,
    'status': id == 'old' ? 'NEW_REQUEST' : status,
    'availableFrom': '23:55',
    'categoryName': 'Cook',
    'startDate': date,
    'workerId': 'w1',
    'worker': {'displayName': 'Test worker', 'initials': 'TW'},
    'paymentId': id == 'old' ? null : 'pay_1',
    'allowedActions': denied
        ? <String>[]
        : id == 'old'
        ? ['cancel']
        : switch (status) {
            'CONFIRMED' => ['start', 'cancel'],
            'ACTIVE' => ['complete', 'report-attendance-exception', 'replace'],
            'COMPLETED' => ['rate'],
            _ => <String>[],
          },
  };
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    status = 'CONFIRMED';
    date = '2026-10-09';
    requests.clear();
    writes.clear();
    failPost = false;
    rejectEarly = false;
    applyPost = true;
    denied = false;
    push = FakePushService(state: PushPermission.granted);
  });
  final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
    ..httpClientAdapter = FakeAdapter((o) async {
      requests.add('${o.method} ${o.path}');
      if (o.method == 'POST') {
        writes.add(o);
        if (rejectEarly) {
          return jsonBody('{"code":"START_TOO_EARLY"}', 422);
        }
        if (applyPost) {
          status = switch (o.path) {
            '/bookings/bk_2048/start' => 'ACTIVE',
            '/bookings/bk_2048/complete' => 'COMPLETED',
            _ => throw StateError('Unexpected request'),
          };
        }
        return jsonBody('{}', failPost ? 500 : 200);
      }
      if (o.path == '/bookings') {
        return jsonBody(
          jsonEncode({
            'data': [data(o.queryParameters['page'] == 1 ? 'old' : 'bk_2048')],
            'meta': {'total': 21},
          }),
          200,
        );
      }
      return jsonBody(
        jsonEncode(
          o.path == '/customers/me/home'
              ? {
                  'activeBooking': data('bk_2048'),
                  'activeBookingsTotal': status == 'ACTIVE' ? 3 : 2,
                  if (status == 'CONFIRMED' || status == 'ACTIVE')
                    'todayAttendance': {
                      'bookingId': status == 'ACTIVE'
                          ? 'bk_2048'
                          : 'a76b42ac-2cd8-4fca-b87b-a3af98a17d74',
                      'workerName': 'Current worker',
                      'status': 'PRESENT',
                    },
                }
              : data(o.path.split('/').last),
        ),
        200,
      );
    });
  Future<DiscoverEnv> open(
    WidgetTester t, {
    String? path = '/bookings/bk_2048',
    String target = 'old',
    List<AppNotification>? inbox,
  }) async {
    AppNotification event(String id, String bookingId) =>
        AppNotification.fromJson({
          'id': id,
          'title': alert,
          'body': message,
          'event': 'WORKER_DECLINED',
          'route': {'type': 'booking', 'id': bookingId},
          'createdAt': '2026-10-09T04:30:00Z',
        })!;
    final env = await launchDiscover(
      t,
      height: 2100,
      push: push,
      notifications: FakeNotificationRepository(
        inbox ??
            [
              event('n1', target),
              event('n1', target),
              event('n2', 'bc2a81ee-c197-4f26-a584-a02093a7bc8e'),
            ],
      ),
      overrides: [
        bookingRepositoryProvider.overrideWithValue(
          BookingRepositoryRemote(dio),
        ),
      ],
    );
    if (path != null) await env.go(path);
    await t.pumpAndSettle();
    return env;
  }

  for (final d in ['2026-10-08', '2026-10-09', '2026-10-10']) {
    testWidgets(
      'Confirmed with start permitted, start date $d relative to 9 October',
      (t) async {
        date = d;
        await open(t);
        expect(find.text('Your booking is confirmed'), findsOneWidget);
        expect(k('booking_receipt_btn'), findsOneWidget);
        expect(k('booking_view_service_btn'), findsNothing);
        expect(
          k('service_start_btn'),
          d == '2026-10-10' ? findsNothing : findsOneWidget,
        );
        expect(find.text(alert), findsNothing);
        expect(writes, isEmpty);
      },
    );
  }
  testWidgets(
    'Scheduled refresh never starts service or generates a decline alert',
    (t) async {
      await open(t);
      final old = requests.length;
      await t.pump(const Duration(hours: 24));
      await t.pumpAndSettle();
      expect(requests.length, greaterThan(old));
      expect(writes, isEmpty);
      expect(find.text(alert), findsNothing);
      expect(k('booking_view_service_btn'), findsNothing);
    },
  );
  testWidgets(
    'Backend becomes ACTIVE and foreground event exposes attendance',
    (t) async {
      final env = await open(t);
      status = 'ACTIVE';
      push.foreground.add(
        const PushMessage(
          title: 'Service started',
          data: {
            'routeType': 'booking',
            'routeId': 'bk_2048',
            'event': 'BOOKING_STARTED',
          },
        ),
      );
      await t.pumpAndSettle();
      expect(k('booking_view_service_btn'), findsOneWidget);
      await t.pump(const Duration(seconds: 7));
      await t.pumpAndSettle();
      await env.tapKey('booking_view_service_btn');
      expect(env.where, '/services/current');
      expect(k('service_today_card'), findsOneWidget);
      expect(k('service_summary_card'), findsOneWidget);
      expect(k('service_report_missing_btn'), findsOneWidget);
      expect(k('service_replace_btn'), findsOneWidget);
      expect(k('service_complete_btn'), findsOneWidget);
    },
  );
  testWidgets(
    'Other booking alert visible while paid booking remains confirmed',
    (t) async {
      await open(t);
      push.foreground.add(
        const PushMessage(
          title: alert,
          body: message,
          data: {
            'routeType': 'booking',
            'routeId': 'old',
            'event': 'WORKER_DECLINED',
          },
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(alert), findsOneWidget);
      expect(find.text('Booking #OLD'), findsOneWidget);
      expect(find.text('Your booking is confirmed'), findsOneWidget);
      expect(k('booking_receipt_btn'), findsOneWidget);
      await t.pump(const Duration(seconds: 7));
      await t.pumpAndSettle();
    },
  );
  const fullId = '725db7a1-f171-4cba-8801-38d71aff0011';
  test(
    'Booking references match the backend prefix while navigation keeps the full ID',
    () {
      final booking = Booking.fromJson(data(fullId))!;
      expect(booking.reference, '725DB7');
      expect(booking.id, fullId);
      expect(Booking.shortReference('b1'), 'B1');
    },
  );
  for (final (title, body) in [
    (
      'Worker declined booking',
      'Asha K. declined booking #725DB7 (service date: 7 Nov 2026). Reason: Schedule conflict. We will find another worker for you.',
    ),
    (
      'Worker did not respond in time',
      'The matched worker did not respond in time for booking #725DB7. We are finding another worker for you.',
    ),
  ]) {
    testWidgets(
      'Inbox shows the full supplied message once and opens the right ID: $title',
      (t) async {
        final item = AppNotification.fromJson({
          'id': 'd1',
          'event': 'WORKER_DECLINED',
          'title': title,
          'body': body,
          'route': {'type': 'booking', 'id': fullId},
          'createdAt': '2026-10-09T04:30:00Z',
        })!;
        final env = await open(t, path: '/notifications', inbox: [item]);
        expect(find.text(title), findsOneWidget);
        expect(t.widget<Text>(find.text(body)).maxLines, isNull);
        expect(find.textContaining('#725DB7'), findsOneWidget);
        expect(k('notification_booking_d1'), findsNothing);
        expect(find.textContaining('FF0011'), findsNothing);
        await env.tapKey('notification_row_d1');
        expect(env.where, '/bookings/$fullId');
        expect(requests, contains('GET /bookings/$fullId'));
        expect(find.text('725DB7'), findsOneWidget);
        expect(writes, isEmpty);
      },
    );
  }
  for (final target in ['old', 'bk_2048']) {
    testWidgets(
      'Decline inbox event opens its referenced booking and reads current state $target',
      (t) async {
        final env = await open(t, path: '/notifications', target: target);
        expect(find.text(alert), findsNWidgets(2));
        expect(find.text('Booking #BC2A81'), findsOneWidget);
        expect(
          find.text('Booking #${Booking.shortReference(target)}'),
          findsOneWidget,
        );
        await env.tapKey('notification_row_n1');
        expect(env.where, '/bookings/$target');
        expect(requests, contains('GET /bookings/$target'));
        if (target != 'old') {
          expect(find.text('Your booking is confirmed'), findsOneWidget);
        } else {
          expect(k('booking_receipt_btn'), findsNothing);
        }
      },
    );
  }
  for (final s in ['CONFIRMED', 'ACTIVE']) {
    testWidgets('Home card destination for $s', (t) async {
      status = s;
      final env = await open(t, path: null);
      final home =
          env.container.read(homeRepositoryProvider) as FakeHomeRepository;
      home.data = (await t.runAsync(() => HomeRepositoryRemote(dio).fetch()))!;
      env.container.invalidate(homeProvider);
      await t.pumpAndSettle();
      expect(
        find.text(s == 'ACTIVE' ? 'View all (3)' : 'View all (2)'),
        findsOneWidget,
      );
      expect(k('home_attendance_open_btn'), findsOneWidget);
      await env.tapKey('home_active_booking_card');
      expect(
        env.where,
        s == 'ACTIVE' ? '/services/current' : '/bookings/bk_2048',
      );
    });
  }
  testWidgets('Home opens the running service alongside a newer confirmation', (
    t,
  ) async {
    final env = await open(t, path: null);
    final home =
        env.container.read(homeRepositoryProvider) as FakeHomeRepository;
    home.data = (await t.runAsync(() => HomeRepositoryRemote(dio).fetch()))!;
    env.container.invalidate(homeProvider);
    await t.pumpAndSettle();
    expect(find.text('Confirmed'), findsWidgets);
    expect(find.text('Booking #A76B42'), findsOneWidget);
    status = 'ACTIVE';
    await env.tapKey('home_attendance_open_btn');
    expect(
      requests,
      contains('GET /bookings/a76b42ac-2cd8-4fca-b87b-a3af98a17d74'),
    );
    expect(k('service_today_card'), findsOneWidget);
  });
  for (final (state, label) in [
    ('NEW_REQUEST', 'Request received'),
    ('PENDING_PAYMENT', 'Payment due'),
  ]) {
    testWidgets('Home identifies $state without reporting an active service', (
      t,
    ) async {
      status = state;
      final env = await open(t, path: null);
      final home =
          env.container.read(homeRepositoryProvider) as FakeHomeRepository;
      home.data = (await t.runAsync(() => HomeRepositoryRemote(dio).fetch()))!;
      env.container.invalidate(homeProvider);
      await t.pumpAndSettle();
      expect(find.text(label), findsWidgets);
      if (state == 'NEW_REQUEST') {
        expect(find.text('Matched'), findsNothing);
      }
      expect(k('home_attendance_open_btn'), findsNothing);
      await env.tapKey('home_active_booking_card');
      expect(env.where, '/bookings/bk_2048');
      expect(k('service_start_btn'), findsNothing);
      expect(k('booking_view_service_btn'), findsNothing);
    });
  }
  testWidgets('Account finds the only active booking on the second page', (
    t,
  ) async {
    status = 'ACTIVE';
    final env = await open(t, path: '/account');
    await env.tapKey('account_active_services_btn');
    expect(requests.where((r) => r == 'GET /bookings'), hasLength(2));
    expect(requests, contains('GET /bookings/bk_2048'));
    expect(k('service_today_card'), findsOneWidget);
  });
  testWidgets('Two concurrent approvals only submit once', (t) async {
    final env = await open(t);
    final action = env.container.read(
      serviceTransitionProvider('bk_2048').notifier,
    );
    final first = action.submit(BookingAction.start);
    expect(await action.submit(BookingAction.start), isNull);
    await t.pumpAndSettle();
    expect((await first)?.status, BookingStatus.active);
    expect(writes, hasLength(1));
  });
  testWidgets('Stale direct service link for CONFIRMED booking', (t) async {
    await open(t, path: '/services/current?bookingId=bk_2048');
    expect(k('service_today_card'), findsNothing);
    expect(k('service_view_booking_btn'), findsOneWidget);
    expect(k('service_report_missing_btn'), findsNothing);
  });
  testWidgets(
    'Reopening app refreshes confirmed booking to active without a notification',
    (t) async {
      await open(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      status = 'ACTIVE';
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(k('booking_view_service_btn'), findsOneWidget);
      expect(k('booking_replace_btn'), findsOneWidget);
      expect(k('booking_pay_btn'), findsNothing);
    },
  );
  testWidgets('Cancellation removes live service controls', (t) async {
    status = 'ACTIVE';
    await open(t, path: '/services/current?bookingId=bk_2048');
    expect(k('service_report_missing_btn'), findsOneWidget);
    status = 'CANCELLED';
    push.foreground.add(
      const PushMessage(
        title: 'Booking cancelled',
        data: {
          'routeType': 'booking',
          'routeId': 'bk_2048',
          'event': 'BOOKING_CANCELLED',
        },
      ),
    );
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 7));
    await t.pumpAndSettle();
    expect(k('service_report_missing_btn'), findsNothing);
    expect(k('service_today_card'), findsNothing);
  });
  for (final s in ['CANCELLED', 'COMPLETED', 'NEW_REQUEST']) {
    testWidgets('No live service action on $s', (t) async {
      status = s;
      await open(t);
      expect(k('booking_view_service_btn'), findsNothing);
      expect(k('booking_replace_btn'), findsNothing);
    });
  }

  test('midnight and shift use India time, even for a device in UTC', () {
    final day = DateTime(2026, 10, 9);
    final midnight = DateTime.utc(2026, 10, 8, 18, 30);
    final shift = DateTime.utc(2026, 10, 9, 5, 30);
    expect(
      Booking.nextShiftBoundary(
        day,
        '11:00',
        midnight.subtract(const Duration(seconds: 1)),
      ),
      midnight,
    );
    expect(Booking.nextShiftBoundary(day, '11:00', midnight), shift);
    expect(Booking.nextShiftBoundary(day, '11:00', shift), isNull);
    expect(Booking.nextShiftBoundary(day, '29:61', midnight), isNull);
  });
  testWidgets(
    'Explicit cancel, start, complete and read back rating eligibility',
    (t) async {
      final env = await open(t);
      await env.tapKey('service_start_btn');
      await env.tapKey('dialog_cancel_btn');
      expect(writes, isEmpty);
      await env.tapKey('service_start_btn');
      await env.tapKey('service_start_confirm');
      expect(writes.single.path, '/bookings/bk_2048/start');
      expect(env.where, '/services/current');
      expect(k('service_today_card'), findsOneWidget);
      await env.tapKey('service_complete_btn');
      await env.tapKey('dialog_cancel_btn');
      expect(writes, hasLength(1));
      await env.tapKey('service_complete_btn');
      await env.tapKey('service_complete_confirm');
      expect(writes.last.path, '/bookings/bk_2048/complete');
      expect(
        writes
            .map((e) => e.headers['Idempotency-Key'])
            .whereType<String>()
            .toSet(),
        hasLength(2),
      );
      expect(
        writes.every((e) => e.data is Map && (e.data as Map).isEmpty),
        isTrue,
      );
      expect(k('service_today_card'), findsNothing);
      expect(k('service_rate_btn'), findsOneWidget);
      expect(k('service_complete_btn'), findsNothing);
    },
  );
  testWidgets('A server start-date rejection leaves the booking confirmed', (
    t,
  ) async {
    rejectEarly = true;
    final env = await open(t);
    await env.tapKey('service_start_btn');
    await env.tapKey('service_start_confirm');
    expect(find.textContaining('agreed start date'), findsOneWidget);
    expect(find.text('Your booking is confirmed'), findsOneWidget);
    expect(k('booking_view_service_btn'), findsNothing);
    expect(writes, hasLength(1));
  });
  testWidgets('A worker starting at the shift boundary appears without push', (
    t,
  ) async {
    await open(t);
    status = 'ACTIVE';
    await t.pump(const Duration(hours: 24));
    await t.pumpAndSettle();
    expect(k('booking_view_service_btn'), findsOneWidget);
    expect(writes, isEmpty);
  });
  testWidgets('Lost response with successful readback uses one POST', (
    t,
  ) async {
    failPost = true;
    final env = await open(t);
    await env.tapKey('service_start_btn');
    await env.tapKey('service_start_confirm');
    expect(writes, hasLength(1));
    expect(env.where, '/services/current');
  });
  testWidgets('Failed start preserves status and retry key', (t) async {
    failPost = true;
    applyPost = false;
    final env = await open(t);
    await env.tapKey('service_start_btn');
    await env.tapKey('service_start_confirm');
    expect(find.textContaining("couldn't confirm the change"), findsOneWidget);
    expect(k('service_start_btn'), findsOneWidget);
    expect(writes, hasLength(1));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    failPost = false;
    applyPost = true;
    await env.tapKey('service_start_btn');
    await env.tapKey('service_start_confirm');
    expect(writes, hasLength(2));
    expect(
      writes.last.headers['Idempotency-Key'],
      writes.first.headers['Idempotency-Key'],
    );
  });
  testWidgets('No customer write permission keeps active service read-only', (
    t,
  ) async {
    denied = true;
    final env = await open(t);
    expect(k('service_start_btn'), findsNothing);
    status = 'ACTIVE';
    await env.go('/services/current?bookingId=bk_2048');
    expect(k('service_today_card'), findsOneWidget);
    expect(k('service_complete_btn'), findsNothing);
    expect(k('service_report_missing_btn'), findsNothing);
    expect(k('service_replace_btn'), findsNothing);
    expect(writes, isEmpty);
  });
}
