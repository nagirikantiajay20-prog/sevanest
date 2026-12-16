// BUG-CUST-023: auto-located address -> save -> onboarding, and the booking gate, through the REAL
// remote serializer and screens. Coordinates are synthetic.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/core/services/location_service.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';

const _gps = AddressInput(
  line: '12',
  line2: 'MG Road',
  area: 'C Camp',
  city: 'Kurnool',
  pincode: '518002',
  // As many decimals as a phone's GPS hands out.
  latitude: 15.828125700000001,
  longitude: 78.03727340000002,
);

const _onProfile = 'Something went wrong. Please try again.';

const _coverage =
    'Our services are currently available in Hyderabad. You can still explore '
    'the app as we expand to more cities.';

/// The addresses route of a backend: stores what it is sent, answers with a Kurnool verdict.
class _Backend {
  final saved = <Map<String, dynamic>>[];
  final posts = <Map<String, dynamic>>[];
  var bookingPosts = 0;
  var listDown = false;

  /// Answers for the next POSTs: 'reject' (400 on latitude), 'badPincode' (400 on pincode),
  /// 'lost' (saved, reply lost).
  final script = <String>[];

  late final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter = FakeAdapter((o) async {
      if (o.path == '/bookings') bookingPosts++;
      if (!o.path.startsWith('/customers/me/addresses')) {
        return jsonBody('[]', 200);
      }
      if (o.method != 'POST') {
        return listDown
            ? jsonBody('{}', 500)
            : jsonBody(jsonEncode(saved), 200);
      }
      final body = jsonDecode(jsonEncode(o.data)) as Map<String, dynamic>;
      posts.add(body);
      final step = script.isEmpty ? 'ok' : script.removeAt(0);
      if (step == 'reject') {
        return jsonBody(
          '{"code":"VALIDATION_FAILED","message":"Request validation failed",'
          '"details":[{"field":"latitude","messages":["latitude must be a '
          'number conforming to the specified constraints"]}]}',
          400,
        );
      }
      if (step == 'badPincode') {
        return jsonBody(
          '{"code":"VALIDATION_FAILED","message":"Request validation failed",'
          '"details":[{"field":"pincode","messages":["pincode must match '
          '^[0-9]{6}"]}]}',
          400,
        );
      }
      final served = body['city'] == 'Hyderabad';
      saved.add({
        'id': 'a${saved.length + 1}',
        ...body,
        'isServiceable': served,
        'unserviceableReason': served ? null : 'CITY_NOT_SERVICEABLE',
      });
      if (step == 'lost') {
        throw DioException.receiveTimeout(
          timeout: const Duration(seconds: 1),
          requestOptions: o,
        );
      }
      return jsonBody(jsonEncode(saved.last), 201);
    });

  late final repo = AddressRepositoryRemote(dio);
}

class _Live extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState(live: true);
}

Finder k(String key) => find.byKey(Key(key));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    addressPhotoEnabled = false;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => addressPhotoEnabled = true);

  test('coordinates go on the wire with at most 6 decimals', () async {
    final api = _Backend();
    await api.repo.create(_gps);
    expect(api.posts.single['latitude'], 15.828126);
    expect(api.posts.single['longitude'], 78.037273);
  });

  test('a retry after a lost reply returns the saved address', () async {
    final api = _Backend()..script.add('lost');
    await expectLater(api.repo.create(_gps), throwsA(isA<NetworkFailure>()));
    final saved = await api.repo.create(_gps);
    expect(saved.id, 'a1');
    expect(api.posts, hasLength(1));
    expect(saved.isOutsideServiceCity, isTrue);
    // Once reconciled, the next create is posted as usual.
    await api.repo.create(_gps);
    expect(api.posts, hasLength(2));
  });

  test('no booking is sent while the address verdict cannot be read', () async {
    final api = _Backend()..listDown = true;
    final c = ProviderContainer(
      overrides: [
        mockApiProvider.overrideWith(_Live.new),
        dioProvider.overrideWithValue(api.dio),
        addressRepositoryProvider.overrideWithValue(api.repo),
      ],
    );
    addTearDown(c.dispose);
    c.read(requirementDraftProvider.notifier)
      ..setService(otherServiceId)
      ..setDescription('Water the garden')
      ..setStartDate(DateTime(2030, 1, 2))
      // A resumed draft: no verdict on the snapshot.
      ..setAddress(
        const Address(
          id: 'knl',
          line: '1',
          area: 'C Camp',
          city: 'Kurnool',
          pincode: '518002',
        ),
      );
    await expectLater(
      c.read(staffMatchProvider)('k'),
      throwsA(isA<AppFailure>()),
    );
    expect(api.bookingPosts, 0);
  });

  test('a refused position is retried once without coordinates', () async {
    final api = _Backend()..script.add('reject');
    final saved = await api.repo.create(_gps);
    expect(api.posts, hasLength(2));
    expect(api.posts.last.containsKey('latitude'), isFalse);
    expect(api.posts.last.containsKey('longitude'), isFalse);
    expect(saved.city, 'Kurnool');
    expect(api.saved, hasLength(1));
  });

  testWidgets('profile setup: a save refused even without the position shows '
      'no location error; Continue then saves once and opens Home', (t) async {
    // Refused with and without the position: the error stays visible.
    final api = _Backend()..script.addAll(['reject', 'reject']);
    final location = FakeLocationService()
      ..result = const LocationResult(LocationOutcome.found, _gps);
    useTestPhone(t);
    t.view.physicalSize = const Size(1170, 3400);
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore((access: 'a', refresh: 'r')),
        repo: FakeAuthRepository()..onProfile = () async => false,
        overrides: [
          customerProfileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(),
          ),
          addressRepositoryProvider.overrideWithValue(api.repo),
          locationServiceProvider.overrideWithValue(location),
        ],
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String key) async {
      await t.ensureVisible(k(key));
      await t.tap(k(key));
      await t.pumpAndSettle();
    }

    await t.enterText(k('profile_name_field'), 'Test User');
    await t.enterText(k('profile_email_field'), 'test@example.com');
    await t.pump();
    await tap('profile_address_card');
    await tap('address_use_location_btn');
    await tap('address_save_btn');
    await tap('profile_continue_btn');
    expect(find.text(_onProfile), findsWidgets);
    expect(find.textContaining('current location'), findsNothing);
    expect(k('nav_home'), findsNothing);
    expect(api.saved, isEmpty);

    await tap('profile_continue_btn');
    expect(find.text(_onProfile), findsNothing);
    expect(k('nav_home'), findsOneWidget);
    expect(api.saved.single['city'], 'Kurnool');
    expect(api.posts.last.containsKey('latitude'), isFalse);
  });

  test('the server verdict decides the coverage notice, not the city name', () {
    bool notice(String city, bool? served, [String? reason]) =>
        isNonHyderabadAddress(
          Address(
            id: 'a',
            line: '1',
            area: 'x',
            city: city,
            pincode: '500081',
            isServiceable: served,
            unserviceableReason: reason,
          ),
        );
    expect(notice('Kurnool', false, 'CITY_NOT_SERVICEABLE'), isTrue);
    expect(notice('Secunderabad', true), isFalse);
    expect(notice('Secunderabad', false, 'AREA_NOT_SERVICEABLE'), isFalse);
    // No verdict from the server: the city name is all there is.
    expect(notice('Kurnool', null), isTrue);
    expect(notice('Hyderabad', null), isFalse);
  });

  testWidgets('profile setup: a genuine 400 keeps the form and shows the field '
      'error, with no retry', (t) async {
    final api = _Backend()..script.add('badPincode');
    final location = FakeLocationService()
      ..result = const LocationResult(LocationOutcome.found, _gps);
    useTestPhone(t);
    t.view.physicalSize = const Size(1170, 3400);
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore((access: 'a', refresh: 'r')),
        repo: FakeAuthRepository()..onProfile = () async => false,
        overrides: [
          customerProfileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(),
          ),
          addressRepositoryProvider.overrideWithValue(api.repo),
          locationServiceProvider.overrideWithValue(location),
        ],
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String key) async {
      await t.ensureVisible(k(key));
      await t.tap(k(key));
      await t.pumpAndSettle();
    }

    await t.enterText(k('profile_name_field'), 'Test User');
    await t.enterText(k('profile_email_field'), 'test@example.com');
    await t.pump();
    await tap('profile_address_card');
    await tap('address_use_location_btn');
    await tap('address_save_btn');
    await tap('profile_continue_btn');

    expect(find.text('Please enter a valid 6-digit pincode.'), findsWidgets);
    expect(k('profile_error_banner'), findsOneWidget);
    expect(find.text('Test User'), findsOneWidget);
    expect(k('nav_home'), findsNothing);
    expect(find.text(_coverage), findsNothing);
    expect(api.posts, hasLength(1));
    expect(api.saved, isEmpty);

    // The address is still there: Continue sends it again, position included.
    await tap('profile_continue_btn');
    expect(api.posts.last['latitude'], 15.828126);
    expect(k('nav_home'), findsOneWidget);
    expect(find.text(_coverage), findsOneWidget);
  });

  for (final (city, pin) in [('Hyderabad', '500081'), ('Kurnool', '518002')]) {
    for (final auto in [false, true]) {
      testWidgets('onboarding, ${auto ? 'auto-located' : 'typed'} $city: GPS '
          'retry clears, address saves once and survives, Home opens', (
        t,
      ) async {
        final api = _Backend();
        final location = FakeLocationService()
          ..result = const LocationResult(LocationOutcome.unavailable);
        useTestPhone(t);
        t.view.physicalSize = const Size(1170, 3400);
        await t.pumpWidget(
          testRootApp(
            store: InMemorySessionStore((access: 'a', refresh: 'r')),
            repo: FakeAuthRepository()..onProfile = () async => false,
            overrides: [
              customerProfileRepositoryProvider.overrideWithValue(
                FakeProfileRepository(),
              ),
              addressRepositoryProvider.overrideWithValue(api.repo),
              locationServiceProvider.overrideWithValue(location),
            ],
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(String key) async {
          await t.ensureVisible(k(key));
          await t.tap(k(key));
          await t.pumpAndSettle();
        }

        await t.enterText(k('profile_name_field'), 'Test User');
        await t.enterText(k('profile_email_field'), 'test@example.com');
        await t.pump();
        await tap('profile_address_card');
        expect(
          t
              .widget<EditableText>(
                find.descendant(
                  of: k('address_city_field'),
                  matching: find.byType(EditableText),
                  matchRoot: true,
                ),
              )
              .controller
              .text,
          isEmpty,
        );
        if (auto) {
          await tap('address_use_location_btn');
          expect(k('address_location_error'), findsOneWidget);
          location.result = LocationResult(
            LocationOutcome.found,
            AddressInput(
              line: '12',
              line2: 'MG Road',
              area: 'Madhapur',
              city: city,
              pincode: pin,
              latitude: 16.5,
              longitude: 78.5,
            ),
          );
          await tap('address_use_location_btn');
          expect(k('address_location_error'), findsNothing);
        } else {
          for (final (key, value) in [
            ('address_line1_field', '12'),
            ('address_line2_field', 'MG Road'),
            ('address_area_field', 'Madhapur'),
            ('address_city_field', city),
            ('address_pincode_field', pin),
          ]) {
            await t.enterText(k(key), value);
          }
        }
        await tap('address_save_btn');
        await tap('profile_continue_btn');
        expect(k('nav_home'), findsOneWidget);
        // Outside coverage only: the notice, dismissed for good by "Got it".
        if (city == 'Hyderabad') {
          expect(find.text(_coverage), findsNothing);
        } else {
          expect(find.text(_coverage), findsOneWidget);
          await tap('home_coverage_ok_btn');
          expect(find.text(_coverage), findsNothing);
          // Leaving Home and coming back does not show it again.
          await tap('nav_account');
          await tap('nav_home');
          expect(find.text(_coverage), findsNothing);
        }
        expect(api.posts, hasLength(1));
        expect(api.posts.single.containsKey('latitude'), auto);
        // Real Dio futures do not complete under the fake clock.
        final reloaded = (await t.runAsync(api.repo.list))!;
        expect(reloaded.single.city, city);
        expect(reloaded.single.isServiceable, city == 'Hyderabad');
      });
    }
  }

  testWidgets('address form: locating again clears the old save error', (
    t,
  ) async {
    final env = await launchDiscover(t, height: 1600);
    env.location.result = const LocationResult(LocationOutcome.found, _gps);
    await env.go('/addresses/new');
    await env.tapKey('address_use_location_btn');
    env.addresses.failNext = const ValidationFailure(null, {
      'latitude': 'latitude must be a number',
    });
    await env.tapKey('address_save_btn');
    expect(k('address_error_banner'), findsOneWidget);
    await env.tapKey('address_use_location_btn');
    expect(k('address_error_banner'), findsNothing);
  });

  testWidgets('Location step: Kurnool shows the coverage message; switching '
      'to Hyderabad and back updates Continue', (t) async {
    const kurnool = Address(
      id: 'k1',
      line: '1',
      area: 'C Camp',
      city: 'Kurnool',
      pincode: '518002',
      isServiceable: false,
      unserviceableReason: 'CITY_NOT_SERVICEABLE',
      isDefault: true,
    );
    const hyderabad = Address(
      id: 'y1',
      line: '2',
      area: 'Madhapur',
      city: 'Hyderabad',
      pincode: '500081',
      isServiceable: true,
    );
    final env = await launchDiscover(
      t,
      height: 1600,
      addresses: const [kurnool, hyderabad],
    );
    env.draftNotifier
      ..setService('cook')
      ..setEngagement(EngagementType.partTime);
    await env.go('/discover/location');
    const message =
        'We currently offer services only in Hyderabad. We plan to expand to '
        'more cities in the future.';
    for (final (id, served) in [('k1', false), ('y1', true), ('k1', false)]) {
      env.draftNotifier.setAddress(id == 'k1' ? kurnool : hyderabad);
      await t.pumpAndSettle();
      expect(find.text(message), served ? findsNothing : findsOneWidget);
      expect(env.nextEnabled, served, reason: id);
    }
  });
}
