// WIDGET tests: both photo uploads (profile photo, address home photo) share `checkPhoto`.
// Limits (JPEG/PNG, 5 MB) are provisional client rules until the backend confirms them.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/home_photo_field.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_photo_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/widgets/profile_photo_avatar.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/widgets/profile_photo_crop_sheet.dart';

import '../../helpers/fakes.dart';

// Real 1x1 PNG so image decoding and the real cropper run cleanly in tests.
final Uint8List _validPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
Uint8List _png([int len = 64]) =>
    Uint8List(len)..setAll(0, [0x89, 0x50, 0x4E, 0x47]);
final _gif = Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 1, 2]);
const _timeout =
    "We're taking a little longer than expected. Please try again.";
const _badFormat = 'Use a JPG or PNG photo.';
const _profileTooBig = 'Image size must not exceed 5 MB.';
const _homeTooBig = 'That photo is over 5 MB. Choose a smaller one.';

class _Photos implements CustomerPhotoRepository {
  int uploads = 0;
  int removals = 0;
  PickedPhoto? lastUploaded;
  Object? fail;
  Object? failRemove;
  Completer<void>? gate;
  ProfilePhoto? initial;

  @override
  bool canRemove = true;

  @override
  Future<ProfilePhoto?> current() async => initial;

  @override
  Future<void> upload(PickedPhoto photo) async {
    uploads++;
    lastUploaded = photo;
    await gate?.future;
    final f = fail;
    if (f != null) throw f;
    initial = ProfilePhoto(bytes: photo.bytes);
  }

  @override
  Future<void> remove() async {
    removals++;
    await gate?.future;
    final f = failRemove;
    if (f != null) throw f;
    initial = null;
  }
}

void main() {
  late _Photos repo;
  setUp(() => repo = _Photos());

  Future<void> pumpProfile(WidgetTester t) async {
    await t.pumpWidget(
      testApp(
        const Center(child: ProfilePhotoAvatar(initials: 'AB')),
        overrides: [customerPhotoRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openCropper(
    WidgetTester t,
    Uint8List? bytes, {
    bool expectSheet = true,
  }) async {
    debugPickProfilePhoto = (_) async =>
        bytes == null ? null : XFile.fromData(bytes);
    addTearDown(() => debugPickProfilePhoto = null);
    await t.tap(find.byKey(const Key('profile_photo_btn')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('profile_photo_gallery_option')));
    await t.pump();
    // Native image decoding completes on the engine thread outside FakeAsync.
    for (
      var i = 0;
      i < (expectSheet ? 40 : 4) &&
          find.byKey(const Key('profile_photo_crop_sheet')).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();
  }

  Future<void> pickProfile(WidgetTester t, Uint8List? bytes) async {
    final expectSheet = bytes != null && checkPhoto(bytes) == PhotoCheck.ok;
    await openCropper(t, bytes, expectSheet: expectSheet);
    if (find
        .byKey(const Key('profile_photo_crop_sheet'))
        .evaluate()
        .isNotEmpty) {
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
    }
  }

  group('profile photo', () {
    testWidgets('a GIF is refused with a message and nothing is uploaded', (
      t,
    ) async {
      await pumpProfile(t);
      await pickProfile(t, _gif);
      expect(find.text(_badFormat), findsOneWidget);
      expect(repo.uploads, 0);
    });

    testWidgets('over 5 MB is refused with the size message', (t) async {
      await pumpProfile(t);
      await pickProfile(t, _png(maxHomePhotoBytes + 1));
      expect(find.text(_profileTooBig), findsOneWidget);
      expect(repo.uploads, 0);
    });

    testWidgets('backing out of the picker uploads nothing, says nothing', (
      t,
    ) async {
      await pumpProfile(t);
      await pickProfile(t, null);
      expect(repo.uploads, 0);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
      'empty or corrupted PNG bytes are refused and nothing uploads',
      (t) async {
        await pumpProfile(t);
        await pickProfile(t, Uint8List(0));
        expect(find.text(_badFormat), findsOneWidget);
        await pickProfile(
          t,
          _png(),
        ); // PNG signature followed by zeroes (corrupt)
        expect(find.text(_badFormat), findsOneWidget);
        expect(repo.uploads, 0);
      },
    );

    testWidgets('while uploading: spinner, tile disabled, no second upload', (
      t,
    ) async {
      repo.gate = Completer();
      await pumpProfile(t);
      await pickProfile(t, _validPng);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        t.widget<InkResponse>(find.byKey(const Key('profile_photo_btn'))).onTap,
        isNull,
      );
      await t.tap(
        find.byKey(const Key('profile_photo_btn')),
        warnIfMissed: false,
      );
      await t.pump();
      expect(repo.uploads, 1);
      expect(repo.lastUploaded?.contentType, 'image/png');
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(find.text('Photo updated'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
      'cropper opens with zoom and cancel; cancelling preserves existing photo',
      (t) async {
        repo.initial = ProfilePhoto(bytes: _validPng);
        await pumpProfile(t);
        await openCropper(t, _validPng);
        expect(
          find.byKey(const Key('profile_photo_crop_sheet')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_photo_zoom_slider')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('profile_photo_zoom_in_btn')));
        await t.pump();
        expect(
          t
              .widget<Slider>(
                find.byKey(const Key('profile_photo_zoom_slider')),
              )
              .value,
          1.5,
        );
        await t.tap(find.byKey(const Key('profile_photo_crop_cancel_btn')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('profile_photo_crop_sheet')), findsNothing);
        expect(repo.uploads, 0);
      },
    );

    test(
      'computeSquareCropRect preserves aspect ratio and applies zoom & pan',
      () {
        final base = computeSquareCropRect(
          imageSize: const ui.Size(400, 200),
          viewportSize: 200,
          zoom: 1.0,
          pan: Offset.zero,
        );
        expect(base, const Rect.fromLTWH(100, 0, 200, 200));

        final zoomed = computeSquareCropRect(
          imageSize: const ui.Size(400, 200),
          viewportSize: 200,
          zoom: 2.0,
          pan: const Offset(-50, 0),
        );
        expect(zoomed.width, 100);
        expect(zoomed.height, 100);
        expect(zoomed.left, 175);
        expect(zoomed.top, 50);
      },
    );

    for (final c in <(String, AppFailure, String)>[
      ('timeout', const NetworkFailure(null, true), _timeout),
      (
        'offline',
        const NetworkFailure(),
        "Couldn't reach SevaNest. Check your connection and try again.",
      ),
      (
        'server',
        const ServerFailure('Prisma stack trace'),
        'Our servers are having trouble. Please try again shortly.',
      ),
    ]) {
      testWidgets(
        'a ${c.$1} failure shows a friendly message, then the retry works',
        (t) async {
          repo.fail = c.$2;
          await pumpProfile(t);
          await pickProfile(t, _validPng);
          await t.pumpAndSettle();
          expect(find.text(c.$3), findsOneWidget);
          expect(find.textContaining('Prisma'), findsNothing);
          expect(
            t
                .widget<InkResponse>(find.byKey(const Key('profile_photo_btn')))
                .onTap,
            isNotNull,
          );
          repo.fail = null;
          await t.pumpAndSettle(const Duration(seconds: 5));
          await pickProfile(t, _validPng);
          await t.pumpAndSettle();
          expect(repo.uploads, 2);
          expect(find.text('Photo updated'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'photo options show Take photo and Choose from gallery when no photo exists, and camera upload works',
      (t) async {
        ImageSource? seenSource;
        debugPickProfilePhoto = (src) async {
          seenSource = src;
          return XFile.fromData(_validPng);
        };
        addTearDown(() => debugPickProfilePhoto = null);
        await pumpProfile(t);

        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_camera_option')),
          findsOneWidget,
        );
        expect(find.text('Take photo'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_photo_gallery_option')),
          findsOneWidget,
        );
        expect(find.text('Choose from gallery'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_photo_delete_option')),
          findsNothing,
        );

        await t.tap(find.byKey(const Key('profile_photo_camera_option')));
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
        expect(seenSource, ImageSource.camera);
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
        expect(repo.uploads, 1);
      },
    );

    testWidgets('a server without the delete route keeps the photo', (t) async {
      repo
        ..initial = ProfilePhoto(bytes: _validPng)
        ..failRemove = const NotFoundFailure();
      await pumpProfile(t);
      await t.tap(find.byKey(const Key('profile_photo_btn')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('profile_photo_delete_option')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('profile_photo_delete_confirm_btn')));
      await t.pumpAndSettle();
      expect(repo.removals, 1);
      expect(
        find.text(
          "Photo deletion isn't available right now. Your photo is unchanged.",
        ),
        findsOneWidget,
      );
      expect(find.text('AB'), findsOneWidget);
      expect(
        t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage,
        isNotNull,
      );
    });

    testWidgets('no Delete option while the server cannot delete', (t) async {
      repo
        ..initial = ProfilePhoto(bytes: _validPng)
        ..canRemove = false;
      await pumpProfile(t);
      await t.tap(find.byKey(const Key('profile_photo_btn')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('profile_photo_gallery_option')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('profile_photo_delete_option')),
        findsNothing,
      );
    });

    testWidgets(
      'Delete photo option appears when a photo exists, requires confirmation, and preserves existing photo on failure',
      (t) async {
        repo.initial = ProfilePhoto(bytes: _validPng);
        await pumpProfile(t);

        // Open sheet -> Delete photo is present; cancel dialog keeps existing photo.
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_delete_option')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('profile_photo_delete_option')));
        await t.pumpAndSettle();
        expect(find.text('Delete photo?'), findsOneWidget);
        await t.tap(find.text('Cancel'));
        await t.pumpAndSettle();
        expect(repo.removals, 0);
        expect(repo.initial, isNotNull);

        // If deletion fails, existing photo stays intact and error is shown.
        repo.failRemove = const ValidationFailure(
          'unsupported',
          {},
          'PHOTO_DELETE_NOT_SUPPORTED',
        );
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_option')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_confirm_btn')));
        await t.pumpAndSettle();
        expect(repo.removals, 1);
        expect(repo.initial, isNotNull);
        expect(
          find.text(
            "Deleting a saved photo isn't supported by the server yet. You can replace it with another photo.",
          ),
          findsOneWidget,
        );

        // Dismiss snackbar and verify Delete succeeds when backend succeeds.
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        repo.failRemove = null;
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_option')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_delete_confirm_btn')));
        await t.pumpAndSettle();
        expect(repo.removals, 2);
        expect(repo.initial, isNull);
        expect(find.text('Photo removed'), findsOneWidget);

        // Once removed, Delete photo option disappears.
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('profile_photo_btn')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_delete_option')),
          findsNothing,
        );
      },
    );
  });

  group('address home photo', () {
    PickedPhoto? got;
    setUp(() => got = null);

    Future<void> pumpHome(WidgetTester t, {bool enabled = true}) async {
      await t.pumpWidget(
        testApp(
          SingleChildScrollView(
            child: HomePhotoField(
              photo: got,
              url: null,
              enabled: enabled,
              onPicked: (p) => got = p,
              onRemoved: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> pickHome(WidgetTester t, Uint8List? bytes) async {
      debugPickHomePhoto = (_) async =>
          bytes == null ? null : XFile.fromData(bytes);
      addTearDown(() => debugPickHomePhoto = null);
      await t.tap(find.byKey(const Key('home_photo_add')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('home_photo_gallery_option')));
      await t.pumpAndSettle();
    }

    testWidgets('a GIF is refused and never handed on', (t) async {
      await pumpHome(t);
      await pickHome(t, _gif);
      expect(find.text(_badFormat), findsOneWidget);
      expect(got, isNull);
    });

    testWidgets('over 5 MB is refused and never handed on', (t) async {
      await pumpHome(t);
      await pickHome(t, _png(maxHomePhotoBytes + 1));
      expect(find.text(_homeTooBig), findsOneWidget);
      expect(got, isNull);
    });

    testWidgets('backing out hands nothing on and shows no error', (t) async {
      await pumpHome(t);
      await pickHome(t, null);
      expect(got, isNull);
      expect(find.text(_badFormat), findsNothing);
    });

    testWidgets('a valid PNG is handed on', (t) async {
      await pumpHome(t);
      await pickHome(t, _png());
      expect(got?.contentType, 'image/png');
    });

    testWidgets('while the address is saving the tile cannot be tapped', (
      t,
    ) async {
      await pumpHome(t, enabled: false);
      await t.tap(find.byKey(const Key('home_photo_add')), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home_photo_gallery_option')), findsNothing);
    });
  });

  test('both flows judge the same bytes the same way (shared checkPhoto)', () {
    expect(checkPhoto(_png()), PhotoCheck.ok);
    expect(checkPhoto(_gif), PhotoCheck.badFormat);
    expect(checkPhoto(Uint8List(0)), PhotoCheck.badFormat);
    expect(checkPhoto(_png(maxHomePhotoBytes + 1)), PhotoCheck.tooBig);
  });
}
