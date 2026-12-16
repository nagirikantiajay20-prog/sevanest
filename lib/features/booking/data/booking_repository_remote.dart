import 'package:dio/dio.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/network/guarded.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/domain/worker_change.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_remote.dart';

/// Customer bookings. Interview requests use a matched booking as their parent.
class BookingRepositoryRemote implements BookingRepository {
  BookingRepositoryRemote(this._dio);
  final Dio _dio;

  static const pageSize = 20;

  String _item(String id, [String suffix = '']) =>
      '/bookings/${Uri.encodeComponent(id)}$suffix';

  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Booking _parse(Object? body) =>
      Booking.fromJson(body) ?? (throw const UnknownFailure());

  @override
  Future<Booking> create(
    BookingRequest r, {
    required String idempotencyKey,
  }) async {
    final res = await guarded(
      () => _dio.post<dynamic>(
        '/bookings',
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        data: {
          'category': r.category,
          'areaId': r.areaId,
          'addressId': r.addressId,
          'startDate': day(r.startDate),
          if (r.engagement != null) 'engagement': engagementCode(r.engagement!),
          'availableFrom': ?r.availableFrom,
          'availableTo': ?r.availableTo,
          'workerId': ?r.workerId,
          if (r.forInterview) 'forInterview': true,
          if (r.budgetMin != null) 'budgetMinMinor': r.budgetMin! * 100,
          if (r.budgetMax != null) 'budgetMaxMinor': r.budgetMax! * 100,
          if (r.budgetMin != null && r.budgetPeriod != null)
            'budgetPeriod': r.budgetPeriod == BudgetPeriod.hourly
                ? 'HOUR'
                : 'MONTH',
          if (r.note != null && r.note!.isNotEmpty) 'requirementNote': r.note,
        },
      ),
    );
    return _parse(res.data);
  }

  @override
  Future<BookingPage> list({String? cursor}) =>
      _page('/bookings', int.tryParse(cursor ?? '') ?? 1, const {});

  Future<BookingPage> _page(
    String path,
    int page,
    Map<String, Object> query,
  ) async {
    final res = await guarded(
      () => _dio.get<dynamic>(
        path,
        queryParameters: {...query, 'page': page, 'limit': pageSize},
      ),
    );
    final body = res.data;
    final meta = body is Map ? body['meta'] : null;
    final total = meta is Map && meta['total'] is num
        ? (meta['total'] as num).toInt()
        : 0;
    return BookingPage([
      for (final m in listOf(body)) ?Booking.fromJson(m),
    ], page * pageSize < total ? '${page + 1}' : null);
  }

  @override
  Future<BookingPage> history(HistoryFilter filter, {String? cursor}) => _page(
    '/customers/me/booking-history',
    int.tryParse(cursor ?? '') ?? 1,
    filter.query,
  );

  @override
  Future<HistorySummary> historySummary(HistoryFilter filter) async {
    final res = await guarded(
      () => _dio.get<dynamic>(
        '/customers/me/booking-history/summary',
        queryParameters: filter.summaryScope.query,
      ),
    );
    return HistorySummary.fromJson(res.data) ?? (throw const UnknownFailure());
  }

  /// The route is `/bookings/rebook`, never `/bookings/{id}/rebook` (that path would be read as
  /// the `/:id/:action` transitions).
  @override
  Future<Booking> rebook(String bookingId, {DateTime? startDate}) async {
    final res = await guarded(
      () => _dio.post<dynamic>(
        '/bookings/rebook',
        data: {
          'bookingId': bookingId,
          if (startDate != null) 'startDate': day(startDate),
        },
      ),
    );
    return _parse(res.data);
  }

  @override
  Future<Booking> get(String id, {CancelToken? cancel}) async {
    final res = await guarded(
      () => _dio.get<dynamic>(_item(id), cancelToken: cancel),
    );
    return _parse(res.data);
  }

  /// The action answers with the booking (or nothing); either way we re-read it so the screen
  /// shows what the server now holds.
  Future<Booking> _act(
    String id,
    String action,
    Map<String, Object?> body,
  ) async {
    await guarded(() => _dio.post<dynamic>(_item(id, '/$action'), data: body));
    return get(id);
  }

  @override
  Future<Booking> schedule(String id, InterviewType type, DateTime at) =>
      _act(id, 'schedule', {
        'scheduleType': type == InterviewType.trial ? 'TRIAL' : 'INTERVIEW',
        'scheduledAt': at.toUtc().toIso8601String(),
      });

  @override
  Future<Booking> interviewComplete(String id, {String? note}) =>
      // The backend requires `outcomeNote` (400 without it, seen live 2026-10-14).
      _act(id, 'interview-complete', {
        'outcomeNote': note ?? 'The interview took place',
      });

  @override
  Future<Booking> confirmWorker(String id, DateTime startDate) =>
      _act(id, 'confirm-worker', {'startDate': day(startDate)});

  // The action response lacks customer permissions. The caller refreshes
  // GET /bookings/{id} before presenting the new state or offering a rating.
  Future<void> _serviceAction(String id, String action, String key) async {
    await guarded(
      () => _dio.post<dynamic>(
        _item(id, '/$action'),
        options: Options(headers: {'Idempotency-Key': key}),
        data: <String, Object?>{},
      ),
    );
  }

  @override
  Future<void> startService(String id, {required String idempotencyKey}) =>
      _serviceAction(id, 'start', idempotencyKey);

  @override
  Future<void> completeService(String id, {required String idempotencyKey}) =>
      _serviceAction(id, 'complete', idempotencyKey);

  @override
  Future<Booking> reopenMatching(String id) => _act(id, 'reopen-matching', {});

  @override
  Future<FindAnotherResult> findAnotherWorker(
    String id, {
    required WorkerChangeInput input,
    required String idempotencyKey,
  }) async {
    final res = await guarded(
      () => _dio.post<dynamic>(
        _item(id, '/reopen-matching'),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        data: {
          'reasonCode': input.reasonCode,
          'reason': ?input.reason,
          'notes': ?input.notes,
        },
      ),
    );
    return FindAnotherResult.fromJson(res.data) ??
        (throw const UnknownFailure());
  }

  @override
  Future<Booking> cancel(String id, String reason) =>
      _act(id, 'cancel', {'reason': reason});
}
