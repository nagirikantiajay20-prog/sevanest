// IT-029: a MATCHED booking with an interview already requested must not offer "Schedule
// interview" again.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';

import '../helpers/discover_harness.dart';

class _Bookings implements BookingRepository {
  @override
  Future<Booking> get(String id, {CancelToken? cancel}) async =>
      Booking.fromJson({
        'id': 'bk_x',
        'status': 'MATCHED',
        'workerId': 'w1',
        'allowedActions': ['schedule', 'cancel'],
      })!;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What `GET /bookings/{id}/interviews` and `GET /interviews/{id}` answer.
class _Interviews implements InterviewRepository {
  Interview? open;
  Object? fails;

  @override
  Future<String?> interviewIdFor(
    String bookingId, {
    bool openOnly = false,
  }) async {
    if (fails != null) throw fails!;
    return open?.id;
  }

  @override
  Future<Interview> get(String id, {CancelToken? cancel}) async => open!;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Interview _requested([InterviewType type = InterviewType.interview]) =>
    Interview.fromJson({
      'id': 'iv1',
      'bookingId': 'bk_x',
      'type': type == InterviewType.trial ? 'TRIAL' : 'INTERVIEW',
      'status': 'REQUESTED',
      'preferredAt': '2026-11-03T10:30:00.000Z',
      'allowedActions': ['reschedule', 'cancel'],
    })!;

void main() {
  Future<DiscoverEnv> open(WidgetTester t, _Interviews interviews) async {
    final env = await launchDiscover(
      t,
      overrides: [
        bookingRepositoryProvider.overrideWithValue(_Bookings()),
        interviewRepositoryProvider.overrideWithValue(interviews),
      ],
    );
    t.view.physicalSize = const Size(1170, 3600);
    await env.go('/bookings/bk_x');
    await _settle(t);
    return env;
  }

  Finder k(String key) => find.byKey(Key(key));

  testWidgets('pending request: says so, with details and reschedule', (
    t,
  ) async {
    await open(t, _Interviews()..open = _requested());
    expect(find.text('Interview requested'), findsWidgets);
    expect(find.text('Waiting for the worker to respond'), findsOneWidget);
    expect(find.textContaining('4 PM'), findsOneWidget); // 10:30 UTC in IST
    expect(find.text('Schedule interview'), findsNothing);
    expect(k('booking_schedule_btn'), findsNothing);
    expect(k('booking_interview_btn'), findsOneWidget);
    expect(k('booking_reschedule_btn'), findsOneWidget);
  });

  testWidgets('a pending trial is named a trial', (t) async {
    await open(t, _Interviews()..open = _requested(InterviewType.trial));
    expect(find.text('Trial requested'), findsWidgets);
  });

  testWidgets('no interview yet: Schedule interview stays', (t) async {
    await open(t, _Interviews());
    expect(k('booking_schedule_btn'), findsOneWidget);
    expect(find.text('Interview requested'), findsNothing);
    expect(k('booking_reschedule_btn'), findsNothing);
  });

  testWidgets('re-reading the booking after submitting picks the request up', (
    t,
  ) async {
    final interviews = _Interviews();
    final env = await open(t, interviews);
    interviews.open = _requested();
    // What the request form does once the backend accepts.
    env.container.invalidate(bookingProvider('bk_x'));
    await _settle(t);
    expect(find.text('Interview requested'), findsWidgets);
    expect(k('booking_schedule_btn'), findsNothing);
  });

  testWidgets('lookup failed: the customer can still schedule', (t) async {
    await open(t, _Interviews()..fails = Exception('down'));
    expect(k('booking_schedule_btn'), findsOneWidget);
  });
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}
