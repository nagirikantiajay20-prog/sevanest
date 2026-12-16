// Location step: coverage follows the selected address, an edit that moves an address erases its
// old GPS position, and the Edit button on the address card.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/features/addresses/data/address_repository_remote.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';

import '../helpers/discover_harness.dart';
import '../helpers/fakes.dart';

const _kurnool = Address(
  id: 'knl',
  line: '4-5, Gandhi Nagar',
  line2: 'Park Road',
  area: 'Gandhi Nagar',
  city: 'Kurnool',
  pincode: '518003',
  latitude: 15.8281,
  longitude: 78.0373,
  isDefault: true,
  isServiceable: false,
  unserviceableReason: 'CITY_NOT_SERVICEABLE',
);

const _gachibowli = Address(
  id: 'gcb',
  line: 'Plot 18',
  line2: 'Financial District Road',
  area: 'Gachibowli',
  city: 'Hyderabad',
  pincode: '500032',
  isServiceable: true,
);

Future<DiscoverEnv> _open(
  WidgetTester t, [
  List<Address> addresses = const [_kurnool, _gachibowli],
]) async {
  final env = await launchDiscover(t, addresses: addresses, height: 1200);
  env.draftNotifier
    ..setService('cook')
    ..setEngagement(EngagementType.fullTime);
  await env.go(Routes.discoverLocation);
  return env;
}

String? _selectedId(DiscoverEnv env) =>
    env.container.read(requirementDraftProvider).address?.id;

void _expectBlocked(DiscoverEnv env, bool blocked) {
  expect(env.nextEnabled, !blocked);
  expect(
    find.byKey(const Key('discover_not_served')),
    blocked ? findsOneWidget : findsNothing,
  );
}

void main() {
  // As shipped: the backend has no home photo yet, so saving needs none.
  setUp(() => addressPhotoEnabled = false);
  tearDown(() => addressPhotoEnabled = true);

  testWidgets('coverage follows the selected address in both directions', (
    t,
  ) async {
    final env = await _open(t);
    expect(_selectedId(env), 'knl');
    _expectBlocked(env, true);

    await env.tapKey('discover_address_gcb');
    expect(_selectedId(env), 'gcb');
    expect(find.text('Continue to Gachibowli'), findsOneWidget);
    _expectBlocked(env, false);

    await env.tapKey('discover_address_knl');
    expect(find.text('Continue to Gandhi Nagar'), findsOneWidget);
    _expectBlocked(env, true);

    // Rapid switching, no settling between taps: the last tap wins.
    for (final id in ['gcb', 'knl', 'gcb']) {
      await t.tap(find.byKey(Key('discover_address_$id')));
    }
    await t.pumpAndSettle();
    expect(_selectedId(env), 'gcb');
    expect(find.text('Continue to Gachibowli'), findsOneWidget);
    _expectBlocked(env, false);
  });

  testWidgets('the warning says whether the city or only the area is not '
      'covered', (t) async {
    const uncovered = Address(
      id: 'area',
      line: 'Plot 9',
      area: 'Kompally',
      city: 'Hyderabad',
      pincode: '500014',
      isServiceable: false,
      unserviceableReason: 'AREA_NOT_SERVICEABLE',
    );
    final env = await _open(t, const [_kurnool, uncovered]);
    expect(find.textContaining('only in Hyderabad'), findsOneWidget);

    await env.tapKey('discover_address_area');
    expect(find.textContaining("don't cover this area"), findsOneWidget);
    expect(find.textContaining('only in Hyderabad'), findsNothing);
    _expectBlocked(env, true);
  });

  testWidgets('editing the selected address updates the button, the draft and '
      'the verdict', (t) async {
    final env = await _open(t);
    await env.tapKey('discover_address_gcb');

    env.addresses.createdServiceable = false;
    await env.tapKey('discover_address_edit_gcb');
    await t.enterText(find.byKey(const Key('address_area_field')), 'Kondapur');
    await t.pumpAndSettle();
    await env.tapKey('address_save_btn');

    expect(env.where, Routes.discoverLocation);
    final draft = env.container.read(requirementDraftProvider).address!;
    expect(draft.id, 'gcb');
    expect(draft.area, 'Kondapur');
    expect(find.text('Continue to Kondapur'), findsOneWidget);
    _expectBlocked(env, true);
  });

  testWidgets('moving an address erases its old GPS position', (t) async {
    final env = await _open(t);
    await env.tapKey('discover_address_edit_knl');
    await t.enterText(
      find.byKey(const Key('address_area_field')),
      'Gachibowli',
    );
    await t.enterText(find.byKey(const Key('address_city_field')), 'Hyderabad');
    await t.enterText(find.byKey(const Key('address_pincode_field')), '500032');
    await t.pumpAndSettle();
    await env.tapKey('address_save_btn');
    expect(env.addresses.lastInput!.clearCoordinates, isTrue);
  });

  testWidgets('an edit that does not move the address keeps its position', (
    t,
  ) async {
    final env = await _open(t);
    await env.tapKey('discover_address_edit_knl');
    await t.enterText(find.byKey(const Key('address_line1_field')), '4-6');
    await t.pumpAndSettle();
    await env.tapKey('address_save_btn');
    expect(env.addresses.lastInput!.clearCoordinates, isFalse);
  });

  test('PATCH sends null coordinates only when asked to clear them', () async {
    final bodies = <Map<dynamic, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter((o) async {
        bodies.add(o.data as Map);
        return jsonBody('{"id":"a1"}', 200);
      });
    final repo = AddressRepositoryRemote(dio);
    AddressInput input({required bool clear}) => AddressInput(
      line: '1',
      area: 'Gachibowli',
      city: 'Hyderabad',
      pincode: '500032',
      clearCoordinates: clear,
    );

    await repo.update('a1', input(clear: true));
    await repo.update('a1', input(clear: false));

    expect(bodies.first.containsKey('latitude'), isTrue);
    expect(bodies.first['latitude'], isNull);
    expect(bodies.first.containsKey('longitude'), isTrue);
    expect(bodies.first['longitude'], isNull);
    expect(bodies.last.containsKey('latitude'), isFalse);
    expect(bodies.last.containsKey('longitude'), isFalse);
  });

  testWidgets('narrow screen: Edit is fully visible, clear of the radio, and '
      'opens that address without selecting it', (t) async {
    final env = await _open(t);
    t.view.physicalSize = const Size(960, 3600); // 320 dp wide
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    final edit = find.byKey(const Key('discover_address_edit_gcb'));
    await t.ensureVisible(edit);
    await t.pumpAndSettle();
    final button = t.getRect(edit);
    final card = t.getRect(find.byKey(const Key('discover_address_gcb')));
    final menu = t.getRect(find.byKey(const Key('discover_address_menu_gcb')));
    expect(button.width, greaterThanOrEqualTo(48));
    expect(button.height, greaterThanOrEqualTo(48));
    expect(card.expandToInclude(button), card);
    expect(card.right, lessThanOrEqualTo(320));
    expect(button.overlaps(menu), isFalse);
    expect(find.byTooltip('Edit address'), findsNWidgets(2));
    // The default card has nothing else to offer.
    expect(find.byKey(const Key('discover_address_menu_knl')), findsNothing);

    await env.tapKey('discover_address_edit_gcb');
    expect(env.where, '/addresses/gcb/edit');
    expect(_selectedId(env), 'knl');
  });

  testWidgets('the menu still offers Make default, at a readable width', (
    t,
  ) async {
    final env = await _open(t);
    await env.tapKey('discover_address_menu_gcb');
    final item = find.text('Make default');
    expect(t.getSize(item).width, greaterThan(44));
    await t.tap(item);
    await t.pumpAndSettle();
    expect(env.addresses.defaultCalls, 1);
    expect(_selectedId(env), 'knl');
  });
}
