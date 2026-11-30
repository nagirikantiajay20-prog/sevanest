// BUG-CUST-016..020: the reported entry points, the values sent and where Back lands.
// Backend contract details and BUG-CUST-021 are in bug_cust_016_021_contract_test.dart.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/support/data/support_repository_remote.dart';
import 'package:sevanest_customer/features/support/domain/support.dart';
import 'package:sevanest_customer/features/support/presentation/providers/support_providers.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';
import '../helpers/support_fakes.dart';

Finder k(String key) => find.byKey(Key(key));

const _text = 'Something went wrong and I need help with it.';

void main() {
  late FakeSupportRepository repo;
  setUp(() => repo = FakeSupportRepository());

  Future<void> settle(WidgetTester t) async {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
  }

  Future<DiscoverEnv> open(
    WidgetTester t, [
    String? route,
    List<Override> overrides = const [],
  ]) async {
    final env = await launchDiscover(
      t,
      height: 1400,
      support: repo,
      overrides: overrides,
    );
    if (route != null) await env.go(route);
    await settle(t);
    return env;
  }

  Future<void> tap(WidgetTester t, String key) async {
    await t.ensureVisible(k(key));
    await t.pump();
    await t.tap(k(key));
    await settle(t);
  }

  Future<void> type(WidgetTester t, String key, String text) async {
    await t.ensureVisible(k(key));
    await t.enterText(k(key), text);
    await t.pump();
  }

  Future<void> pick(WidgetTester t, String id) async {
    await tap(t, 'ticket_category_field');
    await tap(t, 'ticket_category_$id');
  }

  Finder category(String name) => find.descendant(
    of: k('ticket_category_field'),
    matching: find.text(name),
  );

  bool canSubmit(WidgetTester t) =>
      t
          .widget<FilledButton>(
            find.descendant(
              of: k('ticket_submit_btn'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed !=
      null;

  group('BUG-CUST-016 Other Help Reason', () {
    testWidgets('Quick Help > Others shows it at once and sends it trimmed', (
      t,
    ) async {
      await open(t, '/support');
      await tap(t, 'support_topic_c4');
      expect(k('ticket_other_reason_field'), findsOneWidget);
      expect(
        t.getTopLeft(k('ticket_other_reason_field')).dy,
        greaterThan(t.getTopLeft(k('ticket_category_field')).dy),
      );
      expect(
        t.getTopLeft(k('ticket_other_reason_field')).dy,
        lessThan(t.getTopLeft(k('ticket_related_picker')).dy),
      );

      await type(t, 'ticket_description_field', _text);
      expect(canSubmit(t), isTrue); // the reason is optional
      await type(t, 'ticket_other_reason_field', '  Lost keys  ');
      await tap(t, 'ticket_submit_btn');
      expect(repo.lastCategory, 'c4');
      expect(repo.lastSubject, 'Lost keys');
      expect(repo.lastDescription, _text);
    });

    testWidgets('manual choice shows it; switching away drops the text', (
      t,
    ) async {
      await open(t, '/support/new?bookingId=bk_2048');
      expect(k('ticket_other_reason_field'), findsNothing);
      await pick(t, 'c4');
      await type(t, 'ticket_other_reason_field', 'Lost keys');
      await type(t, 'ticket_description_field', _text);
      await pick(t, 'c2');
      expect(k('ticket_other_reason_field'), findsNothing);
      await tap(t, 'ticket_submit_btn');
      expect(repo.lastSubject, isNull);
      expect(repo.lastDescription, _text);
      expect(repo.lastBooking, 'bk_2048');
    });

    test('the remote create sends the reason as `subject`', () async {
      final sent = <Object?>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          sent.add(o.data);
          return jsonBody(
            jsonEncode({
              'id': 't1',
              'status': 'OPEN',
              'category': {'id': 'c4', 'code': 'OTHER', 'name': 'Others'},
            }),
            201,
          );
        });
      final remote = SupportRepositoryRemote(dio);
      await remote.create(
        categoryId: 'c4',
        description: _text,
        subject: ' Lost keys ',
        idempotencyKey: 'k1',
      );
      await remote.create(
        categoryId: 'c2',
        description: _text,
        idempotencyKey: 'k2',
      );
      expect(sent, [
        {'categoryId': 'c4', 'description': _text, 'subject': 'Lost keys'},
        {'categoryId': 'c2', 'description': _text},
      ]);
    });
  });

  testWidgets('BUG-CUST-017 the safety card selects and sends Safety, and the '
      'next ordinary ticket starts empty', (t) async {
    await open(t, '/support');
    await tap(t, 'support_safety_btn');
    expect(category('Safety or trust concern'), findsOneWidget);
    await type(t, 'ticket_description_field', _text);
    await tap(t, 'ticket_submit_btn');
    expect(repo.lastCategory, 'c3');
    expect(repo.lastSubject, isNull);

    await tap(t, 'ticket_back_support_btn');
    await tap(t, 'support_new_btn');
    expect(find.text('Choose a category'), findsOneWidget);
    expect(k('ticket_safety_card'), findsNothing);
  });

  group('BUG-CUST-018 contact actions', () {
    late List<Uri> launched;
    var opens = true;
    const contact = SupportContact(
      phone: '+91 12345-67890',
      email: 'help@example.com',
    );

    Future<void> support(WidgetTester t, SupportContact c) async {
      launched = [];
      await open(t, '/support', [
        supportContactProvider.overrideWith((ref) async => c),
        openContactProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return opens;
        }),
      ]);
    }

    Finder arrow(String row) => find.descendant(
      of: k(row),
      matching: find.byIcon(Icons.chevron_right_rounded),
    );

    testWidgets('the arrow and the row each launch exactly once', (t) async {
      opens = true;
      await support(t, contact);
      for (final row in ['support_call_btn', 'support_email_btn']) {
        await t.ensureVisible(k(row));
        await t.tap(arrow(row));
        await settle(t);
        await tap(t, row);
      }
      expect(launched.map((u) => '$u'), [
        'tel:+911234567890',
        'tel:+911234567890',
        'mailto:help@example.com',
        'mailto:help@example.com',
      ]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a failed launch says so and offers Copy', (t) async {
      opens = false;
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await support(t, contact);
      await t.ensureVisible(k('support_email_btn'));
      await t.tap(arrow('support_email_btn'));
      await t.pumpAndSettle();
      expect(
        find.text("We couldn't open an app for help@example.com."),
        findsOneWidget,
      );
      await t.tap(find.text('Copy'));
      await t.pump();
      expect(copied, 'help@example.com');
    });

    testWidgets('no configured contact: the tap explains, nothing launches', (
      t,
    ) async {
      await support(t, const SupportContact());
      await t.ensureVisible(k('support_call_btn'));
      await t.tap(arrow('support_call_btn'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Not available right now'),
        ),
        findsOneWidget,
      );
      expect(launched, isEmpty);
    });

    test('invalid configuration never becomes a link', () {
      expect(supportPhoneUri('call us'), isNull);
      expect(supportPhoneUri(''), isNull);
      expect(supportEmailUri('help'), isNull);
      expect(supportEmailUri('a@b.com?bcc=x@y.com'), isNull);
    });
  });

  group('BUG-CUST-019 Booking issue does not require a booking', () {
    Override bookings({required bool some}) =>
        bookingRepositoryProvider.overrideWithValue(
          BookingRepositoryMock(
            () => MockApiState(returningUser: some),
            now: () => testNow,
          ),
        );

    for (final some in [false, true]) {
      testWidgets('None selected submits (${some ? 'with' : 'no'} bookings)', (
        t,
      ) async {
        await open(t, '/support/new', [bookings(some: some)]);
        expect(find.text('Related to (optional)'), findsOneWidget);
        await pick(t, 'c1');
        await tap(t, 'ticket_related_picker');
        expect(k('ticket_picker_empty'), some ? findsNothing : findsOneWidget);
        await tap(t, 'ticket_booking_none');
        await type(t, 'ticket_description_field', _text);
        await tap(t, 'ticket_submit_btn');
        expect(repo.createCalls, 1);
        expect(repo.lastBooking, isNull);
      });
    }

    testWidgets('a chosen booking is sent', (t) async {
      await open(t, '/support/new', [bookings(some: true)]);
      await pick(t, 'c1');
      await tap(t, 'ticket_related_picker');
      await tap(t, 'ticket_booking_option_bk_2048');
      await type(t, 'ticket_description_field', _text);
      await tap(t, 'ticket_submit_btn');
      expect(repo.lastBooking, 'bk_2048');
    });
  });

  group('BUG-CUST-020 Back from My activity returns to Account', () {
    const rows = {
      'account_bookings_btn': '/account/bookings',
      'account_favourites_btn': '/account/shortlist',
      'account_interviews_btn': '/interviews',
      'account_history_btn': '/services/history',
    };

    for (final MapEntry(key: row, value: route) in rows.entries) {
      testWidgets('$row: in-app Back and system Back', (t) async {
        final env = await open(t);
        await tap(t, 'nav_account');
        for (final system in [false, true]) {
          final account = t.element(k(row));
          await tap(t, row);
          expect(env.where, route);
          if (system) {
            await t.binding.handlePopRoute();
            await settle(t);
          } else {
            await tap(t, 'app_back_btn');
          }
          expect(env.where, '/account');
          expect(t.element(k(row)), same(account)); // kept, not rebuilt
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('the Bookings tab has no Back and system Back goes Home', (
      t,
    ) async {
      final env = await open(t);
      for (final tab in ['nav_bookings', 'nav_favourites']) {
        await tap(t, tab);
        expect(k('app_back_btn'), findsNothing);
        await t.binding.handlePopRoute();
        await settle(t);
        expect(env.where, '/home');
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  });
}
