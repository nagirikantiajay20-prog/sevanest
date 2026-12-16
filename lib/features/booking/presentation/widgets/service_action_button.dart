import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/features/authentication/presentation/widgets/auth_glass.dart'
    show AuthCta;
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/service_transition.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_parts.dart'
    show showGlassConfirm;
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

class ServiceActionButton extends ConsumerWidget {
  const ServiceActionButton({required this.booking, super.key});
  final Booking booking;

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final start = booking.canStart;
    final confirmed = await showGlassConfirm(
      context,
      title: start ? l.serviceStartQuestion : l.serviceCompleteQuestion,
      body: start
          ? l.serviceStartConfirm(booking.reference)
          : l.serviceCompleteConfirm(booking.reference),
      confirmLabel: start ? l.serviceStart : l.serviceComplete,
      keepLabel: l.cancel,
      confirmKey: Key(
        start ? 'service_start_confirm' : 'service_complete_confirm',
      ),
      destructive: !start,
    );
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final fresh = await ref
          .read(serviceTransitionProvider(booking.id).notifier)
          .submit(start ? BookingAction.start : BookingAction.complete);
      if (fresh == null ||
          !context.mounted ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (start) {
        await context.push(
          '${Routes.serviceCurrent}?bookingId=${Uri.encodeComponent(booking.id)}',
        );
      }
    } on Object catch (e) {
      if (!context.mounted) return;
      final message = switch (e) {
        ValidationFailure(code: 'START_TOO_EARLY') => l.serviceTooEarly,
        ConflictFailure(code: 'INVALID_TRANSITION') => l.serviceChanged,
        UnknownFailure() ||
        ServerFailure() ||
        NetworkFailure(timedOut: true) => l.serviceUnconfirmed,
        _ => failureMessage(l, e),
      };
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final current = ref.watch(bookingProvider(booking.id));
    final busy = ref.watch(serviceTransitionProvider(booking.id));
    final start = booking.canStart;
    if (!start && !booking.canComplete) return const SizedBox.shrink();
    return AuthCta(
      key: Key(start ? 'service_start_btn' : 'service_complete_btn'),
      clock: DiscoverClock.of(context),
      label: start ? l.serviceStart : l.serviceComplete,
      loadingLabel: l.loading,
      loading: busy,
      showArrow: false,
      height: 56,
      icon: start ? Icons.play_circle_outline : Icons.task_alt,
      onPressed: busy || current.isLoading || current.hasError
          ? null
          : () => _confirm(context, ref),
    );
  }
}
