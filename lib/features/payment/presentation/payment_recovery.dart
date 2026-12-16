import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/app_router.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/core/session/auth_state.dart';
import 'package:sevanest_customer/core/widgets/offline_banner.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_flow.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_providers.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// App-kill / resume recovery (module 09): if a payment id is stored, read the payment. A settled
/// one is cleared, the booking and lists are refreshed, and the customer is told; one still being
/// confirmed gets a "View" shortcut to its payment screen. Sits above the router. That "still
/// confirming" message is removed as soon as its payment is settled (BUG-R2-003).
class PaymentRecoveryHost extends ConsumerStatefulWidget {
  const PaymentRecoveryHost({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<PaymentRecoveryHost> createState() => _State();
}

/// The "still confirming" snackbar on screen or queued, and the payment it speaks about.
class _PendingNotice {
  _PendingNotice(this.paymentId);
  final String paymentId;
  var visible = false;
  var obsolete = false;
}

class _State extends ConsumerState<PaymentRecoveryHost>
    with WidgetsBindingObserver {
  bool _running = false;
  _PendingNotice? _notice;
  ScaffoldMessengerState? _messenger;
  GoRouter? _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final router = ref.read(appRouterProvider);
    _router = router;
    router.routerDelegate.addListener(_recheckNotice);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_recover()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_recheckNotice);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_recover());
  }

  /// Takes down that message only; any other snackbar stays.
  void _dismiss(String paymentId) {
    final n = _notice;
    if (n == null || n.paymentId != paymentId) return;
    n.obsolete = true;
    // Still queued: it is taken down the moment it appears.
    if (n.visible) _messenger?.hideCurrentSnackBar();
  }

  /// Moving around while the message is up: it may have been settled elsewhere (webhook), and it
  /// must not follow the customer onto the success screen or the receipt.
  void _recheckNotice() {
    final n = _notice;
    if (n == null || n.obsolete) return;
    unawaited(() async {
      try {
        final p = await ref.read(paymentRepositoryProvider).get(n.paymentId);
        if (!mounted || !p.isSettled) return;
        _dismiss(p.id);
        ref.invalidate(unconfirmedPaymentProvider);
      } on Object {
        // unreadable: it stays, as the payment is still unresolved as far as we know
      }
    }());
  }

  /// The payment screen drives its own payment. A pushed route does not change the router's
  /// `uri`, so the location of the page on top is read.
  bool _onPaymentScreen(GoRouter router) {
    final config = router.routerDelegate.currentConfiguration;
    return config.isNotEmpty &&
        config.last.matchedLocation.startsWith('/payments/');
  }

  Future<void> _recover() async {
    if (_running) return;
    _running = true;
    try {
      // Nothing to read without a signed-in customer.
      if (ref.read(authProvider) != AuthStatus.authenticated) return;
      final store = ref.read(pendingPaymentStoreProvider);
      final id = await store.read();
      if (id == null || !mounted) return;
      // A payment screen that is open on this payment is already driving it.
      final router = ref.read(appRouterProvider);
      if (_onPaymentScreen(router)) return;
      final Payment p;
      try {
        p = await ref.read(paymentRepositoryProvider).get(id);
      } on Object {
        return; // try again on the next resume; the id stays stored
      }
      // The answer took time: the session, the screen or the payment may have moved on.
      if (!mounted || ref.read(authProvider) != AuthStatus.authenticated) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      final messenger = _messenger = ScaffoldMessenger.of(context);
      if (p.isSettled || p.status == PaymentStatus.created) {
        _dismiss(p.id);
        await store.clearFor(p.id);
        ref
          ..invalidate(unconfirmedPaymentProvider)
          ..invalidate(bookingListProvider)
          ..invalidate(homeProvider)
          ..invalidate(transactionListProvider)
          ..invalidate(bookingProvider(p.bookingId));
        // CREATED = opened but never paid; nothing to report.
        if (p.status == PaymentStatus.created) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                p.wasPaid ? l10n.payRecoveredPaid : l10n.payRecoveredFailed,
              ),
              action: SnackBarAction(
                label: l10n.payRecoveredView,
                onPressed: () => router.push(
                  Routes.path(Routes.bookingDetail, {'id': p.bookingId}),
                ),
              ),
            ),
          );
      } else {
        // Settled (record cleared) while this read was out, or the screen now shows it.
        if (await store.read() != id) return;
        if (!mounted || _onPaymentScreen(router)) return;
        final notice = _PendingNotice(p.id);
        _notice?.obsolete = true;
        messenger.hideCurrentSnackBar();
        _notice = notice;
        final shown = messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.payRecoveredPending),
            onVisible: () {
              notice.visible = true;
              if (notice.obsolete) messenger.hideCurrentSnackBar();
            },
            action: SnackBarAction(
              label: l10n.payRecoveredView,
              onPressed: () =>
                  router.push(Routes.path(Routes.payment, {'id': p.id})),
            ),
          ),
        );
        unawaited(
          shown.closed.then((_) {
            notice.visible = false;
            if (identical(_notice, notice)) _notice = null;
          }),
        );
      }
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // The first check may run before the session is restored: look again once signed in.
    ref
      // Keeps the payment flow (its connectivity and resume hooks) alive between screens.
      ..listen(paymentFlowProvider, (_, s) {
        final id = s.payment?.id;
        if (id != null &&
            (s.phase == PayPhase.success || s.phase == PayPhase.failed)) {
          _dismiss(id);
        }
      })
      ..listen(authProvider, (_, s) {
        if (s == AuthStatus.authenticated) {
          unawaited(_recover());
        } else if (_notice case final n?) {
          // Session expired: the message is not the next customer's.
          _dismiss(n.paymentId);
        }
      })
      // Connection back: look at an unresolved payment again (never pays again by itself).
      ..listen(onlineProvider, (prev, next) {
        if (prev?.value == false && next.value == true) unawaited(_recover());
      });
    return widget.child;
  }
}
