import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/shared/utils/validators.dart';

/// Centralized completion calculation across the four required profile items:
/// 1. Valid full name
/// 2. Valid email address (required by `POST /customers/me`)
/// 3. Home address (supports fractional partial address scoring; capped at one address)
/// 4. Profile photo (required for 100% completion)
///
/// Pre-selected English language (`en`) and optional fields never inflate an empty profile above
/// 0% or push a completed profile above 100%.
int calculateProfileCompletion({
  String? name,
  String? email,
  AddressInput? addressInput,
  Address? address,
  List<Address>? savedAddresses,
  bool hasPhoto = false,
}) {
  final nameScore = name != null && isValidName(name) ? 1.0 : 0.0;
  final emailScore = email != null && isValidEmail(email) ? 1.0 : 0.0;
  final addressScore = _bestAddressScore(
    addressInput: addressInput,
    address: address,
    savedAddresses: savedAddresses,
  );
  final photoScore = hasPhoto ? 1.0 : 0.0;
  final ratio = (nameScore + emailScore + addressScore + photoScore) / 4.0;
  return (ratio * 100).round().clamp(0, 100);
}

/// Calculates completion from persisted backend entities (`CustomerProfile`, saved [addresses],
/// and persisted [photo]) using the exact same weights as [calculateProfileCompletion].
int calculateSavedProfileCompletion({
  CustomerProfile? profile,
  List<Address> addresses = const [],
  ProfilePhoto? photo,
  bool? hasPhoto,
}) => calculateProfileCompletion(
  name: profile?.name,
  email: profile?.email,
  savedAddresses: addresses,
  hasPhoto: hasPhoto ?? photo?.hasImage ?? false,
);

double _bestAddressScore({
  AddressInput? addressInput,
  Address? address,
  List<Address>? savedAddresses,
}) {
  var best = 0.0;
  void consider(double score) {
    if (score > best) best = score;
  }

  if (addressInput != null) {
    consider(
      _addressFieldsScore(
        line: addressInput.line,
        area: addressInput.area,
        city: addressInput.city,
        pincode: addressInput.pincode,
      ),
    );
  }
  if (address != null) {
    consider(
      _addressFieldsScore(
        line: address.line,
        area: address.area,
        city: address.city,
        pincode: address.pincode,
      ),
    );
  }
  if (savedAddresses != null) {
    for (final a in savedAddresses) {
      consider(
        _addressFieldsScore(
          line: a.line,
          area: a.area,
          city: a.city,
          pincode: a.pincode,
        ),
      );
    }
  }
  return best.clamp(0.0, 1.0);
}

double _addressFieldsScore({
  String? line,
  String? area,
  String? city,
  String? pincode,
}) {
  var completed = 0;
  if (!isBlank(line)) completed++;
  if (!isBlank(area)) completed++;
  if (!isBlank(city)) completed++;
  if (pincode != null && isValidPincode(pincode)) completed++;
  return completed / 4.0;
}
