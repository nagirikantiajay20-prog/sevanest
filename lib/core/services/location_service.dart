import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';

enum LocationOutcome {
  found,
  denied,
  deniedForever,

  /// The phone's location switch (GPS) is off.
  gpsOff,

  /// A temporary failure: no fix in time, or nothing found for the position.
  unavailable,

  /// The address lookup could not reach the network.
  network,
}

class LocationResult {
  const LocationResult(this.outcome, [this.input]);
  final LocationOutcome outcome;

  /// Address components parsed from reverse geocoding (omitting empty/unavailable fields).
  final AddressInput? input;
}

final _plusCodeRe = RegExp(
  r'^[23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{0,4}$',
  caseSensitive: false,
);
final _coordRe = RegExp(r'^-?\d+(?:\.\d+)?(?:\s*[,;\s]\s*-?\d+(?:\.\d+)?)$');
final _decimalCoordRe = RegExp(r'^-?\d{1,3}\.\d+$');

bool _isNoiseComponent(String value) {
  final t = value.trim();
  if (t.isEmpty) return true;
  if (t.toLowerCase() == 'unnamed road') return true;
  if (_plusCodeRe.hasMatch(t)) return true;
  if (_coordRe.hasMatch(t) || _decimalCoordRe.hasMatch(t) || t.contains('°')) {
    return true;
  }
  return false;
}

String? _cleanPart(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (_isNoiseComponent(trimmed)) return null;
  return trimmed;
}

bool _matchesAny(String candidate, Iterable<String?> others) {
  final norm = candidate.trim().toLowerCase();
  for (final o in others) {
    if (o != null && o.trim().toLowerCase() == norm) return true;
  }
  return false;
}

List<String> _cleanSegments(String? raw) {
  if (raw == null) return const [];
  return [
    for (final s in raw.split(','))
      if (!_isNoiseComponent(s)) s.trim(),
  ];
}

/// Maps a platform [Placemark] to [AddressInput] without fabricating missing parts or inserting
/// coordinates / Google Plus Codes.
AddressInput mapPlacemarkToAddressInput(
  Placemark m, {
  required double latitude,
  required double longitude,
}) {
  final subT = _cleanPart(m.subThoroughfare);
  final thoro = _cleanPart(m.thoroughfare);
  final subLocality = _cleanPart(m.subLocality);
  final locality = _cleanPart(m.locality);
  final subAdmin = _cleanPart(m.subAdministrativeArea);
  final state = _cleanPart(m.administrativeArea);
  final pincode = _cleanPart(m.postalCode) ?? '';
  final country = _cleanPart(m.country);
  final city = locality ?? subAdmin ?? '';
  final area = (subLocality != null && subLocality.isNotEmpty)
      ? subLocality
      : city;

  final excludeHigher = <String?>[
    thoro,
    subLocality,
    locality,
    subAdmin,
    state,
    pincode.isEmpty ? null : pincode,
    country,
  ];

  // Clean House / Building from subThoroughfare and distinct building/premise `name`.
  final nameParts = [
    for (final seg in _cleanSegments(m.name))
      if (!_matchesAny(seg, [subT, ...excludeHigher])) seg,
  ];
  final distinctName = nameParts.isEmpty ? null : nameParts.join(', ');
  final String house;
  if (subT != null && distinctName != null) {
    house = distinctName.toLowerCase().contains(subT.toLowerCase())
        ? distinctName
        : '$subT, $distinctName';
  } else {
    house = subT ?? distinctName ?? '';
  }

  // Clean Street from thoroughfare, falling back to non-duplicate parts of formatted `street`.
  String? street = thoro;
  if (street == null) {
    final streetParts = [
      for (final seg in _cleanSegments(m.street))
        if (!_matchesAny(seg, [
          if (house.isNotEmpty) house,
          subT,
          distinctName,
          ...excludeHigher,
        ]))
          seg,
    ];
    if (streetParts.isNotEmpty) {
      street = streetParts.join(', ');
    }
  }

  return AddressInput(
    line: house,
    line2: street,
    area: area,
    city: city,
    state: state,
    pincode: pincode,
    latitude: latitude,
    longitude: longitude,
  );
}

/// Device GPS + reverse geocoding behind an interface so widget tests need no platform plugin.
abstract interface class LocationService {
  Future<LocationResult> currentAddress();
  Future<void> openSettings();

  /// The phone's location (GPS) switch.
  Future<void> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationResult> currentAddress() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationOutcome.gpsOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        return const LocationResult(LocationOutcome.deniedForever);
      }
      if (perm == LocationPermission.denied) {
        return const LocationResult(LocationOutcome.denied);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 15),
        ),
      );
      final marks = await Geocoding().placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );
      if (marks.isEmpty) {
        return const LocationResult(LocationOutcome.unavailable);
      }
      return LocationResult(
        LocationOutcome.found,
        mapPlacemarkToAddressInput(
          marks.first,
          latitude: pos.latitude,
          longitude: pos.longitude,
        ),
      );
    } on SocketException {
      return const LocationResult(LocationOutcome.network);
    } on PlatformException catch (e) {
      // geocoding reports a failed network lookup as IO_ERROR
      return LocationResult(
        e.code == 'IO_ERROR'
            ? LocationOutcome.network
            : LocationOutcome.unavailable,
      );
    } on LocationServiceDisabledException {
      return const LocationResult(LocationOutcome.gpsOff);
    } on PermissionDeniedException {
      return const LocationResult(LocationOutcome.denied);
    } on Object {
      return const LocationResult(LocationOutcome.unavailable);
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => GeolocatorLocationService(),
);
