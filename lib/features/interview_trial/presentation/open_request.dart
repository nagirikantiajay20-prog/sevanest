import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';

/// A booking that already names the worker and is still at the interview stage. With
/// [interviewId] there is an interview to show; without it the booking is waiting for one.
typedef OpenRequest = ({String bookingId, String? interviewId});

/// The customer's existing request with [workerId], so asking again never makes a second one.
/// Bookings past the interview stage are left to the backend's own rules.
Future<OpenRequest?> findOpenRequest(
  BookingRepository bookings,
  InterviewRepository interviews,
  String workerId,
) async {
  String? cursor;
  // Newest first: five pages is far beyond any open request.
  for (var page = 0; page < 5; page++) {
    final result = await bookings.list(cursor: cursor);
    for (final b in result.items) {
      final completed = b.status == BookingStatus.interviewTrialCompleted;
      final matched = b.status == BookingStatus.matched;
      if (b.workerId != workerId ||
          !(matched ||
              completed ||
              b.status == BookingStatus.interviewTrialScheduled)) {
        continue;
      }
      final id = await interviews.interviewIdFor(b.id, openOnly: !completed);
      if (id != null) return (bookingId: b.id, interviewId: id);
      if (matched) return (bookingId: b.id, interviewId: null);
    }
    cursor = result.nextCursor;
    if (cursor == null) break;
  }
  return null;
}
