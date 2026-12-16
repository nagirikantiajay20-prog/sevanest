// BUG-CUST-023 (current-location address save) and 024 / 025 (engagement options).
// BUG-CUST-026 lives with the other ticket cases in bug_cust_016_021*_test.dart.
// Coordinates are synthetic.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/services/location_service.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/interview_trial/data/interview_repository_over_bookings.dart';
import 'package:sevanest_customer/features/service_discovery/data/catalog_repository_remote.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/requirement_draft.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';

const _outside =
    'Address saved. Services are currently available only in Hyderabad.';
const _badPosition =
    "We couldn't use your current location. Try locating again, or save to keep "
    'the address as typed.';

Finder k(String key) => find.byKey(Key(key));

Future<void> _settle(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await _settle(t);
}

/// The JSON the real remote serializer puts on the wire for a new address.
Future<Map<String, dynamic>> _body(double? lat, double? lng) async {
  late Map<String, dynamic> sent;
  final repo = AddressRepositoryRemote(
    Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        expect('${o.method} ${o.path}', 'POST /customers/me/addresses');
        sent = jsonDecode(jsonEncode(o.data)) as Map<String, dynamic>;
        return jsonBody('{"id":"a1"}', 201);
      }),
  );
  await repo.create(
    AddressInput(
      line: '1',
      area: 'C Camp',
      city: 'Kurnool',
      pincode: '518002',
      latitude: lat,
      longitude: lng,
    ),
  );
  return sent;
}

LocationResult _found(String city, String pin, double lat, double lng) =>
    LocationResult(
      LocationOutcome.found,
      AddressInput(
        line: '12',
        line2: 'MG Road',
        area: 'Madhapur',
        city: city,
        pincode: pin,
        latitude: lat,
        longitude: lng,
      ),
    );

void main() {
  group('BUG-CUST-023', () {
    setUp(() => addressPhotoEnabled = false);
    tearDown(() => addressPhotoEnabled = true);

    test('valid coordinates are JSON numbers, in the right fields', () async {
      for (final (lat, lng) in [
        (17.44, 78.39),
        (15.82, 78.03),
        (-90.0, 180.0),
      ]) {
        final body = await _body(lat, lng);
        expect(body['latitude'], isA<num>());
        expect(body['longitude'], isA<num>());
        expect((body['latitude'], body['longitude']), (lat, lng));
      }
    });

    test('missing or invalid coordinates are omitted, never 0,0', () async {
      for (final (lat, lng) in <(double?, double?)>[
        (null, null),
        (17.44, null),
        (double.nan, 78.0),
        (17.0, double.infinity),
        (91, 78),
        (17, -181),
      ]) {
        final body = await _body(lat, lng);
        expect(body.containsKey('latitude'), isFalse, reason: '$lat,$lng');
        expect(body.containsKey('longitude'), isFalse, reason: '$lat,$lng');
      }
    });

    Future<DiscoverEnv> open(WidgetTester t, LocationResult result) async {
      final env = await launchDiscover(t, height: 1600);
      env.location.result = result;
      await env.go('/addresses/new?firstTime=true');
      await _settle(t);
      await _tap(t, 'address_use_location_btn');
      return env;
    }

    testWidgets('Kurnool saves, says Hyderabad only and onboarding goes on', (
      t,
    ) async {
      final env = await open(t, _found('Kurnool', '518002', 15.82, 78.03));
      env.addresses
        ..createdServiceable = false
        ..createdUnserviceableReason = 'CITY_NOT_SERVICEABLE';
      await _tap(t, 'address_save_btn');
      expect(env.addresses.lastInput?.latitude, 15.82);
      expect(env.addresses.lastInput?.longitude, 78.03);
      expect(find.text(_outside), findsOneWidget);
      expect(k('home_find_worker_btn'), findsOneWidget);
    });

    testWidgets('Hyderabad saves with the plain message', (t) async {
      final env = await open(t, _found('Hyderabad', '500081', 17.44, 78.39));
      env.addresses.createdServiceable = true;
      await _tap(t, 'address_save_btn');
      expect(env.addresses.lastInput?.latitude, 17.44);
      expect(find.text('Address saved'), findsOneWidget);
    });

    testWidgets('a refused position shows no raw text; Save again keeps the '
        'typed address', (t) async {
      final env = await open(t, _found('Kurnool', '518002', 15.82, 78.03));
      env.addresses.failNext = const ValidationFailure(null, {
        'latitude': 'latitude must be a number conforming to the constraints',
      });
      await _tap(t, 'address_save_btn');
      expect(find.text(_badPosition), findsWidgets);
      expect(find.textContaining('must be a number'), findsNothing);
      expect(find.textContaining('Address saved'), findsNothing);
      await _tap(t, 'address_save_btn');
      expect(env.addresses.createCalls, 2);
      expect(env.addresses.lastInput?.latitude, isNull);
      expect(env.addresses.lastInput?.city, 'Kurnool');
    });

    testWidgets('a position read for another city is not sent', (t) async {
      final env = await open(t, _found('Hyderabad', '500081', 17.44, 78.39));
      await t.enterText(k('address_city_field'), 'Kurnool');
      await t.pump();
      await _tap(t, 'address_save_btn');
      expect(env.addresses.lastInput?.city, 'Kurnool');
      expect(env.addresses.lastInput?.latitude, isNull);
      expect(env.addresses.lastInput?.longitude, isNull);
    });
  });

  group('BUG-CUST-024 / 025', () {
    // A backend that offers Part-time for Babysitter and no One-time for Cleaning Helper.
    Future<List<ServiceCategory>> catalogue() => CatalogRepositoryRemote(
      Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter(
          (_) async => jsonBody(
            jsonEncode({
              'data': [
                {
                  'code': 'BABYSITTER',
                  'name': 'Babysitter',
                  'allowedEngagements': ['PART_TIME', 'FULL_TIME', 'HOURLY'],
                },
                {
                  'code': 'CLEANING_HELPER',
                  'name': 'Cleaning Helper',
                  'allowedEngagements': ['HOURLY', 'PART_TIME'],
                },
                {
                  'code': 'COOK',
                  'name': 'Cook',
                  'allowedEngagements': ['PART_TIME', 'MONTHLY'],
                },
              ],
            }),
            200,
          ),
        ),
    ).categories();

    test(
      'exact options per service; other services keep the backend list',
      () async {
        final options = {
          for (final c in await catalogue())
            c.id: [for (final e in c.engagements) e.type.code],
        };
        expect(options, {
          'BABYSITTER': ['HOURLY', 'FULL_TIME'],
          'CLEANING_HELPER': ['ONE_TIME', 'HOURLY'],
          'COOK': ['PART_TIME', 'MONTHLY'],
        });
      },
    );

    test(
      'each allowed option is serialized as itself on POST /bookings',
      () async {
        for (final (service, type) in [
          ('BABYSITTER', EngagementType.hourly),
          ('BABYSITTER', EngagementType.fullTime),
          ('CLEANING_HELPER', EngagementType.oneTime),
          ('CLEANING_HELPER', EngagementType.hourly),
        ]) {
          Object? sent;
          final repo = BookingRepositoryRemote(
            Dio(BaseOptions(baseUrl: 'http://x'))
              ..httpClientAdapter = FakeAdapter((o) async {
                sent = (o.data as Map)['engagement'];
                return jsonBody('{}', 500);
              }),
          );
          final draft = RequirementDraft(
            serviceId: service,
            engagement: type,
            address: testHome,
          );
          await expectLater(
            repo.create(
              InterviewRepositoryOverBookings.bookingRequest(
                draft,
                areaId: 'a1',
                startDate: testNow,
                from: '09:00',
                to: '11:00',
              ),
              idempotencyKey: 'k',
            ),
            throwsA(isA<AppFailure>()),
          );
          expect(sent, type.code);
          // Survives an app restart on the way to Review.
          expect(RequirementDraft.fromJson(draft.toJson()).engagement, type);
        }
      },
    );

    test('a saved draft with a removed option resumes without it', () {
      for (final (service, type) in [
        ('BABYSITTER', EngagementType.partTime),
        ('CLEANING_HELPER', EngagementType.partTime),
      ]) {
        final saved = RequirementDraft(serviceId: service, engagement: type);
        expect(RequirementDraft.fromJson(saved.toJson()).engagement, isNull);
      }
    });

    for (final fromHome in [false, true]) {
      testWidgets('Step 2, ${fromHome ? 'Home tile' : 'Step 1'} entry, then a '
          'service switch', (t) async {
        final env = await launchDiscover(
          t,
          height: 1600,
          catalogRepository: FakeCatalogRepository(
            (await t.runAsync(catalogue))!,
          ),
        );
        if (fromHome) {
          await _tap(t, 'home_category_tile_BABYSITTER');
        } else {
          await env.go('/discover/category');
          await _tap(t, 'discover_category_tile_BABYSITTER');
          await _tap(t, 'discover_next_btn');
        }
        expect(k('discover_engagement_hourly'), findsOneWidget);
        expect(k('discover_engagement_fullTime'), findsOneWidget);
        expect(k('discover_engagement_partTime'), findsNothing);
        await _tap(t, 'discover_engagement_fullTime');

        await t.binding.handlePopRoute();
        await _settle(t);
        await _tap(t, 'discover_category_tile_CLEANING_HELPER');
        expect(env.container.read(requirementDraftProvider).engagement, isNull);
        await _tap(t, 'discover_next_btn');
        expect(k('discover_engagement_oneTime'), findsOneWidget);
        expect(k('discover_engagement_hourly'), findsOneWidget);
        expect(k('discover_engagement_fullTime'), findsNothing);
        expect(env.nextEnabled, isFalse);
      });
    }
  });
}
