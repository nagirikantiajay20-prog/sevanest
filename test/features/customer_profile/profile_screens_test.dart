// WIDGET tests: real app + router + profile screens, with in-memory fake repositories (no network).
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart'
    show isNotServiceable;
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';

import '../../helpers/fakes.dart';

const _name = Key('profile_name_field');
const _email = Key('profile_email_field');
const _continue = Key('profile_continue_btn');

FilledButton fb(WidgetTester t, Key key) {
  final inner = find.descendant(
    of: find.byKey(key),
    matching: find.byType(FilledButton),
  );
  return t.widget<FilledButton>(
    inner.evaluate().isNotEmpty ? inner : find.byKey(key),
  );
}

void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profiles;
  late FakeAddressRepository addresses;

  Future<void> launch(WidgetTester t, {required bool complete}) async {
    useTestPhone(t);
    // Tall enough that the photo above the form does not push Save out of the built range.
    t.view.physicalSize = const Size(1170, 3400);
    auth.onProfile = () async => complete;
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore((access: 'a', refresh: 'r')),
        repo: auth,
        overrides: [
          customerProfileRepositoryProvider.overrideWithValue(profiles),
          addressRepositoryProvider.overrideWithValue(addresses),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openProfile(WidgetTester t) async {
    await t.tap(find.byKey(const Key('nav_account')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account_profile_btn')));
    await t.pumpAndSettle();
  }

  setUp(() {
    auth = FakeAuthRepository();
    profiles = FakeProfileRepository();
    addresses = FakeAddressRepository();
  });

  group('Profile setup (screen 2.1)', () {
    testWidgets(
      'PROF-02 Continue stays disabled until name and 18+ age confirmation are valid (BUG-CUST-003)',
      (t) async {
        await launch(t, complete: false);
        expect(find.byKey(_continue), findsOneWidget);
        expect(fb(t, _continue).onPressed, isNull);

        await t.enterText(find.byKey(_name), 'P');
        await t.pump();
        expect(fb(t, _continue).onPressed, isNull);

        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.pump();
        // Name is valid, but age checkbox is not yet checked
        expect(fb(t, _continue).onPressed, isNull);

        // Check the 18+ confirmation checkbox
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        expect(fb(t, _continue).onPressed, isNotNull);

        // Unchecking disables Continue again
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        expect(fb(t, _continue).onPressed, isNull);
      },
    );

    testWidgets(
      'Profile progress increases smoothly without jumping (BUG-CUST-004)',
      (t) async {
        await launch(t, complete: false);
        // Base progress with default language selected is 10%
        expect(find.text('Profile 10% complete'), findsOneWidget);

        // Name adds +15% (smooth transition to 25%, not 45%)
        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.pump();
        expect(find.text('Profile 25% complete'), findsOneWidget);

        // Email adds +15% (reaching 40%)
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        expect(find.text('Profile 40% complete'), findsOneWidget);

        // 18+ confirmation adds +10% (reaching 50%)
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        expect(find.text('Profile 50% complete'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping the photo offers Gallery (and Camera when available)',
      (t) async {
        await launch(t, complete: false);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_gallery_option')),
          findsOneWidget,
        );
      },
    );

    testWidgets('All preferred languages are selectable (BUG-CUST-001)', (
      t,
    ) async {
      await launch(t, complete: false);
      for (final code in ['en', 'hi', 'te', 'ta', 'kn', 'mr']) {
        final chip = t.widget<InkWell>(
          find.byKey(Key('profile_language_chip_$code')),
        );
        expect(
          chip.onTap,
          isNotNull,
          reason: 'Language $code must be selectable',
        );
      }

      // Tap Hindi and verify selection updates
      await t.tap(find.byKey(const Key('profile_language_chip_hi')));
      await t.pumpAndSettle();
      final hindiSemantics = t.getSemantics(
        find.byKey(const Key('profile_language_chip_hi')),
      );
      expect(hindiSemantics.flagsCollection.isSelected, Tristate.isTrue);

      // Tap Telugu and verify selection updates
      await t.tap(find.byKey(const Key('profile_language_chip_te')));
      await t.pumpAndSettle();
      final teluguSemantics = t.getSemantics(
        find.byKey(const Key('profile_language_chip_te')),
      );
      expect(teluguSemantics.flagsCollection.isSelected, Tristate.isTrue);
    });

    testWidgets(
      'missing / malformed email blocks the request (backend needs it)',
      (t) async {
        await launch(t, complete: false);
        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        await t.tap(find.byKey(_continue));
        await t.pump();
        expect(
          find.byKey(const Key('profile_email_field_error')),
          findsOneWidget,
        );
        expect(profiles.createCalls, 0);

        await t.enterText(find.byKey(_email), 'priya.sharma@gmail');
        await t.pump();
        expect(
          find.byKey(const Key('profile_email_field_error')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PROF-03 Continue creates the profile and the home address once, then goes to Home; system back does nothing',
      (t) async {
        await launch(t, complete: false);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byKey(_continue), findsOneWidget);

        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        await addHomeAddress(t);
        expect(find.text('Home \u00b7 Madhapur'), findsOneWidget);
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();

        expect(profiles.createCalls, 1);
        expect(profiles.stored!.name, 'Priya Sharma');
        expect(profiles.stored!.preferredLanguage, 'en');
        expect(addresses.createCalls, 1);
        expect(addresses.lastInput!.area, 'Madhapur');
        expect(addresses.lastInput!.isDefault, isTrue);
        expect(find.byKey(const Key('nav_home')), findsOneWidget);
        expect(find.byKey(_continue), findsNothing);
      },
    );

    testWidgets('Skip for now saves the profile without an address', (t) async {
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.enterText(find.byKey(_email), 'priya@example.com');
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.ensureVisible(find.byKey(const Key('profile_skip_address_btn')));
      await t.tap(find.byKey(const Key('profile_skip_address_btn')));
      await t.pumpAndSettle();

      expect(profiles.createCalls, 1);
      expect(addresses.createCalls, 0);
    });

    testWidgets('empty email shows "required"; Skip is blocked too', (t) async {
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.ensureVisible(find.byKey(const Key('profile_skip_address_btn')));
      await t.tap(find.byKey(const Key('profile_skip_address_btn')));
      await t.pump();
      expect(find.text('Email is required'), findsOneWidget);
      expect(profiles.createCalls, 0);
    });

    test('only Hyderabad addresses are serviceable', () {
      expect(isServiceableCity(' hyderabad '), isTrue);
      expect(isServiceableCity('Mumbai'), isFalse);
    });

    test(
      'server isServiceable is parsed and OUTSIDE_SERVICE_AREA is recognised',
      () {
        final a = parseAddress({
          'id': '1',
          'city': 'Hyderabad',
          'isServiceable': false,
          'unserviceableReason': 'AREA_NOT_SERVICEABLE',
        })!;
        expect(a.isServiceable, isFalse);
        expect(a.unserviceableReason, 'AREA_NOT_SERVICEABLE');
        expect(parseAddress({'id': '2'})!.isServiceable, isNull);
        expect(
          isNotServiceable(
            const ValidationFailure(null, {}, 'OUTSIDE_SERVICE_AREA'),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'address failure after the profile is saved: retry does not create the profile again',
      (t) async {
        addresses.failNext = const NetworkFailure();
        await launch(t, complete: false);
        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        await addHomeAddress(t);
        await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
        await t.pump();
        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();
        expect(profiles.createCalls, 1);
        expect(find.byKey(const Key('profile_error_banner')), findsOneWidget);
        expect(find.byKey(_continue), findsOneWidget);

        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();
        expect(profiles.createCalls, 1);
        expect(addresses.createCalls, 2); // the failed try and the retry
        expect(find.byKey(const Key('nav_home')), findsOneWidget);
      },
    );

    testWidgets('PROF-04 backend field errors show under the field', (t) async {
      profiles.failNext = const ValidationFailure('bad', {
        'email': 'email must be an email',
      });
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.enterText(find.byKey(_email), 'priya@example.com');
      await t.pump();
      await addHomeAddress(t);
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();

      expect(find.text('email must be an email'), findsOneWidget);
      expect(find.byKey(_continue), findsOneWidget);
      expect(fb(t, _continue).onPressed, isNotNull); // re-enabled
    });

    testWidgets('network failure keeps the typed values and allows retry', (
      t,
    ) async {
      profiles.failNext = const NetworkFailure();
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.enterText(find.byKey(_email), 'priya@example.com');
      await t.pump();
      await addHomeAddress(t);
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('profile_error_banner')), findsOneWidget);
      expect(find.text('Priya Sharma'), findsOneWidget);

      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();
      expect(profiles.createCalls, 2);
      expect(find.byKey(const Key('nav_home')), findsOneWidget);
    });

    testWidgets('double tap while saving sends one request', (t) async {
      final gate = Completer<void>();
      profiles.gate = gate.future;
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.enterText(find.byKey(_email), 'priya@example.com');
      await t.pump();
      await addHomeAddress(t);
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.tap(find.byKey(_continue));
      await t.pump();
      await t.tap(find.byKey(_continue), warnIfMissed: false);
      await t.pump();
      expect(find.text('Saving...'), findsOneWidget);
      expect(profiles.createCalls, 1);

      gate.complete();
      await t.pumpAndSettle();
      expect(profiles.createCalls, 1);
    });

    testWidgets('409 (profile already exists) continues to Home', (t) async {
      profiles.failNext = const ConflictFailure('exists');
      await launch(t, complete: false);
      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.enterText(find.byKey(_email), 'priya@example.com');
      await t.pump();
      await addHomeAddress(t);
      await t.tap(find.byKey(const Key('profile_age_confirm_checkbox')));
      await t.pump();
      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('nav_home')), findsOneWidget);
    });
  });

  group('Profile (screen 2.4)', () {
    const existing = CustomerProfile(
      name: 'Asha Rao',
      email: 'asha@example.com',
      preferredLanguage: 'en',
      mobile: '9876543210',
      verificationStatus: 'PENDING',
    );

    testWidgets(
      'read mode shows backend data; verification chip is read-only',
      (t) async {
        profiles.stored = existing;
        await launch(t, complete: true);
        await openProfile(t);
        expect(find.byKey(const Key('profile_name_value')), findsOneWidget);
        expect(find.text('asha@example.com'), findsOneWidget);
        expect(find.text('+91 98765 43210'), findsOneWidget);
        expect(find.text('Mobile verified'), findsOneWidget);
        // Read mode has no inputs.
        expect(find.byKey(_name), findsNothing);
        expect(find.text('PENDING'), findsOneWidget);
        expect(find.byKey(const Key('profile_edit_btn')), findsOneWidget);
      },
    );

    testWidgets('PROF-05 mobile stays read-only, also in edit mode', (t) async {
      profiles.stored = existing;
      await launch(t, complete: true);
      await openProfile(t);
      const mobile = Key('profile_mobile_value');
      expect(find.byKey(mobile), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      await t.tap(find.byKey(const Key('profile_edit_btn')));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byKey(_name)).readOnly, isFalse);
      // Mobile is still plain text, never an input.
      expect(find.byKey(mobile), findsOneWidget);
      expect(find.byKey(const Key('profile_mobile_field')), findsNothing);
    });

    testWidgets('edit -> save sends PATCH once, confirms, returns to read mode', (
      t,
    ) async {
      profiles.stored = existing;
      await launch(t, complete: true);
      await openProfile(t);
      await t.tap(find.byKey(const Key('profile_edit_btn')));
      await t.pumpAndSettle();
      expect(fb(t, const Key('profile_save_btn')).onPressed, isNull);

      await t.enterText(find.byKey(_name), 'Asha K Rao');
      await t.pump();
      await t.tap(find.byKey(const Key('profile_save_btn')));
      await t.pumpAndSettle();

      expect(profiles.updateCalls, 1);
      expect(find.text('Profile updated'), findsOneWidget);
      expect(find.byKey(const Key('profile_edit_btn')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('profile_name_value')),
          matching: find.text('Asha K Rao'),
        ),
        findsOneWidget,
      );
      // Mobile survives the PATCH even though the (mock) response omits nothing here.
      expect(find.byKey(const Key('profile_mobile_value')), findsOneWidget);
    });

    testWidgets(
      'backend validation error shows under the field and keeps edit mode',
      (t) async {
        profiles.stored = existing;
        await launch(t, complete: true);
        await openProfile(t);
        await t.tap(find.byKey(const Key('profile_edit_btn')));
        await t.pumpAndSettle();
        profiles.failNext = const ValidationFailure('bad', {
          'email': 'email already in use',
        });
        await t.enterText(find.byKey(_email), 'taken@example.com');
        await t.pump();
        await t.tap(find.byKey(const Key('profile_save_btn')));
        await t.pumpAndSettle();
        expect(find.text('email already in use'), findsOneWidget);
        expect(find.byKey(const Key('profile_save_btn')), findsOneWidget);
      },
    );

    testWidgets('edit: a name of only spaces keeps Save disabled', (t) async {
      profiles.stored = existing;
      await launch(t, complete: true);
      await openProfile(t);
      await t.tap(find.byKey(const Key('profile_edit_btn')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(_name), '     ');
      await t.pump();
      expect(fb(t, const Key('profile_save_btn')).onPressed, isNull);
      expect(profiles.updateCalls, 0);
    });

    testWidgets('edit: double tap on Save sends one request', (t) async {
      final gate = Completer<void>();
      profiles.stored = existing;
      await launch(t, complete: true);
      await openProfile(t);
      await t.tap(find.byKey(const Key('profile_edit_btn')));
      await t.pumpAndSettle();
      profiles.gate = gate.future;
      await t.enterText(find.byKey(_name), 'Asha K Rao');
      await t.pump();
      await t.tap(find.byKey(const Key('profile_save_btn')));
      await t.pump();
      await t.tap(
        find.byKey(const Key('profile_save_btn')),
        warnIfMissed: false,
      );
      await t.pump();
      expect(profiles.updateCalls, 1);
      gate.complete();
      await t.pumpAndSettle();
      expect(profiles.updateCalls, 1);
    });

    for (final f in [
      const NetworkFailure(),
      const NetworkFailure(null, true),
    ]) {
      testWidgets(
        'edit: ${f.timedOut ? 'timeout' : 'offline'} keeps the typed name, edit mode and a retry',
        (t) async {
          profiles.stored = existing;
          await launch(t, complete: true);
          await openProfile(t);
          await t.tap(find.byKey(const Key('profile_edit_btn')));
          await t.pumpAndSettle();
          profiles.failNext = f;
          await t.enterText(find.byKey(_name), 'Asha K Rao');
          await t.pump();
          await t.tap(find.byKey(const Key('profile_save_btn')));
          await t.pumpAndSettle();
          expect(find.text('Asha K Rao'), findsWidgets);
          expect(find.byKey(const Key('profile_save_btn')), findsOneWidget);
          expect(find.text('Profile updated'), findsNothing);
          await t.tap(find.byKey(const Key('profile_save_btn')));
          await t.pumpAndSettle();
          expect(profiles.updateCalls, 2);
          expect(find.text('Profile updated'), findsOneWidget);
        },
      );
    }

    testWidgets('Cancel with changes asks to discard, then reverts', (t) async {
      profiles.stored = existing;
      await launch(t, complete: true);
      await openProfile(t);
      await t.tap(find.byKey(const Key('profile_edit_btn')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(_name), 'Someone Else');
      await t.pump();
      await t.scrollUntilVisible(
        find.byKey(const Key('profile_cancel_btn')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.byKey(const Key('profile_cancel_btn')));
      await t.pump();
      await t.tap(find.byKey(const Key('profile_cancel_btn')));
      await t.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await t.tap(find.byKey(const Key('profile_discard_confirm_btn')));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('profile_name_value')),
          matching: find.text('Asha Rao'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile_edit_btn')), findsOneWidget);
      expect(profiles.updateCalls, 0);
    });

    testWidgets('load failure shows retry; retry loads the profile', (t) async {
      await launch(t, complete: true);
      // First GET fails (no stored profile -> NotFoundFailure), then data appears.
      await openProfile(t);
      expect(find.byKey(const Key('error_retry_btn')), findsOneWidget);
      profiles.stored = existing;
      await t.tap(find.byKey(const Key('error_retry_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('profile_edit_btn')), findsOneWidget);
    });
  });
}
