import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/active_service/presentation/providers/service_providers.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/ratings/presentation/providers/rating_providers.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:uuid/uuid.dart';

/// The two manual service transitions. Nothing here runs on its own.
enum ServiceStep { start, complete }

/// What one tap ended in; [error] is null when the server accepted the step.
typedef ServiceStepResult = ({Object? error});

/// Sends `start` / `complete` for one booking. Lives outside the screens so that two screens (or a
/// double tap, or leaving while it is in flight) cannot send the same step twice. State = busy.
class ServiceActionNotifier extends Notifier<bool> {
  ServiceActionNotifier(this.bookingId);
  final String bookingId;

  /// One key per logical request: kept while the outcome is unknown, so a retry replays it.
  final _keys = <ServiceStep, String>{};

  @override
  bool build() => false;

  /// Null when a step is already being sent.
  Future<ServiceStepResult?> run(ServiceStep step) async {
    if (state) return null;
    state = true;
    final key = _keys[step] ??= const Uuid().v4();
    Object? error;
    try {
      final repo = ref.read(bookingRepositoryProvider);
      await switch (step) {
        ServiceStep.start => repo.start(bookingId, idempotencyKey: key),
        ServiceStep.complete => repo.complete(bookingId, idempotencyKey: key),
      };
      _keys.remove(step);
    } on Object catch (e) {
      error = e;
      // A definite refusal is stored against the key: the next attempt needs a new one.
      if (!outcomeUnknown(e)) _keys.remove(step);
    }
    // Whatever happened, the server holds the truth: read everything that shows it again.
    ref
      ..invalidate(bookingProvider(bookingId))
      ..invalidate(bookingListProvider)
      ..invalidate(historyProvider)
      ..invalidate(historySummaryProvider)
      ..invalidate(homeProvider)
      ..invalidate(attendanceProvider(bookingId))
      ..invalidate(attendanceSummaryProvider(bookingId))
      ..invalidate(bookingRatingProvider(bookingId))
      ..invalidate(myRatingsProvider)
      ..invalidate(openReplacementProvider)
      ..invalidate(replacementChainProvider);
    state = false;
    return (error: error);
  }

  static bool outcomeUnknown(Object e) =>
      e is NetworkFailure ||
      e is ServerFailure ||
      e is UnknownFailure ||
      (e is ConflictFailure && e.code == 'IDEMPOTENCY_IN_PROGRESS');
}

final serviceActionProvider =
    NotifierProvider.family<ServiceActionNotifier, bool, String>(
      ServiceActionNotifier.new,
    );
