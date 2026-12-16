import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/widgets/sn_button.dart';
import 'package:sevanest_customer/features/active_service/presentation/providers/service_providers.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/schedule_format.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';
import 'package:uuid/uuid.dart';

/// "Report a missing day": `POST /attendance/bookings/{id}/exceptions`. Pops `true` once recorded.
/// The server enforces the rules (own ACTIVE booking, no entry for that day: 409); the form only
/// limits the date to [first]..[today] and the note to 1-500 characters.
class RaiseExceptionSheet extends ConsumerStatefulWidget {
  const RaiseExceptionSheet({
    required this.bookingId,
    required this.first,
    required this.today,
    super.key,
  });
  final String bookingId;
  final DateTime first;
  final DateTime today;

  @override
  ConsumerState<RaiseExceptionSheet> createState() => _State();
}

class _State extends ConsumerState<RaiseExceptionSheet> {
  final _note = TextEditingController();
  // A retry of the same payload must keep its key after an ambiguous response.
  final _keys = <(String, String, String), String>{};
  bool _inactive = false;
  DateTime? _date;
  var _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? widget.today,
      currentDate: widget.today,
      firstDate: widget.first.isAfter(widget.today)
          ? widget.today
          : widget.first,
      lastDate: widget.today,
    );
    if (mounted && d != null && d != _date) {
      setState(() {
        _date = d;
        _error = null;
      });
    }
  }

  Future<void> _send() async {
    final date = _date;
    final note = _note.text.trim();
    if (date == null || note.isEmpty || _sending || _inactive) return;
    final day = _iso(date);
    final payload = (widget.bookingId, day, note);
    final key = _keys.putIfAbsent(payload, () => const Uuid().v4());
    final l10n = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(attendanceRepositoryProvider)
          .raiseException(
            widget.bookingId,
            date: day,
            note: note,
            idempotencyKey: key,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      final id = widget.bookingId;
      if (e is ConflictFailure && e.code == 'BOOKING_NOT_ACTIVE') {
        _inactive = true;
        ref
          ..invalidate(bookingProvider(id))
          ..invalidate(bookingListProvider)
          ..invalidate(homeProvider);
      } else if (e is ConflictFailure &&
          e.code == 'ATTENDANCE_ALREADY_RECORDED') {
        ref
          ..invalidate(attendanceProvider(id))
          ..invalidate(attendanceSummaryProvider(id))
          ..invalidate(homeProvider);
      } else if (e is ValidationFailure && e.code == 'IDEMPOTENCY_KEY_REUSED') {
        // Wait for explicit review and resubmission with a fresh key.
        _keys.remove(payload);
      }
      setState(
        () => _error = switch (e) {
          ConflictFailure(code: 'BOOKING_NOT_ACTIVE') => l10n.exceptionInactive,
          ConflictFailure(code: 'ATTENDANCE_ALREADY_RECORDED') =>
            l10n.exceptionExists,
          ValidationFailure(code: 'IDEMPOTENCY_KEY_REUSED') =>
            l10n.exceptionKeyReused,
          _ => failureMessage(l10n, e),
        },
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.exceptionTitle, style: text.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.exceptionHint, style: text.bodySmall),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              key: const Key('exception_date_btn'),
              icon: const Icon(Icons.event),
              label: Text(
                _date == null ? l10n.exceptionDate : formatDate(_date!, locale),
              ),
              onPressed: _sending || _inactive ? null : _pick,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const Key('exception_note_field'),
              controller: _note,
              enabled: !_sending && !_inactive,
              maxLength: 500,
              maxLines: 3,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(labelText: l10n.exceptionNote),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('exception_error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: AppSpacing.sm),
            SnButton(
              key: const Key('exception_submit_btn'),
              label: l10n.exceptionSubmit,
              isLoading: _sending,
              onPressed:
                  _inactive ||
                      _sending ||
                      _date == null ||
                      _note.text.trim().isEmpty
                  ? null
                  : _send,
            ),
          ],
        ),
      ),
    );
  }
}
