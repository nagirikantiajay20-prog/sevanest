import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';

/// Preferred language display / selector. In V1 only enabled languages from [profileLanguages]
/// (English only) are displayed, keeping layout compact with no disabled alternatives.
class LanguageChips extends StatelessWidget {
  const LanguageChips({
    required this.selected,
    required this.onSelected,
    this.threeColumns = false,
    super.key,
  });

  final String selected;
  final ValueChanged<String>? onSelected;

  /// Equal-width pills, three per row, no tick (when multiple languages are enabled).
  final bool threeColumns;

  @override
  Widget build(BuildContext context) {
    final languages = [
      for (final l in profileLanguages)
        if (l.enabled) l,
    ];
    if (languages.length <= 1) {
      final only = languages.isNotEmpty
          ? languages.first
          : profileLanguages.first;
      return Align(alignment: Alignment.centerLeft, child: _singlePill(only));
    }
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - 2 * AppSpacing.sm) / 3;
        if (threeColumns) return _grid(w, languages);
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final l in languages)
              SizedBox(width: threeColumns ? w : null, child: _chip(l)),
          ],
        );
      },
    );
  }

  Widget _singlePill(({String code, String label, bool enabled}) l) {
    final on = selected == l.code;
    return Semantics(
      selected: on,
      readOnly: true,
      label: l.label,
      child: Container(
        key: Key('profile_language_chip_${l.code}'),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: on
              ? AppColors.pillActive
              : AppColors.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: on ? AppColors.teal : AppColors.slate300,
            width: 1.5,
          ),
          boxShadow: on
              ? [
                  BoxShadow(
                    color: AppColors.teal.withValues(alpha: 0.16),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (on) ...[
              const Icon(Icons.check_rounded, size: 18, color: AppColors.teal),
              const SizedBox(width: 8),
            ],
            Text(
              l.label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 15,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? AppColors.teal : AppColors.navyDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Design grid: 46 px pills, a highlight that glides to the selected one.
  Widget _grid(
    double w,
    List<({String code, String label, bool enabled})> languages,
  ) {
    const h = 46.0;
    const gap = 10.0;
    final i = languages.indexWhere((l) => l.code == selected);
    final rows = (languages.length + 2) ~/ 3;
    return SizedBox(
      height: rows * h + (rows - 1).clamp(0, 10) * gap,
      child: Stack(
        children: [
          if (i >= 0)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              left: (i % 3) * (w + gap),
              top: (i ~/ 3) * (h + gap),
              width: w,
              height: h,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.pillActive,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.teal, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.teal.withValues(alpha: 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
              ),
            ),
          for (var n = 0; n < languages.length; n++)
            Positioned(
              left: (n % 3) * (w + gap),
              top: (n ~/ 3) * (h + gap),
              width: w,
              height: h,
              child: _gridChip(languages[n]),
            ),
        ],
      ),
    );
  }

  Widget _gridChip(({String code, String label, bool enabled}) l) {
    final on = selected == l.code;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: Key('profile_language_chip_${l.code}'),
        customBorder: const StadiumBorder(),
        onTap: l.enabled && onSelected != null
            ? () => onSelected!(l.code)
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: on
                ? Colors.transparent
                : AppColors.surface.withValues(alpha: 0.72),
            shape: StadiumBorder(
              side: BorderSide(
                color: on ? Colors.transparent : AppColors.slate300,
                width: 1.5,
              ),
            ),
          ),
          child: Text(
            l.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              color: on
                  ? AppColors.teal
                  : l.enabled
                  ? AppColors.navyDeep
                  : AppColors.navyDeep.withValues(alpha: 0.55),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(({String code, String label, bool enabled}) l) {
    final on = selected == l.code;
    return ChoiceChip(
      key: Key('profile_language_chip_${l.code}'),
      label: threeColumns
          ? Center(widthFactor: 1, child: Text(l.label))
          : Text(l.label),
      selected: on,
      showCheckmark: !threeColumns,
      checkmarkColor: AppColors.teal,
      selectedColor: AppColors.tealWash,
      backgroundColor: threeColumns
          ? AppColors.surface.withValues(alpha: 0.72)
          : AppColors.surface,
      labelStyle: AppText.label.copyWith(
        fontSize: 15,
        color: on
            ? AppColors.teal
            : l.enabled
            ? AppColors.brandInk
            : AppColors.slate400,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: on ? AppColors.teal : AppColors.hairline,
          width: on ? 1.5 : 1,
        ),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: l.enabled && onSelected != null
          ? (_) => onSelected!(l.code)
          : null,
    );
  }
}
