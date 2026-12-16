import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_mock.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/shared/models/paged_state.dart';

/// Live backend in stg / prod (and in dev when switched on); the seeded state machine otherwise.
final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  final live = ref.watch(mockApiProvider.select((s) => s.live));
  return live
      ? BookingRepositoryRemote(ref.watch(dioProvider))
      : BookingRepositoryMock(
          () => ref.read(mockApiProvider),
          now: ref.read(nowProvider),
        );
});

/// Timed reads only. The backend decides whether the service has started.
void refreshAtServiceBoundary(Ref ref, DateTime? boundary) {
  if (boundary == null) return;
  final delay = boundary.difference(ref.read(nowProvider)());
  final timer = Timer(delay, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

/// One booking. Re-read after every action and on app resume.
final bookingProvider = FutureProvider.autoDispose.family<Booking, String>((
  ref,
  id,
) async {
  ref.watch(mockApiProvider);
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  final booking = await ref
      .read(bookingRepositoryProvider)
      .get(id, cancel: cancel);
  if (ref.mounted) {
    refreshAtServiceBoundary(
      ref,
      booking.nextServiceRefresh(ref.read(nowProvider)()),
    );
  }
  return booking;
});

/// The customer's bookings, newest first. Current / Past is a filter over this one list because
/// the backend filters by a single status only.
class BookingListNotifier extends AsyncNotifier<PagedState<Booking>> {
  @override
  Future<PagedState<Booking>> build() async {
    ref.watch(mockApiProvider);
    final page = await ref.read(bookingRepositoryProvider).list();
    if (ref.mounted) _schedulePage(page);
    return const PagedState<Booking>().appended(page.items, page.nextCursor);
  }

  void _schedulePage(BookingPage page) {
    final now = ref.read(nowProvider)();
    final starts =
        page.items
            .map((b) => b.nextServiceRefresh(now))
            .whereType<DateTime>()
            .toList()
          ..sort();
    refreshAtServiceBoundary(ref, starts.firstOrNull);
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // The error is already in `state`.
    }
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.canLoadMore) return;
    state = AsyncData(cur.loadingMore());
    try {
      final request = ref;
      final page = await request
          .read(bookingRepositoryProvider)
          .list(cursor: cur.nextCursor);
      if (!request.mounted) return;
      _schedulePage(page);
      state = AsyncData(cur.appended(page.items, page.nextCursor));
    } on Object catch (e) {
      state = AsyncData(cur.failedMore(e));
    }
  }
}

final bookingListProvider =
    AsyncNotifierProvider.autoDispose<BookingListNotifier, PagedState<Booking>>(
      BookingListNotifier.new,
    );

/// `GET /customers/me/booking-history` for one set of filters, paged.
class HistoryNotifier extends AsyncNotifier<PagedState<Booking>> {
  HistoryNotifier(this.filter);
  final HistoryFilter filter;

  @override
  Future<PagedState<Booking>> build() async {
    ref.watch(mockApiProvider);
    final page = await ref.read(bookingRepositoryProvider).history(filter);
    return const PagedState<Booking>().appended(page.items, page.nextCursor);
  }

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || !cur.canLoadMore) return;
    state = AsyncData(cur.loadingMore());
    try {
      final page = await ref
          .read(bookingRepositoryProvider)
          .history(filter, cursor: cur.nextCursor);
      state = AsyncData(cur.appended(page.items, page.nextCursor));
    } on Object catch (e) {
      state = AsyncData(cur.failedMore(e));
    }
  }
}

final historyProvider = AsyncNotifierProvider.autoDispose
    .family<HistoryNotifier, PagedState<Booking>, HistoryFilter>(
      HistoryNotifier.new,
    );

/// Counts and total for the same filters. A failure only hides the line.
final historySummaryProvider = FutureProvider.autoDispose
    .family<HistorySummary, HistoryFilter>((ref, filter) {
      ref.watch(mockApiProvider);
      return ref.read(bookingRepositoryProvider).historySummary(filter);
    });

/// `GET /fees/booking?bookingId=` -> `amountMinor`: the fee `POST /payments` will charge. Null on the
/// mock or when the backend has none (422 FEE_NOT_CONFIGURED) or fails: the screen then keeps the note.
final bookingFeeProvider = FutureProvider.autoDispose.family<int?, String>((
  ref,
  bookingId,
) async {
  if (!ref.watch(mockApiProvider.select((s) => s.live))) return null;
  try {
    final res = await ref
        .read(dioProvider)
        .get<dynamic>(
          '/fees/booking',
          queryParameters: {'bookingId': bookingId},
        );
    final d = res.data;
    final a = d is Map ? d['amountMinor'] : null;
    return a is num && a >= 0 ? a.toInt() : null;
  } on DioException {
    return null;
  }
});
