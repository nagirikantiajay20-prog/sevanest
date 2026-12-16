import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/core/widgets/sn_states.dart';
import 'package:sevanest_customer/features/authentication/presentation/widgets/auth_glass.dart'
    show AuthCta;
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/favourites/presentation/widgets/favourite_button.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/open_request.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/service_discovery/domain/draft_validation.dart';
import 'package:sevanest_customer/features/service_discovery/domain/timing.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/discover_navigation.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/catalog_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/schedule_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/support/presentation/widgets/safety_actions.dart';
import 'package:sevanest_customer/features/worker_profile/presentation/providers/worker_profile_providers.dart';
import 'package:sevanest_customer/features/worker_profile/presentation/widgets/worker_profile_body.dart';
import 'package:sevanest_customer/features/worker_search/presentation/providers/worker_search_providers.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_page.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Set while an existing request is being looked up, so a second tap does nothing.
bool _lookingUp = false;
bool _opening = false;

/// Request interview from the results, the profile or the shortlist: always for exactly
/// [workerId]. From a search the requirement is already complete and the form opens at once.
/// Otherwise an existing request with this worker is opened or reused, and the form asks for
/// whatever is still missing.
Future<void> requestInterviewFor(
  BuildContext context,
  WidgetRef ref,
  String workerId, {
  bool fromShortlist = false,
}) async {
  final form =
      '${Routes.interviewNew}?workerId=${Uri.encodeComponent(workerId)}';
  if (_lookingUp || _opening) return;
  // A service, engagement and address alone can still lack valid timing.
  DraftGap? missingStep() => firstIncompleteStep(
    ref.read(requirementDraftProvider),
    today: ref.read(nowProvider)(),
    config: ref.read(scheduleConfigProvider).value ?? ScheduleConfig.fallback,
    requiresBudget: ref.read(selectedCategoryProvider)?.requiresBudget ?? true,
  );

  if (!fromShortlist && missingStep() == null) {
    // Two taps in one frame would open two forms.
    _opening = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
    await context.push<Object?>(form);
    return;
  }
  _lookingUp = true;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final OpenRequest? open;
  try {
    open = await findOpenRequest(
      ref.read(bookingRepositoryProvider),
      ref.read(interviewRepositoryProvider),
      workerId,
    );
  } on Object catch (e) {
    // Not knowing whether a request exists, don't risk a second one: the customer retries.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, e))));
    return;
  } finally {
    _lookingUp = false;
  }
  if (!context.mounted) return;
  final interviewId = open?.interviewId;
  if (interviewId != null) {
    await context.push<Object?>(
      Routes.path(Routes.interviewDetail, {'id': interviewId}),
    );
    return;
  }
  // Existing matches and shortlist requests keep the inline detail flow.
  final draft = ref.read(requirementDraftProvider);
  if (!fromShortlist && open == null && !draft.isEmpty) {
    final gap = missingStep();
    if (gap != null) {
      await sendToGap(context, gap);
      return;
    }
  }
  await context.push<Object?>(
    '$form&from=shortlist'
    '${open == null ? '' : '&bookingId=${Uri.encodeComponent(open.bookingId)}'}',
  );
}

/// `/workers/:id` (module 05, screen 5.3). Shows only the allow-listed public card: no KYC, no
/// contact details, no account id.
class WorkerDetailScreen extends ConsumerWidget {
  const WorkerDetailScreen({
    required this.workerId,
    this.fromShortlist = false,
    super.key,
  });
  final String workerId;

  /// Opened from the shortlist, where there is no search behind the request.
  final bool fromShortlist;

  /// "Find another": refetch the list (the gone worker drops out) and go back to it.
  void _findAnother(BuildContext context, WidgetRef ref) {
    ref.invalidate(workerSearchProvider);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.workers);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(workerDetailProvider(workerId));
    final gone = detail.error is NotFoundFailure;
    final worker = detail.value;

    return FindGlassPage(
      title: l10n.workerProfileTitle,
      backLabel: l10n.back,
      onBack: () => context.canPop() ? context.pop() : context.go(Routes.home),
      // Report / block (module 12): only for a worker that is still there.
      trailing: worker == null
          ? null
          : DiscoverGlass(
              radius: 22,
              child: SafetyMenuButton(
                workerId: workerId,
                color: dsNavy,
                onBlocked: () => context.canPop()
                    ? context.pop()
                    : context.go(Routes.workers),
              ),
            ),
      body: detail.when(
        loading: () => const SnSkeletonList(count: 3),
        error: (e, _) => gone
            ? SnEmptyState(
                title: l10n.workerUnavailableTitle,
                message: l10n.workerUnavailableBody,
                actionLabel: l10n.workerFindAnother,
                actionKey: const Key('worker_find_another_btn'),
                onAction: () => _findAnother(context, ref),
              )
            : isOffline(e)
            ? SnOfflineState(
                message: failureMessage(l10n, e),
                onRetry: () => ref.invalidate(workerDetailProvider(workerId)),
              )
            : SnErrorState(
                message: failureMessage(l10n, e),
                onRetry: () => ref.invalidate(workerDetailProvider(workerId)),
              ),
        data: (w) => WorkerProfileBody(worker: w),
      ),
      bottom: worker == null
          ? null
          : _StickyBar(
              workerId: workerId,
              canRequest: worker.canRequestInterview,
              onRequest: () => requestInterviewFor(
                context,
                ref,
                workerId,
                fromShortlist: fromShortlist,
              ),
            ),
    );
  }
}

/// Shortlist + Request interview, always in reach. A worker the backend will not take requests
/// for (`canRequestInterview` false) gets a disabled button and the reason above it.
class _StickyBar extends StatelessWidget {
  const _StickyBar({
    required this.workerId,
    required this.canRequest,
    required this.onRequest,
  });
  final String workerId;
  final bool canRequest;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!canRequest) ...[
          Text(
            l10n.workerCannotRequestReason,
            key: const Key('worker_cannot_request_reason'),
            style: const TextStyle(fontSize: 13, height: 1.4, color: dsText),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              flex: 2,
              child: FavouriteButton(
                workerId: workerId,
                keyName: 'worker_detail_fav_btn',
                showLabel: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: AuthCta(
                key: const Key('worker_request_interview_btn'),
                clock: DiscoverClock.of(context),
                label: l10n.workerRequestInterview,
                loadingLabel: l10n.workerRequestInterview,
                loading: false,
                breathe: true,
                radius: 18,
                height: 58,
                onPressed: canRequest ? onRequest : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
