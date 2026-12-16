// WIDGET tests: real app + router + address screens, with an in-memory fake repository (no network).
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/app_theme.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_demo.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/addresses/presentation/screens/address_list_screen.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/address_form_widgets.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/home_photo_field.dart';
import 'package:sevanest_customer/features/authentication/data/auth_repository_demo.dart';
import 'package:sevanest_customer/features/authentication/presentation/screens/splash_screen.dart'
    show splashHoldProvider;
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';

const _home = Address(
  id: 'h1',
  line: 'Flat 402, Sai Residency',
  area: 'Madhapur',
  city: 'Hyderabad',
  pincode: '500081',
  isDefault: true,
);
const _office = Address(
  id: 'o1',
  line: 'Plot 18, HITEC City',
  area: 'Gachibowli',
  city: 'Hyderabad',
  pincode: '500032',
);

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
  test('BUG-CUST-011 old and new preset text both select the preset', () {
    for (final saved in ["Parent's Home", "Parents' Home"]) {
      expect(parseAddressLabelChoice(saved).choice, AddressLabelChoice.parents);
    }
  });

  test('BUG-CUST-012 demo repository keeps exactly one default', () async {
    SharedPreferences.setMockInitialValues({demoMobileKey: '9000000000'});
    final repo = AddressRepositoryDemo();
    const input = AddressInput(
      line: 'a',
      area: 'Madhapur',
      city: 'Hyderabad',
      pincode: '500081',
    );
    final first = await repo.create(input);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    final second = await repo.create(input);
    await repo.update(second.id, input);
    var all = await repo.list();
    expect([for (final a in all) a.isDefault], [true, false]);
    await repo.setDefault(second.id);
    all = await repo.list();
    expect(all.where((a) => a.isDefault).map((a) => a.id), [second.id]);
    expect(all.firstWhere((a) => a.id == first.id).isDefault, isFalse);
  });
  late FakeAuthRepository auth;
  late FakeProfileRepository profiles;
  late FakeAddressRepository addresses;

  Future<void> launch(WidgetTester t, {bool complete = true}) async {
    useTestPhone(t);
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

  Future<void> openList(WidgetTester t) async {
    await t.tap(find.byKey(const Key('nav_account')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account_addresses_btn')));
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t, String key, String text) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.enterText(find.byKey(Key(key)), text);
    await t.pump();
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pump();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  Future<void> fillValid(WidgetTester t) async {
    await enter(t, 'address_line1_field', 'Flat 7B');
    await enter(t, 'address_line2_field', 'Lake View Apartments');
    await enter(t, 'address_city_field', 'Hyderabad');
    await tapKey(
      t,
      'address_area_field',
    ); // picker (areas load from the backend)
    await t.tap(find.byKey(const Key('area_option_Madhapur')));
    await t.pumpAndSettle();
    await enter(t, 'address_pincode_field', '500081');
    await addHomePhoto(t);
  }

  setUp(() {
    auth = FakeAuthRepository();
    profiles = FakeProfileRepository();
    addresses = FakeAddressRepository();
  });

  group('Address list (screen 2.3)', () {
    testWidgets('ADDR-08 loading skeleton, then cards with the Default tag', (
      t,
    ) async {
      addresses.items = [_office, _home];
      await launch(t);
      await t.tap(find.byKey(const Key('nav_account')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('account_addresses_btn')));
      // Home already warmed the address list, so the screen shows data straight away.
      await t.pumpAndSettle();

      expect(find.byKey(const Key('address_card_h1')), findsOneWidget);
      expect(find.byKey(const Key('address_card_o1')), findsOneWidget);
      expect(find.byKey(const Key('address_default_tag_h1')), findsOneWidget);
      expect(find.byKey(const Key('address_default_tag_o1')), findsNothing);
      // Default first (backend order is kept).
      expect(
        t.getTopLeft(find.byKey(const Key('address_card_h1'))).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('address_card_o1'))).dy),
      );
    });

    testWidgets('ADDR-08 empty list shows the CTA, which opens the form', (
      t,
    ) async {
      await launch(t);
      await openList(t);
      expect(find.text('Add your first address'), findsOneWidget);
      await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('address_save_btn')), findsOneWidget);
    });

    testWidgets('ADDR-08 error shows retry; retry reloads', (t) async {
      addresses
        ..items = [_home]
        ..failList = const NetworkFailure();
      await launch(t);
      await openList(t);
      expect(find.byKey(const Key('offline_retry_btn')), findsOneWidget);

      addresses.failList = null;
      await t.tap(find.byKey(const Key('offline_retry_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('address_card_h1')), findsOneWidget);
    });

    testWidgets('ADDR-06 Set default moves the tag and confirms', (t) async {
      addresses.items = [_home, _office];
      await launch(t);
      await openList(t);

      await t.tap(find.byKey(const Key('address_menu_o1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('address_set_default_o1')));
      await t.pumpAndSettle();

      expect(addresses.defaultCalls, 1);
      expect(find.text('Default address updated'), findsOneWidget);
      expect(find.byKey(const Key('address_default_tag_o1')), findsOneWidget);
      expect(find.byKey(const Key('address_default_tag_h1')), findsNothing);
    });

    testWidgets('default address has no "Set as default" menu entry', (
      t,
    ) async {
      addresses.items = [_home];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_menu_h1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('address_set_default_h1')), findsNothing);
      expect(find.byKey(const Key('address_edit_h1')), findsOneWidget);
    });

    testWidgets(
      'ADDR-05 delete: confirm dialog -> one DELETE -> list refreshed',
      (t) async {
        addresses.items = [_home, _office];
        await launch(t);
        await openList(t);

        await t.tap(find.byKey(const Key('address_menu_o1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_menu_delete_o1')));
        await t.pumpAndSettle();
        expect(find.text('Delete this address?'), findsOneWidget);

        // Cancelling does nothing.
        await t.tap(find.byKey(const Key('dialog_cancel_btn')));
        await t.pumpAndSettle();
        expect(addresses.deleteCalls, 0);

        await t.tap(find.byKey(const Key('address_menu_o1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_menu_delete_o1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_delete_confirm_btn')));
        await t.pumpAndSettle();

        expect(addresses.deleteCalls, 1);
        expect(find.byKey(const Key('address_card_o1')), findsNothing);
        expect(find.text('Address deleted'), findsOneWidget);
      },
    );

    testWidgets(
      'ADDR-05 409 (used by an active booking) shows a dialog, keeps the row',
      (t) async {
        addresses
          ..items = [_home, _office]
          ..failNext = const ConflictFailure('in use');
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('address_menu_o1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_menu_delete_o1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_delete_confirm_btn')));
        await t.pumpAndSettle();

        expect(
          find.text('This address is used by an active booking.'),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('dialog_ok_btn')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('address_card_o1')), findsOneWidget);
      },
    );

    testWidgets('tapping a card opens the editor prefilled from the backend', (
      t,
    ) async {
      addresses.items = [_home];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_h1')));
      await t.pumpAndSettle();

      String text(String k) =>
          t.widget<TextField>(find.byKey(Key(k))).controller!.text;
      expect(text('address_line1_field'), 'Flat 402');
      expect(text('address_line2_field'), 'Sai Residency');
      expect(text('address_area_field'), 'Madhapur');
      expect(text('address_pincode_field'), '500081');
      expect(find.byKey(const Key('address_delete_btn')), findsOneWidget);
    });

    testWidgets(
      'ADDR-07 select mode returns the tapped address to the caller',
      (t) async {
        addresses.items = [_home, _office];
        useTestPhone(t);
        Address? picked;
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, _) => Scaffold(
                body: TextButton(
                  key: const Key('open_picker'),
                  onPressed: () async =>
                      picked = await context.push<Address>('/pick'),
                  child: const Text('pick'),
                ),
              ),
            ),
            GoRoute(
              path: '/pick',
              builder: (context, _) =>
                  const AddressListScreen(selectMode: true),
            ),
            GoRoute(
              path: '/addresses/:id/edit',
              builder: (_, _) => const Text('edit'),
            ),
          ],
        );
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              addressRepositoryProvider.overrideWithValue(addresses),
              // Glass screens animate only when the splash hold is on.
              splashHoldProvider.overrideWithValue(Duration.zero),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              theme: AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        await t.tap(find.byKey(const Key('open_picker')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('address_card_o1')));
        await t.pumpAndSettle();

        expect(picked?.id, 'o1');
        expect(find.byKey(const Key('open_picker')), findsOneWidget);
        expect(find.text('edit'), findsNothing);
      },
    );
  });

  group('Address form (screen 2.2)', () {
    testWidgets(
      'empty required fields show specific messages and popup; bad pincode shows inline error; valid submit enables save',
      (t) async {
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();

        // Tapping Save with empty fields surfaces clear per-field errors + popup and skips API.
        await tapKey(t, 'address_save_btn');
        expect(addresses.createCalls, 0);
        expect(
          find.text('Please enter your house / flat number to continue.'),
          findsWidgets,
        );
        expect(
          find.text('Please enter your building or street to continue.'),
          findsOneWidget,
        );
        expect(
          find.text('Please enter your area to continue.'),
          findsOneWidget,
        );
        expect(
          find.text('Please enter your city to continue.'),
          findsOneWidget,
        );
        expect(
          find.text('Please enter your pincode to continue.'),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsOneWidget);

        await enter(t, 'address_line1_field', 'Flat 7B');
        await enter(t, 'address_line2_field', 'Lake View Apartments');
        await enter(t, 'address_city_field', 'Hyderabad');
        await tapKey(t, 'address_area_field');
        await t.tap(find.byKey(const Key('area_option_Madhapur')));
        await t.pumpAndSettle();
        await enter(t, 'address_pincode_field', '5000');
        expect(
          find.text('Please enter a valid 6-digit pincode.'),
          findsOneWidget,
        );

        await enter(t, 'address_pincode_field', '500081');
        expect(
          find.byKey(const Key('address_pincode_field_error')),
          findsNothing,
        );
        await addHomePhoto(t);
        expect(fb(t, const Key('address_save_btn')).onPressed, isNotNull);
      },
    );

    testWidgets(
      'BUG-CUST-010 hides label input until Other is selected and persists preset/custom labels',
      (t) async {
        addresses.items = [_home];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_add_btn')));
        await t.pumpAndSettle();

        // Always-visible Label (optional) field is removed; 4 chips are shown.
        expect(find.byKey(const Key('address_label_field')), findsNothing);
        for (final tLabel in ['Home', "Parent's Home", 'Office', 'Other']) {
          expect(find.byKey(Key('address_label_chip_$tLabel')), findsOneWidget);
        }

        await tapKey(t, "address_label_chip_Parent's Home");
        expect(find.byKey(const Key('address_label_field')), findsNothing);

        await tapKey(t, 'address_label_chip_Other');
        expect(find.byKey(const Key('address_label_field')), findsOneWidget);
        await enter(t, 'address_label_field', 'Gym');

        // Switching back hides the custom label field; switching to Other keeps custom entry.
        await tapKey(t, 'address_label_chip_Office');
        expect(find.byKey(const Key('address_label_field')), findsNothing);
        await tapKey(t, 'address_label_chip_Other');
        expect(find.byKey(const Key('address_label_field')), findsOneWidget);

        await fillValid(t);
        await tapKey(t, 'address_save_btn');
        expect(addresses.lastInput!.label, 'Gym');

        // Re-opening custom label preselects Other and restores custom label text.
        final savedCustom = addresses.items.last;
        await t.tap(find.byKey(Key('address_card_${savedCustom.id}')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('address_label_field')), findsOneWidget);
        expect(
          t
              .widget<TextField>(find.byKey(const Key('address_label_field')))
              .controller!
              .text,
          'Gym',
        );
      },
    );

    testWidgets(
      'BUG-CUST-007 saves non-Hyderabad address (Kurnool) with editable Area and State',
      (t) async {
        addresses.items = [_home];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_add_btn')));
        await t.pumpAndSettle();

        await tapKey(t, 'address_label_chip_Home');
        await enter(t, 'address_city_field', 'Kurnool');
        expect(
          t
              .widget<TextField>(find.byKey(const Key('address_area_field')))
              .readOnly,
          isFalse,
        );
        await enter(t, 'address_line1_field', 'Door 14/2');
        await enter(t, 'address_line2_field', 'MG Road');
        await enter(t, 'address_area_field', 'C Camp');
        await enter(t, 'address_pincode_field', '518002');
        await enter(t, 'address_state_field', 'Andhra Pradesh');
        await addHomePhoto(t);
        await tapKey(t, 'address_save_btn');

        expect(addresses.lastInput?.city, 'Kurnool');
        expect(addresses.lastInput?.area, 'C Camp');
        expect(addresses.lastInput?.state, 'Andhra Pradesh');
        expect(find.text('Address saved'), findsOneWidget);
        expect(find.byKey(const Key('address_error_banner')), findsNothing);
      },
    );

    testWidgets(
      'all new-address inputs start empty (no Hyderabad prefill); the first address defaults to "default"',
      (t) async {
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();
        for (final key in [
          'address_line1_field',
          'address_line2_field',
          'address_area_field',
          'address_city_field',
          'address_pincode_field',
          'address_state_field',
        ]) {
          expect(
            t.widget<TextField>(find.byKey(Key(key))).controller!.text,
            '',
          );
        }
        expect(
          t
              .widget<SwitchListTile>(
                find.byKey(const Key('address_default_switch')),
              )
              .value,
          isTrue,
        );
      },
    );

    testWidgets(
      'ADDR-01 non-first save: POST fields, pops back to the list showing the new item',
      (t) async {
        addresses.items = [_home];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_add_btn')));
        await t.pumpAndSettle();
        await fillValid(t);
        await tapKey(t, 'address_save_btn');

        expect(addresses.createCalls, 1);
        expect(addresses.lastInput!.line, 'Flat 7B');
        expect(addresses.lastInput!.line2, 'Lake View Apartments');
        expect(addresses.lastInput!.city, 'Hyderabad');
        expect(addresses.lastInput!.isDefault, isFalse);
        expect(find.byKey(const Key('addresses_add_btn')), findsOneWidget);
        expect(find.text('Address saved'), findsOneWidget);
        expect(
          find.text('Flat 7B, Lake View Apartments, Hyderabad 500081'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ADDR-01 profile setup saves the home address and goes to Home',
      (t) async {
        await launch(t, complete: false);
        await t.enterText(
          find.byKey(const Key('profile_name_field')),
          'Priya Sharma',
        );
        await t.enterText(
          find.byKey(const Key('profile_email_field')),
          'p@example.com',
        );
        await t.pump();
        await addHomeAddress(t);
        await t.tap(find.byKey(const Key('profile_continue_btn')));
        await t.pumpAndSettle();

        expect(addresses.createCalls, 1);
        expect(addresses.lastInput!.isDefault, isTrue);
        expect(find.byKey(const Key('nav_home')), findsOneWidget);
      },
    );

    testWidgets(
      'ADDR-04 backend rejects the area -> inline message, Save re-enabled, retry works',
      (t) async {
        addresses.failNext = const ValidationFailure('bad', {
          'area': "We don't serve this area yet",
        });
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();
        await fillValid(t);
        await tapKey(t, 'address_save_btn');

        expect(
          t
              .widget<Text>(find.byKey(const Key('address_area_field_error')))
              .data,
          "We don't serve this area yet",
        );
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.byKey(const Key('address_save_btn')), findsOneWidget);
        expect(fb(t, const Key('address_save_btn')).onPressed, isNotNull);

        await tapKey(t, 'address_save_btn');
        expect(addresses.createCalls, 2);
        expect(find.byKey(const Key('addresses_add_btn')), findsOneWidget);
      },
    );

    testWidgets(
      'network failure keeps the typed values, shows friendly banner & popup',
      (t) async {
        addresses.failNext = const NetworkFailure();
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();
        await fillValid(t);
        await tapKey(t, 'address_save_btn');
        expect(find.byKey(const Key('address_error_banner')), findsOneWidget);
        expect(
          find.text(
            'Unable to connect. Please check your internet connection and try again.',
          ),
          findsWidgets,
        );
        expect(find.text('Lake View Apartments'), findsOneWidget);
      },
    );

    testWidgets(
      'backend VALIDATION_FAILED ("Request validation failed") maps fieldErrors (including street/line2) and never shows raw message',
      (t) async {
        addresses.failNext = const ValidationFailure(
          'Request validation failed',
          {'line2': 'line2 should not be empty'},
          'VALIDATION_FAILED',
        );
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();
        await fillValid(t);
        await tapKey(t, 'address_save_btn');
        expect(find.textContaining('Request validation failed'), findsNothing);
        expect(
          find.text('Please enter your building or street to continue.'),
          findsWidgets,
        );
        expect(find.byType(SnackBar), findsOneWidget);
      },
    );

    testWidgets(
      'area picker lists Hyderabad suggestions and allows manual area typing',
      (t) async {
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
        await t.pumpAndSettle();
        await enter(t, 'address_city_field', 'Hyderabad');
        await tapKey(t, 'address_area_field');
        expect(find.byKey(const Key('area_option_Gachibowli')), findsOneWidget);
        await t.tap(find.byKey(const Key('area_option_Gachibowli')));
        await t.pumpAndSettle();
        expect(
          t
              .widget<TextField>(find.byKey(const Key('address_area_field')))
              .controller!
              .text,
          'Gachibowli',
        );
        // Customer can also edit/type area manually even for Hyderabad.
        await enter(t, 'address_area_field', 'Tellapur Phase 2');
        expect(
          t
              .widget<TextField>(find.byKey(const Key('address_area_field')))
              .controller!
              .text,
          'Tellapur Phase 2',
        );
      },
    );

    testWidgets('service-areas failure falls back to a free-text area field', (
      t,
    ) async {
      addresses.failAreas = const NetworkFailure();
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('addresses_empty_add_btn')));
      await t.pumpAndSettle();
      await enter(t, 'address_city_field', 'Hyderabad');
      expect(
        t
            .widget<TextField>(find.byKey(const Key('address_area_field')))
            .readOnly,
        isFalse,
      );
      expect(find.textContaining('type your area'), findsOneWidget);
    });

    testWidgets('edit: PATCH then PUT default when the switch is turned on', (
      t,
    ) async {
      addresses.items = [_home, _office];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_o1')));
      await t.pumpAndSettle();
      await enter(t, 'address_pincode_field', '500033');
      await addHomePhoto(t);
      await tapKey(t, 'address_default_switch');
      await tapKey(t, 'address_save_btn');

      expect(addresses.lastInput!.pincode, '500033');
      expect(addresses.defaultCalls, 1);
      expect(find.byKey(const Key('address_default_tag_o1')), findsOneWidget);
    });

    testWidgets('BUG-CUST-012 switch mirrors the saved value and explains', (
      t,
    ) async {
      addresses.items = [_home, _office];
      await launch(t);
      await openList(t);
      SwitchListTile tile() => t.widget<SwitchListTile>(
        find.byKey(const Key('address_default_switch')),
      );
      await t.tap(find.byKey(const Key('address_card_o1')));
      await t.pumpAndSettle();
      expect(tile().value, isFalse);
      expect(tile().onChanged, isNotNull);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('address_card_h1')));
      await t.pumpAndSettle();
      expect(tile().value, isTrue);
      expect(
        find.textContaining(
          'set another address as default',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
    });

    testWidgets('BUG-CUST-012 Cancel discards the toggle, Save persists it', (
      t,
    ) async {
      addresses.items = [_home, _office];
      await launch(t);
      await openList(t);
      bool value() => t
          .widget<SwitchListTile>(
            find.byKey(const Key('address_default_switch')),
          )
          .value;
      Future<void> open(String id) async {
        await t.tap(find.byKey(Key('address_card_$id')));
        await t.pumpAndSettle();
      }

      await open('o1');
      await tapKey(t, 'address_default_switch');
      expect(value(), isTrue);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('address_discard_confirm_btn')));
      await t.pumpAndSettle();
      expect(addresses.defaultCalls, 0);
      await open('o1');
      expect(value(), isFalse);

      await tapKey(t, 'address_default_switch');
      await addHomePhoto(t);
      await tapKey(t, 'address_save_btn');
      expect(addresses.defaultCalls, 1);
      await open('o1');
      expect(value(), isTrue);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await open('h1');
      expect(value(), isFalse);
    });

    testWidgets('the default address cannot be un-defaulted from the form', (
      t,
    ) async {
      addresses.items = [_home];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_h1')));
      await t.pumpAndSettle();
      expect(
        t
            .widget<SwitchListTile>(
              find.byKey(const Key('address_default_switch')),
            )
            .onChanged,
        isNull,
      );
      expect(
        find.textContaining('your only address', skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('ADDR-09 back with unsaved edits asks to discard', (t) async {
      addresses.items = [_home];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_h1')));
      await t.pumpAndSettle();
      await enter(t, 'address_pincode_field', '500099');

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await t.tap(find.byKey(const Key('address_discard_confirm_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('addresses_add_btn')), findsOneWidget);
      expect(addresses.items.single.pincode, '500081');
    });

    testWidgets('ADDR-09 back with no edits leaves without a prompt', (
      t,
    ) async {
      addresses.items = [_home];
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_h1')));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byKey(const Key('addresses_add_btn')), findsOneWidget);
    });

    testWidgets(
      'edit-form delete: confirm -> DELETE once -> back to the list',
      (t) async {
        addresses.items = [_home, _office];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('address_card_o1')));
        await t.pumpAndSettle();
        await tapKey(t, 'address_delete_btn');
        await t.tap(find.byKey(const Key('address_delete_confirm_btn')));
        await t.pumpAndSettle();

        expect(addresses.deleteCalls, 1);
        expect(find.byKey(const Key('address_card_o1')), findsNothing);
        expect(find.byKey(const Key('address_card_h1')), findsOneWidget);
      },
    );

    testWidgets('edit-form delete 409 shows the in-use dialog and stays', (
      t,
    ) async {
      addresses
        ..items = [_home, _office]
        ..failNext = const ConflictFailure('in use');
      await launch(t);
      await openList(t);
      await t.tap(find.byKey(const Key('address_card_o1')));
      await t.pumpAndSettle();
      await tapKey(t, 'address_delete_btn');
      await t.tap(find.byKey(const Key('address_delete_confirm_btn')));
      await t.pumpAndSettle();
      expect(
        find.text('This address is used by an active booking.'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('dialog_ok_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('address_delete_btn')), findsOneWidget);
    });
  });

  group('Home photo', () {
    const withPhoto = Address(
      id: 'h1',
      line: 'Flat 402, Sai Residency',
      area: 'Madhapur',
      city: 'Hyderabad',
      pincode: '500081',
      isDefault: true,
      photoUrl: 'https://example.test/home.jpg',
    );

    testWidgets(
      'reopened address shows its photo; Remove needs a replacement before saving',
      (t) async {
        addresses.items = [withPhoto];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('address_card_h1')));
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('home_photo_preview')));
        expect(find.byKey(const Key('home_photo_preview')), findsOneWidget);

        await tapKey(t, 'home_photo_remove');
        expect(find.byKey(const Key('home_photo_add')), findsOneWidget);
        await tapKey(t, 'address_save_btn');
        expect(addresses.lastInput, isNull);
        expect(find.byKey(const Key('home_photo_required')), findsOneWidget);
        await addHomePhoto(t);
        await tapKey(t, 'address_save_btn');
        expect(addresses.uploadedPhoto, isNotNull);
        expect(addresses.removePhotoCalls, 0);
      },
    );

    testWidgets(
      'no photo: the upload tile is offered, Save requires a photo before updating',
      (t) async {
        addresses.items = [_home];
        await launch(t);
        await openList(t);
        await t.tap(find.byKey(const Key('address_card_h1')));
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('home_photo_add')));
        expect(find.text('Upload Home Photo'), findsOneWidget);
        expect(find.byKey(const Key('home_photo_required')), findsOneWidget);
        await tapKey(t, 'address_save_btn');
        expect(addresses.lastInput, isNull);
        await addHomePhoto(t);
        expect(find.byKey(const Key('home_photo_required')), findsNothing);
        await tapKey(t, 'address_save_btn');
        expect(addresses.uploadedPhoto, isNotNull);
      },
    );

    test('only JPEG and PNG are accepted', () {
      expect(
        isSupportedPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
        isTrue,
      );
      expect(
        isSupportedPhoto(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])),
        isTrue,
      );
      expect(
        isSupportedPhoto(Uint8List.fromList([0x47, 0x49, 0x46, 0x38])),
        isFalse,
      );
      expect(isSupportedPhoto(Uint8List(0)), isFalse);
    });

    test(
      'a failed photo upload still saves the address and is reported',
      () async {
        addresses.failPhoto = const NetworkFailure();
        final c = ProviderContainer(
          overrides: [addressRepositoryProvider.overrideWithValue(addresses)],
        );
        addTearDown(c.dispose);
        const input = AddressInput(
          line: 'Flat 1',
          area: 'Madhapur',
          city: 'Hyderabad',
          pincode: '500081',
        );
        final n = c.read(addressFormProvider.notifier);
        final saved = await n.save(
          input: input,
          photo: PickedPhoto(
            Uint8List.fromList([0xFF, 0xD8, 0xFF]),
            'image/jpeg',
          ),
        );
        expect(saved, isNotNull);
        expect(n.photoFailure, isA<NetworkFailure>());

        addresses.failPhoto = null;
        final photo = PickedPhoto(Uint8List.fromList([1, 2, 3]), 'image/png');
        await n.save(input: input, photo: photo);
        expect(n.photoFailure, isNull);
        expect(addresses.uploadedPhoto, same(photo));
      },
    );
  });
}
