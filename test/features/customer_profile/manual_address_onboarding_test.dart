// Regression: onboarding with a typed address. The live backend accepts latitude/longitude that are
// omitted, null or numbers, and rejects anything else ("latitude must be a number ..."), so this
// runs the REAL remote serializer and checks the JSON that leaves the app.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';

import '../../helpers/fakes.dart';

void main() {
  // Production setting: the backend has no home-photo route (test config turns it on).
  setUp(() => addressPhotoEnabled = false);
  tearDown(() => addressPhotoEnabled = true);

  for (final (city, pincode, banner) in [
    ('Kurnool', '518003', true),
    ('Hyderabad', '500081', false),
  ]) {
    testWidgets('typed $city address: no coordinates sent, Home opens, '
        'address persists', (t) async {
      final saved = <Map<String, dynamic>>[];
      var wire = '';
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          if (!o.path.startsWith('/customers/me/addresses')) {
            return jsonBody('[]', 200);
          }
          if (o.method == 'POST') {
            wire = jsonEncode(o.data);
            saved.add({'id': 'a1', ...o.data as Map<String, dynamic>});
            return jsonBody(jsonEncode(saved.last), 201);
          }
          return jsonBody(jsonEncode(saved), 200);
        });
      final repo = AddressRepositoryRemote(dio);
      useTestPhone(t);
      t.view.physicalSize = const Size(1170, 3400);
      final auth = FakeAuthRepository()..onProfile = () async => false;
      await t.pumpWidget(
        testRootApp(
          store: InMemorySessionStore((access: 'a', refresh: 'r')),
          repo: auth,
          overrides: [
            customerProfileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
            addressRepositoryProvider.overrideWithValue(repo),
          ],
        ),
      );
      await t.pumpAndSettle();

      Future<void> type(String key, String value) =>
          t.enterText(find.byKey(Key(key)), value);
      Future<void> tap(String key) async {
        await t.ensureVisible(find.byKey(Key(key)));
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }

      await type('profile_name_field', 'Priya Sharma');
      await type('profile_email_field', 'priya@example.com');
      await t.pump();
      await tap('profile_address_card');
      await type('address_line1_field', 'Office 2');
      await type('address_line2_field', 'Park Road');
      await type('address_area_field', 'Gandhi Nagar');
      await type('address_city_field', city);
      await type('address_pincode_field', pincode);
      await tap('address_save_btn');
      await tap('profile_continue_btn');

      expect(wire, isNot(contains('latitude')));
      expect(wire, isNot(contains('longitude')));
      expect(find.byKey(const Key('nav_home')), findsOneWidget);
      expect(
        find.byKey(const Key('home_service_availability_banner')),
        banner ? findsOneWidget : findsNothing,
      );
      // Real Dio futures do not complete under the fake clock.
      final reloaded = (await t.runAsync(repo.list))!;
      expect(reloaded.single.city, city);
      expect(reloaded.single.latitude, isNull);
    });
  }
}
