// "Other" booking request body, and the backend's serviceability verdict on new bookings.
import 'dart:convert';

import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/account_providers.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fakes.dart';

class _Live extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState(live: true);
}

String _address(String id, String city, bool serviceable) =>
    '{"id":"$id","line":"1","area":"Madhapur","city":"$city",'
    '"pincode":"500081","isServiceable":$serviceable,'
    '"unserviceableReason":${serviceable ? null : '"CITY_NOT_SERVICEABLE"'}}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Other staff request omits workerId; blocked for an unserviceable '
      'address, allowed again after switching', () async {
    final posts = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        if (o.path == '/bookings') {
          posts.add(Map<String, dynamic>.from(o.data as Map));
          return jsonBody('{"id":"b1","status":"NEW_REQUEST"}', 201);
        }
        if (o.path == '/customers/me/addresses') {
          return jsonBody(
            '[${_address('hyd', 'Hyderabad', true)},'
            '${_address('knl', 'Kurnool', false)}]',
            200,
          );
        }
        return jsonBody('[{"id":"area1","name":"Madhapur"}]', 200);
      });
    final c = ProviderContainer(
      overrides: [
        mockApiProvider.overrideWith(_Live.new),
        dioProvider.overrideWithValue(dio),
        addressRepositoryProvider.overrideWithValue(
          AddressRepositoryRemote(dio),
        ),
      ],
    );
    addTearDown(c.dispose);
    final draft = c.read(requirementDraftProvider.notifier)
      ..setService(otherServiceId)
      ..setDescription('  Water the garden  ')
      ..setStartDate(DateTime(2030, 1, 2));
    // A stale snapshot without a verdict: the saved address decides.
    Address snapshot(String id) => Address(
      id: id,
      line: '1',
      area: 'Madhapur',
      city: 'x',
      pincode: '500081',
    );

    draft.setAddress(snapshot('knl'));
    await expectLater(
      c.read(staffMatchProvider)('k1'),
      throwsA(predicate((e) => isNotServiceable(e!))),
    );
    expect(posts, isEmpty);

    draft.setAddress(snapshot('hyd'));
    await c.read(staffMatchProvider)('k2');
    final body = jsonDecode(jsonEncode(posts.single)) as Map;
    expect(body['addressId'], 'hyd');
    expect(body['category'], 'OTHER');
    expect(body['requirementNote'], 'Water the garden');
    expect(body.containsKey('workerId'), isFalse);
    expect(body.containsKey('subject'), isFalse);
  });

  test('a refused booking says whether the city or only the area is not '
      'covered', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    String message(String code) =>
        failureMessage(l10n, ValidationFailure(null, const {}, code));
    expect(message('AREA_NOT_AVAILABLE'), l10n.locationAreaNotServed);
    expect(message('OUTSIDE_SERVICE_AREA'), l10n.locationNotServed);
    expect(message('ADDRESS_NOT_SERVICEABLE'), l10n.locationNotServed);
  });

  test('support contact: an unusable phone never hides a valid email', () {
    Uri? uri(Object? phone, Object? email) => AccountConfig.from({
      'support': {'phone': phone, 'email': email},
    }).preferredSupportUri;
    expect('${uri('+91 90000 00001', null)}', 'tel:+919000000001');
    expect('${uri('TBD', 'help@example.com')}', 'mailto:help@example.com');
    expect(uri(null, '  '), isNull);
  });
}
