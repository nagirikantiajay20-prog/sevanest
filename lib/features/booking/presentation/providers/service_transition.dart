import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/features/active_service/presentation/providers/service_providers.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:uuid/uuid.dart';

/// Both booking detail and the running service use the same lock for a booking.
final serviceTransitionProvider = NotifierProvider.autoDispose
    .family<ServiceTransition, bool, String>(ServiceTransition.new);

class ServiceTransition extends Notifier<bool> {
  ServiceTransition(this.id);
  final String id;
  final _keys = <BookingAction, String>{};

  @override
  bool build() => false;

  /// Returns only a state confirmed by a fresh customer read. An ambiguous
  /// response keeps the key for an explicit retry, never an automatic second POST.
  Future<Booking?> submit(BookingAction action) async {
    if (state) return null;
    final starting = action == BookingAction.start;
    final current = ref.read(bookingProvider(id));
    final booking = current.value;
    if (current.hasError ||
        current.isLoading ||
        booking == null ||
        booking.id != id ||
        !(starting
            ? booking.canStart
            : action == BookingAction.complete && booking.canComplete)) {
      throw const ConflictFailure(null, 'INVALID_TRANSITION');
    }
    if (starting && !booking.startDateReached(ref.read(nowProvider)())) {
      throw const ValidationFailure(null, {}, 'START_TOO_EARLY');
    }
    state = true;
    final hold = ref.keepAlive();
    try {
      final repo = ref.read(bookingRepositoryProvider);
      final key = _keys.putIfAbsent(action, () => const Uuid().v4());
      Object? failure;
      try {
        if (starting) {
          await repo.startService(id, idempotencyKey: key);
        } else {
          await repo.completeService(id, idempotencyKey: key);
        }
      } on Object catch (e) {
        failure = e;
        if (e is ValidationFailure ||
            e is ForbiddenFailure ||
            (e is ConflictFailure && e.code != 'IDEMPOTENCY_IN_PROGRESS')) {
          _keys.remove(action);
        }
      }
      if (!ref.mounted) return null;
      ref
        ..invalidate(bookingListProvider)
        ..invalidate(historyProvider)
        ..invalidate(historySummaryProvider)
        ..invalidate(homeProvider)
        ..invalidate(attendanceProvider(id))
        ..invalidate(attendanceSummaryProvider(id));
      final Booking fresh;
      try {
        fresh = await ref.refresh(bookingProvider(id).future);
      } on Object {
        throw failure ?? const UnknownFailure();
      }
      if (fresh.id == id &&
          fresh.status ==
              (starting ? BookingStatus.active : BookingStatus.completed)) {
        _keys.remove(action);
        return fresh;
      }
      throw failure ?? const ConflictFailure(null, 'INVALID_TRANSITION');
    } finally {
      if (ref.mounted) state = false;
      hold.close();
    }
  }
}
