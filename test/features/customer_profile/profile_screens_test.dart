// WIDGET tests: real app + router + profile screens, with in-memory fake repositories (no network).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart'
    show isNotServiceable;
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/widgets/profile_photo_avatar.dart';

import '../../helpers/fakes.dart';

final Uint8List _validProfilePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _SetupPhotos implements CustomerPhotoRepository {
  int uploads = 0;
  int removals = 0;
  PickedPhoto? uploaded;
  ProfilePhoto? stored;

  @override
  bool get canRemove => true;

  @override
  Future<ProfilePhoto?> current() async => stored;
  @override
  Future<void> upload(PickedPhoto photo) async {
    uploads++;
    uploaded = photo;
    stored = ProfilePhoto(bytes: photo.bytes);
  }

  @override
  Future<void> remove() async {
    removals++;
    stored = null;
  }
}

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

  Future<void> launch(
    WidgetTester t, {
    required bool complete,
    CustomerPhotoRepository? customerPhoto,
  }) async {
    useTestPhone(t);
    // Tall enough that the photo above the form does not push Save out of the built range.
    t.view.physicalSize = const Size(1170, 3400);
    auth.onProfile = () async => complete;
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore((access: 'a', refresh: 'r')),
        repo: auth,
        customerPhoto: customerPhoto,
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
    testWidgets('PROF-02 Continue stays disabled until the name is valid', (
      t,
    ) async {
      await launch(t, complete: false);
      expect(find.byKey(_continue), findsOneWidget);
      expect(fb(t, _continue).onPressed, isNull);

      await t.enterText(find.byKey(_name), 'P');
      await t.pump();
      expect(fb(t, _continue).onPressed, isNull);

      await t.enterText(find.byKey(_name), 'Priya Sharma');
      await t.pump();
      expect(fb(t, _continue).onPressed, isNotNull);
    });

    testWidgets(
      'tapping the photo offers Gallery (and Camera when available)',
      (t) async {
        await launch(t, complete: false);
        expect(
          find.byKey(const Key('profile_photo_size_hint')),
          findsOneWidget,
        );
        expect(find.text('Maximum image size: 5 MB'), findsOneWidget);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_gallery_option')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'BUG-CUST-008/009 onboarding photo enforces 5 MB, opens cropper with zoom/cancel, and saves cropped image',
      (t) async {
        useTestPhone(t);
        t.view.physicalSize = const Size(1170, 3400);
        final photoRepo = _SetupPhotos();
        auth.onProfile = () async => false;
        await t.pumpWidget(
          testRootApp(
            store: InMemorySessionStore((access: 'a', refresh: 'r')),
            repo: auth,
            customerPhoto: photoRepo,
            overrides: [
              customerProfileRepositoryProvider.overrideWithValue(profiles),
              addressRepositoryProvider.overrideWithValue(addresses),
            ],
          ),
        );
        await t.pumpAndSettle();

        // 1. Oversized photo > 5 MB is rejected before cropper opens.
        final tooLarge = Uint8List(maxProfilePhotoBytes + 1)
          ..setAll(0, [0x89, 0x50, 0x4E, 0x47]);
        debugPickProfilePhoto = (_) async => XFile.fromData(tooLarge);
        addTearDown(() => debugPickProfilePhoto = null);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_gallery_option')));
        await t.pumpAndSettle();
        expect(find.text('Image size must not exceed 5 MB.'), findsOneWidget);
        expect(find.byKey(const Key('profile_photo_crop_sheet')), findsNothing);
        // Dismiss the size error snackbar cleanly before tapping Continue below.
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();

        // 2. Valid photo opens cropper -> zoom -> confirm -> Continue uploads cropped PNG.
        debugPickProfilePhoto = (_) async => XFile.fromData(_validProfilePng);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_gallery_option')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_crop_sheet')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('profile_photo_zoom_in_btn')));
        await t.pump();
        await t.tap(find.byKey(const Key('profile_photo_crop_confirm_btn')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isNotEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();

        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();

        expect(photoRepo.uploads, 1);
        expect(photoRepo.uploaded?.contentType, 'image/png');
        expect(
          photoRepo.uploaded!.bytes.length,
          lessThanOrEqualTo(maxProfilePhotoBytes),
        );
      },
    );

    testWidgets(
      'English is the only preferred language option and is selected by default',
      (t) async {
        await launch(t, complete: false);
        expect(
          find.byKey(const Key('profile_language_chip_en')),
          findsOneWidget,
        );
        expect(find.text('English'), findsOneWidget);
        for (final code in ['hi', 'te', 'ta', 'kn', 'mr']) {
          expect(find.byKey(Key('profile_language_chip_$code')), findsNothing);
        }
        for (final label in ['हिन्दी', 'తెలుగు', 'தமிழ்', 'ಕನ್ನಡ', 'मराठी']) {
          expect(find.text(label), findsNothing);
        }
        expect(
          find.text('You can change this anytime in Settings.'),
          findsNothing,
        );
        final chipSemantics = t.getSemantics(
          find.byKey(const Key('profile_language_chip_en')),
        );
        expect(chipSemantics.flagsCollection.isSelected, isNot(Tristate.none));
        expect(chipSemantics.flagsCollection.isSelected, Tristate.isTrue);
        expect(
          find.descendant(
            of: find.byKey(const Key('profile_language_chip_en')),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'profile completion starts at 0% and progresses accurately with photo (0% -> 25% -> 50% -> 75% -> 100%)',
      (t) async {
        await launch(t, complete: false);
        expect(find.text('Profile 0% complete'), findsOneWidget);

        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.pump();
        expect(find.text('Profile 25% complete'), findsOneWidget);

        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        expect(find.text('Profile 50% complete'), findsOneWidget);

        await addHomeAddress(t);
        expect(find.text('Profile 75% complete'), findsOneWidget);

        // Attaching a profile photo takes completion from 75% to 100%.
        debugPickProfilePhoto = (_) async => XFile.fromData(_validProfilePng);
        addTearDown(() => debugPickProfilePhoto = null);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_gallery_option')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_crop_confirm_btn')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isNotEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();
        expect(find.text('Profile 100% complete'), findsOneWidget);

        // Removing the local setup photo drops completion back to 75%.
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_option')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_confirm_btn')));
        await t.pumpAndSettle();
        expect(find.text('Profile 75% complete'), findsOneWidget);
      },
    );

    testWidgets(
      'missing / malformed email blocks the request (backend needs it)',
      (t) async {
        await launch(t, complete: false);
        await t.enterText(find.byKey(_name), 'Priya Sharma');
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
      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();

      expect(
        t.widget<Text>(find.byKey(const Key('profile_email_field_error'))).data,
        'email must be an email',
      );
      expect(find.byType(SnackBar), findsOneWidget);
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
      await t.tap(find.byKey(_continue));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('nav_home')), findsOneWidget);
    });

    testWidgets(
      'generic backend Request validation failed on home address create is mapped to clear customer copy',
      (t) async {
        addresses.failNext = const ValidationFailure(
          'Request validation failed',
          {'pincode': 'pincode must match ^[0-9]{6}\$'},
          'VALIDATION_FAILED',
        );
        await launch(t, complete: false);
        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();
        await addHomeAddress(t);
        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();

        expect(find.textContaining('Request validation failed'), findsNothing);
        expect(
          find.text('Please enter a valid 6-digit pincode.'),
          findsWidgets,
        );
        expect(find.byType(SnackBar), findsOneWidget);
      },
    );

    testWidgets(
      'non-Hyderabad address succeeds through profile creation and shows exploration banner on Home',
      (t) async {
        await launch(t, complete: false);
        await t.enterText(find.byKey(_name), 'Priya Sharma');
        await t.enterText(find.byKey(_email), 'priya@example.com');
        await t.pump();

        await t.ensureVisible(find.byKey(const Key('profile_address_card')));
        await t.tap(find.byKey(const Key('profile_address_card')));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('address_line1_field')),
          'Flat 4B',
        );
        await t.enterText(
          find.byKey(const Key('address_line2_field')),
          'Indiranagar 100ft Rd',
        );
        await t.enterText(
          find.byKey(const Key('address_area_field')),
          'Indiranagar',
        );
        await t.enterText(
          find.byKey(const Key('address_city_field')),
          'Bengaluru',
        );
        await t.enterText(
          find.byKey(const Key('address_pincode_field')),
          '560038',
        );
        await addHomePhoto(t);
        await t.ensureVisible(find.byKey(const Key('address_save_btn')));
        await t.tap(find.byKey(const Key('address_save_btn')));
        await t.pumpAndSettle();

        await t.tap(find.byKey(_continue));
        await t.pumpAndSettle();

        expect(profiles.createCalls, 1);
        expect(addresses.createCalls, 1);
        expect(addresses.lastInput!.city, 'Bengaluru');
        expect(addresses.lastInput!.area, 'Indiranagar');
        expect(find.byKey(const Key('nav_home')), findsOneWidget);
        expect(
          find.byKey(const Key('home_service_availability_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'You can explore all our services here. Bookings are currently available only in Hyderabad. We plan to expand to more cities.',
          ),
          findsOneWidget,
        );
      },
    );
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

    testWidgets(
      'profile completion pill reflects persisted photo (75% without -> 100% on upload -> 75% on delete & reopen)',
      (t) async {
        final photoRepo = _SetupPhotos();
        profiles.stored = existing;
        addresses.items.add(
          const Address(
            id: 'a1',
            line: 'Flat 1',
            area: 'Madhapur',
            city: 'Hyderabad',
            pincode: '500081',
            isDefault: true,
          ),
        );
        await launch(t, complete: true, customerPhoto: photoRepo);
        await openProfile(t);

        expect(
          find.byKey(const Key('profile_completion_pill')),
          findsOneWidget,
        );
        expect(find.text('Profile 75% complete'), findsOneWidget);

        // Upload photo -> immediately updates to 100%.
        debugPickProfilePhoto = (_) async => XFile.fromData(_validProfilePng);
        addTearDown(() => debugPickProfilePhoto = null);
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_gallery_option')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_crop_confirm_btn')));
        await t.pump();
        for (
          var i = 0;
          i < 40 &&
              find
                  .byKey(const Key('profile_photo_crop_sheet'))
                  .evaluate()
                  .isNotEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();
        expect(find.text('Profile 100% complete'), findsOneWidget);

        // Delete photo -> immediately recalculates back to 75%.
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_option')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_confirm_btn')));
        await t.pumpAndSettle();
        expect(photoRepo.removals, 1);
        expect(find.text('Profile 75% complete'), findsOneWidget);

        // Close and reopen Profile screen -> still 75% from persisted data.
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('account_profile_btn')));
        await t.pumpAndSettle();
        expect(find.text('Profile 75% complete'), findsOneWidget);
      },
    );
  });
}
