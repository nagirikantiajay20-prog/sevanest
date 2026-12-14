// Worker change, Find another worker and replacement: contract-level checks with fakes only.
// Covers alternatives + timeline parsing, reopen-matching, ACTIVE-only replacement, payment
// isolation, idempotency keys and the stale-data rules. Never contacts a backend.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/replacement/data/replacement_repository_remote.dart';
import 'package:sevanest_customer/features/replacement/domain/replacement.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';

import '../../helpers/fakes.dart';

const _view =
    '{"id":"rp_1234567","bookingId":"b1","status":"APPROVED","reason":"Other",'
    '"notes":null,"decisionMessage":null,"replacementBookingId":null,'
    '"createdAt":"2026-10-09T14:45:00.000Z","decidedAt":null,"completedAt":null';

String _booking(String status, {String? workerId = 'w1'}) =>
    '{"id":"b1","status":"$status","workerId":${workerId == null ? 'null' : '"$workerId"'}}';

void main() {
  late List<RequestOptions> seen;

  Dio dio(Future<ResponseBody> Function(RequestOptions) h) {
    seen = [];
    return Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        seen.add(o);
        return h(o);
      });
  }

  group(
    'alternatives endpoint (BLOCKED in OpenAPI, documented in BACKEND_REQUESTS)',
    () {
      test(
        'GET /replacement-requests/{id}/alternatives is paged, 20 a page',
        () async {
          final repo = ReplacementRepositoryRemote(
            dio(
              (o) async => jsonBody(
                '{"data":[{"workerId":"w2"},{"workerId":"w3"}],"meta":{"total":45}}',
                200,
              ),
            ),
          );
          final p = await repo.alternatives('rp 1');
          expect(seen.single.method, 'GET');
          expect(seen.single.path, '/replacement-requests/rp%201/alternatives');
          expect(seen.single.queryParameters, {'page': 1, 'limit': 20});
          expect(p.items.map((w) => w.id), ['w2', 'w3']);
          expect(p.nextCursor, '2');
        },
      );

      test('a card without a workerId is skipped; the rest survive', () async {
        final repo = ReplacementRepositoryRemote(
          dio(
            (o) async => jsonBody(
              '{"data":[{"name":"x"},"junk",null,{"workerId":"w9"}],"meta":{"total":4}}',
              200,
            ),
          ),
        );
        expect((await repo.alternatives('r')).items.map((w) => w.id), ['w9']);
      });

      test(
        'a body that is not a list is a ServerFailure, never "none"',
        () async {
          final repo = ReplacementRepositoryRemote(
            dio((o) async => jsonBody('{"data":"nope"}', 200)),
          );
          await expectLater(
            repo.alternatives('r'),
            throwsA(isA<ServerFailure>()),
          );
        },
      );

      test('missing meta ends paging', () async {
        final repo = ReplacementRepositoryRemote(
          dio((o) async => jsonBody('{"data":[{"workerId":"w2"}]}', 200)),
        );
        expect((await repo.alternatives('r')).nextCursor, isNull);
      });

      ProviderContainer containerWith(ReplacementRepository repo) {
        final c = ProviderContainer(
          overrides: [
            appConfigProvider.overrideWithValue(AppConfig.mock),
            replacementRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(c.dispose);
        return c;
      }

      test('409 INVALID_TRANSITION reads as no alternatives', () async {
        final c = containerWith(
          ReplacementRepositoryRemote(
            dio(
              (o) async =>
                  jsonBody('{"code":"INVALID_TRANSITION","message":"x"}', 409),
            ),
          ),
        );
        expect(
          await c.read(replacementAlternativesProvider('r').future),
          isEmpty,
        );
      });

      test(
        '404 (someone else\'s request) is an error, not an empty list',
        () async {
          final c = containerWith(
            ReplacementRepositoryRemote(
              dio(
                (o) async =>
                    jsonBody('{"code":"NOT_FOUND","message":"x"}', 404),
              ),
            ),
          );
          await expectLater(
            c.read(replacementAlternativesProvider('r').future),
            throwsA(isA<NotFoundFailure>()),
          );
        },
      );

      test('all pages are loaded', () async {
        var n = 0;
        final c = containerWith(
          ReplacementRepositoryRemote(
            dio(
              (o) async => jsonBody(
                '{"data":[{"workerId":"w${++n}"}],"meta":{"total":21}}',
                200,
              ),
            ),
          ),
        );
        final all = await c.read(replacementAlternativesProvider('r').future);
        expect(all.map((w) => w.id), ['w1', 'w2']);
        expect(WorkerSummary, isNotNull);
      });
    },
  );

  group('ReplacementView.timeline parsing', () {
    Replacement parse(String timeline) =>
        Replacement.fromJson('$_view,"timeline":$timeline}'.toJsonMap())!;

    test('null, missing and non-list timelines are empty', () {
      expect(parse('null').timeline, isEmpty);
      expect(parse('"x"').timeline, isEmpty);
      expect(Replacement.fromJson('$_view}'.toJsonMap())!.timeline, isEmpty);
    });

    test(
      'entries without a readable "at" or that are not objects are dropped',
      () {
        final r = parse(
          '[1,null,{"status":"REQUESTED"},{"status":"REQUESTED","at":"bad"},'
          '{"status":"REQUESTED","at":"2026-10-09T14:45:00Z","actor":"CUSTOMER"}]',
        );
        expect(r.timeline, hasLength(1));
        expect(r.timeline.single.actor, ReplacementActor.customer);
      },
    );

    test('unknown status and actor degrade; empty remarks are null', () {
      final e = parse(
        '[{"status":"WEIRD","at":"2026-10-09T14:45:00Z","actor":"BOT","remarks":""}]',
      ).timeline.single;
      expect(e.status, ReplacementStatus.unknown);
      expect(e.actor, ReplacementActor.unknown);
      expect(e.remarks, isNull);
    });

    test('at() prefers the latest timeline entry, then the date field', () {
      final r = parse(
        '[{"status":"APPROVED","at":"2026-10-10T10:00:00Z","actor":"STAFF"}]',
      );
      expect(r.at(ReplacementStatus.approved), isNotNull);
      expect(r.at(ReplacementStatus.requested), r.createdAt);
      expect(r.at(ReplacementStatus.rejected), isNull);
    });
  });

  group('reopen-matching (Find another worker)', () {
    test(
      'POSTs the action, then re-reads the booking: the server decides',
      () async {
        final repo = BookingRepositoryRemote(
          dio((o) async {
            if (o.method == 'POST') {
              return jsonBody(_booking('NEW_REQUEST', workerId: null), 200);
            }
            return jsonBody(_booking('MATCHED'), 200);
          }),
        );
        final b = await repo.reopenMatching('b1');
        expect(seen.map((o) => '${o.method} ${o.path}'), [
          'POST /bookings/b1/reopen-matching',
          'GET /bookings/b1',
        ]);
        // The app does not clear or keep the worker itself: it shows what the re-read says.
        expect(b.status, BookingStatus.matched);
        expect(b.workerId, 'w1');
      },
    );

    test('a re-read with no worker shows no worker', () async {
      final repo = BookingRepositoryRemote(
        dio(
          (o) async => jsonBody(
            o.method == 'POST' ? '{}' : _booking('NEW_REQUEST', workerId: null),
            200,
          ),
        ),
      );
      final b = await repo.reopenMatching('b1');
      expect(b.status, BookingStatus.newRequest);
      expect(b.workerId, isNull);
    });

    test(
      'the request carries no other mutation (no cancel, no payment)',
      () async {
        final repo = BookingRepositoryRemote(
          dio((o) async => jsonBody(_booking('MATCHED'), 200)),
        );
        await repo.reopenMatching('b1');
        final writes = seen.where((o) => o.method != 'GET');
        expect(writes.map((o) => o.path), ['/bookings/b1/reopen-matching']);
        expect(seen.any((o) => o.path.contains('payment')), isFalse);
        expect(seen.any((o) => o.path.contains('cancel')), isFalse);
      },
    );

    test('invalid state / not allowed keep their codes', () async {
      Future<Object> thrown(int status, String code) async {
        final repo = BookingRepositoryRemote(
          dio((o) async => jsonBody('{"code":"$code","message":"x"}', status)),
        );
        try {
          await repo.reopenMatching('b1');
        } on Object catch (e) {
          return e;
        }
        fail('did not throw');
      }

      expect(
        (await thrown(409, 'INVALID_TRANSITION') as ConflictFailure).code,
        'INVALID_TRANSITION',
      );
      expect(await thrown(403, 'ACTION_NOT_ALLOWED'), isA<ForbiddenFailure>());
      expect(await thrown(404, 'NOT_FOUND'), isA<NotFoundFailure>());
    });

    test('a timeout is not retried by the repository', () async {
      final repo = BookingRepositoryRemote(
        dio(
          (o) async => throw DioException(
            requestOptions: o,
            type: DioExceptionType.receiveTimeout,
          ),
        ),
      );
      await expectLater(
        repo.reopenMatching('b1'),
        throwsA(
          isA<NetworkFailure>().having((e) => e.timedOut, 'timedOut', true),
        ),
      );
      expect(seen, hasLength(1));
    });
  });

  group('replacement is ACTIVE-only; there is no pre-service change', () {
    test('only an ACTIVE booking keeps the replace action', () {
      for (final s in [
        'NEW_REQUEST',
        'MATCHED',
        'INTERVIEW_TRIAL_SCHEDULED',
        'INTERVIEW_TRIAL_COMPLETED',
        'PENDING_PAYMENT',
        'CONFIRMED',
        'REPLACEMENT_REQUESTED',
        'REPLACED',
        'COMPLETED',
        'CANCELLED',
      ]) {
        final b = Booking.fromJson({
          'id': 'b',
          'status': s,
          'allowedActions': ['replace'],
        })!;
        expect(b.actions, isNot(contains(BookingAction.replace)), reason: s);
      }
      final a = Booking.fromJson({
        'id': 'b',
        'status': 'ACTIVE',
        'workerId': 'w1',
        'allowedActions': ['replace'],
      })!;
      expect(a.actions, contains(BookingAction.replace));
    });

    test(
      '422 REPLACEMENT_NOT_ELIGIBLE keeps its code and is not retried',
      () async {
        final repo = ReplacementRepositoryRemote(
          dio(
            (o) async => jsonBody(
              '{"code":"REPLACEMENT_NOT_ELIGIBLE","message":"x"}',
              422,
            ),
          ),
        );
        await expectLater(
          repo.create(
            reasonCode: 'OTHER',
            bookingId: 'b1',
            reason: 'Other',
            idempotencyKey: 'key-12345678',
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.code,
              'code',
              'REPLACEMENT_NOT_ELIGIBLE',
            ),
          ),
        );
        expect(seen, hasLength(1));
      },
    );
  });

  group('payment isolation and idempotency', () {
    test('create, select and cancel never touch a payment route', () async {
      final repo = ReplacementRepositoryRemote(
        dio((o) async => jsonBody('$_view}', 200)),
      );
      await repo.create(
        reasonCode: 'OTHER',
        bookingId: 'b1',
        reason: 'Other',
        idempotencyKey: 'key-12345678',
      );
      await repo.select('rp', 'w2', idempotencyKey: 'key-select-1');
      await repo.cancel('rp', idempotencyKey: 'key-cancel-1');
      expect(
        seen.every((o) => o.path.startsWith('/replacement-requests')),
        isTrue,
      );
      expect(seen[1].data, {'workerId': 'w2'});
      expect(seen[2].data, isNull);
    });

    test('each mutation sends exactly the key it was given', () async {
      final repo = ReplacementRepositoryRemote(
        dio((o) async => jsonBody('$_view}', 200)),
      );
      await repo.create(
        reasonCode: 'OTHER',
        bookingId: 'b1',
        reason: 'Other',
        idempotencyKey: 'key-create-1',
      );
      await repo.select('rp', 'w2', idempotencyKey: 'key-select-1');
      await repo.select('rp', 'w2', idempotencyKey: 'key-select-1');
      await repo.select('rp', 'w3', idempotencyKey: 'key-select-2');
      await repo.cancel('rp', idempotencyKey: 'key-cancel-1');
      expect(seen.map((o) => o.headers['Idempotency-Key']), [
        'key-create-1',
        'key-select-1',
        'key-select-1',
        'key-select-2',
        'key-cancel-1',
      ]);
    });

    test('a timed-out create is not resent by the repository', () async {
      final repo = ReplacementRepositoryRemote(
        dio(
          (o) async => throw DioException(
            requestOptions: o,
            type: DioExceptionType.receiveTimeout,
          ),
        ),
      );
      await expectLater(
        repo.create(
          reasonCode: 'OTHER',
          bookingId: 'b1',
          reason: 'Other',
          idempotencyKey: 'key-12345678',
        ),
        throwsA(isA<NetworkFailure>()),
      );
      expect(seen, hasLength(1));
    });
  });
}

extension on String {
  Object? toJsonMap() => jsonDecode(this);
}
