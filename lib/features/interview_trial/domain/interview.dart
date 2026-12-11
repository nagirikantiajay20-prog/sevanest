import 'package:dio/dio.dart';
import 'package:sevanest_customer/features/service_discovery/domain/requirement_draft.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';

enum InterviewType { interview, trial }

/// Backend-owned status (`GET /interviews`: REQUESTED, CONFIRMED, RESCHEDULE_PROPOSED, DECLINED,
/// CANCELLED, COMPLETED). Backend CONFIRMED = the time is agreed, so it is [scheduled] here;
/// [confirmed] and [notAFit] describe the customer's decision on the worker afterwards (set from
/// the booking state). Anything unknown maps to [unknown] and renders neutrally ("Updated"); it
/// must never crash or be guessed (module 07).
enum InterviewStatus {
  requested,
  scheduled,
  rescheduleProposed,
  completed,
  cancelled,
  declined,
  confirmed,
  notAFit,
  unknown,
}

InterviewStatus interviewStatusFrom(Object? code) => switch (code is String
    ? code.toUpperCase()
    : null) {
  'REQUESTED' => InterviewStatus.requested,
  // The OpenAPI says CONFIRMED; the backend code names the same state ACCEPTED.
  'CONFIRMED' || 'ACCEPTED' => InterviewStatus.scheduled,
  'RESCHEDULE_PROPOSED' => InterviewStatus.rescheduleProposed,
  'COMPLETED' => InterviewStatus.completed,
  'CANCELLED' || 'CANCELED' => InterviewStatus.cancelled,
  'DECLINED' => InterviewStatus.declined,
  _ => InterviewStatus.unknown,
};

/// What the customer may do right now. The UI shows exactly these, nothing inferred. The backend's
/// `allowedActions` are reschedule, cancel, complete, accept-proposal and reject-proposal;
/// [confirm] and [decline] ("not a fit") come from the booking once the interview is completed.
enum InterviewAction {
  cancel,
  reschedule,
  complete,
  confirm,
  decline,
  acceptProposal,
  rejectProposal,
}

Set<InterviewAction> interviewActionsFrom(Object? raw) => {
  if (raw is List)
    for (final a in raw)
      if (a is String)
        ...switch (a.toLowerCase().replaceAll('_', '-')) {
          'cancel' => [InterviewAction.cancel],
          'reschedule' => [InterviewAction.reschedule],
          'complete' => [InterviewAction.complete],
          'accept-proposal' => [InterviewAction.acceptProposal],
          'reject-proposal' => [InterviewAction.rejectProposal],
          _ => const <InterviewAction>[],
        },
};

enum TimelineState { done, current, upcoming, failed }

class InterviewTimelineEntry {
  const InterviewTimelineEntry(this.title, this.state, [this.at]);
  final String title;
  final TimelineState state;
  final DateTime? at;
}

class Interview {
  const Interview({
    required this.id,
    required this.status,
    required this.type,
    required this.workerId,
    this.bookingId = '',
    this.worker,
    this.workerPhone,
    this.date,
    this.slot,
    this.proposedAt,
    this.note,
    this.requirement,
    this.timeline = const [],
    this.actions = const {},
  });

  final String id;
  final InterviewStatus status;
  final InterviewType type;
  final String workerId;

  /// The booking this interview belongs to (it names the worker).
  final String bookingId;

  /// The worker's public card, when the backend embeds it.
  final WorkerSummary? worker;

  /// `CustomerInterviewView.worker.phone` when it is E.164. Shown only while [status] is
  /// [InterviewStatus.scheduled] (backend CONFIRMED). Never persisted or logged.
  final String? workerPhone;

  /// Date only; [slot] is the start time as `HH:mm`.
  final DateTime? date;
  final String? slot;

  /// The other time the worker proposed (status [InterviewStatus.rescheduleProposed]), local.
  final DateTime? proposedAt;
  final String? note;
  final RequirementDraft? requirement;
  final List<InterviewTimelineEntry> timeline;
  final Set<InterviewAction> actions;

  /// Start as minutes since midnight, from [slot].
  int? get slotMinutes => parseSlot(slot);

  Interview copyWith({
    String? workerId,
    String? workerPhone,
    RequirementDraft? requirement,
    Set<InterviewAction>? actions,
  }) => Interview(
    id: id,
    status: status,
    type: type,
    workerId: workerId ?? this.workerId,
    bookingId: bookingId,
    worker: worker,
    workerPhone: workerPhone ?? this.workerPhone,
    date: date,
    slot: slot,
    proposedAt: proposedAt,
    note: note,
    requirement: requirement ?? this.requirement,
    timeline: timeline,
    actions: actions ?? this.actions,
  );

  /// `GET /interviews/{id}` (OpenAPI `InterviewView`). The time shown is the agreed one, else the
  /// requested one. Worker and requirement come from the booking. Null when there is no id.
  static Interview? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    if (id is! String || id.isEmpty) return null;
    final at = _time(j['scheduledAt']) ?? _time(j['preferredAt']);
    return Interview(
      id: id,
      workerPhone: _e164(j['worker']),
      status: interviewStatusFrom(j['status']),
      type: '${j['type']}'.toLowerCase() == 'trial'
          ? InterviewType.trial
          : InterviewType.interview,
      // `CustomerInterviewView` names the worker only inside `worker`.
      workerId: switch (j) {
        {'workerId': final String id} => id,
        {'worker': {'workerId': final String id}} => id,
        _ => '',
      },
      bookingId: j['bookingId'] is String ? j['bookingId'] as String : '',
      date: at == null ? null : DateTime(at.year, at.month, at.day),
      slot: at == null ? null : slotId(at.hour * 60 + at.minute),
      proposedAt: _time(j['proposedAt']),
      note: j['note'] is String ? j['note'] as String : null,
      timeline: [
        if (j['timeline'] is List)
          for (final e in j['timeline'] as List)
            if (e is Map && e['title'] is String)
              InterviewTimelineEntry(
                e['title'] as String,
                switch ('${e['state']}'.toLowerCase()) {
                  'done' => TimelineState.done,
                  'current' => TimelineState.current,
                  'failed' => TimelineState.failed,
                  _ => TimelineState.upcoming,
                },
                _time(e['at']),
              ),
      ],
      actions: interviewActionsFrom(j['allowedActions']),
    );
  }
}

String? _e164(Object? worker) {
  final p = worker is Map ? worker['phone'] : null;
  return p is String && RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(p) ? p : null;
}

/// India (Asia/Kolkata) is a fixed UTC+5:30 with no DST, and worker hours are India wall times.
const _istOffset = Duration(hours: 5, minutes: 30);

/// The instant of an India wall-clock [date] + `HH:mm` [slot], sent as UTC. It does not depend on
/// the phone's timezone, so the time shown is the time the backend checks.
DateTime istInstant(DateTime date, String slot) {
  final m = parseSlot(slot) ?? 0;
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
    m ~/ 60,
    m % 60,
  ).subtract(_istOffset);
}

/// ISO time as an India wall-clock value (so it reads back as the slot that was picked), or null.
DateTime? _time(Object? v) {
  final d = v is String ? DateTime.tryParse(v) : null;
  if (d == null) return null;
  if (!d.isUtc) return d;
  final i = d.add(_istOffset);
  return DateTime(i.year, i.month, i.day, i.hour, i.minute);
}

/// "17:30" -> 1050, or null when malformed.
int? parseSlot(String? s) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s ?? '');
  if (m == null) return null;
  final h = int.parse(m[1]!);
  final min = int.parse(m[2]!);
  return h > 23 || min > 59 ? null : h * 60 + min;
}

String slotId(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// One bookable start time. One hour long (assumed: the backend has no slot endpoint yet).
class InterviewSlot {
  const InterviewSlot(this.id, {this.minutes = 60});
  final String id;

  /// Slot length from `GET /search/workers/{id}/slots` -> `slotMinutes` (60 when absent).
  final int minutes;
  int get startMinutes => parseSlot(id) ?? 0;
  int get endMinutes => startMinutes + minutes;
}

class InterviewRequest {
  const InterviewRequest({
    required this.workerId,
    required this.type,
    required this.date,
    required this.slot,
    required this.requirement,
    this.note,
    this.bookingId,
  });

  final String workerId;
  final InterviewType type;
  final DateTime date;
  final String slot;
  final RequirementDraft requirement;
  final String? note;

  /// An existing booking with this worker to hang the interview on; null = make one from
  /// [requirement].
  final String? bookingId;
}

class InterviewPage {
  const InterviewPage(this.items, this.nextCursor);
  final List<Interview> items;
  final String? nextCursor;
}

/// Hourly start times inside a worker's availability window (09:00-18:00 when it states none). On
/// the current day a slot must start at least an hour from [now]. The backend only checks that the
/// time is in the future, so the windows are the app's own guard against pointless requests.
List<InterviewSlot> generateInterviewSlots({
  required DateTime date,
  required DateTime now,
  String? windowStart,
  String? windowEnd,
}) {
  final from = parseSlot(windowStart) ?? 9 * 60;
  final to = parseSlot(windowEnd) ?? 18 * 60;
  final isToday =
      DateTime(date.year, date.month, date.day) ==
      DateTime(now.year, now.month, now.day);
  final earliest = isToday ? now.hour * 60 + now.minute + 60 : 0;
  return [
    for (var m = from; m + 60 <= to; m += 60)
      if (m >= earliest) InterviewSlot(slotId(m)),
  ];
}

/// Outcome of checking a customer-chosen start time (see [checkInterviewTime]).
enum TimeCheck { ok, past, tooEarly, unavailable }

/// The worker's free stretches (minutes since midnight, start to end) on one day: the slots the
/// backend returned, merged where they touch.
List<({int start, int end})> freeWindows(List<InterviewSlot> slots) {
  final sorted = [...slots]
    ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
  final out = <({int start, int end})>[];
  for (final s in sorted) {
    if (out.isNotEmpty && s.startMinutes <= out.last.end) {
      final last = out.removeLast();
      out.add((
        start: last.start,
        end: s.endMinutes > last.end ? s.endMinutes : last.end,
      ));
    } else {
      out.add((start: s.startMinutes, end: s.endMinutes));
    }
  }
  return out;
}

/// Is a visit starting at [minutes] (since midnight) on [date] bookable? It must be in the future
/// and the whole visit ([InterviewSlot.minutes] long) must sit inside the worker's free windows
/// from the backend, so any minute is allowed, not just the hour marks.
TimeCheck checkInterviewTime({
  required int minutes,
  required DateTime date,
  required DateTime now,
  required List<InterviewSlot> slots,
}) {
  final isToday =
      DateTime(date.year, date.month, date.day) ==
      DateTime(now.year, now.month, now.day);
  if (isToday && minutes <= now.hour * 60 + now.minute) return TimeCheck.past;
  if (slots.isEmpty) return TimeCheck.unavailable;
  final end = minutes + slots.first.minutes;
  if (minutes < freeWindows(slots).first.start) return TimeCheck.tooEarly;
  final fits = freeWindows(
    slots,
  ).any((w) => minutes >= w.start && end <= w.end);
  return fits ? TimeCheck.ok : TimeCheck.unavailable;
}

/// The interview screens' view of a booking (see `InterviewRepositoryOverBookings`).
abstract interface class InterviewRepository {
  /// [idempotencyKey] is generated once per form so a retry cannot create a second request.
  Future<Interview> create(
    InterviewRequest request, {
    required String idempotencyKey,
  });

  Future<Interview> reschedule(
    String id,
    DateTime date,
    String slot, {
    required String idempotencyKey,
  });

  Future<InterviewPage> list({String? cursor});

  /// The interview id to open or reschedule for a booking. The booking and interview ids differ
  /// on the live backend, so a booking screen must resolve it. [openOnly]: only one still open
  /// (requested, scheduled or reschedule proposed). Null when there is none.
  Future<String?> interviewIdFor(String bookingId, {bool openOnly = false});

  Future<Interview> get(String id, {CancelToken? cancel});
  Future<Interview> cancel(String id, {String? reason});

  /// "Not a fit". Confirming goes through the booking flow instead.
  Future<Interview> decline(String id);

  /// "The interview took place" (backend `interview-complete`).
  Future<Interview> complete(String id);

  /// Answer the time the worker proposed: accept it, or keep the original.
  Future<Interview> answerProposal(String id, {required bool accept});

  /// Free start times for [workerId] on [date].
  Future<List<InterviewSlot>> slots(String workerId, DateTime date);
}
