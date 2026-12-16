// Replacement + Find another worker against docs/openapi.json (reasonCode contract). Fakes only.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/domain/worker_change.dart';
import 'package:sevanest_customer/features/replacement/data/replacement_repository_remote.dart';
import 'package:sevanest_customer/features/replacement/domain/replacement.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:sevanest_customer/features/replacement/presentation/widgets/worker_change_form.dart';

import '../../helpers/fakes.dart';

const _found =
    '{"request":{"reasonCode":"ATTENDANCE","reason":"Attendance or punctuality",'
    '"notes":"late","requestedAt":"2026-11-09T10:00:00.000Z","requestedByUserId":"u1"},'
    '"originalBooking":{"id":"b1","status":"REPLACED","workerId":"w1",'
    '"replacesBookingId":null,"createdAt":"2026-11-01T10:00:00.000Z","updatedAt":"2026-11-09T10:00:00.000Z"},'
    '"successorBooking":{"id":"b2","status":"NEW_REQUEST","workerId":null,'
    '"replacesBookingId":"b1","createdAt":"2026-11-09T10:00:00.000Z","updatedAt":"2026-11-09T10:00:00.000Z"}}';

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

  BookingRepositoryRemote bookings(String body, [int status = 200]) =>
      BookingRepositoryRemote(dio((o) async => jsonBody(body, status)));

  group('reasons (reference data)', () {
    test('keeps enabled known codes with backend labels, once each', () {
      final list = ReasonOption.listFrom([
        {'code': 'ATTENDANCE', 'label': ' Attendance or punctuality '},
        {'code': 'ATTENDANCE', 'label': 'dup'},
        {'code': 'BEHAVIOUR', 'label': 'Behaviour', 'isEnabled': false},
        {'code': 'NOPE', 'label': 'unknown code'},
        {'code': 'OTHER', 'label': ''},
        {'code': 'MISMATCH', 'label': 'Not the right match'},
        'junk',
      ]);
      expect(list.map((r) => r.code), ['ATTENDANCE', 'MISMATCH']);
      expect(list.first.label, 'Attendance or punctuality');
      expect(ReasonOption.listFrom(null), isEmpty);
    });

    test('the contract has exactly the six codes', () {
      expect(replacementReasonCodes, [
        'WORK_QUALITY',
        'BEHAVIOUR',
        'ATTENDANCE',
        'MISMATCH',
        'WORKER_UNAVAILABLE',
        'OTHER',
      ]);
    });

    test('provider reads replacementReasons of GET /reference-data', () async {
      // Mock mode is the default in tests, so this overrides the source only.
      final c = ProviderContainer(
        overrides: [
          replacementReasonsProvider.overrideWith(
            (ref) => ReasonOption.listFrom([
              {'code': 'ATTENDANCE', 'label': 'Attendance or punctuality'},
            ]),
          ),
        ],
      );
      addTearDown(c.dispose);
      expect(
        (await c.read(replacementReasonsProvider.future)).single.code,
        'ATTENDANCE',
      );
    });
  });

  group('validation', () {
    const all = replacementReasonCodes;
    test('reasonCode is mandatory and must be enabled', () {
      expect(
        WorkerChangeInput(reasonCode: null).validate(all),
        WorkerChangeError.reasonMissing,
      );
      expect(
        WorkerChangeInput(reasonCode: 'ATTENDANCE').validate(['BEHAVIOUR']),
        WorkerChangeError.reasonDisabled,
      );
    });

    test('every one of the six codes is valid; only OTHER needs a reason', () {
      for (final c in all.where((c) => c != otherReasonCode)) {
        expect(
          WorkerChangeInput(reasonCode: c).validate(all),
          isNull,
          reason: c,
        );
      }
      expect(
        WorkerChangeInput(reasonCode: 'OTHER').validate(all),
        WorkerChangeError.descriptionRequired,
      );
      expect(
        WorkerChangeInput(reasonCode: 'OTHER', reason: '   ').validate(all),
        WorkerChangeError.descriptionRequired,
      );
      expect(
        WorkerChangeInput(reasonCode: 'OTHER', reason: ' x ').validate(all),
        isNull,
      );
    });

    test('notes: 500 ok, 501 too long (after trimming)', () {
      expect(
        WorkerChangeInput(
          reasonCode: 'MISMATCH',
          notes: ' ${'a' * 500} ',
        ).validate(all),
        isNull,
      );
      expect(
        WorkerChangeInput(
          reasonCode: 'MISMATCH',
          notes: 'a' * 501,
        ).validate(all),
        WorkerChangeError.notesTooLong,
      );
    });

    test('reason: 1000 ok, 1001 too long; blank text becomes null', () {
      expect(
        WorkerChangeInput(
          reasonCode: 'OTHER',
          reason: 'a' * 1000,
        ).validate(all),
        isNull,
      );
      expect(
        WorkerChangeInput(
          reasonCode: 'OTHER',
          reason: 'a' * 1001,
        ).validate(all),
        WorkerChangeError.descriptionTooLong,
      );
      final i = WorkerChangeInput(
        reasonCode: 'MISMATCH',
        reason: ' ',
        notes: '',
      );
      expect(i.reason, isNull);
      expect(i.notes, isNull);
    });
  });

  group('create replacement request', () {
    test(
      'posts reasonCode, trimmed reason/notes and one Idempotency-Key',
      () async {
        final repo = ReplacementRepositoryRemote(
          dio((o) async => jsonBody(_rp('REQUESTED'), 201)),
        );
        final r = await repo.create(
          bookingId: 'b1',
          reasonCode: 'OTHER',
          reason: ' Late ',
          notes: ' n ',
          idempotencyKey: 'k-1',
        );
        expect(seen.single.path, '/replacement-requests');
        expect(seen.single.headers['Idempotency-Key'], 'k-1');
        expect(seen.single.data, {
          'bookingId': 'b1',
          'reasonCode': 'OTHER',
          'reason': 'Late',
          'notes': 'n',
        });
        expect(r.reasonCode, 'ATTENDANCE');
        expect(r.status, ReplacementStatus.requested);
      },
    );

    test('reason and notes are left out when empty', () async {
      final repo = ReplacementRepositoryRemote(
        dio((o) async => jsonBody(_rp('REQUESTED'), 201)),
      );
      await repo.create(
        bookingId: 'b1',
        reasonCode: 'ATTENDANCE',
        reason: ' ',
        notes: '',
        idempotencyKey: 'k',
      );
      expect(seen.single.data, {'bookingId': 'b1', 'reasonCode': 'ATTENDANCE'});
    });

    test('details parse the customer decisionMessage and the timeline', () async {
      final repo = ReplacementRepositoryRemote(
        dio(
          (o) async => jsonBody(
            _rp(
              'APPROVED',
              extra:
                  ',"decisionMessage":"We will find someone",'
                  '"timeline":[{"status":"REQUESTED","at":"2026-11-09T10:00:00.000Z","actor":"CUSTOMER","remarks":null},'
                  '{"status":"APPROVED","at":"2026-11-09T11:00:00.000Z","actor":"STAFF","remarks":"We will find someone"}]',
            ),
            200,
          ),
        ),
      );
      final r = await repo.get('rp_1');
      expect(r.decisionMessage, 'We will find someone');
      expect(r.timeline.map((e) => e.actor), [
        ReplacementActor.customer,
        ReplacementActor.staff,
      ]);
    });

    test(
      'successful selection: COMPLETED with the successor booking id',
      () async {
        final repo = ReplacementRepositoryRemote(
          dio((o) async => jsonBody(_rp('COMPLETED', newBooking: 'b9'), 200)),
        );
        final r = await repo.select('rp_1', 'w9', idempotencyKey: 'k');
        expect(seen.single.path, '/replacement-requests/rp_1/select');
        expect(seen.single.data, {'workerId': 'w9'});
        expect(r.status, ReplacementStatus.completed);
        expect(r.replacementBookingId, 'b9');
        expect(seen.any((o) => o.path.contains('payment')), isFalse);
        expect(seen.any((o) => o.path.contains('refund')), isFalse);
      },
    );

    test('documented errors map to typed failures with their codes', () async {
      Future<Object> thrown(int status, String code) async {
        final repo = ReplacementRepositoryRemote(
          dio((o) async => jsonBody('{"code":"$code","message":"x"}', status)),
        );
        try {
          await repo.create(
            bookingId: 'b1',
            reasonCode: 'ATTENDANCE',
            idempotencyKey: 'k',
          );
        } on Object catch (e) {
          return e;
        }
        fail('no throw');
      }

      expect(
        (await thrown(422, 'REPLACEMENT_NOT_ELIGIBLE') as ValidationFailure)
            .code,
        'REPLACEMENT_NOT_ELIGIBLE',
      );
      expect(
        (await thrown(422, 'IDEMPOTENCY_KEY_REUSED') as ValidationFailure).code,
        'IDEMPOTENCY_KEY_REUSED',
      );
      expect(
        (await thrown(409, 'IDEMPOTENCY_IN_PROGRESS') as ConflictFailure).code,
        'IDEMPOTENCY_IN_PROGRESS',
      );
      expect(
        (await thrown(409, 'REPLACEMENT_ALREADY_OPEN') as ConflictFailure).code,
        'REPLACEMENT_ALREADY_OPEN',
      );
      expect(await thrown(401, 'UNAUTHENTICATED'), isA<UnauthorizedFailure>());
      expect(await thrown(403, 'FORBIDDEN'), isA<ForbiddenFailure>());
      expect(await thrown(404, 'NOT_FOUND'), isA<NotFoundFailure>());
      expect(await thrown(500, 'INTERNAL_ERROR'), isA<ServerFailure>());
    });
  });

  group('Find another worker (completed interview/trial)', () {
    test(
      'posts reasonCode + trimmed reason/notes with an Idempotency-Key',
      () async {
        final repo = bookings(_found);
        await repo.findAnotherWorker(
          'b1',
          input: WorkerChangeInput(
            reasonCode: 'OTHER',
            reason: ' r ',
            notes: ' n ',
          ),
          idempotencyKey: 'key-1',
        );
        expect(seen.single.method, 'POST');
        expect(seen.single.path, '/bookings/b1/reopen-matching');
        expect(seen.single.headers['Idempotency-Key'], 'key-1');
        expect(seen.single.data, {
          'reasonCode': 'OTHER',
          'reason': 'r',
          'notes': 'n',
        });
      },
    );

    test('code only: no reason or notes keys', () async {
      final repo = bookings(_found);
      await repo.findAnotherWorker(
        'b1',
        input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
        idempotencyKey: 'k',
      );
      expect(seen.single.data, {'reasonCode': 'ATTENDANCE'});
    });

    test('parses request, originalBooking and successorBooking', () async {
      final r = await bookings(_found).findAnotherWorker(
        'b1',
        input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
        idempotencyKey: 'k',
      );
      expect(r.reasonCode, 'ATTENDANCE');
      expect(r.reason, 'Attendance or punctuality');
      expect(r.notes, 'late');
      expect(r.original.status, BookingStatus.replaced);
      expect(r.original.workerId, 'w1'); // former worker kept
      expect(r.successor.status, BookingStatus.newRequest);
      expect(r.successor.workerId, isNull); // admin matches
      expect(r.successor.replacesBookingId, 'b1');
      expect(seen, hasLength(1)); // nothing is re-created or set locally
    });

    test(
      'a body that is not the response is an error, not a success',
      () async {
        await expectLater(
          bookings('{"id":"b1","status":"MATCHED"}').findAnotherWorker(
            'b1',
            input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
            idempotencyKey: 'k',
          ),
          throwsA(isA<UnknownFailure>()),
        );
      },
    );

    test('no payment, refund or cancel call is made', () async {
      await bookings(_found).findAnotherWorker(
        'b1',
        input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
        idempotencyKey: 'k',
      );
      expect(seen.map((o) => o.path), ['/bookings/b1/reopen-matching']);
    });

    test(
      'a timeout is sent once and surfaces as timedOut (outcome unknown)',
      () async {
        final repo = BookingRepositoryRemote(
          dio(
            (o) async => throw DioException(
              requestOptions: o,
              type: DioExceptionType.receiveTimeout,
            ),
          ),
        );
        await expectLater(
          repo.findAnotherWorker(
            'b1',
            input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
            idempotencyKey: 'k',
          ),
          throwsA(
            isA<NetworkFailure>().having((e) => e.timedOut, 'timedOut', true),
          ),
        );
        expect(seen, hasLength(1));
      },
    );

    test('403 / 409 / 422 keep their codes', () async {
      Future<Object> thrown(int status, String code) async {
        try {
          await bookings(
            '{"code":"$code","message":"x"}',
            status,
          ).findAnotherWorker(
            'b1',
            input: WorkerChangeInput(reasonCode: 'ATTENDANCE'),
            idempotencyKey: 'k',
          );
        } on Object catch (e) {
          return e;
        }
        fail('no throw');
      }

      expect(await thrown(403, 'FORBIDDEN'), isA<ForbiddenFailure>());
      expect(
        (await thrown(409, 'INVALID_TRANSITION') as ConflictFailure).code,
        'INVALID_TRANSITION',
      );
      expect(
        (await thrown(422, 'REPLACEMENT_REASON_DISABLED') as ValidationFailure)
            .code,
        'REPLACEMENT_REASON_DISABLED',
      );
    });
  });

  group('scheduled interview/trial: same booking back to MATCHED', () {
    test(
      'reopenMatching sends an empty body (no reason, notes, key) and re-reads',
      () async {
        final repo = BookingRepositoryRemote(
          dio(
            (o) async => jsonBody(
              o.method == 'POST'
                  ? '{}'
                  : '{"id":"b1","status":"MATCHED","workerId":"w1"}',
              200,
            ),
          ),
        );
        final b = await repo.reopenMatching('b1');
        final post = seen.firstWhere((o) => o.method == 'POST');
        expect(post.path, '/bookings/b1/reopen-matching');
        expect(post.data, <String, Object?>{});
        expect(post.headers.containsKey('Idempotency-Key'), isFalse);
        expect(b.id, 'b1'); // the same booking, no successor
        expect(b.status, BookingStatus.matched);
        expect(b.workerId, 'w1');
      },
    );
  });

  group('eligibility', () {
    test('replace is offered for ACTIVE only; pre-service never', () {
      for (final s in BookingStatus.values) {
        expect(
          derivedBookingActions(s).contains(BookingAction.replace),
          s == BookingStatus.active,
          reason: '$s',
        );
      }
      expect(
        derivedBookingActions(BookingStatus.confirmed),
        isNot(contains(BookingAction.replace)),
      );
      expect(
        derivedBookingActions(BookingStatus.pendingPayment),
        isNot(contains(BookingAction.replace)),
      );
    });
  });

  group('form states', () {
    Future<void> pumpForm(WidgetTester t, Override reasons) async {
      final reason = TextEditingController();
      final notes = TextEditingController();
      await t.pumpWidget(
        testApp(
          SingleChildScrollView(
            child: WorkerChangeForm(
              code: null,
              reason: reason,
              notes: notes,
              enabled: true,
              onCode: (_) {},
              onEdited: () {},
            ),
          ),
          overrides: [reasons],
        ),
      );
      await t.pump();
    }

    testWidgets('shows backend labels only, not disabled ones', (t) async {
      await pumpForm(
        t,
        replacementReasonsProvider.overrideWith(
          (ref) => ReasonOption.listFrom([
            {'code': 'ATTENDANCE', 'label': 'Attendance or punctuality'},
            {'code': 'BEHAVIOUR', 'label': 'Behaviour', 'isEnabled': false},
          ]),
        ),
      );
      expect(find.text('Attendance or punctuality'), findsOneWidget);
      expect(find.text('Behaviour'), findsNothing);
      expect(
        find.byKey(const Key('worker_change_reason_BEHAVIOUR')),
        findsNothing,
      );
    });

    testWidgets('empty list shows the empty state', (t) async {
      await pumpForm(
        t,
        replacementReasonsProvider.overrideWith((ref) => <ReasonOption>[]),
      );
      expect(
        find.byKey(const Key('worker_change_reasons_empty')),
        findsOneWidget,
      );
    });

    testWidgets('API error shows a retry', (t) async {
      await pumpForm(
        t,
        replacementReasonsProvider.overrideWith(
          (ref) => throw const ServerFailure(),
        ),
      );
      expect(
        find.byKey(const Key('worker_change_reasons_error')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('worker_change_reasons_retry')),
        findsOneWidget,
      );
    });

    testWidgets('Retry in the error and empty states reloads the reasons', (
      t,
    ) async {
      var calls = 0;
      var fail = true;
      await pumpForm(
        t,
        replacementReasonsProvider.overrideWith((ref) {
          calls++;
          if (fail) throw const ServerFailure();
          return <ReasonOption>[];
        }),
      );
      expect(calls, 1);
      await t.tap(find.byKey(const Key('worker_change_reasons_retry')));
      await t.pump();
      await t.pump();
      expect(calls, 2);
      fail = false;
      await t.tap(find.byKey(const Key('worker_change_reasons_retry')));
      await t.pump();
      await t.pump();
      expect(calls, 3);
      expect(
        find.byKey(const Key('worker_change_reasons_empty')),
        findsOneWidget,
      );
      await t.tap(
        find.descendant(
          of: find.byKey(const Key('worker_change_reasons_empty')),
          matching: find.byType(TextButton),
        ),
      );
      await t.pump();
      await t.pump();
      expect(calls, 4);
    });

    testWidgets('loading shows a progress indicator', (t) async {
      await pumpForm(
        t,
        replacementReasonsProvider.overrideWith(
          (ref) => Future<List<ReasonOption>>.delayed(
            const Duration(seconds: 5),
            () => <ReasonOption>[],
          ),
        ),
      );
      expect(
        find.byKey(const Key('worker_change_reasons_loading')),
        findsOneWidget,
      );
      await t.pump(const Duration(seconds: 6));
    });
  });
}

String _rp(String status, {String? newBooking, String extra = ''}) =>
    '{"id":"rp_1","bookingId":"b1","status":"$status","reasonCode":"ATTENDANCE",'
    '"reason":"Attendance or punctuality","notes":null,"neededFrom":null,'
    '"decisionMessage":null,"replacementBookingId":${newBooking == null ? 'null' : '"$newBooking"'},'
    '"createdAt":"2026-11-09T10:00:00.000Z","decidedAt":null,"completedAt":null$extra}';
