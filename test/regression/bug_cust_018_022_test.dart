// BUG-CUST-018, 019, 021 and 022 (re-audit): the cases the 016..021 files do not cover.
// Numbers are synthetic.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/support/data/support_repository_remote.dart';
import 'package:sevanest_customer/features/support/domain/support.dart';
import 'package:sevanest_customer/features/support/presentation/providers/support_providers.dart';
import 'package:sevanest_customer/features/support/presentation/widgets/new_ticket_parts.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';
import '../helpers/support_fakes.dart';

const _phone = '+919000000001';
const _text = 'Something went wrong and I need help with it.';
const _callLater = 'You can call the worker once the interview is confirmed.';

Finder k(String key) => find.byKey(Key(key));

Future<void> _settle(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

Future<DiscoverEnv> _open(
  WidgetTester t,
  String route, {
  FakeSupportRepository? support,
  List<Override> overrides = const [],
  void Function(DiscoverEnv env)? before,
}) async {
  final env = await launchDiscover(
    t,
    height: 1600,
    support: support,
    overrides: overrides,
  );
  before?.call(env);
  await env.go(route);
  await _settle(t);
  return env;
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await _settle(t);
}

Future<void> _type(WidgetTester t, String key, String text) async {
  await t.ensureVisible(k(key));
  await t.enterText(k(key), text);
  await t.pump();
}

/// Records the JSON the real remote serializer puts on the wire for each ticket.
class _Wire extends FakeSupportRepository {
  final bodies = <Object?>[];

  late final _remote = SupportRepositoryRemote(
    Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        bodies.add(jsonDecode(jsonEncode(o.data)));
        return jsonBody(
          '{"id":"t1","status":"OPEN",'
          '"category":{"id":"c1","code":"BOOKING","name":"Booking issue"}}',
          201,
        );
      }),
  );

  @override
  Future<Ticket> create({
    required String categoryId,
    required String description,
    String? bookingId,
    String? subject,
    required String idempotencyKey,
  }) => _remote.create(
    categoryId: categoryId,
    description: description,
    bookingId: bookingId,
    subject: subject,
    idempotencyKey: idempotencyKey,
  );
}

class _Interviews implements InterviewRepository {
  _Interviews(this.value);
  Interview value;

  @override
  Future<Interview> get(String id, {CancelToken? cancel}) async => value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Interview _iv(InterviewStatus status) => Interview(
  id: 'iv1',
  status: status,
  type: InterviewType.interview,
  workerId: 'cook-4',
  workerPhone: _phone,
);

void main() {
  group('018 support contact', () {
    for (final (name, contact, live, dead, uri) in [
      (
        'phone only',
        const SupportContact(phone: _phone),
        'support_call_btn',
        'support_email_btn',
        'tel:$_phone',
      ),
      (
        'email only',
        const SupportContact(email: 'help@example.com'),
        'support_email_btn',
        'support_call_btn',
        'mailto:help@example.com',
      ),
    ]) {
      testWidgets('$name: the other channel is unavailable, and a double tap '
          'launches once', (t) async {
        final launched = <Uri>[];
        final gate = Completer<bool>();
        await _open(
          t,
          '/support',
          overrides: [
            supportContactProvider.overrideWith((ref) async => contact),
            openContactProvider.overrideWithValue((u) {
              launched.add(u);
              return gate.future;
            }),
          ],
        );
        await t.ensureVisible(k(live));
        await t.tap(k(live));
        await t.tap(k(live));
        gate.complete(true);
        await _settle(t);
        expect(launched.map((u) => '$u'), [uri]);
        expect(
          find.descendant(
            of: k(dead),
            matching: find.text('Not available right now'),
          ),
          findsOneWidget,
        );
        await _tap(t, dead);
        expect(launched, hasLength(1));
      });
    }
  });

  for (final (name, some, select, clear, expected) in [
    ('no bookings', false, false, false, null),
    ('a selected booking', true, true, false, 'bk_2048'),
    ('a cleared selection', true, true, true, null),
  ]) {
    testWidgets('019 serialized ticket with $name', (t) async {
      final wire = _Wire();
      await _open(
        t,
        '/support/new',
        support: wire,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(
            BookingRepositoryMock(
              () => MockApiState(returningUser: some),
              now: () => testNow,
            ),
          ),
        ],
      );
      await _tap(t, 'ticket_category_field');
      await _tap(t, 'ticket_category_c1');
      if (select) {
        await _tap(t, 'ticket_related_picker');
        await _tap(t, 'ticket_booking_option_bk_2048');
      }
      if (clear) {
        await t.tap(
          find.descendant(
            of: find.byType(RelatedChip),
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        await _settle(t);
      }
      await _type(t, 'ticket_description_field', _text);
      await _tap(t, 'ticket_submit_btn');
      expect(wire.bodies, [
        {'categoryId': 'c1', 'description': _text, 'bookingId': ?expected},
      ]);
    });
  }

  group('021 call worker', () {
    testWidgets('the scheduling screen explains when calling opens', (t) async {
      await _open(t, '/interviews/new?workerId=cook-4');
      expect(find.text(_callLater), findsOneWidget);
    });

    testWidgets('REQUESTED explains, CONFIRMED calls once, and leaving '
        'CONFIRMED hides the number on resume', (t) async {
      final repo = _Interviews(_iv(InterviewStatus.requested));
      final launched = <Uri>[];
      final gate = Completer<bool>();
      await _open(
        t,
        '/interviews/iv1',
        overrides: [
          interviewRepositoryProvider.overrideWithValue(repo),
          openContactProvider.overrideWithValue((u) {
            launched.add(u);
            return gate.future;
          }),
        ],
      );
      expect(find.text(_callLater), findsOneWidget);
      expect(k('interview_call_btn'), findsNothing);

      Future<void> becomes(InterviewStatus s) async {
        repo.value = _iv(s);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await _settle(t);
      }

      await becomes(InterviewStatus.scheduled);
      expect(find.text(_callLater), findsNothing);
      await t.ensureVisible(k('interview_call_btn'));
      await t.tap(k('interview_call_btn'));
      await t.tap(k('interview_call_btn'));
      gate.complete(true);
      await _settle(t);
      expect(launched.map((u) => '$u'), ['tel:$_phone']);

      await becomes(InterviewStatus.cancelled);
      expect(k('interview_call_btn'), findsNothing);
      expect(find.textContaining(_phone), findsNothing);
    });
  });

  group('022 area field, saved-address entry', () {
    const manual = 'Enter your area';
    const selectable = 'Enter or select your area';

    // Production setting: the backend has no home-photo route (test config turns it on).
    setUp(() => addressPhotoEnabled = false);
    tearDown(() => addressPhotoEnabled = true);

    String text(WidgetTester t, String key) => t
        .widget<EditableText>(
          find.descendant(
            of: k(key),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
        )
        .controller
        .text;

    Future<void> fill(WidgetTester t, String city, String pincode) async {
      await _type(t, 'address_line1_field', 'Office 2');
      await _type(t, 'address_line2_field', 'Park Road');
      await _type(t, 'address_city_field', city);
      await _type(t, 'address_pincode_field', pincode);
    }

    testWidgets('new form: no city; Kurnool is typed and saved although it is '
        'not serviceable', (t) async {
      final env = await _open(
        t,
        '/addresses/new',
        before: (e) => e.addresses.createdServiceable = false,
      );
      expect(text(t, 'address_city_field'), isEmpty);
      expect(find.text(manual), findsOneWidget);
      await fill(t, 'Kurnool', '518003');
      expect(find.text(manual), findsOneWidget);
      await _type(t, 'address_area_field', 'Gandhi Nagar');
      await _tap(t, 'address_save_btn');
      expect(env.addresses.lastInput?.area, 'Gandhi Nagar');
      expect(env.addresses.lastInput?.city, 'Kurnool');
      expect(env.addresses.items.last.isServiceable, isFalse);
      expect(k('address_error_banner'), findsNothing);
      expect(k('address_save_btn'), findsNothing);
    });

    testWidgets(
      'with a list: a tapped suggestion fills the field and is saved',
      (t) async {
        final env = await _open(t, '/addresses/new');
        await fill(t, 'Hyderabad', '500081');
        expect(find.text(selectable), findsOneWidget);
        await _tap(t, 'address_area_field');
        await _tap(t, 'area_option_Madhapur');
        expect(text(t, 'address_area_field'), 'Madhapur');
        await _tap(t, 'address_save_btn');
        expect(env.addresses.lastInput?.area, 'Madhapur');
      },
    );

    for (final failed in [false, true]) {
      testWidgets('${failed ? 'unavailable' : 'empty'} list: manual entry', (
        t,
      ) async {
        final env = await _open(
          t,
          '/addresses/new',
          before: (e) {
            if (failed) {
              e.addresses.failAreas = Exception('down');
            } else {
              e.addresses.areas = const [];
            }
            e.container.invalidate(serviceAreasProvider);
          },
        );
        await fill(t, 'Hyderabad', '500081');
        expect(find.text(manual), findsOneWidget);
        expect(
          find.text("Couldn't load areas. You can type your area instead."),
          failed ? findsOneWidget : findsNothing,
        );
        await _type(t, 'address_area_field', 'Kondapur');
        await _tap(t, 'address_save_btn');
        expect(env.addresses.lastInput?.area, 'Kondapur');
      });
    }
  });
}
