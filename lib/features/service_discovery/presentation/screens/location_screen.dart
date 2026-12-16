import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/core/services/location_service.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/addresses/presentation/screens/address_form_screen.dart';
import 'package:sevanest_customer/features/authentication/presentation/widgets/auth_glass.dart'
    show authSerif;
import 'package:sevanest_customer/features/home/presentation/providers/home_providers.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_scaffold.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/location_widgets.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// `/discover/location` (screen 08, step 3 of 6): pick the address workers must serve.
/// States: loading, error, no saved addresses, list (Home / Office selected), finding GPS,
/// permission denied. "Add address" reuses the shared address form.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({this.edit = false, super.key});
  final bool edit;

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  bool _finding = false;
  LocationOutcome? _problem;
  bool _seeded = false;

  /// Default selection: the draft's address, else the Home chip choice, else the default address.
  void _seed(List<Address> list) {
    if (_seeded || list.isEmpty) return;
    _seeded = true;
    final notifier = ref.read(requirementDraftProvider.notifier);
    final current = ref.read(requirementDraftProvider).address;
    final stillThere = list.where((a) => a.id == current?.id).firstOrNull;
    if (stillThere != null) return;
    final chip = ref.read(selectedAddressProvider);
    final pick =
        list.where((a) => a.id == chip?.id).firstOrNull ??
        list.where((a) => a.isDefault).firstOrNull ??
        list.first;
    Future.microtask(() => notifier.setAddress(pick));
  }

  Future<void> _add([AddressInput? prefill]) async {
    final saved = await showAddAddressSheet(context, prefill: prefill);
    if (saved != null && mounted) {
      ref.read(requirementDraftProvider.notifier).setAddress(saved);
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_finding) return;
    setState(() {
      _finding = true;
      _problem = null;
    });
    final res = await ref.read(locationServiceProvider).currentAddress();
    if (!mounted) return;
    setState(() => _finding = false);
    switch (res.outcome) {
      case LocationOutcome.found:
        final found = res.input;
        final area = found == null ? null : await resolveFoundArea(ref, found);
        await _add(
          found == null || area == null
              ? found
              : AddressInput(
                  line: found.line,
                  line2: found.line2,
                  state: found.state,
                  area: area.name,
                  city: area.city ?? found.city,
                  pincode: found.pincode,
                  latitude: found.latitude,
                  longitude: found.longitude,
                ),
        );
      case _:
        setState(() => _problem = res.outcome);
    }
  }

  /// An area outside `GET /service-areas` is not served; no list (call failed or empty) = no block.
  bool _served(Address a, List<ServiceArea>? areas) =>
      a.isServiceable ??
      isServiceableCity(a.city) &&
          (areas == null ||
              areas.isEmpty ||
              areas.any((s) => s.name.toLowerCase() == a.area.toLowerCase()));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = ref.watch(requirementDraftProvider);
    final addresses = ref.watch(addressesProvider);
    final list = addresses.value;
    if (list != null) _seed(list);

    final selected = list?.where((a) => a.id == draft.address?.id).firstOrNull;
    // An edit reloads the list: later steps and search must see the new details, not the snapshot.
    if (selected != null && !identical(selected, draft.address)) {
      Future.microtask(() {
        if (!mounted) return;
        // Another card may have been tapped meanwhile: only refresh the same address.
        if (ref.read(requirementDraftProvider).address?.id == selected.id) {
          ref.read(requirementDraftProvider.notifier).setAddress(selected);
        }
      });
    }
    // Module 04: an area outside `GET /service-areas` blocks Continue.
    final areas = ref.watch(serviceAreasProvider).value;
    final served = selected == null || _served(selected, areas);
    final canContinue = selected != null && served && draft.engagement != null;

    Widget body;
    if (addresses.hasError && list == null) {
      body = StepErrorCard(
        title: l10n.locationLoadFailedTitle,
        body: l10n.discoverLoadFailedBody,
        onRetry: () => ref.read(addressesProvider.notifier).refresh(),
      );
    } else if (list == null) {
      body = const AddressSkeleton();
    } else if (list.isEmpty) {
      body = NoAddressCard(onAdd: _add);
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(l10n.locationSaved, style: authSerif(20, 1.25)),
                ),
              ),
              Text(
                l10n.locationSavedCount(list.length),
                style: AppText.body.copyWith(fontSize: 14, color: dsMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final (i, a) in list.indexed) ...[
            AddressCard(
              address: a,
              index: i,
              selected: a.id == selected?.id,
              served: _served(a, areas),
              onTap: () =>
                  ref.read(requirementDraftProvider.notifier).setAddress(a),
              onEdit: () => context.push<Object?>(
                Routes.path(Routes.addressEdit, {'id': a.id}),
              ),
              onMakeDefault: () =>
                  ref.read(addressesProvider.notifier).setDefault(a.id),
            ),
            const SizedBox(height: 12),
          ],
          AddAddressButton(onTap: _add),
        ],
      );
    }

    return DiscoverScaffold(
      step: 3,
      title: l10n.locationTitle,
      continueLabel: selected == null
          ? null
          : l10n.locationContinueTo(
              selected.area.isEmpty ? selected.city : selected.area,
            ),
      onContinue: canContinue
          ? () => discoverContinue(
              context,
              edit: widget.edit,
              next: Routes.discoverTiming,
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.only(top: 18, bottom: 24),
        children: [
          DiscoverRise(
            delayMs: 0,
            child: StepHeading(
              heading: l10n.locationHeading,
              sub: l10n.locationSub,
            ),
          ),
          const SizedBox(height: 16),
          DiscoverRise(
            delayMs: 200,
            child: CurrentLocationButton(
              finding: _finding,
              onTap: _useCurrentLocation,
            ),
          ),
          const SizedBox(height: 12),
          if (_problem case final problem?) ...[
            PermissionOffCard(
              outcome: problem,
              onAction: () => runLocationProblemAction(
                ref.read(locationServiceProvider),
                problem,
                _useCurrentLocation,
              ),
              onChooseSaved: () => setState(() => _problem = null),
            ),
            const SizedBox(height: 12),
          ],
          if (!served) ...[
            NotServedNote(
              // The server's reason wins; without a verdict the city name decides.
              areaOnly: selected.isServiceable == null
                  ? isServiceableCity(selected.city)
                  : selected.unserviceableReason == 'AREA_NOT_SERVICEABLE',
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }
}
