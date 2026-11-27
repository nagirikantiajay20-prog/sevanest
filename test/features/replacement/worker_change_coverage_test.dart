// Gap-closing tests for Worker replacement / Find another worker: live reference-data provider,
// repository branches, mock helpers and failure messages. Fakes only, no live backend.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/replacement/data/replacement_repository_mock.dart';
import 'package:sevanest_customer/features/replacement/data/replacement_repository_remote.dart';
import 'package:sevanest_customer/features/replacement/domain/replacement.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations_en.dart';

import '../../helpers/fakes.dart';

class _Mock extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState();
}

class _Live extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState(live: true);
}

void main() {
  final l10n = AppLocalizationsEn();

  group('replacementReasonsProvider (live /reference-data)', () {
    late List<RequestOptions> seen;

    ProviderContainer live(Future<ResponseBody> Function() answer) {
      seen = [];
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          seen.add(o);
          return answer();
        });
      final c = ProviderContainer(
        overrides: [
          mockApiProvider.overrideWith(_Live.new),
          dioProvider.overrideWithValue(dio),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('parses enabled reasons of replacementReasons', () async {
      final c = live(
        () async => jsonBody(
          '{"replacementReasons":[{"code":"ATTENDANCE","label":"Attendance"},'
          '{"code":"BEHAVIOUR","label":"Behaviour","isEnabled":false}]}',
          200,
        ),
      );
      final list = await c.read(replacementReasonsProvider.future);
      expect(list.map((r) => r.code), ['ATTENDANCE']);
      expect(seen.single.path, '/reference-data');
    });

    test(
      'missing key, wrong type or non-map body gives an empty list',
      () async {
        for (final body in ['{}', '{"replacementReasons":"x"}', '[1,2]']) {
          final c = live(() async => jsonBody(body, 200));
          expect(await c.read(replacementReasonsProvider.future), isEmpty);
        }
      },
    );

    test('server failure reaches the UI as an error, no auto-retry', () async {
      final c = live(() async => jsonBody('{"message":"boom"}', 500));
      await expectLater(
        c.read(replacementReasonsProvider.future),
        throwsA(isA<ServerFailure>()),
      );
      expect(seen, hasLength(1));
    });

    test('network failure reaches the UI as an error', () async {
      final c = live(
        () async => throw DioException(
          requestOptions: RequestOptions(path: '/reference-data'),
          type: DioExceptionType.connectionError,
        ),
      );
      await expectLater(
        c.read(replacementReasonsProvider.future),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('live mode uses the remote repository, mock mode the mock', () {
      final liveC = live(() async => jsonBody('{}', 200));
      expect(
        liveC.read(replacementRepositoryProvider),
        isA<ReplacementRepositoryRemote>(),
      );
      final mockC = ProviderContainer(
        overrides: [mockApiProvider.overrideWith(_Mock.new)],
      );
      addTearDown(mockC.dispose);
      expect(
        mockC.read(replacementRepositoryProvider),
        isA<ReplacementRepositoryMock>(),
      );
    });
  });

  test('remote create sends neededFrom when given, omits it otherwise', () async {
    final seen = <RequestOptions>[];
    final repo = ReplacementRepositoryRemote(
      Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          seen.add(o);
          return jsonBody(
            '{"id":"rp_1","bookingId":"b1","status":"REQUESTED","reasonCode":"ATTENDANCE",'
            '"reason":"A","createdAt":"2026-11-09T10:00:00.000Z"}',
            201,
          );
        }),
    );
    await repo.create(
      bookingId: 'b1',
      reasonCode: 'ATTENDANCE',
      neededFrom: '2026-11-20',
      idempotencyKey: 'k1',
    );
    await repo.create(
      bookingId: 'b1',
      reasonCode: 'ATTENDANCE',
      idempotencyKey: 'k2',
    );
    expect((seen[0].data as Map)['neededFrom'], '2026-11-20');
    expect((seen[1].data as Map).containsKey('neededFrom'), isFalse);
  });

  group('replacement mock', () {
    ReplacementRepositoryMock repo() => ReplacementRepositoryMock(
      () => const MockApiState(returningUser: true),
      autoApprove: false,
    );

    test(
      'reject keeps remarks; list filters by booking; notes trimmed',
      () async {
        final r = repo();
        final a = await r.create(
          bookingId: 'b1',
          reasonCode: 'ATTENDANCE',
          notes: '  late  ',
          neededFrom: '2026-11-20',
          idempotencyKey: 'k1',
        );
        final blank = await r.create(
          bookingId: 'b2',
          reasonCode: 'MISMATCH',
          notes: '   ',
          idempotencyKey: 'k2',
        );
        expect(a.notes, 'late');
        expect(blank.notes, isNull);
        expect((await r.list()).items, hasLength(2));
        expect((await r.list(bookingId: 'b2')).items.single.id, blank.id);
        r.reject(a.id, 'Not possible');
        final got = await r.get(a.id);
        expect(got.status, ReplacementStatus.rejected);
        expect(got.decisionMessage, 'Not possible');
      },
    );

    test(
      'chain lists the successor once the replacement is completed',
      () async {
        final r = repo();
        final a = await r.create(
          bookingId: 'b1',
          reasonCode: 'OTHER',
          reason: 'x',
          idempotencyKey: 'k1',
        );
        expect(await r.chain('b1'), hasLength(1));
        r.approve(a.id);
        await r.select(a.id, 'cook-5', idempotencyKey: 'k');
        final chain = await r.chain('b1');
        expect(chain, hasLength(2));
        expect(chain.first.status, BookingStatus.replaced);
        expect(chain.last.replacesBookingId, 'b1');
      },
    );
  });

  group('booking mock', () {
    BookingRepositoryMock repo() =>
        BookingRepositoryMock(() => const MockApiState(returningUser: true));

    test('rebook makes a NEW_REQUEST for the same worker', () async {
      final r = repo();
      final old = (await r.list()).items.firstWhere((b) => b.workerId != null);
      final made = await r.rebook(old.id);
      expect(made.status, BookingStatus.newRequest);
      expect(made.workerId, old.workerId);
      expect(made.id, isNot(old.id));
      final dated = await r.rebook(old.id, startDate: DateTime(2027, 1, 5));
      expect(dated.startDate, DateTime(2027, 1, 5));
    });

    test('history search matches category and worker name only', () async {
      final r = repo();
      final all = (await r.history(const HistoryFilter())).items;
      final hit = await r.history(
        HistoryFilter(search: ' ${all.first.categoryName!.toUpperCase()} '),
      );
      expect(hit.items, isNotEmpty);
      expect(
        (await r.history(const HistoryFilter(search: 'zzz-none'))).items,
        isEmpty,
      );
    });

    test('create with a repeated key returns the first booking', () async {
      final r = repo();
      final req = BookingRequest(
        category: 'cook',
        areaId: 'a1',
        addressId: 'ad1',
        startDate: DateTime(2027, 1, 5),
      );
      final a = await r.create(req, idempotencyKey: 'same');
      final b = await r.create(req, idempotencyKey: 'same');
      expect(b.id, a.id);
    });
  });

  group('failureMessage (worker change codes)', () {
    test('422 codes map to their own copy', () {
      for (final (code, text) in [
        ('REPLACEMENT_NOT_ELIGIBLE', l10n.wcErrNotEligible),
        ('REPLACEMENT_REASON_DISABLED', l10n.wcErrReasonDisabled),
        ('IDEMPOTENCY_KEY_REUSED', l10n.wcErrKeyReused),
      ]) {
        expect(failureMessage(l10n, ValidationFailure('x', {}, code)), text);
      }
    });

    test('409 IDEMPOTENCY_IN_PROGRESS maps to its copy', () {
      expect(
        failureMessage(
          l10n,
          const ConflictFailure('x', 'IDEMPOTENCY_IN_PROGRESS'),
        ),
        l10n.wcErrInProgress,
      );
    });
  });
}
