import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/app.dart';
import 'package:sevanest_customer/app/session_reset_host.dart';
import 'package:sevanest_customer/app/theme/app_theme.dart';
import 'package:sevanest_customer/core/config/app_config.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/core/services/location_service.dart';
import 'package:sevanest_customer/core/storage/secure_session_store.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/home_photo_field.dart'
    show debugPickHomePhoto;
import 'package:sevanest_customer/features/authentication/domain/auth_repository.dart';
import 'package:sevanest_customer/features/authentication/presentation/providers/auth_providers.dart';
import 'package:sevanest_customer/features/authentication/presentation/screens/splash_screen.dart'
    show splashChoiceProvider, splashHoldProvider;
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_photo_providers.dart';
import 'package:sevanest_customer/features/favourites/domain/favourites.dart';
import 'package:sevanest_customer/features/favourites/presentation/providers/favourites_providers.dart';
import 'package:sevanest_customer/features/home/domain/home_data.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/notifications/domain/notification.dart';
import 'package:sevanest_customer/features/notifications/domain/push_service.dart';
import 'package:sevanest_customer/features/notifications/presentation/providers/notification_providers.dart';
import 'package:sevanest_customer/features/notifications/presentation/providers/push_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/budget.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/schedule_repository.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/catalog_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/schedule_providers.dart';
import 'package:sevanest_customer/features/support/domain/support.dart';
import 'package:sevanest_customer/features/support/presentation/providers/support_providers.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

import 'favourites_repository_mock.dart';
import 'notification_fakes.dart';
import 'support_fakes.dart';

class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this._tokens]);
  ({String access, String refresh})? _tokens;

  @override
  Future<({String access, String refresh})?> read() async => _tokens;

  @override
  Future<void> write({required String access, required String refresh}) async {
    _tokens = (access: access, refresh: refresh);
  }

  @override
  Future<void> clear() async => _tokens = null;
}

typedef AdapterHandler = Future<ResponseBody> Function(RequestOptions o);

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  final AdapterHandler handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(String json, int status) => ResponseBody.fromString(
  json,
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

/// Pumps [child] inside a localized MaterialApp for widget tests.
Widget testApp(Widget child, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );

/// Test double for the auth backend. Unit/widget tests only: the app never ships a fake auth path.
class FakeAuthRepository implements AuthRepository {
  int requestCalls = 0;
  int verifyCalls = 0;
  int profileCalls = 0;
  int logoutCalls = 0;
  String? lastMobile;
  String? lastOtp;

  Future<OtpChallenge> Function(String mobile) onRequest = (_) async =>
      const OtpChallenge();
  Future<AuthTokens> Function(String mobile, String otp) onVerify =
      (_, _) async => (access: 'access-1', refresh: 'refresh-1');
  Future<bool> Function() onProfile = () async => true;
  Future<void> Function() onLogout = () async {};

  @override
  Future<OtpChallenge> requestOtp(String mobile) {
    requestCalls++;
    lastMobile = mobile;
    return onRequest(mobile);
  }

  @override
  Future<AuthTokens> verifyOtp(String mobile, String otp) {
    verifyCalls++;
    lastOtp = otp;
    return onVerify(mobile, otp);
  }

  @override
  Future<bool> profileComplete() {
    profileCalls++;
    return onProfile();
  }

  @override
  Future<void> logout() {
    logoutCalls++;
    return onLogout();
  }
}

/// Full app with the fakes wired in. Phone-sized surface set by [useTestPhone].
Widget testRootApp({
  required SessionStore store,
  required AuthRepository repo,
  HomeRepository? home,
  CustomerPhotoRepository? customerPhoto,
  CatalogRepository? catalog,
  ScheduleRepository? schedule,
  GuidanceRepository? guidance,
  NotificationRepository? notifications,
  SupportRepository? support,
  SafetyRepository? safety,
  PushService? push,
  bool splashChoice = false,
  AppConfig? config,
  List<Override> overrides = const [],
}) => SessionResetHost(
  overrides: [
    splashHoldProvider.overrideWithValue(Duration.zero),
    splashChoiceProvider.overrideWithValue(splashChoice),
    appConfigProvider.overrideWithValue(config ?? AppConfig.mock),
    mockApiProvider.overrideWith(SeededMockApi.new),
    sessionStoreProvider.overrideWithValue(store),
    authRepositoryProvider.overrideWithValue(repo),
    homeRepositoryProvider.overrideWithValue(home ?? FakeHomeRepository()),
    customerPhotoRepositoryProvider.overrideWithValue(
      customerPhoto ?? FakeCustomerPhotoRepository(),
    ),
    catalogRepositoryProvider.overrideWithValue(
      catalog ?? FakeCatalogRepository(),
    ),
    scheduleRepositoryProvider.overrideWithValue(
      schedule ?? FakeScheduleRepository(),
    ),
    guidanceRepositoryProvider.overrideWithValue(
      guidance ?? FakeGuidanceRepository(),
    ),
    nowProvider.overrideWithValue(() => testNowMoved ?? testNow),
    notificationRepositoryProvider.overrideWithValue(
      notifications ?? FakeNotificationRepository(),
    ),
    supportRepositoryProvider.overrideWithValue(
      support ?? FakeSupportRepository(),
    ),
    safetyRepositoryProvider.overrideWithValue(
      safety ?? FakeSafetyRepository(),
    ),
    pushServiceProvider.overrideWithValue(push ?? FakePushService()),
    ...overrides,
  ],
  child: const SevaNestApp(),
);

void useTestPhone(WidgetTester t) {
  t.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// In-memory customer profile backend for widget tests (never shipped).
class FakeProfileRepository implements CustomerProfileRepository {
  FakeProfileRepository([this.stored]);
  CustomerProfile? stored;
  int createCalls = 0;
  int updateCalls = 0;
  Object? failNext;
  Future<void>? gate;

  Future<CustomerProfile> _write(String n, String e, String l) async {
    await gate;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
    return stored = CustomerProfile(
      name: n,
      email: e,
      preferredLanguage: l,
      mobile: stored?.mobile,
      verificationStatus: stored?.verificationStatus,
    );
  }

  @override
  Future<CustomerProfile> get() async {
    await gate;
    final s = stored;
    if (s == null) throw const NotFoundFailure();
    return s;
  }

  @override
  Future<CustomerProfile> create({
    required String name,
    required String email,
    required String preferredLanguage,
  }) {
    createCalls++;
    return _write(name, email, preferredLanguage);
  }

  @override
  Future<CustomerProfile> update({
    required String name,
    required String email,
    required String preferredLanguage,
  }) {
    updateCalls++;
    return _write(name, email, preferredLanguage);
  }
}

/// In-memory address backend for widget tests (never shipped).
class FakeAddressRepository implements AddressRepository {
  FakeAddressRepository([List<Address>? seed]) : items = [...?seed];
  List<Address> items;
  List<ServiceArea> areas = const [
    ServiceArea(id: 'a1', name: 'Madhapur', city: 'Hyderabad'),
    ServiceArea(id: 'a2', name: 'Gachibowli', city: 'Hyderabad'),
  ];
  int listCalls = 0;
  int createCalls = 0;
  int deleteCalls = 0;
  int defaultCalls = 0;
  AddressInput? lastInput;
  Object? failNext;
  Object? failList;
  Object? failAreas;

  PickedPhoto? uploadedPhoto;
  int removePhotoCalls = 0;
  Object? failPhoto;

  @override
  Future<void> uploadPhoto(String id, PickedPhoto photo) async {
    final f = failPhoto;
    if (f != null) throw f;
    uploadedPhoto = photo;
  }

  @override
  Future<void> removePhoto(String id) async => removePhotoCalls++;

  /// The backend's serviceability verdict on a newly created address.
  bool? createdServiceable;
  String? createdUnserviceableReason;

  /// What `resolveServiceArea` answers (null = no area matches).
  ServiceArea? resolved;
  var _seq = 100;

  void _maybeFail() {
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
  }

  @override
  Future<List<Address>> list() async {
    listCalls++;
    final f = failList;
    if (f != null) throw f;
    return [...items]..sort((a, b) => b.isDefault ? 1 : (a.isDefault ? -1 : 0));
  }

  @override
  Future<ServiceArea?> resolveServiceArea({
    double? latitude,
    double? longitude,
    String? name,
    String? city,
  }) async => resolved;

  Address _from(String id, AddressInput i) => Address(
    id: id,
    label: i.label,
    line2: i.line2,
    state: i.state,
    line: i.line,
    area: i.area,
    city: i.city,
    pincode: i.pincode,
    isDefault: i.isDefault,
    isServiceable: createdServiceable,
    unserviceableReason: createdUnserviceableReason,
  );

  @override
  Future<Address> create(AddressInput input) async {
    createCalls++;
    lastInput = input;
    _maybeFail();
    if (input.isDefault) {
      items = [
        for (final a in items)
          _from(
            a.id,
            AddressInput(
              line: a.line,
              area: a.area,
              city: a.city,
              pincode: a.pincode,
            ),
          ),
      ];
    }
    final a = _from('${_seq++}', input);
    items = [...items, a];
    return a;
  }

  @override
  Future<Address> update(String id, AddressInput input) async {
    lastInput = input;
    _maybeFail();
    final old = items.firstWhere((a) => a.id == id);
    final a = _from(
      id,
      AddressInput(
        line: input.line,
        area: input.area,
        city: input.city,
        pincode: input.pincode,
        isDefault: old.isDefault,
      ),
    );
    items = [for (final x in items) x.id == id ? a : x];
    return a;
  }

  @override
  Future<void> delete(String id) async {
    deleteCalls++;
    _maybeFail();
    items = items.where((a) => a.id != id).toList();
  }

  @override
  Future<void> setDefault(String id) async {
    defaultCalls++;
    _maybeFail();
    items = [
      for (final a in items)
        Address(
          id: a.id,
          line: a.line,
          area: a.area,
          city: a.city,
          pincode: a.pincode,
          isDefault: a.id == id,
        ),
    ];
  }

  @override
  Future<List<ServiceArea>> serviceAreas({String? city}) async {
    final f = failAreas;
    if (f != null) throw f;
    return areas;
  }
}

/// Instant Home aggregate for widget tests (no mock latency, so no pending timers).
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository([this.data = const HomeData()]);
  HomeData data;
  int fetchCalls = 0;
  Object? failNext;

  @override
  Future<HomeData> fetch() async {
    fetchCalls++;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
    return data;
  }
}

const _everyEngagement = [
  EngagementOption(EngagementType.fullTime),
  EngagementOption(EngagementType.partTime),
  EngagementOption(EngagementType.daily),
  EngagementOption(EngagementType.hourly),
  EngagementOption(EngagementType.liveIn),
];

/// Flow-test catalogue: every engagement for most services, Driver without Live-in. Independent of
/// the seeded mock catalogue, which follows the client's category table.
const flowCatalogue = [
  ServiceCategory(
    id: 'maid',
    name: 'Maid',
    description: 'Cleaning and chores',
    icon: Icons.cleaning_services_outlined,
    popular: true,
    engagements: _everyEngagement,
  ),
  ServiceCategory(
    id: 'cook',
    name: 'Cook',
    description: 'Meals and everyday cooking',
    icon: Icons.soup_kitchen_outlined,
    popular: true,
    engagements: _everyEngagement,
  ),
  ServiceCategory(
    id: 'driver',
    name: 'Driver',
    description: 'Car, school runs, errands',
    icon: Icons.directions_car_outlined,
    engagements: [
      EngagementOption(EngagementType.fullTime),
      EngagementOption(EngagementType.partTime),
      EngagementOption(EngagementType.daily),
      EngagementOption(EngagementType.hourly),
      EngagementOption(
        EngagementType.liveIn,
        unavailableReason: 'Not available for drivers',
      ),
    ],
  ),
  ServiceCategory(
    id: 'nanny',
    name: 'Nanny',
    description: 'Childcare at home',
    icon: Icons.child_care_outlined,
    engagements: _everyEngagement,
  ),
];

/// Instant catalogue for widget tests; [gate] holds the response, [failNext] throws once.
class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository([List<ServiceCategory>? seed])
    : items = seed ?? flowCatalogue;
  List<ServiceCategory> items;
  Object? failNext;
  Future<void>? gate;
  int calls = 0;

  @override
  Future<List<ServiceCategory>> categories() async {
    calls++;
    await gate;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
    return items;
  }
}

class FakeLocationService implements LocationService {
  LocationResult result = const LocationResult(LocationOutcome.denied);
  Future<void>? gate;
  int calls = 0;
  int settingsCalls = 0;
  int locationSettingsCalls = 0;

  @override
  Future<LocationResult> currentAddress() async {
    calls++;
    await gate;
    return result;
  }

  @override
  Future<void> openSettings() async => settingsCalls++;

  @override
  Future<void> openLocationSettings() async => locationSettingsCalls++;
}

/// Fixed "now" for date rules: Friday 9 Oct 2026, as in the design screens.
final testNow = DateTime(2026, 10, 9, 10);

/// Set by a test to let time pass while a screen is open; reset it in a tear-down.
DateTime? testNowMoved;

class FakeScheduleRepository implements ScheduleRepository {
  ScheduleConfig value = ScheduleConfig.fallback;
  Object? failNext;
  Future<void>? gate;
  int calls = 0;

  @override
  Future<ScheduleConfig> config() async {
    calls++;
    await gate;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
    return value;
  }
}

class FakeGuidanceRepository implements GuidanceRepository {
  Guidance? value;
  Object? failNext;
  Future<void>? gate;
  final queries = <GuidanceQuery>[];

  @override
  Future<Guidance> guidance(GuidanceQuery q) async {
    queries.add(q);
    await gate;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
    return value ??
        Guidance(
          min: q.engagement == EngagementType.hourly ? 100 : 6000,
          max: q.engagement == EngagementType.hourly ? 200 : 10000,
          period: q.engagement == EngagementType.hourly
              ? BudgetPeriod.hourly
              : BudgetPeriod.monthly,
          city: q.city,
          basis: 'Based on recent bookings',
        );
  }
}

/// Profile setup: opens the "Add your home address" card, fills the sheet and saves it (nothing is
/// sent to the backend until Continue).
/// A valid 1x1 PNG, so the preview decodes.
final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Picks a (fake) home photo through the Gallery option of the chooser sheet.
Future<void> addHomePhoto(WidgetTester t) async {
  debugPickHomePhoto = (_) async => XFile.fromData(_onePixelPng);
  addTearDown(() => debugPickHomePhoto = null);
  await t.ensureVisible(find.byKey(const Key('home_photo_add')));
  await t.tap(find.byKey(const Key('home_photo_add')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('home_photo_gallery_option')));
  await t.pumpAndSettle();
}

Future<void> addHomeAddress(WidgetTester t) async {
  Future<void> enter(String key, String text) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.enterText(find.byKey(Key(key)), text);
    await t.pump();
  }

  await t.ensureVisible(find.byKey(const Key('profile_address_card')));
  await t.tap(find.byKey(const Key('profile_address_card')));
  await t.pumpAndSettle();
  await enter('address_line1_field', 'Flat 7B');
  await enter('address_line2_field', 'Lake View Apartments');
  await enter('address_city_field', 'Hyderabad');
  await t.ensureVisible(find.byKey(const Key('address_area_field')));
  await t.tap(find.byKey(const Key('address_area_field')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('area_option_Madhapur')));
  await t.pumpAndSettle();
  await enter('address_pincode_field', '500081');
  await addHomePhoto(t);
  await t.ensureVisible(find.byKey(const Key('address_save_btn')));
  await t.tap(find.byKey(const Key('address_save_btn')));
  await t.pumpAndSettle();
}

/// Instant, empty shortlist so Home's hearts never leave a mock-latency timer pending.
class FakeFavouritesRepository implements FavouritesRepository {
  final _ids = <String>{};

  @override
  Future<FavouritesPage> list({String? cursor}) async =>
      FavouritesPage([for (final id in _ids) FavouriteEntry(id, null)], null);

  @override
  Future<Set<String>> ids() async => {..._ids};

  @override
  Future<void> add(String workerId) async => _ids.add(workerId);

  @override
  Future<void> remove(String workerId) async => _ids.remove(workerId);
}

/// Instant in-memory photo backend for widget tests (never shipped).
class FakeCustomerPhotoRepository implements CustomerPhotoRepository {
  ProfilePhoto? stored;
  int uploads = 0;
  int removals = 0;
  bool failRemove = false;

  @override
  bool get canRemove => true;

  @override
  Future<ProfilePhoto?> current() async => stored;

  @override
  Future<void> upload(PickedPhoto photo) async {
    uploads++;
    stored = ProfilePhoto(bytes: photo.bytes);
  }

  @override
  Future<void> remove() async {
    if (failRemove) throw Exception('remove failed');
    removals++;
    stored = null;
  }
}

/// Test default: the seeded mock repositories behave like a returning customer (the app itself
/// defaults to a new one and never ships these records).
class SeededMockApi extends MockApiNotifier {
  @override
  MockApiState build() => const MockApiState(returningUser: true);
}

/// Seeded in-memory shortlist for tests that open the shortlist without their own fake.
Override mockFavouritesOverride() => favouritesRepositoryProvider.overrideWith(
  (ref) => FavouritesRepositoryMock(() => ref.read(mockApiProvider)),
);
