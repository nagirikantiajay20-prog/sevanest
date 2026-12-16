import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/features/authentication/presentation/widgets/auth_glass.dart'
    show authSerif;
import 'package:sevanest_customer/features/booking/domain/booking.dart';
import 'package:sevanest_customer/features/booking/domain/worker_change.dart';
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:sevanest_customer/features/replacement/presentation/widgets/worker_change_form.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';
import 'package:uuid/uuid.dart';

/// "Find another worker" after a COMPLETED interview/trial (`reopen-matching` with a reason).
/// Pops the successor booking id (empty when it could not be looked up), or null when nothing
/// changed. The sheet keeps one Idempotency-Key per logical request: a retry after a timeout reuses
/// it, a changed form gets a new one, and a lost answer is checked against the server first.
class FindAnotherSheet extends ConsumerStatefulWidget {
  const FindAnotherSheet({required this.bookingId, super.key});
  final String bookingId;

  @override
  ConsumerState<FindAnotherSheet> createState() => _State();
}

class _State extends ConsumerState<FindAnotherSheet> {
  final _description = TextEditingController();
  final _notes = TextEditingController();
  String? _code;
  var _sending = false;
  String? _error;
  var _key = const Uuid().v4();

  @override
  void dispose() {
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  WorkerChangeInput get _input => WorkerChangeInput(
    reasonCode: _code,
    reason: _description.text,
    notes: _notes.text,
  );

  bool get _valid =>
      _input.validate([
        for (final r
            in ref.read(replacementReasonsProvider).value ?? <ReasonOption>[])
          r.code,
      ]) ==
      null;

  void _edited(VoidCallback change) => setState(() {
    change();
    _key = const Uuid().v4(); // a changed request is a new operation
    _error = null;
  });

  void _refresh() => ref
    ..invalidate(bookingProvider(widget.bookingId))
    ..invalidate(bookingListProvider);

  Future<void> _submit() async {
    if (_sending || !_valid) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    String? done;
    String? error;
    try {
      final r = await ref
          .read(bookingRepositoryProvider)
          .findAnotherWorker(
            widget.bookingId,
            input: _input,
            idempotencyKey: _key,
          );
      done = r.successor.id;
    } on ValidationFailure catch (e) {
      _key = const Uuid().v4(); // refused before anything was stored
      if (e.code == 'REPLACEMENT_REASON_DISABLED') {
        ref.invalidate(replacementReasonsProvider);
        _code = null;
        error = l10n.wcErrReasonDisabled;
      } else if (e.code == 'IDEMPOTENCY_KEY_REUSED') {
        error = l10n.wcErrKeyReused;
      } else {
        error = failureMessage(l10n, e);
      }
    } on ConflictFailure catch (e) {
      if (e.code == 'IDEMPOTENCY_IN_PROGRESS') {
        error = l10n.wcErrInProgress; // same key: wait, then retry
      } else {
        _refresh(); // INVALID_TRANSITION etc.: show what the server holds now
        error = failureMessage(l10n, e);
      }
    } on NetworkFailure catch (e) {
      if (e.offline) {
        error = failureMessage(l10n, e); // nothing was sent
      } else {
        done = await _reconcile();
        error = done == null ? l10n.wcErrUncertain : null;
      }
    } on UnknownFailure {
      done = await _reconcile();
      error = done == null ? l10n.wcErrUncertain : null;
    } on Object catch (e) {
      error = failureMessage(l10n, e);
    }
    if (!mounted) return;
    if (done != null) {
      Navigator.of(context).pop(done);
      return;
    }
    setState(() {
      _sending = false;
      _error = error;
    });
  }

  /// The answer was lost: read the booking. REPLACED means the request went through, and the
  /// successor is found through the replacement chain. Otherwise null (still unknown / unchanged).
  Future<String?> _reconcile() async {
    try {
      ref.invalidate(bookingProvider(widget.bookingId));
      final b = await ref.read(bookingProvider(widget.bookingId).future);
      if (b.status != BookingStatus.replaced) return null;
      final chain = await ref
          .read(replacementRepositoryProvider)
          .chain(widget.bookingId);
      for (final e in chain) {
        if (e.replacesBookingId == widget.bookingId) return e.bookingId;
      }
      return '';
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The sheet's own column is not scrollable: cap the height so the form scrolls on short phones.
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.wcFindTitle, style: authSerif(24, 1.15)),
            const SizedBox(height: 8),
            Text(
              l10n.wcFindBody,
              style: AppText.body.copyWith(fontSize: 15, color: dsText),
            ),
            const SizedBox(height: 4),
            WorkerChangeForm(
              code: _code,
              reason: _description,
              notes: _notes,
              enabled: !_sending,
              onCode: (c) => _edited(() => _code = c),
              onEdited: () => _edited(() {}),
            ),
            Text(
              l10n.wcFindPrivacy,
              style: AppText.body.copyWith(fontSize: 13, color: dsMuted),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const Key('find_another_error'),
                  style: AppText.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.rose700,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('find_another_submit_btn'),
              onPressed: _sending || !_valid ? null : _submit,
              child: _sending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.wcFindSubmit),
            ),
            TextButton(
              key: const Key('find_another_cancel_btn'),
              onPressed: _sending ? null : () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ),
    );
  }
}
