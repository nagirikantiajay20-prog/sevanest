import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_photo.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/domain/profile_completion.dart';

void main() {
  group('calculateProfileCompletion (including profile photo)', () {
    test('new user with empty or null profile starts at 0%', () {
      expect(calculateProfileCompletion(), 0);
      expect(calculateProfileCompletion(name: '', email: ''), 0);
      expect(calculateProfileCompletion(name: '   ', email: '   '), 0);
    });

    test('entering only valid name gives 25% (no 10% -> 45% jump)', () {
      expect(calculateProfileCompletion(name: 'Priya Sharma'), 25);
      expect(calculateProfileCompletion(name: 'P'), 0);
    });

    test('entering valid name and email updates proportionally to 50%', () {
      expect(
        calculateProfileCompletion(
          name: 'Priya Sharma',
          email: 'priya@example.com',
        ),
        50,
      );
      expect(
        calculateProfileCompletion(
          name: 'Priya Sharma',
          email: 'invalid-email',
        ),
        25,
      );
    });

    test('partial address reflects partial field completeness below 75%', () {
      const onePart = AddressInput(
        line: 'Flat 402',
        area: '',
        city: '',
        pincode: '',
      );
      const twoParts = AddressInput(
        line: 'Flat 402',
        area: 'Madhapur',
        city: '',
        pincode: '',
      );
      const threePartsInvalidPin = AddressInput(
        line: 'Flat 402',
        area: 'Madhapur',
        city: 'Hyderabad',
        pincode: '50008',
      );
      expect(
        calculateProfileCompletion(
          name: 'Priya Sharma',
          email: 'priya@example.com',
          addressInput: onePart,
        ),
        56,
      );
      expect(
        calculateProfileCompletion(
          name: 'Priya Sharma',
          email: 'priya@example.com',
          addressInput: twoParts,
        ),
        63,
      );
      expect(
        calculateProfileCompletion(
          name: 'Priya Sharma',
          email: 'priya@example.com',
          addressInput: threePartsInvalidPin,
        ),
        69,
      );
    });

    test(
      'name, email and complete address reach 75% without profile photo and 100% with photo',
      () {
        const complete = AddressInput(
          line: 'Flat 402',
          line2: 'Sai Residency',
          area: 'Madhapur',
          city: 'Hyderabad',
          pincode: '500081',
        );
        expect(
          calculateProfileCompletion(
            name: 'Priya Sharma',
            email: 'priya@example.com',
            addressInput: complete,
          ),
          75,
        );
        expect(
          calculateProfileCompletion(
            name: 'Priya Sharma',
            email: 'priya@example.com',
            addressInput: complete,
            hasPhoto: true,
          ),
          100,
        );
        expect(calculateProfileCompletion(hasPhoto: true), 25);
      },
    );

    test(
      'existing saved profile, addresses and photo match accurately and update when photo changes',
      () {
        const partialProfile = CustomerProfile(
          name: 'Asha Rao',
          email: '',
          preferredLanguage: 'en',
        );
        expect(calculateSavedProfileCompletion(profile: partialProfile), 25);

        const fullProfile = CustomerProfile(
          name: 'Asha Rao',
          email: 'asha@example.com',
          preferredLanguage: 'en',
        );
        expect(calculateSavedProfileCompletion(profile: fullProfile), 50);

        const addr1 = Address(
          id: 'a1',
          line: 'Flat 402, Sai Residency',
          area: 'Madhapur',
          city: 'Hyderabad',
          pincode: '500081',
        );
        const addr2 = Address(
          id: 'a2',
          line: 'Plot 18',
          area: 'Gachibowli',
          city: 'Hyderabad',
          pincode: '500032',
        );
        expect(
          calculateSavedProfileCompletion(
            profile: fullProfile,
            addresses: const [addr1, addr2],
          ),
          75,
        );

        final withUrlPhoto = calculateSavedProfileCompletion(
          profile: fullProfile,
          addresses: const [addr1, addr2],
          photo: const ProfilePhoto(url: 'https://img.test/avatar.png'),
        );
        expect(withUrlPhoto, 100);

        final withBytesPhoto = calculateSavedProfileCompletion(
          profile: fullProfile,
          addresses: const [addr1],
          photo: ProfilePhoto(bytes: Uint8List.fromList([1, 2, 3])),
        );
        expect(withBytesPhoto, 100);

        // Deleting/clearing photo recalculates back to 75%.
        expect(
          calculateSavedProfileCompletion(
            profile: fullProfile,
            addresses: const [addr1, addr2],
            photo: null,
          ),
          75,
        );
        expect(withUrlPhoto, inInclusiveRange(0, 100));
      },
    );
  });
}
