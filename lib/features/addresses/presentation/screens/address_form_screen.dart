import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/localization/failure_message.dart';
import 'package:sevanest_customer/core/services/location_service.dart';
import 'package:sevanest_customer/core/widgets/async_value_view.dart';
import 'package:sevanest_customer/core/widgets/labeled_field.dart';
import 'package:sevanest_customer/core/widgets/sn_button.dart';
import 'package:sevanest_customer/core/widgets/sn_header.dart';
import 'package:sevanest_customer/core/widgets/sn_states.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/address_form_widgets.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/home_photo_field.dart';
import 'package:sevanest_customer/features/authentication/presentation/screens/splash_screen.dart'
    show splashHoldProvider;
import 'package:sevanest_customer/features/authentication/presentation/widgets/auth_glass.dart';
import 'package:sevanest_customer/features/authentication/presentation/widgets/motion.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/location_widgets.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';
import 'package:sevanest_customer/shared/utils/validators.dart';

/// `/addresses/new` and `/addresses/:id/edit` (modules/02, screen 2.2).
/// [firstTime] = reached right after profile setup: Skip is offered and Save continues to Home.
class AddressFormScreen extends ConsumerWidget {
  const AddressFormScreen({
    this.addressId,
    this.firstTime = false,
    this.prefill,
    super.key,
  });

  /// Area / city / pincode found from the device location (discovery step 3).
  final AddressInput? prefill;

  final String? addressId;
  final bool firstTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final id = addressId;
    final title = id == null ? l10n.addAddress : l10n.editAddressTitle;
    if (id == null) {
      return Scaffold(
        backgroundColor: AppColors.canvasCool,
        body: Column(
          children: [
            SnHeader(
              title: title,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _AddressForm(firstTime: firstTime, prefill: prefill),
            ),
          ],
        ),
      );
    }
    final list = ref.watch(addressesProvider);
    return Scaffold(
      backgroundColor: AppColors.canvasCool,
      body: Column(
        children: [
          SnHeader(
            title: title,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: AsyncValueView<List<Address>>(
              value: list,
              onRetry: () => ref.invalidate(addressesProvider),
              data: (all) {
                final match = all.where((a) => a.id == id);
                if (match.isEmpty) {
                  return SnErrorState(message: l10n.addressNotFound);
                }
                return _AddressForm(initial: match.first, firstTime: firstTime);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The add-address bottom sheet of design screen 08 (same form as `/addresses/new`). Resolves to
/// the saved [Address], or null when closed.
Future<Address?> showAddAddressSheet(
  BuildContext context, {
  AddressInput? prefill,
}) => _showAddressSheet<Address>(context, prefill: prefill);

/// The same sheet for profile setup, where the profile does not exist yet: nothing is saved, the
/// typed address and its (mandatory) home photo come back for the caller to save once the profile
/// exists.
Future<CollectedAddress?> showCollectAddressSheet(
  BuildContext context, {
  AddressInput? initial,
  PickedPhoto? initialPhoto,
}) => _showAddressSheet<CollectedAddress>(
  context,
  prefill: initial,
  photo: initialPhoto,
  collect: true,
);

/// What the profile-setup address sheet hands back.
typedef CollectedAddress = ({AddressInput input, PickedPhoto? photo});

Future<T?> _showAddressSheet<T>(
  BuildContext context, {
  AddressInput? prefill,
  PickedPhoto? photo,
  bool collect = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: AppColors.blue0F2340A38,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.9,
        child: AddressSheetFrame(
          title: l10n.addAddress,
          child: _AddressForm(
            firstTime: false,
            prefill: prefill,
            initialPhoto: photo,
            inSheet: true,
            collect: collect,
          ),
        ),
      ),
    ),
  );
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({
    required this.firstTime,
    this.initial,
    this.prefill,
    this.initialPhoto,
    this.inSheet = false,
    this.collect = false,
  });
  final bool inSheet;

  /// Profile setup: return the typed [AddressInput] instead of saving it.
  final bool collect;
  final AddressInput? prefill;

  /// Photo chosen earlier in profile setup, kept when the sheet is reopened.
  final PickedPhoto? initialPhoto;
  final Address? initial;
  final bool firstTime;

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm>
    with SingleTickerProviderStateMixin {
  static final _fill = AppColors.surface.withValues(alpha: 0.8);
  late final _clock = ScreenClock(
    this,
    motion: ref.read(splashHoldProvider) > Duration.zero,
  );
  bool _locationFound = false;
  bool _areaOpen = false;
  late final ({AddressLabelChoice? choice, String custom}) _initialLabel =
      parseAddressLabelChoice(widget.initial?.label ?? widget.prefill?.label);
  late AddressLabelChoice? _labelChoice = _initialLabel.choice;
  late final _label = TextEditingController(text: _initialLabel.custom);
  late final _house = TextEditingController(
    text: widget.initial == null
        ? (widget.prefill?.line ?? '')
        : _parts(widget.initial).$1,
  );
  late final _street = TextEditingController(
    text: widget.initial == null
        ? (widget.prefill?.line2 ?? '')
        : _parts(widget.initial).$2,
  );
  late final _area = TextEditingController(
    text: widget.initial?.area ?? widget.prefill?.area ?? '',
  );
  late final _city = TextEditingController(
    text: widget.initial?.city ?? widget.prefill?.city ?? '',
  );
  late final _state = TextEditingController(
    text: widget.initial?.state ?? widget.prefill?.state ?? '',
  );
  late final _pincode = TextEditingController(
    text: widget.initial?.pincode ?? widget.prefill?.pincode ?? '',
  );
  bool _houseEdited = false;
  bool _streetEdited = false;
  bool _areaEdited = false;
  bool _cityEdited = false;
  bool _stateEdited = false;
  bool _pincodeEdited = false;
  bool _houseTouched = false;
  bool _streetTouched = false;
  bool _areaTouched = false;
  bool _cityTouched = false;
  bool _pincodeTouched = false;
  bool _submitted = false;
  late bool _default = widget.initial?.isDefault ?? widget.collect;
  late double? _lat = widget.prefill?.latitude;
  late double? _lng = widget.prefill?.longitude;

  /// City and pincode the position was read for: if the form says otherwise, the position is stale.
  late String _locatedCity = widget.prefill?.city ?? '';
  late String _locatedPincode = widget.prefill?.pincode ?? '';
  bool _locating = false;
  LocationOutcome? _locationProblem;
  bool _defaultTouched = false;

  /// A photo chosen in this session (uploaded on save) / the saved one removed by the customer.
  late PickedPhoto? _photo = widget.initialPhoto;
  bool _photoRemoved = false;

  Address? get _initial => widget.initial;
  bool get _isEdit => _initial != null;

  /// House and street: `line` and `line2`. An address saved before `line2` existed kept both in
  /// `line` as "house, street".
  static (String, String) _parts(Address? a) {
    if (a == null) return ('', '');
    final line2 = a.line2;
    if (line2 != null && line2.isNotEmpty) return (a.line, line2);
    final i = a.line.indexOf(', ');
    return i < 0
        ? (a.line, '')
        : (a.line.substring(0, i), a.line.substring(i + 2));
  }

  @override
  void initState() {
    super.initState();
    // First address ever: pre-select "default" (user can still switch it off).
    if (!_isEdit && !widget.collect) {
      ref.read(addressesProvider.future).then((list) {
        if (mounted && list.isEmpty && !_defaultTouched) {
          setState(() => _default = true);
        }
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    for (final c in [_label, _house, _street, _area, _city, _state, _pincode]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _labelChanged =>
      _labelChoice != _initialLabel.choice ||
      (_labelChoice == AddressLabelChoice.other &&
          _label.text.trim() != _initialLabel.custom);

  String _submittedLabel(AppLocalizations l10n) {
    final choice = _labelChoice;
    if (choice == null) return '';
    return labelForChoice(l10n, choice, _label.text);
  }

  bool get _dirty {
    final a = _initial;
    if (a == null) {
      return _labelChoice != null ||
          [
            _house,
            _street,
            _area,
            _city,
            _state,
            _pincode,
          ].any((c) => c.text.isNotEmpty) ||
          _defaultTouched ||
          _photo != null;
    }
    final (house, street) = _parts(a);
    return _house.text.trim() != house ||
        _street.text.trim() != street ||
        _labelChanged ||
        _area.text.trim() != a.area ||
        _city.text.trim() != a.city ||
        _state.text.trim() != (a.state ?? '') ||
        _pincode.text.trim() != a.pincode ||
        _default != a.isDefault ||
        _photo != null ||
        _photoRemoved;
  }

  /// The home photo is mandatory while [addressPhotoEnabled]: a new pick, or the saved one not removed.
  bool get _hasPhoto =>
      !addressPhotoEnabled ||
      _photo != null ||
      (!_photoRemoved && (_initial?.photoUrl?.isNotEmpty ?? false));

  bool get _fieldsValid =>
      _house.text.trim().isNotEmpty &&
      _street.text.trim().isNotEmpty &&
      _area.text.trim().isNotEmpty &&
      _city.text.trim().isNotEmpty &&
      isValidPincode(_pincode.text);

  bool get _valid => _fieldsValid && _hasPhoto;

  void _leave() => widget.inSheet
      ? Navigator.of(context).pop()
      : context.canPop()
      ? context.pop()
      : context.go(Routes.home);

  Future<void> _confirmLeave() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showDiscoverDiscard(
      context,
      title: l10n.discardTitle,
      body: l10n.discardBody,
      keep: l10n.keepEditing,
      discard: l10n.discard,
      keepKey: const Key('dialog_cancel_btn'),
      discardKey: const Key('address_discard_confirm_btn'),
    );
    if (discard && mounted) _leave();
  }

  /// Fills all available address components (and keeps coordinates) from device location while
  /// preserving any values already typed by the customer.
  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationProblem = null;
      _locationFound = false;
    });
    final res = await ref.read(locationServiceProvider).currentAddress();
    if (!mounted) return;
    setState(() => _locating = false);
    final found = res.input;
    if (res.outcome != LocationOutcome.found || found == null) {
      setState(() => _locationProblem = res.outcome);
      return;
    }
    final known = ref.read(serviceAreasProvider).asData?.value ?? const [];
    final foundCity = found.city.trim();
    final resolveForHyderabad =
        foundCity.isEmpty || isServiceableCity(foundCity);
    final match = resolveForHyderabad
        ? known
              .where((a) => a.name.toLowerCase() == found.area.toLowerCase())
              .firstOrNull
        : null;
    // The backend knows Hyderabad's area boundaries: resolve when in or near Hyderabad.
    final resolved = resolveForHyderabad
        ? (match ?? await resolveFoundArea(ref, found))
        : null;
    if (!mounted) return;
    ref.read(addressFormProvider.notifier).clearFailure();
    setState(() {
      if ((!_houseEdited || _house.text.trim().isEmpty) &&
          found.line.isNotEmpty) {
        _house.text = found.line;
      }
      final street = found.line2?.trim() ?? '';
      if ((!_streetEdited || _street.text.trim().isEmpty) &&
          street.isNotEmpty) {
        _street.text = street;
      }
      final resolvedCity = resolved?.city ?? foundCity;
      if ((!_cityEdited || _city.text.trim().isEmpty) &&
          resolvedCity.isNotEmpty) {
        _city.text = resolvedCity;
      }
      final effectiveCity = _city.text.trim();
      final isHyderabad = isServiceableCity(effectiveCity);
      if (!_areaEdited || _area.text.trim().isEmpty) {
        if (!isHyderabad || known.isEmpty) {
          if (found.area.isNotEmpty) _area.text = found.area;
        } else {
          _area.text = resolved?.name ?? '';
        }
      }
      final state = found.state?.trim() ?? '';
      if ((!_stateEdited || _state.text.trim().isEmpty) && state.isNotEmpty) {
        _state.text = state;
      }
      if ((!_pincodeEdited || _pincode.text.trim().isEmpty) &&
          found.pincode.isNotEmpty) {
        _pincode.text = found.pincode;
      }
      _areaOpen = false;
      _lat = found.latitude;
      _lng = found.longitude;
      _locatedCity = resolvedCity;
      _locatedPincode = found.pincode;
      _locationFound = true;
    });
  }

  String? _firstValidationError(AppLocalizations l10n) {
    if (_house.text.trim().isEmpty) return l10n.addressErrHouseEmpty;
    if (_street.text.trim().isEmpty) return l10n.addressErrStreetEmpty;
    if (_area.text.trim().isEmpty) return l10n.addressErrAreaEmpty;
    if (_city.text.trim().isEmpty) return l10n.addressErrCityEmpty;
    if (_pincode.text.trim().isEmpty) return l10n.addressErrPincodeEmpty;
    if (!isValidPincode(_pincode.text)) return l10n.pincodeInvalid;
    if (!_hasPhoto) return l10n.homePhotoRequired;
    return null;
  }

  String? _fieldError(
    AppLocalizations l10n, {
    required bool touched,
    required String value,
    required String emptyMessage,
    required String fieldKey,
    required Map<String, String> backendErrors,
  }) {
    if ((_submitted || touched) && value.trim().isEmpty) return emptyMessage;
    final raw = backendErrors[fieldKey];
    return raw == null ? null : mapBackendFieldMessage(l10n, fieldKey, raw);
  }

  Future<void> _save() async {
    final formState = ref.read(addressFormProvider);
    if (formState.busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!_valid) {
      setState(() {
        _submitted = true;
        _areaOpen = false;
      });
      final err = _firstValidationError(l10n);
      if (err != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                widget.firstTime ? 152 : 104,
              ),
              content: Text(err),
            ),
          );
      }
      return;
    }
    final stateValue = _state.text.trim();
    final labelValue = _submittedLabel(l10n);
    bool moved(String located, String now) =>
        located.trim().isNotEmpty &&
        located.trim().toLowerCase() != now.trim().toLowerCase();
    final stale =
        moved(_locatedCity, _city.text) ||
        moved(_locatedPincode, _pincode.text);
    final located = !stale && isValidPosition(_lat, _lng);
    final lat = located ? _lat : null;
    final lng = located ? _lng : null;
    if (widget.collect) {
      Navigator.of(context).pop((
        input: AddressInput(
          line: _house.text.trim(),
          line2: _street.text.trim(),
          label: labelValue,
          state: stateValue.isEmpty ? null : stateValue,
          area: _area.text.trim(),
          city: _city.text.trim(),
          pincode: _pincode.text.trim(),
          isDefault: true,
          latitude: lat,
          longitude: lng,
        ),
        photo: _photo,
      ));
      return;
    }
    final initial = _initial;
    // The saved position belongs to the old place: coverage must not be judged by it.
    final relocated =
        initial?.latitude != null &&
        (moved(initial!.area, _area.text) ||
            moved(initial.city, _city.text) ||
            moved(initial.pincode, _pincode.text));
    final photoFailedText = l10n.homePhotoUploadFailed;
    final saved = await ref
        .read(addressFormProvider.notifier)
        .save(
          id: _initial?.id,
          makeDefault: _isEdit && _default && !_initial!.isDefault,
          photo: _photo,
          removePhoto: _photoRemoved && _photo == null,
          input: AddressInput(
            line: _house.text.trim(),
            line2: _street.text.trim(),
            label: labelValue,
            state: stateValue.isEmpty ? null : stateValue,
            area: _area.text.trim(),
            city: _city.text.trim(),
            pincode: _pincode.text.trim(),
            isDefault: _default,
            latitude: lat,
            longitude: lng,
            clearCoordinates: relocated,
          ),
        );
    if (!mounted) return;
    if (saved == null) {
      final failure = ref.read(addressFormProvider).failure;
      if (failure != null) {
        // The next Save sends the typed address alone; locating again brings a new position.
        if (isCoordinateRejection(failure)) {
          setState(() {
            _lat = _lng = null;
            _locationFound = false;
          });
        }
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                widget.firstTime ? 152 : 104,
              ),
              content: Text(addressSubmissionFailureMessage(l10n, failure)),
            ),
          );
      }
      return;
    }
    final photoFailed =
        ref.read(addressFormProvider.notifier).photoFailure != null;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            photoFailed
                ? photoFailedText
                : saved.isOutsideServiceCity
                ? l10n.addressSavedOutsideCity
                : l10n.addressSaved,
          ),
        ),
      );
    if (widget.inSheet) {
      Navigator.of(context).pop(saved);
    } else if (widget.firstTime) {
      context.go(Routes.home);
    } else if (context.canPop()) {
      context.pop(saved);
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final yes = await confirmDialog(
      context,
      title: l10n.deleteConfirmTitle,
      body: l10n.deleteConfirmBody,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      confirmKey: const Key('address_delete_confirm_btn'),
      destructive: true,
    );
    if (!yes || !mounted) return;
    final ok = await ref
        .read(addressFormProvider.notifier)
        .delete(_initial!.id);
    if (!mounted) return;
    if (ok) {
      _leave();
    } else if (ref.read(addressFormProvider).failure is ConflictFailure) {
      await infoDialog(
        context,
        body: l10n.addressInUse,
        okLabel: MaterialLocalizations.of(context).okButtonLabel,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final form = ref.watch(addressFormProvider);
    final failure = form.failure;
    final fieldErrors = failure is ValidationFailure
        ? failure.fieldErrors
        : const <String, String>{};
    const displayedFields = {
      'line',
      'line2',
      'area',
      'city',
      'pincode',
      'state',
    };
    final hasUnmappedValidationError =
        failure is ValidationFailure &&
        (fieldErrors.isEmpty ||
            !fieldErrors.keys.any(displayedFields.contains));
    final general =
        failure != null &&
            (failure is! ValidationFailure || hasUnmappedValidationError) &&
            failure is! ConflictFailure
        ? addressSubmissionFailureMessage(l10n, failure)
        // Conflict on save (not delete) is a business rule: show the backend's message.
        : failure is ConflictFailure && isCustomerSafe(failure.message)
        ? failure.message
        : null;
    final areas = ref.watch(serviceAreasProvider);
    final areaList = areas.asData?.value ?? const <ServiceArea>[];
    final isHyderabad = isServiceableCity(_city.text);
    final picker = areaList.isNotEmpty && isHyderabad;
    final houseError = _fieldError(
      l10n,
      touched: _houseTouched,
      value: _house.text,
      emptyMessage: l10n.addressErrHouseEmpty,
      fieldKey: 'line',
      backendErrors: fieldErrors,
    );
    final streetError = _fieldError(
      l10n,
      touched: _streetTouched,
      value: _street.text,
      emptyMessage: l10n.addressErrStreetEmpty,
      fieldKey: 'line2',
      backendErrors: fieldErrors,
    );
    final areaError = _fieldError(
      l10n,
      touched: _areaTouched,
      value: _area.text,
      emptyMessage: l10n.addressErrAreaEmpty,
      fieldKey: 'area',
      backendErrors: fieldErrors,
    );
    final cityError = _fieldError(
      l10n,
      touched: _cityTouched,
      value: _city.text,
      emptyMessage: l10n.addressErrCityEmpty,
      fieldKey: 'city',
      backendErrors: fieldErrors,
    );
    final String? pincodeError;
    if (_pincode.text.trim().isEmpty) {
      pincodeError = (_submitted || _pincodeTouched)
          ? l10n.addressErrPincodeEmpty
          : (fieldErrors['pincode'] == null
                ? null
                : mapBackendFieldMessage(
                    l10n,
                    'pincode',
                    fieldErrors['pincode']!,
                  ));
    } else if (!isValidPincode(_pincode.text)) {
      pincodeError = l10n.pincodeInvalid;
    } else {
      pincodeError = fieldErrors['pincode'] == null
          ? null
          : mapBackendFieldMessage(l10n, 'pincode', fieldErrors['pincode']!);
    }
    final stateError = fieldErrors['state'] == null
        ? null
        : mapBackendFieldMessage(l10n, 'state', fieldErrors['state']!);

    return PopScope(
      canPop: !_dirty || form.busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_isEdit) ...[
                    AddressLocationCard(
                      clock: _clock,
                      locating: _locating,
                      found: _locationFound,
                      failed: _locationProblem != null,
                      onTap: form.busy || _locating
                          ? null
                          : _useCurrentLocation,
                    ),
                    if (_locationProblem case final problem?)
                      _LocationProblemNote(
                        outcome: problem,
                        onAction: () => runLocationProblemAction(
                          ref.read(locationServiceProvider),
                          problem,
                          _useCurrentLocation,
                        ),
                      ),
                    if (_locationFound) ...[
                      const SizedBox(height: 12),
                      AddressFoundMap(
                        clock: _clock,
                        caption: [
                          _area.text.trim(),
                          '${_city.text.trim()} ${_pincode.text.trim()}'.trim(),
                        ].where((s) => s.isNotEmpty).join(' \u00b7 '),
                      ),
                    ],
                    const SizedBox(height: 18),
                  ],
                  Text(
                    l10n.addressLabelName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navyDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AddressLabelChips(
                    selected: _labelChoice,
                    onPick: form.busy
                        ? null
                        : (choice) => setState(() => _labelChoice = choice),
                  ),
                  if (_labelChoice == AddressLabelChoice.other) ...[
                    const SizedBox(height: 12),
                    LabeledField(
                      fill: _fill,
                      name: 'address_label_field',
                      label: l10n.addressCustomLabelName,
                      prefixIcon: Icons.label_outline,
                      hint: l10n.addressLabelHint,
                      controller: _label,
                      enabled: !form.busy,
                      maxLength: 40,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  LabeledField(
                    fill: _fill,
                    name: 'address_line1_field',
                    label: l10n.houseLabel,
                    requiredMark: true,
                    prefixIcon: Icons.apartment_outlined,
                    hint: l10n.houseHint,
                    controller: _house,
                    enabled: !form.busy,
                    textInputAction: TextInputAction.next,
                    error: houseError,
                    onChanged: (_) => setState(() {
                      _houseEdited = true;
                      _houseTouched = true;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  LabeledField(
                    fill: _fill,
                    name: 'address_line2_field',
                    label: l10n.streetLabel,
                    requiredMark: true,
                    prefixIcon: Icons.location_on_outlined,
                    hint: l10n.streetHint,
                    controller: _street,
                    enabled: !form.busy,
                    textInputAction: TextInputAction.next,
                    error: streetError,
                    onChanged: (_) => setState(() {
                      _streetEdited = true;
                      _streetTouched = true;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  LabeledField(
                    fill: _fill,
                    name: 'address_area_field',
                    label: l10n.areaLabel,
                    requiredMark: true,
                    prefixIcon: Icons.map_outlined,
                    hint: picker ? l10n.areaSelectHint : l10n.areaHint,
                    controller: _area,
                    enabled: !form.busy,
                    readOnly: false,
                    onTap: picker
                        ? () => setState(() => _areaOpen = !_areaOpen)
                        : null,
                    suffixIcon: picker
                        ? AnimatedRotation(
                            turns: _areaOpen ? 0.5 : 0,
                            duration: const Duration(milliseconds: 250),
                            child: const Icon(Icons.expand_more_rounded),
                          )
                        : null,
                    helper: areas.hasError && isHyderabad
                        ? l10n.areasUnavailable
                        : null,
                    error: areaError,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {
                      _areaEdited = true;
                      _areaTouched = true;
                      _areaOpen = false;
                    }),
                  ),
                  if (picker && _areaOpen)
                    AddressAreaList(
                      names: [for (final a in areaList) a.name],
                      selected: _area.text.trim(),
                      onPick: (n) => setState(() {
                        _area.text = n;
                        _areaEdited = true;
                        _areaTouched = true;
                        _areaOpen = false;
                      }),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: LabeledField(
                          fill: _fill,
                          name: 'address_city_field',
                          label: l10n.cityLabel,
                          hint: l10n.cityHint,
                          requiredMark: true,
                          controller: _city,
                          enabled: !form.busy,
                          textInputAction: TextInputAction.next,
                          error: cityError,
                          onChanged: (_) => setState(() {
                            _cityEdited = true;
                            _cityTouched = true;
                            if (!isServiceableCity(_city.text)) {
                              _areaOpen = false;
                            }
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: LabeledField(
                          fill: _fill,
                          name: 'address_pincode_field',
                          label: l10n.pincodeLabel,
                          requiredMark: true,
                          hint: l10n.pincodeHint,
                          controller: _pincode,
                          enabled: !form.busy,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          error: pincodeError,
                          onChanged: (_) => setState(() {
                            _pincodeEdited = true;
                            _pincodeTouched = true;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  LabeledField(
                    fill: _fill,
                    name: 'address_state_field',
                    label: l10n.stateLabel,
                    hint: l10n.stateHint,
                    prefixIcon: Icons.public_outlined,
                    controller: _state,
                    enabled: !form.busy,
                    textInputAction: TextInputAction.done,
                    error: stateError,
                    onChanged: (_) => setState(() => _stateEdited = true),
                  ),
                  const SizedBox(height: 18),
                  if (addressPhotoEnabled) ...[
                    HomePhotoField(
                      showRequired: _submitted || _fieldsValid,
                      photo: _photo,
                      url: _photoRemoved ? null : _initial?.photoUrl,
                      enabled: !form.busy,
                      onPicked: (p) => setState(() {
                        _photo = p;
                        _photoRemoved = false;
                      }),
                      onRemoved: () => setState(() {
                        _photo = null;
                        _photoRemoved = true;
                      }),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  SwitchListTile(
                    key: const Key('address_default_switch'),
                    contentPadding: EdgeInsets.zero,
                    // activeTrackColor is ignored while disabled: the locked default
                    // switch must still read as on.
                    trackColor: WidgetStateProperty.resolveWith(
                      (s) => !s.contains(WidgetState.selected)
                          ? AppColors.slate400Light
                          : s.contains(WidgetState.disabled)
                          ? AppColors.teal.withValues(alpha: 0.5)
                          : AppColors.teal,
                    ),
                    thumbColor: const WidgetStatePropertyAll(AppColors.surface),
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    title: Text(
                      l10n.setAsDefault,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: authNavy,
                      ),
                    ),
                    subtitle: Text(
                      !(_initial?.isDefault ?? false)
                          ? l10n.setAsDefaultSub
                          : ref.watch(addressesProvider).value?.length == 1
                          ? l10n.alreadyDefaultOnly
                          : l10n.alreadyDefault,
                    ),
                    value: _default,
                    // The API can't unset a default: another address must be made default instead.
                    onChanged: form.busy || (_initial?.isDefault ?? false)
                        ? null
                        : (v) => setState(() {
                            _default = v;
                            _defaultTouched = true;
                          }),
                  ),
                  if (general != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    FormErrorBanner(
                      general,
                      key: const Key('address_error_banner'),
                    ),
                  ],
                  if (_isEdit) ...[
                    const SizedBox(height: AppSpacing.md),
                    TextButton.icon(
                      key: const Key('address_delete_btn'),
                      onPressed: form.busy ? null : _delete,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      label: Text(
                        l10n.deleteAddress,
                        style: const TextStyle(color: AppColors.danger),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.6),
              border: Border(
                top: BorderSide(color: authNavy.withValues(alpha: 0.08)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.s12,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AuthCta(
                      key: const Key('address_save_btn'),
                      clock: _clock,
                      breathe: true,
                      showArrow: false,
                      radius: 17,
                      label: l10n.saveAddress,
                      loadingLabel: l10n.saving,
                      loading: form.busy,
                      onPressed: form.busy ? null : _save,
                    ),
                    if (widget.firstTime)
                      SnButton(
                        key: const Key('address_skip_btn'),
                        label: l10n.skipForNow,
                        variant: SnButtonVariant.text,
                        onPressed: form.busy
                            ? null
                            : () => context.go(Routes.home),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Why "Use my current location" failed, in plain words, with the one action that helps. The form
/// stays fully usable: the address can always be typed in.
class _LocationProblemNote extends StatelessWidget {
  const _LocationProblemNote({required this.outcome, required this.onAction});
  final LocationOutcome outcome;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final info = locationProblemInfo(AppLocalizations.of(context), outcome);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            info.body,
            key: const Key('address_location_error'),
            style: const TextStyle(
              color: AppColors.red700,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          TextButton(
            key: const Key('address_location_action_btn'),
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(info.action),
          ),
        ],
      ),
    );
  }
}
