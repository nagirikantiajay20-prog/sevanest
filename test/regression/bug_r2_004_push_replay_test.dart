// BUG-R2-004 / R2-AUTH-011: a notification tap already acted on must not navigate again after
// logout, on the same account or another one. Real app and router, fake push provider.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/session/auth_state.dart';
import 'package:sevanest_customer/features/authentication/presentation/providers/auth_providers.dart';
import 'package:sevanest_customer/features/notifications/domain/push_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fakes.dart';
import '../helpers/notification_fakes.dart';

/// Behaves like firebase_messaging on Android: after a tap from the background the native side
/// still holds the message, and `getInitialMessage()` hands it out again to later callers.
class _ReplayingPush extends FakePushService {
  _ReplayingPush() : super(state: PushPermission.granted);

  PushMessage? held;
  var initialCalls = 0;

  void backgroundTap(PushMessage m) {
    held = m;
    opened.add(m);
  }

  @override
  Future<PushMessage?> initialMessage() async {
    initialCalls++;
    return held;
  }
}

const _booking = 'bk_2100';
PushMessage _msg(String id) =>
    PushMessage(id: id, data: const {'type': 'booking', 'id': _booking});

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  }
  await t.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late _ReplayingPush push;
  setUp(() => push = _ReplayingPush());

  Future<void> start(WidgetTester t, {bool signedIn = true}) async {
    useTestPhone(t);
    await t.pumpWidget(
      testRootApp(
        store: InMemorySessionStore(
          signedIn ? (access: 'a', refresh: 'r') : null,
        ),
        repo: FakeAuthRepository(),
        push: push,
      ),
    );
    await settle(t);
  }

  Element page(WidgetTester t) => t.element(find.byType(Scaffold).first);
  ProviderContainer box(WidgetTester t) => ProviderScope.containerOf(page(t));
  String where(WidgetTester t) => GoRouter.of(
    page(t),
  ).routerDelegate.currentConfiguration.last.matchedLocation;

  Future<void> logout(WidgetTester t) async {
    await t.runAsync(() => box(t).read(logoutProvider)());
    await settle(t);
    expect(where(t), '/login');
  }

  Future<void> login(WidgetTester t, {bool complete = true}) async {
    final c = box(t);
    c.read(profileCompleteProvider.notifier).set(complete);
    await t.runAsync(
      () => c.read(authProvider.notifier).signIn(access: 'a2', refresh: 'r2'),
    );
    await settle(t);
  }

  testWidgets('a background tap opens the booking once', (t) async {
    await start(t);
    push.backgroundTap(_msg('m1'));
    await settle(t);
    expect(where(t), '/bookings/$_booking');
  });

  testWidgets('two sign-ins after the tap both land on Home, no replay', (
    t,
  ) async {
    await start(t);
    push.backgroundTap(_msg('m1'));
    await settle(t);

    // Same account.
    await logout(t);
    await login(t);
    expect(where(t), '/home');

    // Another account.
    await logout(t);
    await login(t);
    expect(where(t), '/home');
    expect(
      push.initialCalls,
      1,
    ); // the launch notification is read once per run
  });

  testWidgets('a launch notification is not replayed by a session reset', (
    t,
  ) async {
    push.held = _msg('m1');
    await start(t);
    expect(where(t), '/bookings/$_booking');
    await logout(t);
    await login(t);
    expect(where(t), '/home');
  });

  testWidgets('the same delivery arriving again does not navigate', (t) async {
    await start(t);
    push.backgroundTap(_msg('m1'));
    await settle(t);
    await logout(t);
    await login(t);
    push.opened.add(_msg('m1'));
    await settle(t);
    expect(where(t), '/home');
  });

  testWidgets('a new notification for the same booking still opens it', (
    t,
  ) async {
    await start(t);
    push.backgroundTap(_msg('m1'));
    await settle(t);
    await logout(t);
    await login(t);
    push.opened.add(_msg('m2'));
    await settle(t);
    expect(where(t), '/bookings/$_booking');
  });

  testWidgets('a tap while signed out opens after sign-in', (t) async {
    await start(t, signedIn: false);
    push.opened.add(_msg('m1'));
    await settle(t);
    expect(where(t), '/login');
    await login(t);
    expect(where(t), '/bookings/$_booking');
  });

  testWidgets('a target still waiting when the session expires is dropped', (
    t,
  ) async {
    await start(t);
    final c = box(t);
    // Profile not complete yet: the target has to wait.
    c.read(profileCompleteProvider.notifier).set(false);
    await settle(t);
    push.opened.add(_msg('m1'));
    await settle(t);
    // Expired session: signed out without the logout reset.
    await t.runAsync(() => c.read(authProvider.notifier).signOut());
    await settle(t);
    await login(t);
    expect(where(t), '/home');
  });

  testWidgets('a navigation scheduled before logout does not run afterwards', (
    t,
  ) async {
    await start(t);
    final c = box(t);
    push.opened.add(_msg('m1'));
    await t.idle(); // delivered and scheduled, frame not yet drawn
    await t.runAsync(() => c.read(authProvider.notifier).signOut());
    await login(t);
    expect(where(t), '/home');
  });

  testWidgets('profile setup still comes first, then the target', (t) async {
    await start(t, signedIn: false);
    push.opened.add(_msg('m1'));
    await settle(t);
    await login(t, complete: false);
    expect(where(t), '/profile/setup');
    box(t).read(profileCompleteProvider.notifier).set(true);
    await settle(t);
    expect(where(t), '/bookings/$_booking');
  });
}
