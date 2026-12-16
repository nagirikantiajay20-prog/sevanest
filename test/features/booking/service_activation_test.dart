// Manual service activation: `POST /bookings/{id}/start` and `/complete`.
// Everything here is mocked; nothing talks to a backend.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/service_action_provider.dart';

import '../../helpers/discover_harness.dart';
import '../../helpers/fakes.dart';

Booking _booking(
  String status,
  List<String>? allowed, {
  String? startDate = '2026-11-07',
}) => Booking.fromJson({
  'id': 'b1',
  'status': status,
  'workerId': 'w1',
  'worker': {'displayName': 'Lakshmi D.'},
  'startDate': ?startDate,
  'allowedActions': ?allowed,
})!;

/// Only what the service screens read and send.
class _Repo implements BookingRepository {
  _Repo(this.booking);
  Booking booking;
  final sent = <(String, String)>[];
  Object? fail;
  Completer<void>? gate;
  var gets = 0;

  Future<void> _step(String step, String key) async {
    sent.add((step, key));
    await gate?.future;
    final f = fail;
    if (f != null) throw f;
    booking = step == 'start'
        ? _booking('ACTIVE', ['complete'])
        : _booking('COMPLETED', ['rate']);
  }

  @override
  Future<void> start(String id, {required String idempotencyKey}) =>
      _step('start', idempotencyKey);

  @override
  Future<void> complete(String id, {required String idempotencyKey}) =>
      _step('complete', idempotencyKey);

  @override
  Future<Booking> get(String id, {CancelToken? cancel}) async {
    gets++;
    return booking;
  }

  @override
  Future<BookingPage> list({String? cursor}) async =>
      BookingPage([booking], null);

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  group('contract', () {
    test('start and complete come only from allowedActions', () {
      expect(
        _booking('CONFIRMED', ['start', 'cancel']).actions,
        containsAll([BookingAction.start, BookingAction.cancel]),
      );
      expect(
        _booking('ACTIVE', ['complete']).actions,
        contains(BookingAction.complete),
      );
      for (final b in [
        _booking('CONFIRMED', []),
        _booking('CONFIRMED', null),
        _booking('ACTIVE', null),
      ]) {
        expect(b.actions, isNot(contains(BookingAction.start)));
        expect(b.actions, isNot(contains(BookingAction.complete)));
      }
    });

    test('POSTs {} with the Idempotency-Key and reads nothing back', () async {
      final seen = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          seen.add(o);
          return jsonBody('{}', 200);
        });
      final repo = BookingRepositoryRemote(dio);
      await repo.start('b 1', idempotencyKey: 'key-start');
      await repo.complete('b 1', idempotencyKey: 'key-done');
      expect(seen.map((o) => (o.method, o.path)), [
        ('POST', '/bookings/b%201/start'),
        ('POST', '/bookings/b%201/complete'),
      ]);
      expect(seen.map((o) => o.data), [
        <String, Object?>{},
        <String, Object?>{},
      ]);
      expect(seen.map((o) => o.headers['Idempotency-Key']), [
        'key-start',
        'key-done',
      ]);
    });
  });

  group('sending', () {
    (ProviderContainer, ServiceActionNotifier) setUpFor(_Repo repo) {
      final c = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              env: AppEnv.dev,
              apiBaseUrl: 'http://x',
              useMocks: false,
            ),
          ),
          bookingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      return (c, c.read(serviceActionProvider('b1').notifier));
    }

    test('a second tap while sending is ignored', () async {
      final repo = _Repo(_booking('CONFIRMED', ['start']))
        ..gate = Completer<void>();
      final (c, n) = setUpFor(repo);
      final first = n.run(ServiceStep.start);
      expect(c.read(serviceActionProvider('b1')), isTrue);
      expect(await n.run(ServiceStep.start), isNull);
      repo.gate!.complete();
      expect((await first)!.error, isNull);
      expect(repo.sent, hasLength(1));
      expect(c.read(serviceActionProvider('b1')), isFalse);
    });

    test('a lost answer is retried with the same key', () async {
      for (final failure in <Object>[
        const NetworkFailure(null, true),
        const ServerFailure(),
        const ConflictFailure(null, 'IDEMPOTENCY_IN_PROGRESS'),
      ]) {
        final repo = _Repo(_booking('CONFIRMED', ['start']))..fail = failure;
        final (_, n) = setUpFor(repo);
        expect((await n.run(ServiceStep.start))!.error, failure);
        repo.fail = null;
        await n.run(ServiceStep.start);
        expect(repo.sent[0].$2, repo.sent[1].$2, reason: '$failure');
      }
    });

    test('a refusal gets a new key, so it is not replayed tomorrow', () async {
      final repo = _Repo(_booking('CONFIRMED', ['start']))
        ..fail = const ValidationFailure(null, {}, 'START_TOO_EARLY');
      final (_, n) = setUpFor(repo);
      await n.run(ServiceStep.start);
      await n.run(ServiceStep.start);
      expect(repo.sent[0].$2, isNot(repo.sent[1].$2));
    });

    test('the booking is read again after success and after failure', () async {
      final repo = _Repo(_booking('CONFIRMED', ['start']));
      final (c, n) = setUpFor(repo);
      c.listen(bookingProvider('b1'), (_, _) {});
      await c.read(bookingProvider('b1').future);
      await n.run(ServiceStep.start);
      expect(
        (await c.read(bookingProvider('b1').future)).status,
        BookingStatus.active,
      );
      repo.fail = const NetworkFailure();
      final before = repo.gets;
      await n.run(ServiceStep.complete);
      await c.read(bookingProvider('b1').future);
      expect(repo.gets, greaterThan(before));
    });
  });

  group('screens', () {
    Future<void> open(WidgetTester t, _Repo repo, String route) async {
      final env = await launchDiscover(
        t,
        height: 1600,
        overrides: [bookingRepositoryProvider.overrideWithValue(repo)],
      );
      await env.go(route);
      await t.pumpAndSettle();
    }

    Future<void> tap(WidgetTester t, String key) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pump();
      await t.tap(find.byKey(Key(key)));
      // Not pumpAndSettle: the primary button keeps animating.
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    testWidgets('nothing is sent until the customer confirms', (t) async {
      final repo = _Repo(_booking('CONFIRMED', ['start']));
      await open(t, repo, '/bookings/b1');
      expect(repo.sent, isEmpty);
      await tap(t, 'booking_start_btn');
      await tap(t, 'service_step_keep_btn');
      expect(repo.sent, isEmpty);
      await tap(t, 'booking_start_btn');
      await tap(t, 'service_step_confirm_btn');
      expect(repo.sent.single.$1, 'start');
      expect(find.text('Service started.'), findsOneWidget);
      expect(find.byKey(const Key('booking_start_btn')), findsNothing);
      expect(find.byKey(const Key('booking_complete_btn')), findsOneWidget);
    });

    testWidgets('CONFIRMED without `start` offers no Start', (t) async {
      final repo = _Repo(_booking('CONFIRMED', ['cancel']));
      await open(t, repo, '/bookings/b1');
      expect(find.byKey(const Key('booking_start_btn')), findsNothing);
      expect(find.byKey(const Key('booking_complete_btn')), findsNothing);
    });

    testWidgets('START_TOO_EARLY names the start date and stays confirmed', (
      t,
    ) async {
      final repo = _Repo(_booking('CONFIRMED', ['start']))
        ..fail = const ConflictFailure(null, 'START_TOO_EARLY');
      await open(t, repo, '/bookings/b1');
      await tap(t, 'booking_start_btn');
      await tap(t, 'service_step_confirm_btn');
      expect(
        find.textContaining("It's too early to start this service."),
        findsOneWidget,
      );
      expect(find.textContaining('7 Nov'), findsWidgets);
      expect(find.byKey(const Key('booking_start_btn')), findsOneWidget);
    });

    testWidgets('a timeout does not claim success or failure', (t) async {
      final repo = _Repo(_booking('ACTIVE', ['complete']))
        ..fail = const NetworkFailure(null, true);
      await open(t, repo, '/bookings/b1');
      await tap(t, 'booking_complete_btn');
      await tap(t, 'service_step_confirm_btn');
      expect(find.textContaining("We couldn't confirm that."), findsOneWidget);
      expect(find.text('Service completed.'), findsNothing);
    });

    testWidgets('Active service completes and then offers rating', (t) async {
      final repo = _Repo(_booking('ACTIVE', ['complete']));
      await open(t, repo, '/services/current?bookingId=b1');
      await tap(t, 'service_complete_btn');
      await tap(t, 'service_step_confirm_btn');
      expect(repo.sent.single.$1, 'complete');
      expect(find.byKey(const Key('service_complete_btn')), findsNothing);
      expect(find.byKey(const Key('service_rate_btn')), findsOneWidget);
    });
  });
}
