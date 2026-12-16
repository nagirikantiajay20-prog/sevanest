import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/active_service/domain/attendance.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart'
    show istDate;

/// Seeded attendance for the active mock booking `bk_2048` (dev toggle only).
class AttendanceRepositoryMock implements AttendanceRepository {
  AttendanceRepositoryMock(this._state, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final MockApiState Function() _state;
  final DateTime Function() _now;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  final _raised = <(String, String), AttendanceEntry>{};

  List<AttendanceEntry> _entries(String bookingId) {
    final today = istDate(_now());
    return [
      for (final item in _raised.entries)
        if (item.key.$1 == bookingId) item.value,
      if (bookingId == 'bk_2048')
        for (var i = 0; i < 3; i++)
          AttendanceEntry(
            id: 'at_$i',
            date: _day(DateTime(today.year, today.month, today.day - i)),
            status: i == 1 ? AttendanceStatus.absent : AttendanceStatus.present,
            recordedBy: i == 1
                ? AttendanceRecorder.admin
                : AttendanceRecorder.worker,
            note: i == 1 ? 'Called in sick' : null,
          ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<AttendancePage> page(String bookingId, {String? cursor}) => mockCall(
    _state(),
    () => AttendancePage(
      _state().mode == MockMode.empty ? const [] : _entries(bookingId),
      null,
    ),
  );

  @override
  Future<AttendanceSummary> summary(String bookingId, String month) =>
      mockCall(_state(), () {
        final e = _state().mode != MockMode.empty
            ? _entries(bookingId).where((x) => x.date.startsWith(month))
            : const <AttendanceEntry>[];
        int c(AttendanceStatus s) => e.where((x) => x.status == s).length;
        return AttendanceSummary(
          month: month,
          present: c(AttendanceStatus.present),
          absent: c(AttendanceStatus.absent),
          exception: c(AttendanceStatus.exception),
          late: c(AttendanceStatus.late),
          leave: c(AttendanceStatus.leave),
        );
      });

  @override
  Future<AttendanceEntry> raiseException(
    String bookingId, {
    required String date,
    required String note,
    required String idempotencyKey,
  }) => mockCall(_state(), () {
    final key = (bookingId, idempotencyKey);
    final previous = _raised[key];
    if (previous != null) {
      if (previous.date == date && previous.note == note) return previous;
      throw const ValidationFailure(null, {}, 'IDEMPOTENCY_KEY_REUSED');
    }
    if (_entries(bookingId).any((e) => e.date == date)) {
      throw const ConflictFailure(
        'Entry exists',
        'ATTENDANCE_ALREADY_RECORDED',
      );
    }
    final e = AttendanceEntry(
      id: 'at_x${_raised.length}',
      date: date,
      status: AttendanceStatus.exception,
      recordedBy: AttendanceRecorder.customer,
      note: note,
    );
    _raised[key] = e;
    return e;
  });
}
