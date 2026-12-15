import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Maps any error to user-facing text. Backend-supplied messages are shown for 4xx business errors
/// (validation / conflict) only, and only when they read like a sentence for a person: anything
/// that looks technical (exception names, SQL, stack traces, JSON, status codes) is replaced.
String failureMessage(AppLocalizations l10n, Object error) {
  final plain = _known(l10n, error);
  if (plain != null) return plain;
  if ((error is ValidationFailure || error is ConflictFailure) &&
      error is AppFailure &&
      isCustomerSafe(error.message)) {
    return error.message!;
  }
  // A 409 with no readable reason is almost always "someone already changed this".
  if (error is ConflictFailure) return l10n.errorConflictGeneric;
  return l10n.errorGeneric;
}

String? _known(AppLocalizations l10n, Object error) {
  if (isNotServiceable(error)) return _notServedMessage(l10n, error);
  if (error is ValidationFailure) {
    switch (error.code) {
      case 'REPLACEMENT_NOT_ELIGIBLE':
        return l10n.wcErrNotEligible;
      case 'REPLACEMENT_REASON_DISABLED':
        return l10n.wcErrReasonDisabled;
      case 'IDEMPOTENCY_KEY_REUSED':
        return l10n.wcErrKeyReused;
      case 'PAYLOAD_TOO_LARGE':
        return l10n.profilePhotoTooBig;
      case 'PHOTO_DELETE_NOT_SUPPORTED':
        return l10n.profilePhotoDeleteUnsupported;
    }
  }
  if (error is ConflictFailure) {
    switch (error.code) {
      case 'IDEMPOTENCY_IN_PROGRESS':
        return l10n.wcErrInProgress;
      case 'DUPLICATE_BOOKING':
        return l10n.errorDuplicateBooking;
      case 'WORKER_UNAVAILABLE':
        return l10n.errorWorkerUnavailable;
      // Create and reschedule answer SLOT_TAKEN; accept-proposal answers INTERVIEW_CONFLICT.
      case 'SLOT_TAKEN' || 'INTERVIEW_CONFLICT':
        return l10n.interviewSlotTaken;
    }
  }
  if (error is NetworkFailure) {
    if (error.offline) return l10n.errorOffline;
    return error.timedOut ? l10n.errorTimeout : l10n.errorNetwork;
  }
  if (error is UnauthorizedFailure) return l10n.errorSessionExpired;
  if (error is ForbiddenFailure) return l10n.errorForbidden;
  if (error is NotFoundFailure) return l10n.errorNotFound;
  if (error is RateLimitedFailure) {
    final s = error.retryAfterSeconds;
    return s == null ? l10n.errorRateLimited : l10n.errorRateLimitedIn(s);
  }
  if (error is ServerFailure) return l10n.errorServer;
  return null;
}

final _technical = RegExp(
  r'exception|error:|stack ?trace|\bsql\b|prisma|\bnull\b|undefined|\bhttps?\b|status ?code|econn|[{}<>]|\.dart',
  caseSensitive: false,
);

bool _isGenericValidationWrapper(String m) {
  final n = m.trim().toLowerCase();
  return n == 'request validation failed' || n == 'validation failed';
}

/// True when a backend message is short, plain text that is safe to show a customer.
bool isCustomerSafe(String? m) =>
    m != null &&
    m.trim().contains(' ') && // a sentence, not a bare code like ERR_STATE
    m.length <= 200 &&
    !_isGenericValidationWrapper(m) &&
    !_technical.hasMatch(m);

/// Maps a raw backend validation message for an address/profile field into clear customer text.
String mapBackendFieldMessage(AppLocalizations l10n, String field, String raw) {
  final lower = raw.trim().toLowerCase();
  final emptyHint =
      lower.contains('should not be empty') ||
      lower.contains('must not be empty') ||
      lower.contains('is required') ||
      lower == 'required';
  if (emptyHint) {
    switch (field) {
      case 'city':
        return l10n.addressErrCityEmpty;
      case 'area':
        return l10n.addressErrAreaEmpty;
      case 'line':
        return l10n.addressErrHouseEmpty;
      case 'line2':
        return l10n.addressErrStreetEmpty;
      case 'pincode':
        return l10n.addressErrPincodeEmpty;
      case 'email':
        return l10n.emailRequired;
    }
  }
  if (field == 'pincode' &&
      (lower.contains('pincode') ||
          lower.contains('match') ||
          lower.contains('digit') ||
          lower.contains('length') ||
          lower.contains('invalid'))) {
    return l10n.pincodeInvalid;
  }
  if (field == 'city' &&
      (lower.contains('longer than') || lower.contains('shorter than'))) {
    return l10n.addressErrCityEmpty;
  }
  if (field == 'area' &&
      (lower.contains('longer than') || lower.contains('shorter than'))) {
    return l10n.addressErrAreaEmpty;
  }
  if (isCustomerSafe(raw)) return raw.trim();
  switch (field) {
    case 'city':
      return l10n.addressErrCityEmpty;
    case 'area':
      return l10n.addressErrAreaEmpty;
    case 'line':
      return l10n.addressErrHouseEmpty;
    case 'line2':
      return l10n.addressErrStreetEmpty;
    case 'pincode':
      return l10n.pincodeInvalid;
    case 'email':
      return l10n.emailInvalid;
    case 'name':
      return l10n.nameInvalid;
    default:
      return l10n.addressErrCheckFields;
  }
}

/// Customer-friendly error text for address and profile submission flows.
String addressSubmissionFailureMessage(AppLocalizations l10n, Object error) {
  if (isNotServiceable(error)) return _notServedMessage(l10n, error);
  if (isCoordinateRejection(error)) return l10n.addressErrLocation;
  if (error is NetworkFailure) return l10n.addressErrNetwork;
  if (error is ServerFailure) return l10n.addressErrGeneric;
  if (error is ValidationFailure) {
    if (error.fieldErrors.isNotEmpty) {
      final first = error.fieldErrors.entries.first;
      return mapBackendFieldMessage(l10n, first.key, first.value);
    }
    if (isCustomerSafe(error.message)) return error.message!;
    return l10n.addressErrCheckFields;
  }
  return failureMessage(l10n, error);
}

/// Like [failureMessage] but never shows text the server wrote (support, safety and notification
/// screens map the codes they know themselves and fall back to this).
String plainFailureMessage(AppLocalizations l10n, Object error) {
  return _known(l10n, error) ?? l10n.errorGeneric;
}

final _coordinateField = RegExp('latitude|longitude', caseSensitive: false);

/// The backend refused the device position. This says nothing about whether the city is served.
bool isCoordinateRejection(Object error) =>
    error is ValidationFailure &&
    (error.fieldErrors.keys.any(_coordinateField.hasMatch) ||
        _coordinateField.hasMatch(error.message ?? ''));

/// `AREA_NOT_AVAILABLE` is about the area alone; the other codes get the city wording.
String _notServedMessage(AppLocalizations l10n, Object error) =>
    error is ValidationFailure && error.code == 'AREA_NOT_AVAILABLE'
    ? l10n.locationAreaNotServed
    : l10n.locationNotServed;

/// Booking refused because the address or area is outside the enabled service areas (422).
bool isNotServiceable(Object error) =>
    error is ValidationFailure &&
    const {
      'OUTSIDE_SERVICE_AREA',
      'AREA_NOT_AVAILABLE',
      'ADDRESS_NOT_SERVICEABLE',
    }.contains(error.code);
