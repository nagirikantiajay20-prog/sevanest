import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/features/booking/domain/worker_change.dart';
import 'package:sevanest_customer/features/replacement/presentation/providers/replacement_providers.dart';
import 'package:sevanest_customer/features/replacement/presentation/replacement_widgets.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/support/presentation/widgets/support_glass_parts.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_parts.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Reason + description + notes, shared by "Replace worker" and "Find another worker". The reasons
/// come from `GET /reference-data` (backend labels, enabled ones only); the form owns no state, the
/// parent keeps the code and the two controllers and validates with [WorkerChangeInput].
class WorkerChangeForm extends ConsumerWidget {
  const WorkerChangeForm({
    required this.code,
    required this.reason,
    required this.notes,
    required this.enabled,
    required this.onCode,
    required this.onEdited,
    super.key,
  });
  final String? code;
  final TextEditingController reason;
  final TextEditingController notes;
  final bool enabled;
  final ValueChanged<String> onCode;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reasons = ref.watch(replacementReasonsProvider);
    final isOther = code == otherReasonCode;
    final needsDescription = isOther && reason.text.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Section(
          title: l10n.repWhy,
          child: reasons.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(
                  key: Key('worker_change_reasons_loading'),
                ),
              ),
            ),
            error: (_, _) => SupportNotice(
              key: const Key('worker_change_reasons_error'),
              icon: Icons.error_outline_rounded,
              iconColor: supportDanger,
              title: l10n.wcReasonsError,
              trailing: TextButton(
                key: const Key('worker_change_reasons_retry'),
                onPressed: () => ref.invalidate(replacementReasonsProvider),
                child: Text(l10n.retry),
              ),
            ),
            data: (list) => list.isEmpty
                ? SupportNotice(
                    key: const Key('worker_change_reasons_empty'),
                    icon: Icons.info_outline_rounded,
                    iconColor: AppColors.orange8A4B06,
                    tint: supportWarnTint,
                    title: l10n.wcReasonsEmpty,
                    trailing: TextButton(
                      onPressed: () =>
                          ref.invalidate(replacementReasonsProvider),
                      child: Text(l10n.retry),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final r in list)
                        ReasonRadio(
                          key: Key('worker_change_reason_${r.code}'),
                          label: r.label,
                          selected: code == r.code,
                          enabled: enabled,
                          onTap: () => onCode(r.code),
                        ),
                    ],
                  ),
          ),
        ),
        _Section(
          title: l10n.wcDescTitle,
          hint: isOther ? l10n.hintRequired : l10n.hintOptional,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassNoteField(
                key: const Key('worker_change_reason_field'),
                controller: reason,
                enabled: enabled,
                maxLength: reasonMaxLength,
                showCounter: true,
                minLines: 3,
                hint: l10n.wcDescHint,
                onChanged: (_) => onEdited(),
              ),
              if (needsDescription)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.repNotesRequired,
                    key: const Key('worker_change_description_required'),
                    style: AppText.body.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: supportDanger,
                    ),
                  ),
                ),
            ],
          ),
        ),
        _Section(
          title: l10n.repNotesTitle,
          hint: l10n.hintOptional,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassNoteField(
                key: const Key('replacement_notes_field'),
                controller: notes,
                enabled: enabled,
                maxLength: notesMaxLength,
                showCounter: true,
                minLines: 3,
                hint: l10n.repNotesHint,
                onChanged: (_) => onEdited(),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.repNotesNote,
                style: AppText.body.copyWith(fontSize: 13, color: dsMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Title (+ optional hint) over its content. Self-contained so it also works inside a bottom sheet.
class _Section extends StatelessWidget {
  const _Section({required this.title, this.hint, required this.child});
  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: title,
            style: AppText.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: dsText,
            ),
            children: [
              if (hint != null)
                TextSpan(
                  text: '  $hint',
                  style: AppText.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: dsMuted,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}
