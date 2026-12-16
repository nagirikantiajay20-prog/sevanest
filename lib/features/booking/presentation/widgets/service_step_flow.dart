import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/service_action_provider.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/schedule_format.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Asks the customer to confirm, sends the step and says how it ended.
Future<void> runServiceStep(
  BuildContext context,
  WidgetRef ref,
  Booking b,
  ServiceStep step,
) async {
  final l10n = AppLocalizations.of(context);
  final locale = Localizations.localeOf(context).toString();
  final messenger = ScaffoldMessenger.of(context);
  final action = ref.read(serviceActionProvider(b.id).notifier);
  final start = step == ServiceStep.start;
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(start ? l10n.serviceStartTitle : l10n.serviceCompleteTitle),
      content: Text(start ? l10n.serviceStartBody : l10n.serviceCompleteBody),
      actions: [
        TextButton(
          key: const Key('service_step_keep_btn'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.serviceActionKeep),
        ),
        FilledButton(
          key: const Key('service_step_confirm_btn'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            start ? l10n.serviceStartAction : l10n.serviceCompleteAction,
          ),
        ),
      ],
    ),
  );
  if (yes != true) return;
  final result = await action.run(step);
  if (result == null) return;
  final e = result.error;
  final code = switch (e) {
    ValidationFailure(:final code) => code,
    ConflictFailure(:final code) => code,
    _ => null,
  };
  final message = e == null
      ? (start ? l10n.serviceStarted : l10n.serviceCompleted)
      : code == 'START_TOO_EARLY'
      ? (b.startDate == null
            ? l10n.serviceStartTooEarly
            : l10n.serviceStartTooEarlyOn(formatDate(b.startDate!, locale)))
      : ServiceActionNotifier.outcomeUnknown(e)
      ? l10n.serviceActionUnconfirmed
      : failureMessage(l10n, e);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
