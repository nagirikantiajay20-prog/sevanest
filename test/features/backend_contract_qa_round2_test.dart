import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/active_service/domain/attendance.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';

Map<String, Object?> _booking(
  String status, {
  Object? paymentId = _absent,
  List<String>? allowed,
}) => {
  'id': 'b1',
  'status': status,
  'workerId': 'w1',
  'allowedActions': ?allowed,
  if (!identical(paymentId, _absent)) 'paymentId': paymentId,
};

const _absent = Object();

void main() {
  group('R2-PAY-021 refund amount', () {
    Map<String, Object?> pay(String status, {Object? refund}) => {
      'id': 'p1',
      'bookingId': 'b1',
      'status': status,
      'amountMinor': 50000,
      'refundAmountMinor': refund,
    };

    test('parsed on payment and receipt', () {
      final p = Payment.fromJson(pay('REFUND_PENDING', refund: 50000))!;
      expect(p.refundAmountMinor, 50000);
      expect(p.withCheckout(null).refundAmountMinor, 50000);
      final r = Receipt.fromJson({
        'receiptNumber': 'R1',
        'paymentId': 'p1',
        'bookingId': 'b1',
        'amountMinor': 50000,
        'status': 'REFUNDED',
        'refundAmountMinor': 50000,
      })!;
      expect(r.refundAmountMinor, 50000);
    });

    test('null or absent stays null (never derived locally)', () {
      expect(Payment.fromJson(pay('SUCCEEDED'))!.refundAmountMinor, isNull);
      final old = pay('SUCCEEDED')..remove('refundAmountMinor');
      expect(Payment.fromJson(old)!.refundAmountMinor, isNull);
    });
  });

  group('R2-SVC-001 receipt and active-service visibility', () {
    test('receipt follows paymentId, not allowedActions', () {
      for (final s in ['CONFIRMED', 'ACTIVE', 'COMPLETED', 'CANCELLED']) {
        final b = Booking.fromJson(
          _booking(s, paymentId: 'p1', allowed: const []),
        )!;
        expect(b.actions, contains(BookingAction.receipt), reason: s);
      }
    });

    test('paymentId null hides receipt even if the status is active', () {
      final b = Booking.fromJson(
        _booking('ACTIVE', paymentId: null, allowed: const ['replace']),
      )!;
      expect(b.actions, isNot(contains(BookingAction.receipt)));
      expect(b.actions, contains(BookingAction.replace));
    });

    test('older response without paymentId keeps the status rule', () {
      final b = Booking.fromJson(_booking('ACTIVE', allowed: const []))!;
      expect(b.actions, contains(BookingAction.receipt));
      final done = Booking.fromJson(_booking('COMPLETED', allowed: const []))!;
      expect(done.actions, isNot(contains(BookingAction.receipt)));
    });

    test('active service link follows status, replace follows the backend', () {
      expect(
        bookingScreenLinks(BookingStatus.active),
        contains(BookingAction.viewService),
      );
      expect(
        bookingScreenLinks(BookingStatus.confirmed),
        isNot(contains(BookingAction.viewService)),
      );
      final b = Booking.fromJson(_booking('ACTIVE', allowed: const []))!;
      expect(b.actions, isNot(contains(BookingAction.replace)));
    });
  });

  group('R2-SVC-002/003 attendance', () {
    test('every contract status maps', () {
      expect(attendanceStatusFrom('HALF_DAY'), AttendanceStatus.halfDay);
      for (final s in ['PRESENT', 'ABSENT', 'LATE', 'LEAVE', 'EXCEPTION']) {
        expect(attendanceStatusFrom(s), isNot(AttendanceStatus.unknown));
      }
      expect(attendanceStatusFrom('SOMETHING'), AttendanceStatus.unknown);
    });

    test('customer-recorded exception is identified', () {
      final e = AttendanceEntry.fromJson({
        'id': 'a1',
        'date': '2026-12-14',
        'status': 'EXCEPTION',
        'note': 'Did not come',
        'recordedBy': 'CUSTOMER',
      })!;
      expect(e.recordedByCustomer, isTrue);
      final w = AttendanceEntry.fromJson({
        'date': '2026-12-14',
        'status': 'PRESENT',
      })!;
      expect(w.recordedByCustomer, isFalse);
    });
  });
}
