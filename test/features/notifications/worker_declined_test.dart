// WORKER_DECLINED pushes and inbox rows. Mocked; no FCM or backend involved.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/notifications/data/local_push_display.dart';
import 'package:sevanest_customer/features/notifications/domain/notification.dart';

void main() {
  const fields = {
    'event': 'WORKER_DECLINED',
    'bookingReference': '#725DB7',
    'declineKind': 'TIMEOUT',
    'reason': 'No answer',
  };

  test('a legacy payload with only bookingId opens that booking', () {
    expect(routeForPushData({'bookingId': 'b1'}), '/bookings/b1');
    expect(routeForPushData({...fields, 'bookingId': 'b1'}), '/bookings/b1');
    expect(
      routeForPushData({'routeType': 'booking', 'bookingId': 'b1'}),
      '/bookings/b1',
    );
  });

  test('an explicit route is never replaced by bookingId', () {
    expect(
      routeForPushData({
        'routeType': 'booking',
        'routeId': 'b2',
        'bookingId': 'b1',
      }),
      '/bookings/b2',
    );
    expect(
      routeForPushData({
        'routeType': 'ticket',
        'routeId': 't1',
        'bookingId': 'b1',
      }),
      '/support/t1',
    );
  });

  test('the display reference is never used as an id', () {
    expect(routeForPushData(fields), '/notifications');
    expect(routeForPushData({'bookingId': '#725DB7'}), '/notifications');
  });

  test('a rejection and a timeout each open their own booking', () {
    for (final (kind, id) in const [('REJECTED', 'b1'), ('TIMEOUT', 'b2')]) {
      expect(
        routeForPushData({
          ...fields,
          'declineKind': kind,
          'bookingId': id,
          'startDate': '2026-11-07',
        }),
        '/bookings/$id',
      );
    }
  });

  test('the inbox keeps the backend wording and shows all of it', () {
    const body =
        'Lakshmi declined booking #725DB7 (service date: 7 Nov). Reason: Unwell. '
        'We will find another worker for you.';
    final n = AppNotification.fromJson({
      'id': 'n1',
      'event': 'WORKER_DECLINED',
      'title': 'Worker declined booking',
      'body': body,
      'route': {'type': 'booking', 'id': 'b1'},
      'createdAt': '2026-11-01T10:00:00Z',
    })!;
    expect((n.title, n.body), ('Worker declined booking', body));
    expect(n.showsFullBody, isTrue);
  });

  test('a tapped local notification payload survives a restart', () {
    final m = LocalPushDisplay.decode(
      jsonEncode({
        't': 'T',
        'b': 'B',
        'd': {'bookingId': 'b1'},
      }),
    )!;
    expect(
      (m.title, m.body, routeForPushData(m.data)),
      ('T', 'B', '/bookings/b1'),
    );
    expect(LocalPushDisplay.decode(null), isNull);
    expect(LocalPushDisplay.decode('not json'), isNull);
  });
}
