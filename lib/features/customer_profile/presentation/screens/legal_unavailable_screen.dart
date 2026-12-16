import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/core/widgets/sn_button.dart';
import 'package:sevanest_customer/core/widgets/sn_header.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Shown by Account -> Terms / Privacy while `GET /app-config` serves no URL (or it cannot be
/// opened). It never shows made-up legal text: it says the document is not published yet and
/// offers support.
class LegalUnavailableScreen extends StatelessWidget {
  const LegalUnavailableScreen({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.canvasCool,
      body: Column(
        children: [
          SnHeader(
            title: title,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    key: const Key('account_legal_unavailable'),
                    l10n.accountLegalUnavailable,
                  ),
                  const SizedBox(height: 16),
                  SnButton(
                    key: const Key('legal_unavailable_support_btn'),
                    label: l10n.contactSupport,
                    onPressed: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push(Routes.support);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
