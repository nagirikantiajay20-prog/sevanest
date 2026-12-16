// BUG-CUST-016..019 and 021 against the backend team's confirmations of 2026-11-30: serialized
// ticket requests, nullable parsing and status-dependent phone handling. Numbers are synthetic.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/interview_trial/data/interview_repository_remote.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/support/data/support_repository_remote.dart';
import 'package:sevanest_customer/features/support/domain/support.dart';
import 'package:sevanest_customer/features/support/presentation/providers/support_providers.dart';
import 'package:sevanest_customer/features/worker_search/data/worker_search_repository_mock.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';
import '../helpers/support_fakes.dart';

const _text = 'Something went wrong and I need help with it.';
const _phone = '+919000000001';

Finder k(String key) => find.byKey(Key(key));

class _Live extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState(live: true);
}

Dio _dio(Future<ResponseBody> Function(RequestOptions) handler) =>
    Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter(handler);

class _FixedInterview implements InterviewRepository {
  _FixedInterview(this.interview);
  final Interview interview;

  @override
  Future<Interview> get(String id, {CancelToken? cancel}) async => interview;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

Future<void> _open(
  WidgetTester t,
  String route, {
  FakeSupportRepository? support,
  List<Override> overrides = const [],
}) async {
  final env = await launchDiscover(
    t,
    height: 1600,
    support: support,
    overrides: overrides,
  );
  await env.go(route);
  await _settle(t);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await _settle(t);
}

bool _canSubmit(WidgetTester t) =>
    t
        .widget<FilledButton>(
          find.descendant(
            of: k('ticket_submit_btn'),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  group('ticket request and response (016, 019)', () {
    test('blank subject and absent booking are left out of the body', () async {
      final sent = <Object?>[];
      final repo = SupportRepositoryRemote(
        _dio((o) async {
          sent.add(o.data);
          return jsonBody(
            '{"id":"t1","status":"OPEN","subject":null,'
            '"category":{"id":"c1","code":"BOOKING_ISSUE","name":"Booking issue"}}',
            201,
          );
        }),
      );
      final t = await repo.create(
        categoryId: 'c1',
        description: ' $_text ',
        subject: '   ',
        bookingId: '',
        idempotencyKey: 'k1',
      );
      await repo.create(
        categoryId: 'c1',
        description: _text,
        bookingId: 'bk_1',
        idempotencyKey: 'k2',
      );
      expect(sent, [
        {'categoryId': 'c1', 'description': _text},
        {'categoryId': 'c1', 'description': _text, 'bookingId': 'bk_1'},
      ]);
      expect(t.subject, isNull);
      expect(t.title(), '');
    });

    test('a returned subject is read; older tickets use the description', () {
      Ticket parse(Object? subject) => Ticket.fromJson({
        'id': 't1',
        'category': {'id': 'c', 'code': 'OTHER', 'name': 'Other'},
        'subject': ?subject,
        'description': 'First line\nmore',
      })!;
      expect(parse('Lost keys').title(), 'Lost keys');
      expect(parse('Lost keys').description, 'First line\nmore');
      expect(parse(null).subject, isNull);
      expect(parse(null).title(), 'First line');
    });

    testWidgets('Other: a nonblank reason is required, capped at 120', (
      t,
    ) async {
      final repo = FakeSupportRepository();
      await _open(t, '/support/new?categoryId=c4', support: repo);
      await t.enterText(k('ticket_description_field'), _text);
      await t.pump();
      await _tap(t, 'ticket_submit_btn');
      await t.enterText(k('ticket_other_reason_field'), '   ');
      await t.pump();
      await _tap(t, 'ticket_submit_btn');
      expect(repo.createCalls, 0);
      expect(find.text('Enter the other help reason.'), findsOneWidget);
      // Another category drops the requirement.
      await _tap(t, 'ticket_category_field');
      await _tap(t, 'ticket_category_c1');
      expect(k('ticket_other_reason_field'), findsNothing);
      expect(_canSubmit(t), isTrue);
      await _tap(t, 'ticket_category_field');
      await _tap(t, 'ticket_category_c4');
      await t.enterText(k('ticket_other_reason_field'), 'x' * 121);
      await t.pump();
      await _tap(t, 'ticket_submit_btn');
      expect(repo.createCalls, 0);
      expect(
        find.text('Keep the reason to 120 characters or fewer.'),
        findsOneWidget,
      );
      await t.enterText(k('ticket_other_reason_field'), ' ${'x' * 120} ');
      await t.pump();
      await _tap(t, 'ticket_submit_btn');
      expect(repo.lastSubject, 'x' * 120);
      expect(repo.lastDescription, _text);
    });

    testWidgets('clearing a linked booking removes its id', (t) async {
      final repo = FakeSupportRepository();
      await _open(t, '/support/new?bookingId=bk_2048', support: repo);
      await _tap(t, 'ticket_category_field');
      await _tap(t, 'ticket_category_c1');
      await t.enterText(k('ticket_description_field'), _text);
      await t.pump();
      final chip = k('ticket_related_chip');
      expect(
        find.descendant(of: chip, matching: find.textContaining('BK_204')),
        findsOneWidget,
      );
      await t.tap(
        find.descendant(of: chip, matching: find.byIcon(Icons.close_rounded)),
      );
      await _settle(t);
      await _tap(t, 'ticket_submit_btn');
      expect(repo.createCalls, 1);
      expect(repo.lastBooking, isNull);
    });
  });

  group('safety category (017)', () {
    test('code and isSafety are read from the category', () {
      final c = SupportCategory.fromJson({
        'id': 'c9',
        'code': 'SAFETY_ISSUE',
        'name': 'Report a Safety Issue',
        'isSafety': true,
      })!;
      expect(c.isSafety, isTrue);
      expect(c.flaggedSafety, isTrue);
    });

    testWidgets('missing from a successful list: feedback, nothing selected', (
      t,
    ) async {
      final repo = FakeSupportRepository(
        categories: const [
          SupportCategory(id: 'c2', code: 'PAYMENT', name: 'Payment'),
          SupportCategory(
            id: 'c8',
            code: 'OTHER_SAFETY',
            name: 'Another safety',
            flaggedSafety: true,
          ),
        ],
      );
      await _open(t, '/support/new?safety=true', support: repo);
      expect(k('ticket_safety_unavailable'), findsOneWidget);
      expect(find.text('Choose a category'), findsOneWidget);
      await t.enterText(k('ticket_description_field'), _text);
      await t.pump();
      expect(_canSubmit(t), isFalse);
    });

    testWidgets('authentication failure asks to sign in again', (t) async {
      final repo = FakeSupportRepository()
        ..categoriesFail = const UnauthorizedFailure();
      await _open(t, '/support/new?safety=true', support: repo);
      expect(find.textContaining('Sign in again'), findsOneWidget);
      expect(k('ticket_safety_unavailable'), findsNothing);
    });
  });

  test(
    'support contact (018): each field is nullable and a re-read picks up values',
    () async {
      var support = '{"phone":null,"email":null}';
      final container = ProviderContainer(
        overrides: [
          mockApiProvider.overrideWith(_Live.new),
          dioProvider.overrideWithValue(
            _dio((o) async => jsonBody('{"support":$support}', 200)),
          ),
        ],
      );
      addTearDown(container.dispose);
      Future<(String?, String?)> read() async {
        final sub = container.listen(supportContactProvider, (_, _) {});
        final c = await container.read(supportContactProvider.future);
        sub.close();
        await Future<void>.delayed(Duration.zero); // autoDispose
        return (c.phone, c.email);
      }

      expect(await read(), (null, null));
      support = '{"phone":"$_phone","email":null}';
      expect(await read(), (_phone, null));
      support = '{"phone":null,"email":"help@example.com"}';
      expect(await read(), (null, 'help@example.com'));
    },
  );

  group('worker phone (021)', () {
    String iv(String status, {String? worker}) =>
        '{"id":"iv1","bookingId":"","type":"INTERVIEW","status":"$status",'
        '"preferredAt":"2026-12-03T04:30:00.000Z"'
        '${worker == null ? '' : ',"worker":$worker'}}';
    const withPhone = '{"workerId":"w1","phone":"$_phone"}';

    test('only an E.164 value is kept', () {
      Interview parse(String? worker) =>
          Interview.fromJson(jsonDecode(iv('CONFIRMED', worker: worker)))!;
      expect(parse(withPhone).workerPhone, _phone);
      expect(parse('null').workerPhone, isNull);
      expect(parse(null).workerPhone, isNull);
      expect(parse('{"phone":null}').workerPhone, isNull);
      expect(parse('{"phone":"9000000001"}').workerPhone, isNull);
    });

    Future<(Interview, List<String>)> get(String detail, String list) async {
      final paths = <String>[];
      final dio = _dio((o) async {
        paths.add(o.uri.path);
        return jsonBody(o.path == '/interviews' ? list : detail, 200);
      });
      final repo = InterviewRepositoryRemote(
        dio,
        BookingRepositoryRemote(dio),
        WorkerSearchRepositoryMock(() => const MockApiState()),
        areaIdFor: (d) async => 'a1',
      );
      return (await repo.get('iv1'), paths);
    }

    final list =
        '{"data":[${iv('CONFIRMED', worker: withPhone)}],"meta":{"total":1}}';

    test('detail with a worker is enough', () async {
      final (i, paths) = await get(iv('CONFIRMED', worker: withPhone), list);
      expect(i.workerPhone, _phone);
      expect(paths, ['/interviews/iv1']);
    });

    test(
      'detail with a null worker or phone: no number, no list lookup',
      () async {
        for (final w in ['null', '{"workerId":"w1","phone":null}']) {
          final (i, paths) = await get(iv('CONFIRMED', worker: w), list);
          expect(i.workerPhone, isNull);
          expect(paths, ['/interviews/iv1']);
        }
      },
    );

    test('the worker id comes from `worker`', () async {
      final (i, _) = await get(iv('CONFIRMED', worker: withPhone), list);
      expect(i.workerId, 'w1');
    });

    Future<List<Uri>> screen(
      WidgetTester t,
      InterviewStatus status, {
      String? phone = _phone,
      bool opens = true,
    }) async {
      final launched = <Uri>[];
      await _open(
        t,
        '/interviews/iv1',
        overrides: [
          interviewRepositoryProvider.overrideWithValue(
            _FixedInterview(
              Interview(
                id: 'iv1',
                status: status,
                type: InterviewType.interview,
                workerId: 'cook-4',
                workerPhone: phone,
              ),
            ),
          ),
          openContactProvider.overrideWithValue((uri) async {
            launched.add(uri);
            return opens;
          }),
        ],
      );
      return launched;
    }

    testWidgets('CONFIRMED: the button opens the dialer', (t) async {
      final launched = await screen(t, InterviewStatus.scheduled);
      expect(find.textContaining(_phone), findsOneWidget);
      await _tap(t, 'interview_call_btn');
      expect(launched.map((u) => '$u'), ['tel:$_phone']);
    });

    testWidgets('no dialer: says so and offers Copy', (t) async {
      await screen(t, InterviewStatus.scheduled, opens: false);
      await t.ensureVisible(k('interview_call_btn'));
      await t.tap(k('interview_call_btn'));
      await t.pumpAndSettle();
      expect(find.text("We couldn't open an app for $_phone."), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
    });

    testWidgets('CONFIRMED without a phone says it is unavailable', (t) async {
      await screen(t, InterviewStatus.scheduled, phone: null);
      expect(k('interview_call_btn'), findsNothing);
      expect(k('interview_phone_unavailable'), findsOneWidget);
    });

    for (final status in InterviewStatus.values) {
      if (status == InterviewStatus.scheduled) continue;
      testWidgets('${status.name}: number and action stay hidden', (t) async {
        await screen(t, status);
        expect(k('interview_call_btn'), findsNothing);
        expect(k('interview_phone_unavailable'), findsNothing);
        expect(find.textContaining(_phone), findsNothing);
      });
    }
  });
}
