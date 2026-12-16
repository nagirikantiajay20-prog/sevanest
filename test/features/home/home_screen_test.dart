// WIDGET tests: real app + router + Home, with fake repositories (docs/modules/03 HOME-01..10).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';
import 'package:sevanest_customer/features/favourites/presentation/providers/favourites_providers.dart';
import 'package:sevanest_customer/features/home/domain/home_data.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/home/presentation/screens/home_screen.dart';
import 'package:sevanest_customer/features/service_discovery/data/catalog_repository_mock.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';

import '../../helpers/fakes.dart';

const _addr = Address(
  id: 'h1',
  line: 'Flat 402',
  area: 'Madhapur',
  city: 'Hyderabad',
  pincode: '500081',
  isDefault: true,
);

final _returning = HomeData(
  activeBooking: const ActiveBookingSummary(
    id: 'bk_2048',
    reference: 'SN-2048',
    workerName: 'Lakshmi Devi',
    service: 'Cook',
    engagement: 'Full-time',
    startLabel: 'From 8 Oct',
    stage: BookingStage.trial,
  ),
  upcomingInterview: UpcomingInterview(
    id: 'iv_301',
    workerName: 'Sunita R.',
    startsAt: DateTime.now().add(const Duration(days: 1)),
  ),
  shortlist: const [
    ShortlistPreview(workerId: 'w_1', name: 'Anita K.', service: 'Cook'),
  ],
  unreadCount: 3,
);

const _elderCta = 'Find a helper';

/// Only `list` is used by Home.
class _Bookings implements BookingRepository {
  List<Booking> items = const [];
  Object? fail;
  Completer<void>? gate;

  @override
  Future<BookingPage> list({String? cursor}) async {
    await gate?.future;
    final f = fail;
    if (f != null) throw f;
    return BookingPage(items, null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeHomeRepository home;
  late FakeAddressRepository addresses;
  late _Bookings bookings;

  setUp(() => bookings = _Bookings());

  Future<ProviderContainer> launch(
    WidgetTester t, {
    HomeData? data,
    List<Address> addrs = const [_addr],
    CatalogRepository? catalog,
    bool settle = true,
  }) async {
    useTestPhone(t);
    home = FakeHomeRepository(data ?? _returning);
    addresses = FakeAddressRepository(addrs);
    final auth = FakeAuthRepository()..onProfile = () async => true;
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore((access: 'a', refresh: 'r')),
        repo: auth,
        home: home,
        catalog: catalog,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(bookings),
          addressRepositoryProvider.overrideWithValue(addresses),
          favouritesRepositoryProvider.overrideWithValue(
            FakeFavouritesRepository(),
          ),
          customerProfileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(
              const CustomerProfile(
                name: 'Priya Sharma',
                email: 'p@x.in',
                preferredLanguage: 'en',
              ),
            ),
          ),
        ],
      ),
    );
    if (settle) {
      await t.pumpAndSettle();
    } else {
      // The skeleton animates forever, so step through the splash by hand.
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
    return ProviderScope.containerOf(t.element(find.byType(HomeScreen)));
  }

  String location(WidgetTester t) => GoRouter.of(
    t.element(find.byType(Scaffold).first),
  ).routerDelegate.currentConfiguration.last.matchedLocation;

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pump();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  group('header', () {
    testWidgets('greets by first name and shows the default address', (
      t,
    ) async {
      await launch(t);
      expect(find.text('Namaste, Priya'), findsOneWidget);
      expect(find.text('Madhapur, Hyderabad'), findsOneWidget);
    });

    testWidgets('HOME-05 bell shows unread and opens notifications', (t) async {
      await launch(t);
      expect(find.byKey(const Key('home_bell_badge')), findsOneWidget);
      await tapKey(t, 'home_bell_btn');
      expect(location(t), '/notifications');
    });

    testWidgets('no unread -> no badge', (t) async {
      await launch(t, data: const HomeData());
      expect(find.byKey(const Key('home_bell_badge')), findsNothing);
    });

    testWidgets('address chip opens the picker; the choice is kept', (t) async {
      const other = Address(
        id: 'o1',
        line: 'Plot 18',
        area: 'Gachibowli',
        city: 'Hyderabad',
        pincode: '500032',
      );
      final c = await launch(t, addrs: const [_addr, other]);
      await tapKey(t, 'home_address_chip');
      expect(location(t), '/addresses');
      await t.tap(find.byKey(const Key('address_card_o1')));
      await t.pumpAndSettle();
      expect(find.text('Gachibowli, Hyderabad'), findsOneWidget);
      expect(c.read(selectedAddressProvider)?.id, 'o1');
    });

    testWidgets('HOME-07 no address -> banner -> address form', (t) async {
      await launch(t, addrs: const []);
      expect(find.text('Add an address to find workers'), findsOneWidget);
      await tapKey(t, 'home_add_address_btn');
      expect(location(t), '/addresses/new');
    });

    testWidgets('View all (activity) switches to the Bookings tab', (t) async {
      await launch(t);
      await tapKey(t, 'home_view_bookings_btn');
      expect(location(t), '/bookings');
    });

    testWidgets('See all opens the service step with a fresh draft', (t) async {
      await launch(t);
      await tapKey(t, 'home_see_all_btn');
      expect(location(t), '/discover/category');
    });
  });

  group('start hiring', () {
    testWidgets(
      'HOME-02 Find CTA resets the draft and opens the service step',
      (t) async {
        final c = await launch(t);
        c.read(requirementDraftProvider.notifier).startWithService('driver');
        await tapKey(t, 'home_find_worker_btn');
        expect(location(t), '/discover/category');
        expect(c.read(requirementDraftProvider).serviceId, isNull);
      },
    );

    testWidgets('HOME-03 service tile presets the draft and skips ahead', (
      t,
    ) async {
      final c = await launch(t);
      await tapKey(t, 'home_category_tile_cook');
      expect(location(t), '/discover/engagement');
      expect(c.read(requirementDraftProvider).serviceId, 'cook');
    });

    Future<void> tapPromo(WidgetTester t, int page, String cta) async {
      final carousel = find.byKey(const Key('home_promo_carousel'));
      await t.scrollUntilVisible(
        carousel,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      t.widget<PageView>(carousel).controller!.jumpToPage(page);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(cta));
      await t.pumpAndSettle();
      await t.tap(find.text(cta));
      await t.pumpAndSettle();
    }

    testWidgets(
      'BUG-CUST-015 Babysitter card opens step 2; Back keeps the selection',
      (t) async {
        final c = await launch(
          t,
          catalog: FakeCatalogRepository(CatalogRepositoryMock.categories_),
        );
        await tapPromo(t, 4, 'Find a babysitter');
        expect(location(t), '/discover/engagement');
        expect(c.read(requirementDraftProvider).serviceId, 'babysitter');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(location(t), '/discover/category');
        expect(c.read(requirementDraftProvider).serviceId, 'babysitter');
        expect(find.text('Continue with Babysitter'), findsOneWidget);
        await tapKey(t, 'discover_category_tile_cook');
        expect(c.read(requirementDraftProvider).serviceId, 'cook');
      },
    );

    testWidgets('BUG-CUST-015 card matches a live backend category code', (
      t,
    ) async {
      final c = await launch(
        t,
        catalog: FakeCatalogRepository([
          const ServiceCategory(
            id: 'ELDERLY_CARE',
            name: 'Elderly Care Helper',
            description: '',
            icon: Icons.volunteer_activism_outlined,
            engagements: [EngagementOption(EngagementType.shift)],
          ),
        ]),
      );
      await tapPromo(t, 5, _elderCta);
      expect(location(t), '/discover/engagement');
      expect(c.read(requirementDraftProvider).serviceId, 'ELDERLY_CARE');
    });

    testWidgets('BUG-CUST-015 unavailable card service falls back to step 1', (
      t,
    ) async {
      final c = await launch(
        t,
        catalog: FakeCatalogRepository([flowCatalogue.first]),
      );
      await tapPromo(t, 4, 'Find a babysitter');
      expect(location(t), '/discover/category');
      expect(c.read(requirementDraftProvider).serviceId, isNull);
    });

    testWidgets('HOME-01 new user: onboarding only, CTA starts a fresh draft', (
      t,
    ) async {
      final c = await launch(t, data: const HomeData());
      expect(find.text('No bookings yet'), findsOneWidget);
      expect(find.text('Your activity'), findsNothing);
      await tapKey(t, 'home_onboarding_cta');
      expect(location(t), '/discover/category');
      expect(c.read(requirementDraftProvider).serviceId, isNull);
    });
  });

  group('BUG-004 first-booking prompt', () {
    const past = Booking(
      id: 'bk_old',
      status: BookingStatus.completed,
      actions: {BookingAction.rebook},
    );

    testWidgets('past bookings only: no first-booking prompt', (t) async {
      bookings.items = const [past];
      await launch(t, data: const HomeData());
      expect(find.text('No bookings yet'), findsNothing);
      expect(find.byKey(const Key('home_onboarding_cta')), findsNothing);
      expect(find.byKey(const Key('home_find_worker_btn')), findsOneWidget);
      expect(find.text('Your activity'), findsNothing);
    });

    testWidgets('active booking: activity card, no prompt', (t) async {
      await launch(t);
      expect(find.text('Your activity'), findsOneWidget);
      expect(find.text('Lakshmi Devi'), findsOneWidget);
      expect(find.text('No bookings yet'), findsNothing);
    });

    testWidgets('bookings still loading: no prompt yet', (t) async {
      bookings.gate = Completer<void>();
      await launch(t, data: const HomeData(), settle: false);
      expect(find.text('No bookings yet'), findsNothing);
      bookings.gate!.complete();
      await t.pumpAndSettle();
      expect(find.text('No bookings yet'), findsOneWidget);
    });

    testWidgets('bookings failed: error with retry, not the prompt', (t) async {
      bookings.fail = const ServerFailure();
      await launch(t, data: const HomeData());
      expect(find.text('No bookings yet'), findsNothing);
      expect(find.text("We couldn't load your home"), findsOneWidget);
      bookings.fail = null;
      await tapKey(t, 'home_retry_btn');
      expect(find.text('No bookings yet'), findsOneWidget);
    });
  });

  group('returning user', () {
    testWidgets('HOME-04 booking card opens that booking', (t) async {
      await launch(t);
      expect(find.text('Lakshmi Devi'), findsOneWidget);
      expect(find.text('Booking #SN-2048'), findsOneWidget);
      await tapKey(t, 'home_view_booking_btn');
      expect(location(t), '/bookings/bk_2048');
      // The real detail screen loads; let its request finish.
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
    });

    testWidgets('interview card opens that interview', (t) async {
      await launch(t);
      expect(find.text('Interview with Sunita R.'), findsOneWidget);
      await tapKey(t, 'home_interview_card');
      expect(location(t), '/interviews/iv_301');
      // The real detail screen now loads; let its request finish.
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
    });

    testWidgets('sections the backend omits are hidden (no placeholders)', (
      t,
    ) async {
      await launch(
        t,
        data: const HomeData(
          shortlist: [
            ShortlistPreview(
              workerId: 'w_1',
              name: 'Anita K.',
              service: 'Cook',
            ),
          ],
        ),
      );
      expect(find.text('Your activity'), findsNothing);
      expect(find.text('Your shortlist'), findsOneWidget);
    });

    testWidgets('shortlist worker opens detail; View shortlist switches tab', (
      t,
    ) async {
      await launch(t);
      await tapKey(t, 'home_fav_worker_w_1');
      expect(location(t), '/workers/w_1');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await tapKey(t, 'home_view_favs_btn');
      expect(location(t), '/favourites');
    });

    testWidgets('support shortcut opens support', (t) async {
      await launch(t);
      await tapKey(t, 'home_support_btn');
      expect(location(t), '/support');
    });
  });

  group('states', () {
    testWidgets('loading skeleton, then content', (t) async {
      useTestPhone(t);
      home = FakeHomeRepository(_returning);
      final auth = FakeAuthRepository()..onProfile = () async => true;
      await t.pumpWidget(
        testRootApp(
          store: InMemorySessionStore((access: 'a', refresh: 'r')),
          repo: auth,
          home: home,
          overrides: [
            addressRepositoryProvider.overrideWithValue(
              FakeAddressRepository(const [_addr]),
            ),
            favouritesRepositoryProvider.overrideWithValue(
              FakeFavouritesRepository(),
            ),
            customerProfileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
          ],
        ),
      );
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      await t.pumpAndSettle();
      expect(find.text('Your activity'), findsOneWidget);
    });

    testWidgets('HOME-06 error -> Try again recovers', (t) async {
      useTestPhone(t);
      home = FakeHomeRepository(_returning)..failNext = const ServerFailure();
      final auth = FakeAuthRepository()..onProfile = () async => true;
      await t.pumpWidget(
        testRootApp(
          store: InMemorySessionStore((access: 'a', refresh: 'r')),
          repo: auth,
          home: home,
          overrides: [
            addressRepositoryProvider.overrideWithValue(
              FakeAddressRepository(const [_addr]),
            ),
            favouritesRepositoryProvider.overrideWithValue(
              FakeFavouritesRepository(),
            ),
            customerProfileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      expect(find.text("We couldn't load your home"), findsOneWidget);
      // The CTA stays usable.
      expect(find.byKey(const Key('home_find_worker_btn')), findsOneWidget);
      await tapKey(t, 'home_retry_btn');
      expect(home.fetchCalls, 2);
      expect(find.text('Your activity'), findsOneWidget);
    });

    testWidgets(
      'offline: banner over saved info, CTA disabled, Retry refetches',
      (t) async {
        await launch(t, data: _returning.asCached());
        expect(
          find.text("You're offline. Showing saved info."),
          findsOneWidget,
        );
        expect(find.text('Lakshmi Devi'), findsOneWidget);
        await tapKey(t, 'home_find_worker_btn');
        expect(location(t), '/home'); // disabled
        home.data = _returning;
        await tapKey(t, 'home_offline_retry');
        expect(find.text("You're offline. Showing saved info."), findsNothing);
      },
    );

    testWidgets('HOME-10 pull to refresh refetches', (t) async {
      await launch(t);
      expect(home.fetchCalls, 1);
      await t.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
      await t.pumpAndSettle();
      expect(home.fetchCalls, 2);
    });

    testWidgets(
      'non-Hyderabad address shows informational availability notice without blocking Home',
      (t) async {
        const kurnool = Address(
          id: 'k1',
          line: '12 Main Road',
          line2: 'C Camp',
          area: 'C Camp',
          city: 'Kurnool',
          state: 'Andhra Pradesh',
          pincode: '518002',
          isDefault: true,
        );
        await launch(t, addrs: const [kurnool]);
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
        // Banner sits at the top of Home without hiding/disabling services or exploration.
        expect(
          t
              .getTopLeft(
                find.byKey(const Key('home_service_availability_banner')),
              )
              .dy,
          lessThan(
            t.getTopLeft(find.byKey(const Key('home_category_tile_cook'))).dy,
          ),
        );
        expect(find.byKey(const Key('home_find_worker_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('home_category_tile_cook')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('home_support_btn')), findsOneWidget);
        await tapKey(t, 'home_category_tile_cook');
        expect(location(t), '/discover/engagement');
        GoRouter.of(t.element(find.byType(Scaffold).last)).go('/home');
        await t.pumpAndSettle();
        await tapKey(t, 'home_support_btn');
        expect(location(t), '/support');
      },
    );

    testWidgets(
      'Hyderabad address hides non-Hyderabad availability notice; switching shows/hides it',
      (t) async {
        const kurnool = Address(
          id: 'k1',
          line: '12 Main Road',
          area: 'C Camp',
          city: 'Kurnool',
          pincode: '518002',
        );
        await launch(t, addrs: const [_addr, kurnool]);
        expect(
          find.byKey(const Key('home_service_availability_banner')),
          findsNothing,
        );
        // Pick non-Hyderabad address from top chip -> banner appears.
        await tapKey(t, 'home_address_chip');
        await tapKey(t, 'address_card_k1');
        expect(
          find.byKey(const Key('home_service_availability_banner')),
          findsOneWidget,
        );
        // Switch back to Hyderabad -> banner hides.
        await tapKey(t, 'home_address_chip');
        await tapKey(t, 'address_card_h1');
        expect(
          find.byKey(const Key('home_service_availability_banner')),
          findsNothing,
        );
      },
    );
  });

  group('navigation shell', () {
    testWidgets('HOME-09 back on another tab returns to Home', (t) async {
      await launch(t);
      await t.tap(find.byKey(const Key('nav_bookings')));
      await t.pumpAndSettle();
      // The Bookings tab loads its list; let that request finish.
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home_find_worker_btn')), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home_find_worker_btn')), findsOneWidget);
    });
  });
}
