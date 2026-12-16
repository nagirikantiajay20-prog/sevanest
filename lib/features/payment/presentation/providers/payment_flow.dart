import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/analytics/telemetry.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/session/auth_state.dart';
import 'package:sevanest_customer/core/widgets/offline_banner.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';
import 'package:sevanest_customer/features/payment/presentation/providers/payment_providers.dart';
import 'package:uuid/uuid.dart';

enum PayPhase {
  loading,
  loadFailed,
  ready,
  paying,
  verifying,
  success,
  failed,
  pending,
  notPayable,
}

/// Calls [onResume] whenever the app returns to the foreground.
class _ResumeObserver with WidgetsBindingObserver {
  _ResumeObserver(this.onResume);
  final VoidCallback onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResume();
  }
}

/// One-shot message for the screen to show (and clear).
enum PayNotice { cancelled, offline }

/// A booking counts as confirmed only when the backend says so. Payment status and booking
/// status are separate: a SUCCEEDED payment can sit beside a booking that is not confirmed yet.
bool bookingIsConfirmed(BookingStatus? s) =>
    s == BookingStatus.confirmed || s == BookingStatus.active;

class PaymentFlowState {
  const PaymentFlowState({
    this.phase = PayPhase.loading,
    this.payment,
    this.failure,
    this.offline = false,
    this.resumed = false,
    this.bookingStatus,
    this.notice,
    this.bookingId,
    this.reconciled = false,
  });

  final PayPhase phase;
  final Payment? payment;

  /// Why the payment could not be loaded ([PayPhase.loadFailed]).
  final Object? failure;

  /// The last status read failed for lack of a connection: the payment is not judged, only unread.
  final bool offline;

  /// Opened again after the checkout may have been paid: reads "confirming", offers Pay again.
  final bool resumed;

  /// The booking as the backend reports it after a payment; null until read.
  final BookingStatus? bookingStatus;
  final PayNotice? notice;
  final String? bookingId;

  /// The unresolved payment has been looked at again (a manual check, or the first automatic
  /// checks) and is still unpaid. Until then paying again is not offered.
  final bool reconciled;

  /// The checkout may be opened again on the same order: its earlier result was never seen, the
  /// gateway did not report it paid, and the checkout for this payment is at hand.
  bool get canPayAgain =>
      phase == PayPhase.pending &&
      resumed &&
      reconciled &&
      (payment?.canPay ?? false);

  PaymentFlowState copyWith({
    PayPhase? phase,
    Payment? payment,
    Object? failure,
    bool clearFailure = false,
    bool? offline,
    bool? resumed,
    BookingStatus? bookingStatus,
    bool clearBooking = false,
    PayNotice? notice,
    bool clearNotice = false,
    String? bookingId,
    bool? reconciled,
  }) => PaymentFlowState(
    phase: phase ?? this.phase,
    payment: payment ?? this.payment,
    failure: clearFailure ? null : failure ?? this.failure,
    offline: offline ?? this.offline,
    resumed: resumed ?? this.resumed,
    bookingStatus: clearBooking ? null : bookingStatus ?? this.bookingStatus,
    notice: clearNotice ? null : notice ?? this.notice,
    bookingId: bookingId ?? this.bookingId,
    reconciled: reconciled ?? this.reconciled,
  );
}

/// The one place that drives a payment: create/resume, open the gateway, verify with the backend,
/// poll while unresolved, recover after the app was closed, and read the booking separately.
/// Screens only show [PaymentFlowState] and forward taps.
///
/// Riverpod pauses a provider nobody listens to, and with it the connectivity listener below, so
/// [PaymentRecoveryHost] keeps this provider listened to for the life of the app.
///
/// Rules it keeps: the backend decides (the SDK answer is a hint); a timeout, a lost connection or
/// a local timer never means "failed"; an unresolved payment is never paid again on its own; one
/// request of each kind at a time; every timer is cancelled on settle and on dispose.
class PaymentFlow extends Notifier<PaymentFlowState> {
  static const _uuid = Uuid();

  String? _paymentId;
  bool _fresh = true;
  String? _startKey; // reused while the outcome of a start is unknown
  String? _verifyKey; // reused for every re-send of the same SDK payload
  PaymentPaid?
  _unverified; // in memory only; the backend webhook covers a killed app
  String? _unverifiedId; // the payment [_unverified] belongs to
  /// Payments the gateway reported paid and the backend has not settled: never payable again.
  final _reportedPaid = <String>{};

  /// Payments as `POST /payments` gave them: `GET` and `/verify` answer without `checkout`.
  final _checkouts = <String, Payment>{};
  final _reacquireKeys = <String, String>{};
  bool _reconcileFirst =
      false; // after "pay again" or a cancel: read the status before the checkout

  /// A checkout was closed as cancelled: the Pay button is back, but the payment is still looked
  /// at for a while, because the gateway may have taken the money all the same.
  bool _watching = false;

  /// Bumped by every new attempt; an answer that belongs to an earlier one is dropped.
  int _generation = 0;
  bool _confirming = false; // the SDK reported a payment: never "can pay" again
  bool _restarted = false;
  bool _busy = false; // a start / gateway / verify is running
  int? _checking; // the generation a status read is running for
  bool _disposed = false;
  int _pollIndex = 0;
  Timer? _timer;

  @override
  PaymentFlowState build() {
    final life = _ResumeObserver(_wake);
    WidgetsBinding.instance.addObserver(life);
    ref
      ..onDispose(() {
        _disposed = true;
        _timer?.cancel();
        WidgetsBinding.instance.removeObserver(life);
      })
      ..listen(onlineProvider, (prev, next) {
        if (prev?.value == false && next.value == true) _wake();
      })
      // Nothing of one customer's payment is held for the next one.
      ..listen(authProvider, (_, next) {
        if (next == AuthStatus.unauthenticated) _forgetSession();
      });
    return const PaymentFlowState();
  }

  void _forgetSession() {
    _generation++;
    _timer?.cancel();
    _checkouts.clear();
    _reacquireKeys.clear();
    _reportedPaid.clear();
    _unverified = null;
    _unverifiedId = null;
    _verifyKey = null;
    _startKey = null;
    _paymentId = null;
    _confirming = false;
    _reconcileFirst = false;
    _watching = false;
    if (!_disposed) state = const PaymentFlowState();
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  /// Puts the checkout known for this payment back on a status-only answer.
  Payment _withCheckout(Payment p) {
    if (p.isSettled) {
      _checkouts.remove(p.id);
      _reportedPaid.remove(p.id);
      return p;
    }
    if (p.checkout != null) return _checkouts[p.id] = p;
    final known = _checkouts[p.id];
    return p.status == PaymentStatus.pending &&
            known != null &&
            known.sameOrder(p)
        ? p.withCheckout(known.checkout)
        : p;
  }

  /// The checkout of an open payment this run does not hold (app restarted, opened by its id):
  /// `POST /payments` returns the same open payment with it. Asked when the payment is opened and
  /// on Check again / resume / reconnect, never by the poll timer.
  Future<Payment> _reacquire(Payment p) async {
    try {
      final again = await _repo.start(
        p.bookingId,
        idempotencyKey: _reacquireKeys[p.bookingId] ??= _key(),
      );
      _reacquireKeys.remove(p.bookingId);
      return again.sameOrder(p) ? _withCheckout(again) : p;
    } on ConflictFailure {
      _reacquireKeys.remove(p.bookingId);
      return p; // the booking is no longer waiting for payment
    } on Object {
      return p; // unknown outcome: the same key is sent next time
    }
  }

  String _key() => _uuid.v4();

  PaymentRepository get _repo => ref.read(paymentRepositoryProvider);
  PendingPaymentStore get _store => ref.read(pendingPaymentStoreProvider);

  void _emit(PaymentFlowState s) {
    if (_disposed) return;
    state = s;
    ref.invalidate(unconfirmedPaymentProvider);
  }

  void clearNotice() {
    if (!_disposed && state.notice != null) {
      state = state.copyWith(clearNotice: true);
    }
  }

  /// Opens `/payments/new?bookingId=` ([paymentId] null) or an existing payment.
  Future<void> open({String? paymentId, String? bookingId}) async {
    // The gateway or a verification is running: keep that attempt.
    if (_busy) return;
    _timer?.cancel();
    _generation++;
    _paymentId = paymentId;
    _fresh = paymentId == null;
    _confirming = false;
    _restarted = false;
    _reconcileFirst = false;
    _watching = false;
    _emit(PaymentFlowState(bookingId: bookingId));
    await _load();
  }

  /// "Try again" on a load error.
  Future<void> reload() => _busy ? Future.value() : _load();

  /// "Try again" after the backend confirmed a failure: a new payment, with a new key.
  Future<void> retry() async {
    if (_busy || state.phase != PayPhase.failed) return;
    _generation++;
    _fresh = true;
    _startKey = null;
    _confirming = false;
    _restarted = false;
    _reconcileFirst = false;
    _unverified = null;
    _unverifiedId = null;
    _verifyKey = null;
    await _load();
  }

  Future<void> _load() async {
    _timer?.cancel();
    _emit(state.copyWith(phase: PayPhase.loading, clearFailure: true));
    _busy = true;
    final generation = _generation;
    try {
      final Payment p;
      if (_fresh) {
        final key = _startKey ??= _key();
        p = await _repo.start(state.bookingId ?? '', idempotencyKey: key);
        _startKey = null;
      } else {
        p = await _repo.get(_paymentId!);
      }
      _busy = false;
      if (_stale(generation)) return;
      await _show(p, mayReacquire: true);
    } on ConflictFailure catch (e) {
      _busy = false;
      _startKey = null;
      if (e.code == 'BOOKING_NOT_PAYABLE') {
        // Already paid, cancelled, or not at the payment step: show what the server holds now.
        refreshAfterPayment(ref, state.bookingId ?? '');
        _emit(state.copyWith(phase: PayPhase.notPayable));
      } else {
        _emit(state.copyWith(phase: PayPhase.loadFailed, failure: e));
      }
    } on Object catch (e) {
      _busy = false;
      // Unknown outcome (offline, timeout, 5xx): keep the key so a retry cannot double-create.
      if (e is ValidationFailure) _startKey = null;
      var bookingId = state.bookingId;
      if (!_fresh && (bookingId == null || bookingId.isEmpty)) {
        bookingId = await _store.readBookingId();
      }
      _emit(
        state.copyWith(
          phase: PayPhase.loadFailed,
          failure: e,
          offline: isOffline(e),
          bookingId: bookingId,
        ),
      );
    } finally {
      _busy = false;
    }
  }

  /// Puts a payment from the server on screen.
  Future<void> _show(Payment read, {bool mayReacquire = false}) async {
    if (_disposed) return;
    final generation = _generation;
    var p = _withCheckout(read);
    final reportedPaid =
        !p.isSettled &&
        (_reportedPaid.contains(p.id) || await _store.wasReportedPaid(p.id));
    if (_stale(generation)) return;
    if (reportedPaid) {
      _confirming = true;
    } else if (mayReacquire &&
        p.status == PaymentStatus.pending &&
        p.checkout == null) {
      p = await _reacquire(p);
      if (_stale(generation)) return;
    }
    _emit(
      state.copyWith(
        payment: p,
        bookingId: p.bookingId,
        offline: false,
        resumed: reportedPaid ? false : null,
      ),
    );
    if (p.wasPaid) {
      await _settle(p);
    } else if (p.status == PaymentStatus.failed) {
      _timer?.cancel();
      await _store.clearFor(p.id);
      if (_stale(generation)) return;
      _emit(state.copyWith(phase: PayPhase.failed));
    } else if (_confirming) {
      _unresolved();
    } else if (p.canPay) {
      // The checkout was opened earlier and its result never seen (back, app closed): the
      // customer may have paid. Confirm before offering the checkout again.
      final opened = await _store.read() == p.id;
      if (_stale(generation)) return;
      if (opened) {
        _confirming = true;
        _emit(state.copyWith(resumed: true));
        _unresolved();
      } else {
        _emit(state.copyWith(phase: PayPhase.ready));
      }
    } else if (p.status == PaymentStatus.created && !_restarted) {
      // The gateway order does not exist yet: `POST /payments` again makes it.
      _restarted = true;
      _fresh = true;
      await _load();
    } else {
      _unresolved();
    }
  }

  void _unresolved() {
    final wasPending = state.phase == PayPhase.pending;
    _watching = false;
    _emit(
      state.copyWith(
        phase: PayPhase.pending,
        reconciled: wasPending ? null : false,
      ),
    );
    if (!wasPending) _pollIndex = 0;
    _schedule();
  }

  Future<void> _settle(Payment p) async {
    final generation = _generation;
    _timer?.cancel();
    _watching = false;
    if (_unverifiedId == p.id) _unverified = null;
    await _store.clearFor(p.id);
    if (_disposed) return;
    telemetry.event(TelemetryEvent.paymentSuccess);
    final status = await _readBooking(p.bookingId);
    if (_disposed) return;
    refreshAfterPayment(ref, p.bookingId);
    if (_stale(generation)) return;
    _pollIndex = 0;
    _emit(state.copyWith(phase: PayPhase.success, bookingStatus: status));
    _schedule(); // keeps looking while the booking is not confirmed
  }

  Future<BookingStatus?> _readBooking(String id) async {
    try {
      return (await ref
              .read(bookingRepositoryProvider)
              .get(id)
              .timeout(const Duration(seconds: 8)))
          .status;
    } on Object {
      return null; // unknown, never "confirmed"
    }
  }

  /// A payment tap. Only from [PayPhase.ready]; the guard is synchronous, so a double tap pays once.
  Future<void> pay() async {
    var p = state.payment;
    if (_busy || p == null || state.phase != PayPhase.ready || !p.canPay) {
      return;
    }
    // Known to have no network: the checkout is not opened, so no attempt is recorded.
    if (ref.read(onlineProvider).value == false) {
      _emit(state.copyWith(notice: PayNotice.offline));
      return;
    }
    _busy = true;
    final generation = ++_generation;
    _timer?.cancel(); // no status read while the checkout is open
    _watching = false;
    try {
      _emit(state.copyWith(phase: PayPhase.paying));
      if (_reconcileFirst) {
        // The earlier attempt may have landed since: ask before opening the same order again.
        final read = await _read(p.id);
        if (_stale(generation)) return;
        if (read == null) {
          _confirming = true;
          _emit(
            state.copyWith(
              phase: PayPhase.pending,
              resumed: true,
              reconciled: false,
            ),
          );
          _pollIndex = 0;
          _schedule();
          return;
        }
        final fresh = _withCheckout(read);
        _reconcileFirst = false;
        if (!fresh.canPay) {
          await _show(fresh);
          return;
        }
        p = fresh;
      }
      final store = _store; // held: a logout during the checkout disposes `ref`
      await store.write(
        p.id,
        bookingId: p.bookingId,
        status: paymentStatusCode(p.status),
      );
      PaymentOutcome out;
      try {
        out = await ref.read(paymentServiceProvider).pay(p);
      } on Object {
        out = const PaymentSdkFailed();
      }
      if (out is PaymentPaid) await store.markReportedPaid(p.id);
      if (_stale(generation)) return; // signed out meanwhile
      switch (out) {
        case PaymentPaid():
          _confirming = true;
          _reportedPaid.add(p.id);
          _unverified = out;
          _unverifiedId = p.id;
          _verifyKey = _key();
          _emit(state.copyWith(phase: PayPhase.verifying, resumed: false));
          await _check();
        case PaymentCancelled():
          await _noPayment(p, cancelled: true);
        case PaymentSdkFailed():
          await _noPayment(p, cancelled: false);
      }
    } finally {
      _busy = false;
    }
  }

  /// Cancelled or failed inside the SDK (or the customer came back from a UPI app without a
  /// result): the server is still the judge, and a payment it cannot show is not "failed".
  Future<void> _noPayment(Payment p, {required bool cancelled}) async {
    final generation = _generation;
    final read = await _read(p.id);
    if (_stale(generation)) return;
    final q = read == null ? null : _withCheckout(read);
    if (q == null) {
      // Could not ask: keep the attempt, say so, check again when we can.
      _confirming = true;
      _emit(
        state.copyWith(
          phase: PayPhase.pending,
          resumed: true,
          reconciled: false,
        ),
      );
      _pollIndex = 0;
      _schedule();
    } else if (!q.canPay && q.status != PaymentStatus.created) {
      await _show(q); // paid anyway, failed, or still being confirmed
    } else if (cancelled && q.gatewayReference == null) {
      await _store.clearFor(p.id);
      if (_stale(generation)) return;
      _emit(
        state.copyWith(
          payment: q,
          phase: PayPhase.ready,
          resumed: false,
          notice: PayNotice.cancelled,
        ),
      );
      // Closing the gateway's own error page reads as "cancelled" even when the money went
      // through: keep looking, and read again before the checkout is opened another time.
      _reconcileFirst = true;
      _watching = true;
      _pollIndex = 0;
      _schedule();
    } else {
      // The SDK reported an error but the backend has not failed it: it may still land (a UPI
      // app can return without a result). Confirm, and let the customer retry on the same order.
      _confirming = true;
      _emit(state.copyWith(payment: q, resumed: true));
      _unresolved();
    }
  }

  Future<Payment?> _read(String id) async {
    final generation = _generation;
    try {
      final p = await _repo.get(id);
      if (!_stale(generation) && state.offline) {
        state = state.copyWith(offline: false);
      }
      return p;
    } on NetworkFailure catch (e) {
      // A timeout is not "offline": the status stays unresolved and reads as pending.
      if (!_stale(generation) && isOffline(e)) {
        state = state.copyWith(offline: true);
      }
      return null;
    } on Object {
      return null;
    }
  }

  /// "Check again": one status read now, and the schedule restarts.
  Future<void> refresh() async {
    _pollIndex = 0;
    final answered = await _check(mayReacquire: true);
    if (answered) _markReconciled();
    _schedule();
  }

  void _markReconciled() {
    if (!_disposed && state.phase == PayPhase.pending && !state.reconciled) {
      _emit(state.copyWith(reconciled: true));
    }
  }

  /// Customer says it was not paid: back to the checkout (same order).
  void payAgain() {
    final p = state.payment;
    if (p == null || _busy || !state.canPayAgain) return;
    if (_reportedPaid.contains(p.id)) return;
    _generation++; // a poll still in flight belongs to the attempt being left
    _confirming = false;
    _reconcileFirst = true;
    _timer?.cancel();
    _emit(state.copyWith(resumed: false, phase: PayPhase.ready));
  }

  /// One status read. If an SDK result has not reached the backend yet it is sent again with the
  /// same idempotency key; otherwise the payment is read. Overlapping calls are dropped.
  Future<bool> _check({bool mayReacquire = false}) async {
    final p = state.payment;
    final generation = _generation;
    if (_checking == generation || p == null) return false;
    _checking = generation;
    try {
      if (state.phase == PayPhase.success) {
        final status = await _readBooking(p.bookingId);
        if (!_stale(generation)) {
          state = state.copyWith(bookingStatus: status);
          if (bookingIsConfirmed(status)) refreshAfterPayment(ref, p.bookingId);
        }
        return true;
      }
      if (state.phase == PayPhase.ready) {
        // Watching after a cancel: only a settled answer changes what is on screen.
        final read = _watching ? await _read(p.id) : null;
        if (!_stale(generation) && !_busy && (read?.isSettled ?? false)) {
          await _show(read!);
        }
        return read != null;
      }
      Payment? latest;
      final sdk = _unverifiedId == p.id ? _unverified : null;
      if (sdk != null) {
        try {
          latest = await _repo.verify(
            p.id,
            providerPaymentId: sdk.providerPaymentId,
            signature: sdk.signature,
            idempotencyKey: _verifyKey ??= _key(),
          );
          _unverified = null;
        } on ValidationFailure catch (e) {
          // Another 400 says nothing about the money: treat it like a lost answer.
          _unverified = null;
          latest = await _read(p.id);
          if (_stale(generation)) return false;
          // The signature was refused and nothing changed. With no status to show for it the
          // payment stays unresolved.
          if (e.code == 'PAYMENT_VERIFICATION_FAILED' &&
              latest != null &&
              !latest.isSettled) {
            _reportedPaid.remove(p.id);
            await _store.clearFor(p.id);
            _emit(state.copyWith(phase: PayPhase.failed));
            return true;
          }
        } on Object {
          // A lost answer or a repeat in flight: the payment may well have gone through.
          latest = await _read(p.id);
        }
      } else {
        latest = await _read(p.id);
      }
      if (_stale(generation)) return false;
      if (latest == null) {
        if (state.phase != PayPhase.pending) {
          _emit(state.copyWith(phase: PayPhase.pending));
        }
        return false; // unread, not failed
      }
      await _show(latest, mayReacquire: mayReacquire);
      return true;
    } finally {
      if (_checking == generation) _checking = null;
    }
  }

  bool get _waiting =>
      (state.phase == PayPhase.ready && _watching) ||
      state.phase == PayPhase.pending ||
      (state.phase == PayPhase.success &&
          !bookingIsConfirmed(state.bookingStatus));

  void _schedule() {
    if (_disposed) {
      return; // a check can finish after logout; `ref` is gone by then
    }
    final delays = ref.read(paymentPollDelaysProvider);
    if (_disposed ||
        !_waiting ||
        (_timer?.isActive ?? false) ||
        _pollIndex >= delays.length) {
      return;
    }
    _timer = Timer(delays[_pollIndex++], () async {
      final answered = await _check();
      // The first two automatic checks (or all there are) count as reconciliation.
      if (answered && _pollIndex >= delays.length.clamp(0, 2)) {
        _markReconciled();
      }
      _schedule();
    });
  }

  /// The app came back to the foreground or the connection returned.
  void _wake() {
    if (_disposed || _busy || !_waiting) return;
    _pollIndex = 0;
    _timer?.cancel();
    unawaited(
      _check(mayReacquire: true).then((answered) {
        if (answered) _markReconciled();
        _schedule();
      }),
    );
  }
}

final paymentFlowProvider = NotifierProvider<PaymentFlow, PaymentFlowState>(
  PaymentFlow.new,
);
