// R2-SVC-002 / R2-SVC-003: attendance history and "report a missing day" against the documented
// routes (docs/openapi.json), and the India calendar day the contract uses for "today".
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/features/active_service/data/attendance_repository_remote.dart';
import 'package:sevanest_customer/features/active_service/domain/attendance.dart';
import 'package:sevanest_customer/features/active_service/presentation/providers/service_providers.dart';

import '../helpers/fakes.dart';

void main() {
  late List<RequestOptions> seen;
  late AttendanceRepositoryRemote repo;
  late ResponseBody Function(RequestOptions) answer;

  setUp(() {
    seen = [];
    answer = (_) => jsonBody('{}', 200);
    repo = AttendanceRepositoryRemote(
      Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = FakeAdapter((o) async {
          seen.add(o);
          return answer(o);
        }),
    );
  });

  test('history: pages by number, maps rows, stops at meta.total', () async {
    answer = (_) => jsonBody(
      '{"data":[{"id":"a","bookingId":"b1","date":"2026-11-03",'
      '"status":"PRESENT","note":null,"checkInAt":"2026-11-03T02:30:00.000Z",'
      '"checkOutAt":null},{"id":"b","date":"2026-11-02T00:00:00.000Z",'
      '"status":"EXCEPTION","note":"No show"}],"meta":{"total":2}}',
      200,
    );
    final page = await repo.page('b1');
    expect(seen.single.path, '/attendance/bookings/b1');
    expect(seen.single.queryParameters, {'page': 1, 'limit': 20});
    expect(page.items.map((e) => e.date), ['2026-11-03', '2026-11-02']);
    expect(page.items[0].status, AttendanceStatus.present);
    expect(page.items[0].checkInAt, isNotNull);
    expect(page.items[1].status, AttendanceStatus.exception);
    expect(page.items[1].note, 'No show');
    expect(page.nextCursor, isNull);
  });

  test('history: more pages give the next page number', () async {
    answer = (_) => jsonBody(
      '{"data":[{"id":"a","date":"2026-11-03","status":"ABSENT"}],'
      '"meta":{"total":45}}',
      200,
    );
    expect((await repo.page('b1')).nextCursor, '2');
    expect((await repo.page('b1', cursor: '3')).nextCursor, isNull);
    expect(seen.last.queryParameters['page'], 3);
  });

  test('history: an unknown status reads as unknown, never a guess', () async {
    answer = (_) => jsonBody(
      '{"data":[{"id":"a","date":"2026-11-03","status":"SOMETHING_NEW"}],"meta":{"total":1}}',
      200,
    );
    expect(
      (await repo.page('b1')).items.single.status,
      AttendanceStatus.unknown,
    );
  });

  test('exception: posts date and note with an Idempotency-Key', () async {
    answer = (_) => jsonBody(
      '{"id":"x","bookingId":"b1","date":"2026-11-03","status":"EXCEPTION",'
      '"note":"Worker did not come"}',
      201,
    );
    final e = await repo.raiseException(
      'b1',
      date: '2026-11-03',
      note: 'Worker did not come',
      idempotencyKey: 'k1',
    );
    final o = seen.single;
    expect(o.method, 'POST');
    expect(o.path, '/attendance/bookings/b1/exceptions');
    expect(o.headers['Idempotency-Key'], 'k1');
    expect(o.data, {'date': '2026-11-03', 'note': 'Worker did not come'});
    expect(e.status, AttendanceStatus.exception);
  });

  test(
    'exception: 409 for a day that already has an entry is a conflict',
    () async {
      answer = (_) => jsonBody(
        '{"code":"ATTENDANCE_ALREADY_RECORDED","message":"exists"}',
        409,
      );
      await expectLater(
        repo.raiseException(
          'b1',
          date: '2026-11-03',
          note: 'x',
          idempotencyKey: 'k',
        ),
        throwsA(isA<ConflictFailure>()),
      );
    },
  );

  test('the summary month is the India month, not the phone\'s', () async {
    // 2026-11-30 20:00 UTC is already 1 December 01:30 in India.
    final c = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(AppConfig.dev),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 30, 20)),
        attendanceRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
    answer = (_) => jsonBody(
      '{"month":"2026-12","present":1,"absent":0,"exception":0}',
      200,
    );
    await c.read(attendanceSummaryProvider('b1').future);
    expect(seen.single.queryParameters['month'], '2026-12');
  });
}
