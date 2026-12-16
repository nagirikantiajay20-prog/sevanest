import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/domain/requirement_draft.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/engagement_labels.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/choice_pill.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// A request needs a service, a type of work and an address.
bool hasBookableRequirement(RequirementDraft d) =>
    d.serviceId != null && d.engagement != null && d.address != null;

/// What an interview request for one worker will be booked with, and which parts the customer
/// still has to be asked because the draft does not already have them.
class InterviewRequirement {
  const InterviewRequirement._({
    required this.requirement,
    required this.services,
    required this.engagements,
    required this.addresses,
    required this.askService,
    required this.askEngagement,
    required this.askAddress,
  });

  /// [draft] is reused only for a service this worker offers; [serviceId], [engagement] and
  /// [addressId] are the customer's picks on the form. A single possible answer, or the default
  /// address, is preselected.
  factory InterviewRequirement.resolve({
    required RequirementDraft draft,
    required List<String> workerServices,
    required List<ServiceCategory> catalogue,
    required List<Address> saved,
    String? serviceId,
    EngagementType? engagement,
    String? addressId,
  }) {
    String key(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    final offered = {for (final s in workerServices) key(s)};
    bool offers(ServiceCategory c) =>
        offered.contains(key(c.name)) || offered.contains(key(c.id));
    // "Others" needs a written description, which this form does not collect.
    final listed = catalogue.where((c) => c.id != otherServiceId).toList();
    final matching = listed.where(offers).toList();
    // A worker card without recognisable services leaves the whole catalogue to choose from.
    final services = matching.isEmpty ? listed : matching;

    final reuse =
        draft.serviceId != null &&
        (matching.isEmpty ||
            catalogue.any((c) => c.id == draft.serviceId && offers(c)));
    final chosenService = reuse
        ? draft.serviceId
        : serviceId ?? (services.length == 1 ? services.single.id : null);
    final category = catalogue.where((c) => c.id == chosenService).firstOrNull;
    final engagements = [
      for (final o in category?.engagements ?? const <EngagementOption>[])
        if (o.available) o.type,
    ];
    final drafted = reuse ? draft.engagement : null;
    final chosenEngagement =
        drafted ??
        (engagements.contains(engagement)
            ? engagement
            : engagements.length == 1
            ? engagements.single
            : null);
    final address =
        draft.address ??
        saved.where((a) => a.id == addressId).firstOrNull ??
        saved.where((a) => a.isDefault).firstOrNull ??
        (saved.length == 1 ? saved.single : null);

    var requirement = reuse
        ? draft
        : RequirementDraft(serviceId: chosenService);
    if (chosenEngagement != null) {
      requirement = requirement.withEngagement(chosenEngagement);
    }
    if (address != null) requirement = requirement.withAddress(address);

    return InterviewRequirement._(
      requirement: requirement,
      services: services,
      engagements: engagements,
      addresses: saved,
      askService: !reuse,
      askEngagement: drafted == null,
      askAddress: draft.address == null,
    );
  }

  final RequirementDraft requirement;
  final List<ServiceCategory> services;
  final List<EngagementType> engagements;
  final List<Address> addresses;
  final bool askService;
  final bool askEngagement;
  final bool askAddress;

  bool get asksAnything => askService || askEngagement || askAddress;
  bool get complete => hasBookableRequirement(requirement);
}

/// The missing details, asked inside the interview form.
class InterviewRequirementFields extends StatelessWidget {
  const InterviewRequirementFields({
    required this.value,
    required this.onService,
    required this.onEngagement,
    required this.onAddress,
    required this.onAddAddress,
    super.key,
  });

  final InterviewRequirement value;
  final ValueChanged<String> onService;
  final ValueChanged<EngagementType> onEngagement;
  final ValueChanged<String> onAddress;
  final VoidCallback onAddAddress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = value.requirement;
    List<Widget> group(String title, List<Widget> pills) => [
      Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.md,
          bottom: AppSpacing.sm,
        ),
        child: Text(title, style: AppText.label),
      ),
      Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: pills),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (value.askService)
          ...group(l10n.interviewDetailsService, [
            for (final c in value.services)
              ChoicePill(
                key: Key('interview_service_${c.id}'),
                label: c.name,
                selected: r.serviceId == c.id,
                onTap: () => onService(c.id),
              ),
          ]),
        if (value.askEngagement && value.engagements.isNotEmpty)
          ...group(l10n.interviewDetailsEngagement, [
            for (final e in value.engagements)
              ChoicePill(
                key: Key('interview_engagement_${e.name}'),
                label: engagementLabels(l10n, e).name,
                selected: r.engagement == e,
                onTap: () => onEngagement(e),
              ),
          ]),
        if (value.askAddress) ...[
          ...group(l10n.interviewDetailsAddress, [
            for (final a in value.addresses)
              ChoicePill(
                key: Key('interview_address_${a.id}'),
                label: [
                  a.label,
                  a.area,
                ].nonNulls.where((s) => s.isNotEmpty).join(' · '),
                selected: r.address?.id == a.id,
                onTap: () => onAddress(a.id),
              ),
          ]),
          TextButton.icon(
            key: const Key('interview_add_address_btn'),
            onPressed: onAddAddress,
            icon: const Icon(Icons.add),
            label: Text(l10n.addAddress),
          ),
        ],
      ],
    );
  }
}
