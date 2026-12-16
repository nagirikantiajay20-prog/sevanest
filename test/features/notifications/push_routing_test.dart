import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/notifications/domain/notification.dart';

void main() {
  test(
    'Only an exact, already displayed booking reference suppresses the label',
    () {
      const route = '/bookings/725db7a1-f171-4cba-8801-38d71aff0011';
      expect(
        notificationBookingReference(route, body: 'Worker unavailable'),
        '725DB7',
      );
      expect(
        notificationBookingReference(route, title: 'Booking #725db7'),
        isNull,
      );
      expect(
        notificationBookingReference(route, body: 'Booking #725DB7.'),
        isNull,
      );
      expect(
        notificationBookingReference(route, body: 'Booking #725DB71'),
        '725DB7',
      );
      expect(notificationBookingReference('/payments/725db7'), isNull);
      final invalid = routeForPushData({
        'routeType': 'booking',
        'routeId': '../other',
        'event': 'WORKER_DECLINED',
      });
      expect(invalid, '/notifications');
      expect(
        notificationBookingReference(invalid, body: 'Booking #725DB7'),
        isNull,
      );
    },
  );

  test('payload forms route to the right screen', () {
    expect(routeForPushData({'route': 'rating:b1'}), '/ratings/b1');
    expect(
      routeForPushData({
        'route': {'type': 'ticket', 'id': 't1'},
      }),
      '/support/t1',
    );
    expect(routeForPushData({'type': 'booking', 'id': 'b1'}), '/bookings/b1');
    expect(routeForPushData({'type': 'rating'}), '/notifications');
    expect(routeForPushData({}), '/notifications');
  });
}
