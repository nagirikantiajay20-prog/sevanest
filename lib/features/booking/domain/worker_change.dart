import 'package:sevanest_customer/features/booking/domain/booking.dart';

/// Shared by "Replace worker" (ACTIVE) and "Find another worker" (after a completed interview/trial).
/// Contract: docs/openapi.json (`CreateReplacementDto`, `FindAnotherWorkerDto`).

const otherReasonCode = 'OTHER';

/// The fixed enum of the contract. A code outside it is never offered or sent.
const replacementReasonCodes = [
  'WORK_QUALITY',
  'BEHAVIOUR',
  'ATTENDANCE',
  'MISMATCH',
  'WORKER_UNAVAILABLE',
  otherReasonCode,
];

/// `reason` (description) and `notes` limits of both DTOs.
const reasonMaxLength = 1000;
const notesMaxLength = 500;

/// One `replacementReasons` entry of `GET /reference-data`: send [code], show [label].
class ReasonOption {
  const ReasonOption(this.code, this.label);
  final String code;
  final String label;

  /// Keeps known codes only, once each, and skips entries the backend marks disabled
  /// (`isEnabled` / `enabled` false) or without a label.
  static List<ReasonOption> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final seen = <String>{};
    return [
      for (final e in raw)
        if (e is Map &&
            e['code'] is String &&
            replacementReasonCodes.contains(e['code']) &&
            e['label'] is String &&
            (e['label'] as String).trim().isNotEmpty &&
            e['isEnabled'] != false &&
            e['enabled'] != false &&
            seen.add(e['code'] as String))
          ReasonOption(e['code'] as String, (e['label'] as String).trim()),
    ];
  }
}

enum WorkerChangeError {
  reasonMissing,
  reasonDisabled,
  descriptionRequired,
  descriptionTooLong,
  notesTooLong,
}

/// Trimmed answers of the form; empty text is null.
class WorkerChangeInput {
  WorkerChangeInput({required this.reasonCode, String? reason, String? notes})
    : reason = _clean(reason),
      notes = _clean(notes);
  final String? reasonCode;
  final String? reason;
  final String? notes;

  static String? _clean(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// The first problem, or null when the request may be sent. [enabled] are the codes of the
  /// current reference data.
  WorkerChangeError? validate(Iterable<String> enabled) {
    final code = reasonCode;
    if (code == null || code.isEmpty) return WorkerChangeError.reasonMissing;
    if (!enabled.contains(code)) return WorkerChangeError.reasonDisabled;
    if (code == otherReasonCode && reason == null) {
      return WorkerChangeError.descriptionRequired;
    }
    if ((reason?.length ?? 0) > reasonMaxLength) {
      return WorkerChangeError.descriptionTooLong;
    }
    if ((notes?.length ?? 0) > notesMaxLength) {
      return WorkerChangeError.notesTooLong;
    }
    return null;
  }
}

/// A booking as `FindAnotherWorkerBookingView` returns it.
class LinkedBooking {
  const LinkedBooking({
    required this.id,
    required this.status,
    this.workerId,
    this.replacesBookingId,
  });
  final String id;
  final BookingStatus status;
  final String? workerId;
  final String? replacesBookingId;

  static LinkedBooking? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    return LinkedBooking(
      id: j['id'] as String,
      status: bookingStatusFrom(j['status']),
      workerId: s(j['workerId']),
      replacesBookingId: s(j['replacesBookingId']),
    );
  }
}

/// `FindAnotherWorkerResponse`. Everything shown comes from here or from a re-read; no status is
/// ever set locally.
class FindAnotherResult {
  const FindAnotherResult({
    required this.reasonCode,
    required this.reason,
    this.notes,
    required this.original,
    required this.successor,
  });
  final String reasonCode;
  final String reason;
  final String? notes;
  final LinkedBooking original;
  final LinkedBooking successor;

  /// Null when the body is not that response (e.g. the booking itself came back).
  static FindAnotherResult? fromJson(Object? json) {
    if (json is! Map) return null;
    final j = json['data'] is Map ? json['data'] as Map : json;
    final req = j['request'];
    final original = LinkedBooking.fromJson(j['originalBooking']);
    final successor = LinkedBooking.fromJson(j['successorBooking']);
    if (original == null || successor == null) return null;
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    return FindAnotherResult(
      reasonCode: req is Map ? s(req['reasonCode']) ?? '' : '',
      reason: req is Map ? s(req['reason']) ?? '' : '',
      notes: req is Map ? s(req['notes']) : null,
      original: original,
      successor: successor,
    );
  }
}
