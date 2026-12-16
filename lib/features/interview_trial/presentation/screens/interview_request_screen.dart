import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/core/analytics/telemetry.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/services/clock.dart';
import 'package:sevanest_customer/core/widgets/labeled_field.dart';
import 'package:sevanest_customer/core/widgets/sn_states.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/addresses/presentation/screens/address_form_screen.dart'
    show showAddAddressSheet;
import 'package:sevanest_customer/features/booking/presentation/providers/booking_providers.dart';
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/interview_trial/domain/interview.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/interview_labels.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/providers/interview_providers.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/widgets/interview_request_parts.dart';
import 'package:sevanest_customer/features/interview_trial/presentation/widgets/interview_requirement_fields.dart';
import 'package:sevanest_customer/features/legal/legal_consent.dart';
import 'package:sevanest_customer/features/notifications/presentation/providers/push_providers.dart';
import 'package:sevanest_customer/features/notifications/presentation/push_prompt.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/catalog_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/schedule_format.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/worker_profile/presentation/providers/worker_profile_providers.dart';
import 'package:sevanest_customer/features/worker_search/domain/worker_search.dart';
import 'package:sevanest_customer/features/worker_search/presentation/providers/worker_search_providers.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_page.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_parts.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/glass_success_overlay.dart';
import 'package:sevanest_customer/features/worker_search/presentation/widgets/worker_card.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Interviews can be booked today and the next 13 days (the backend's 14-day horizon).
const interviewWindowDays = 14;

/// `/interviews/new?workerId=` (module 07, screen 7.1). With [rescheduleId] it moves an existing
/// request instead of creating one.
class InterviewRequestScreen extends ConsumerStatefulWidget {
  const InterviewRequestScreen({
    required this.workerId,
    this.rescheduleId,
    this.bookingId,
    this.fromShortlist = false,
    super.key,
  });

  final String workerId;
  final String? rescheduleId;

  /// An existing booking with this worker that still needs its interview.
  final String? bookingId;

  /// No search led here, so a leftover draft is only used if it fits this worker.
  final bool fromShortlist;

  @override
  ConsumerState<InterviewRequestScreen> createState() => _State();
}

class _State extends ConsumerState<InterviewRequestScreen>
    with WidgetsBindingObserver {
  InterviewType _type = InterviewType.interview;
  DateTime? _date;
  InterviewSlot? _slot;
  final _note = TextEditingController();
  bool _busy = false;

  /// Set from the tap until the submit ends, including the consent check before [_busy].
  bool _submitting = false;
  String? _error;

  /// Picks for the details the draft does not have (see [InterviewRequirement]).
  String? _service;
  EngagementType? _engagement;
  String? _addressId;

  /// The request that was just created: the "Request sent" card shows until View request.
  Interview? _sent;

  /// One key per form, reused by every retry, so a lost response can never become two requests.
  final String _key =
      'iv-${DateTime.now().microsecondsSinceEpoch}-${UniqueKey().hashCode}';

  bool get _isReschedule => widget.rescheduleId != null;
  bool get _dirty =>
      _sent == null &&
      (_date != null ||
          _slot != null ||
          _service != null ||
          _engagement != null ||
          _addressId != null ||
          _note.text !=
              (_isReschedule || widget.bookingId != null
                  ? ''
                  : ref.read(requirementNoteProvider)));

  /// India wall-clock now: the slot dates and times are India ones wherever the phone is.
  DateTime _now() => indiaWallTime(ref.read(nowProvider)());

  bool get _canSubmit {
    final date = _date;
    final slot = _slot;
    if (_busy || _sent != null || date == null || slot == null) return false;
    final worker = ref.read(workerDetailProvider(widget.workerId)).value;
    if (worker?.canRequestInterview == false) return false;
    final free = ref.read(
      interviewSlotsProvider((workerId: widget.workerId, date: date)),
    );
    return !free.isLoading &&
        free.hasValue &&
        !free.hasError &&
        isOfferedSlot(slot.id, date, _now(), free.requireValue) &&
        (!_needsDetails || (_details(ref.read)?.complete ?? false));
  }

  /// A new booking is made from the requirement: ask for what the draft lacks. A complete draft
  /// from a search is used as it is.
  bool get _needsDetails =>
      !_isReschedule &&
      widget.bookingId == null &&
      (widget.fromShortlist ||
          !hasBookableRequirement(ref.read(requirementDraftProvider)) ||
          _draftNotOffered);

  /// The draft is for a service this worker does not offer (a leftover from another search, on a
  /// profile opened from Home or a booking): ask, never book the wrong service.
  bool get _draftNotOffered => _details(ref.read)?.askService ?? false;

  /// Null until the worker, the catalogue and the saved addresses are all loaded.
  InterviewRequirement? _details(
    T Function<T>(ProviderListenable<T> provider) get,
  ) {
    final worker = get(workerDetailProvider(widget.workerId)).value;
    final catalogue = get(categoriesProvider).value;
    final saved = get(addressesProvider).value;
    if (worker == null || catalogue == null || saved == null) return null;
    return InterviewRequirement.resolve(
      draft: get(requirementDraftProvider),
      workerServices: worker.categories,
      catalogue: catalogue,
      saved: saved,
      serviceId: _service,
      engagement: _engagement,
      addressId: _addressId,
    );
  }

  Future<void> _addAddress() async {
    final saved = await showAddAddressSheet(context);
    if (saved == null || !mounted) return;
    ref.invalidate(addressesProvider);
    setState(() => _addressId = saved.id);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The note typed on Review carries over to the first request.
    if (!_isReschedule && widget.bookingId == null) {
      _note.text = ref.read(requirementNoteProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _note.dispose();
    super.dispose();
  }

  /// Times may have been taken, or the day may have changed, while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted || _sent != null) return;
    final date = _date;
    if (date == null) return setState(() {});
    ref.invalidate(
      interviewSlotsProvider((workerId: widget.workerId, date: date)),
    );
    setState(() {
      if (date.isBefore(_today())) {
        _date = null;
        _slot = null;
      }
    });
  }

  void _pickDate(DateTime d) => setState(() {
    // Tapping the chosen day again re-reads it.
    if (_date == d) {
      ref.invalidate(
        interviewSlotsProvider((workerId: widget.workerId, date: d)),
      );
    } else {
      // Another day has its own starts: the old choice does not carry over.
      _slot = null;
    }
    _date = d;
    _error = null;
  });

  DateTime _today() {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<void> _submitOnce() async {
    // [_sentId]: a tap that lands after the answer but before the success card is drawn.
    if (_submitting) return;
    final date = _date;
    final slot = _slot;
    // The chosen start passed while the form sat open: say so instead of ignoring the tap.
    if (_sent == null &&
        date != null &&
        slot != null &&
        !isFutureStart(date, slot.startMinutes, _now())) {
      ref.invalidate(
        interviewSlotsProvider((workerId: widget.workerId, date: date)),
      );
      setState(() {
        _slot = null;
        _error = AppLocalizations.of(context).interviewSlotTaken;
      });
      return;
    }
    if (!_canSubmit) return;
    _submitting = true;
    try {
      await _submit();
    } finally {
      _submitting = false;
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repo = ref.read(interviewRepositoryProvider);
    final date = _date!;
    final slot = _slot!;
    var gone = false;
    // Read before any wait, so the request is what the customer saw when tapping.
    final requirement = _needsDetails
        ? _details(ref.read)!.requirement
        : ref.read(requirementDraftProvider);
    // Locked from here, including the time the consent check takes.
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_isReschedule && !await ref.read(legalConsentProvider)(context)) {
        return;
      }
      if (!mounted) return;
      // Availability is read again right before sending: the list on screen may be old, and a
      // time that was taken meanwhile is reported here instead of being sent and refused.
      final provider = interviewSlotsProvider((
        workerId: widget.workerId,
        date: date,
      ));
      ref.invalidate(provider);
      final fresh = await ref.read(provider.future);
      if (!mounted) return;
      if (!isOfferedSlot(slot.id, date, _now(), fresh) ||
          !fresh.any((s) => s.id == slot.id && s.minutes == slot.minutes)) {
        setState(() {
          _slot = null;
          _error = l10n.interviewSlotTaken;
        });
        return;
      }
      final Interview result;
      if (_isReschedule) {
        result = await repo.reschedule(
          widget.rescheduleId!,
          date,
          slot.id,
          idempotencyKey: _key,
        );
      } else {
        result = await repo.create(
          InterviewRequest(
            workerId: widget.workerId,
            type: _type,
            date: date,
            slot: slot.id,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            requirement: requirement,
            bookingId: widget.bookingId,
          ),
          idempotencyKey: _key,
        );
      }
      if (!_isReschedule) telemetry.event(TelemetryEvent.interviewRequest);
      _done(result, messenger, router, l10n);
    } on ConflictFailure catch (e) {
      if (e.code == 'DUPLICATE_BOOKING') {
        // Already requested: not a slot problem, so keep the choices and just say so.
        if (mounted) setState(() => _error = l10n.interviewDuplicate);
        return;
      }
      // A 409 has other causes too (e.g. INVALID_INTERVIEW_STATE). Blame the time only when the
      // code says so or the worker's availability, read again, no longer has it.
      // An attempt still in progress says nothing about the time: don't blame it.
      // The re-read also refreshes the listed times after a lost slot.
      final gone =
          e.code != 'IDEMPOTENCY_IN_PROGRESS' && await _slotGone(date, slot.id);
      final taken =
          e.code == 'SLOT_TAKEN' || e.code == 'INTERVIEW_CONFLICT' || gone;
      var reason = failureMessage(l10n, e);
      // An unknown code with no readable reason: don't claim something was already updated.
      if (reason == l10n.errorConflictGeneric &&
          e.code != 'INVALID_INTERVIEW_STATE') {
        reason = l10n.errorGeneric;
      }
      if (mounted) {
        setState(() {
          if (taken) _slot = null;
          _error = taken ? l10n.interviewSlotTaken : reason;
        });
      }
    } on NotFoundFailure {
      gone = true;
    } on ValidationFailure catch (e) {
      // A definite refusal: keep the choices.
      if (mounted) {
        setState(
          () => _error = e.code == 'WORKER_NOT_ELIGIBLE'
              ? l10n.interviewWorkerNotEligible
              : failureMessage(l10n, e),
        );
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = failureMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // After the spinner stops, so the dialog is not shown over a busy button.
    if (gone && mounted) await _workerGone();
  }

  /// Re-reads the day's availability: true only when the server no longer offers [slot].
  Future<bool> _slotGone(DateTime date, String slot) async {
    if (!mounted) return false;
    final provider = interviewSlotsProvider((
      workerId: widget.workerId,
      date: date,
    ));
    ref.invalidate(provider);
    try {
      final fresh = await ref.read(provider.future);
      return mounted && !isOfferedSlot(slot, date, _now(), fresh);
    } on Object {
      return false;
    }
  }

  void _done(
    Interview result,
    ScaffoldMessengerState messenger,
    GoRouter router,
    AppLocalizations l10n,
  ) {
    if (!mounted) return;
    final id = result.id;
    // The booking holds the status and time: drop its cached copies too.
    final booking = result.bookingId.isEmpty ? id : result.bookingId;
    ref
      ..invalidate(interviewListProvider)
      ..invalidate(interviewProvider(id))
      ..invalidate(bookingProvider(booking))
      ..invalidate(bookingListProvider)
      ..invalidate(homeProvider);
    // A new request is confirmed by the "Request sent" card; View request opens the detail.
    if (!_isReschedule) {
      setState(() => _sent = result);
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.interviewRescheduled)));
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.path(Routes.interviewDetail, {'id': id}));
    }
  }

  /// Replaces the form with the detail so Back cannot resubmit it.
  void _viewRequest() {
    final id = _sent?.id;
    if (id == null) return;
    final router = GoRouter.of(context);
    final push = ref.read(pushControllerProvider);
    router.pushReplacement(Routes.path(Routes.interviewDetail, {'id': id}));
    // The first meaningful action: offer notifications once the detail is on screen (never at
    // launch). The form is gone by then, so the navigator's context is used.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        // The overlay sits below the navigator, so a dialog can find it.
        final c =
            router.routerDelegate.navigatorKey.currentState?.overlay?.context;
        if (c != null && c.mounted) unawaited(askForPushAfterAction(push));
      })
      ..scheduleFrame();
  }

  Future<void> _workerGone() async {
    final l10n = AppLocalizations.of(context);
    final find = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.workerUnavailableTitle),
        content: Text(l10n.workerUnavailableBody),
        actions: [
          TextButton(
            key: const Key('interview_find_another_btn'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.workerFindAnother),
          ),
        ],
      ),
    );
    if ((find ?? false) && mounted) context.go(Routes.workers);
  }

  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showGlassConfirm(
      context,
      title: l10n.discardTitle,
      body: l10n.discardBody,
      confirmLabel: l10n.discard,
      keepLabel: l10n.keepEditing,
      confirmKey: const Key('interview_discard_confirm_btn'),
    );
    if (discard && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final worker = ref.watch(workerDetailProvider(widget.workerId));
    final date = _date;
    final slots = date == null
        ? null
        : ref.watch(
            interviewSlotsProvider((workerId: widget.workerId, date: date)),
          );
    final sent = _sent;
    // Watched here so the submit button follows the missing details as they load and are picked.
    if (!_isReschedule && widget.bookingId == null) _details(ref.watch);
    final details = _needsDetails ? _details(ref.read) : null;
    final canSubmit = _canSubmit;

    return PopScope(
      // A request on its way cannot be abandoned with Back.
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _confirmLeave();
      },
      child: FindGlassPage(
        title: _isReschedule
            ? l10n.interviewRescheduleTitle
            : l10n.interviewRequestTitle,
        backLabel: l10n.back,
        onBack: () => Navigator.of(context).maybePop(),
        body: _form(context, l10n, worker, slots, date, details),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              FormErrorBanner(_error!, key: const Key('interview_error')),
              const SizedBox(height: 6),
            ],
            RequestSubmitBar(
              summary: date == null || !canSubmit
                  ? null
                  : _summary(date, locale, _slot!),
              hint: date == null
                  ? l10n.interviewPickToContinue
                  : l10n.interviewNowPickTime,
              label: _isReschedule
                  ? l10n.interviewSubmitReschedule
                  : l10n.interviewSubmit,
              loadingLabel: l10n.interviewSubmitting,
              loading: _busy,
              onPressed: canSubmit ? _submitOnce : null,
            ),
          ],
        ),
        overlay: sent == null
            ? null
            : _sentOverlay(l10n, worker.value?.title ?? '', sent, locale),
      ),
    );
  }

  Widget _sentOverlay(
    AppLocalizations l10n,
    String name,
    Interview result,
    String locale,
  ) {
    final kind = interviewTypeName(l10n, result.type).toLowerCase();
    final confirmedSlot = result.slot;
    final when = _summary(
      result.date ?? _date!,
      locale,
      parseSlot(confirmedSlot) == null
          ? _slot!
          : InterviewSlot(confirmedSlot!, minutes: _slot!.minutes),
    );
    // Only the status the backend returned is claimed; a request is not a confirmation.
    final waiting = result.status == InterviewStatus.requested;
    return GlassSuccessOverlay(
      title: l10n.interviewSentTitle,
      body: waiting
          ? l10n.interviewSentBody(name, kind, when)
          : interviewStatusCopy(l10n, result, locale),
      rows: [
        (l10n.interviewTkWorker, name),
        (l10n.interviewTypeRow, '${kind[0].toUpperCase()}${kind.substring(1)}'),
        (l10n.interviewWhenRow, when),
        (
          l10n.interviewTkStatus,
          waiting
              ? l10n.interviewTkWaiting
              : interviewStatusLabel(l10n, result.status),
        ),
      ],
      ctaKey: const Key('interview_view_request_btn'),
      ctaLabel: l10n.interviewViewRequest,
      onPressed: _viewRequest,
    );
  }

  /// "Thu, 29 Oct · 10 AM – 11 AM".
  String _summary(DateTime date, String locale, InterviewSlot slot) =>
      '${formatDate(date, locale)} · '
      '${formatTimeSpan(slot.startMinutes, slot.endMinutes)}';

  Widget _form(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<WorkerSummary> worker,
    AsyncValue<List<InterviewSlot>>? slots,
    DateTime? date,
    InterviewRequirement? details,
  ) {
    var n = 0;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          worker.when(
            data: (w) => KeyedSubtree(
              key: const Key('interview_worker_mini'),
              child: Consumer(
                builder: (context, ref, _) {
                  final scale = ref.watch(ratingScaleMaxProvider).value ?? 5;
                  return RequestWorkerCard(
                    title: w.title,
                    initials: w.initials,
                    photoUrl: w.photoUrl,
                    gradient: avatarGradientFor(w.id),
                    subtitle: [
                      experienceLabel(l10n, w.experienceMonths),
                      ?w.categories.firstOrNull,
                    ].join(' · '),
                    rating: w.hasRating
                        ? ratingText(w.ratingAverage!, scale)
                        : l10n.workerNew,
                  );
                },
              ),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => e is NotFoundFailure
                ? SnEmptyState(
                    title: l10n.workerUnavailableTitle,
                    message: l10n.workerUnavailableBody,
                    actionLabel: l10n.workerFindAnother,
                    actionKey: const Key('interview_find_another_btn'),
                    onAction: () => context.go(Routes.workers),
                  )
                : SnErrorState(
                    message: failureMessage(l10n, e),
                    onRetry: () =>
                        ref.invalidate(workerDetailProvider(widget.workerId)),
                  ),
          ),
          if (worker.value?.canRequestInterview == false)
            Text(
              l10n.workerCannotRequestReason,
              key: const Key('worker_cannot_request_reason'),
            ),
          if (_needsDetails && (details?.asksAnything ?? true))
            RequestSection(
              number: ++n,
              title: l10n.interviewDetailsTitle,
              delayMs: 40,
              child: details == null
                  ? _detailsPending(l10n)
                  : InterviewRequirementFields(
                      value: details,
                      onService: (id) => setState(() {
                        _service = id;
                        _engagement = null;
                      }),
                      onEngagement: (e) => setState(() => _engagement = e),
                      onAddress: (id) => setState(() => _addressId = id),
                      onAddAddress: _addAddress,
                    ),
            ),
          if (!_isReschedule)
            RequestSection(
              number: ++n,
              title: l10n.interviewTypeLabel,
              delayMs: 80,
              child: Column(
                children: [
                  TypeOption(
                    key: const Key('interview_type_interview'),
                    title: l10n.interviewTypeInterview,
                    hint: l10n.interviewTypeInterviewHint,
                    selected: _type == InterviewType.interview,
                    onTap: _busy
                        ? null
                        : () => setState(() => _type = InterviewType.interview),
                  ),
                  const SizedBox(height: 10),
                  TypeOption(
                    key: const Key('interview_type_trial'),
                    title: l10n.interviewTypeTrial,
                    hint: l10n.interviewTypeTrialHint,
                    selected: _type == InterviewType.trial,
                    onTap: _busy
                        ? null
                        : () => setState(() => _type = InterviewType.trial),
                  ),
                ],
              ),
            ),
          RequestSection(
            number: ++n,
            title: l10n.interviewDateLabel,
            delayMs: 160,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DateStrip(
                  today: _today(),
                  days: interviewWindowDays,
                  selected: date,
                  onSelect: _busy ? null : _pickDate,
                ),
                Text(
                  l10n.interviewDateHorizon(interviewWindowDays),
                  style: AppText.body.copyWith(fontSize: 13, color: dsMuted),
                ),
              ],
            ),
          ),
          RequestSection(
            number: ++n,
            title: l10n.interviewSlotLabel,
            delayMs: 240,
            child: _slots(l10n, slots, date),
          ),
          if (!_isReschedule)
            RequestSection(
              number: ++n,
              title: l10n.interviewNoteTitle,
              delayMs: 320,
              child: RequestNoteField(
                controller: _note,
                enabled: !_busy,
                label: l10n.interviewNoteLabel,
                hint: l10n.interviewNoteHint,
                onChanged: () => setState(() {}),
              ),
            ),
          const SizedBox(height: 14),
          Text(
            l10n.interviewCallAfterConfirm,
            key: const Key('interview_call_after_confirm'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(fontSize: 13.5, color: dsText),
          ),
        ],
      ),
    );
  }

  /// The catalogue or the addresses are still loading, or failed.
  Widget _detailsPending(AppLocalizations l10n) {
    final error =
        ref.watch(categoriesProvider).error ??
        ref.watch(addressesProvider).error;
    if (error == null) return const LinearProgressIndicator();
    return SnErrorState(
      message: failureMessage(l10n, error),
      onRetry: () => ref
        ..invalidate(categoriesProvider)
        ..invalidate(addressesProvider),
    );
  }

  Widget _slots(
    AppLocalizations l10n,
    AsyncValue<List<InterviewSlot>>? slots,
    DateTime? date,
  ) {
    if (slots == null) return SlotHint(l10n.interviewPickDateFirst);
    if (slots.error is NotFoundFailure) {
      return SnEmptyState(
        title: l10n.workerUnavailableTitle,
        message: l10n.workerUnavailableBody,
        actionLabel: l10n.workerFindAnother,
        actionKey: const Key('interview_slots_find_another_btn'),
        onAction: () => context.go(Routes.workers),
      );
    }
    return slots.when(
      skipLoadingOnRefresh: false,
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => SnErrorState(
        message: failureMessage(l10n, e),
        onRetry: () => ref.invalidate(
          interviewSlotsProvider((workerId: widget.workerId, date: date!)),
        ),
      ),
      data: (all) {
        final now = _now();
        final list = [
          for (final s in all)
            if (isFutureStart(date!, s.startMinutes, now)) s,
        ];
        if (list.isEmpty) {
          return SlotHint(
            l10n.interviewNoSlots,
            key: const Key('interview_no_slots'),
          );
        }
        return InterviewTimeField(
          slots: list,
          selected: _slot?.id,
          onSelect: _busy
              ? null
              : (slot) => setState(() {
                  _slot = slot;
                  _error = null;
                }),
        );
      },
    );
  }
}
