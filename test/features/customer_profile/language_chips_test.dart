import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_profile_providers.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/widgets/language_chips.dart';

void main() {
  group('LanguageChips widget tests (BUG-CUST-001)', () {
    testWidgets('renders all 6 languages in three-column grid mode', (t) async {
      String? selectedCode = 'en';

      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => LanguageChips(
                threeColumns: true,
                selected: selectedCode ?? 'en',
                onSelected: (code) => setState(() => selectedCode = code),
              ),
            ),
          ),
        ),
      );

      for (final l in profileLanguages) {
        expect(
          find.byKey(Key('profile_language_chip_${l.code}')),
          findsOneWidget,
        );
        expect(find.text(l.label), findsOneWidget);
      }

      // Default selected is English
      final enSemantics = t.getSemantics(
        find.byKey(const Key('profile_language_chip_en')),
      );
      expect(enSemantics.flagsCollection.isSelected, Tristate.isTrue);

      // Tap Hindi
      await t.tap(find.byKey(const Key('profile_language_chip_hi')));
      await t.pumpAndSettle();
      expect(selectedCode, 'hi');

      final hiSemantics = t.getSemantics(
        find.byKey(const Key('profile_language_chip_hi')),
      );
      expect(hiSemantics.flagsCollection.isSelected, Tristate.isTrue);

      // Tap Telugu
      await t.tap(find.byKey(const Key('profile_language_chip_te')));
      await t.pumpAndSettle();
      expect(selectedCode, 'te');

      // Tap Tamil
      await t.tap(find.byKey(const Key('profile_language_chip_ta')));
      await t.pumpAndSettle();
      expect(selectedCode, 'ta');

      // Tap Kannada
      await t.tap(find.byKey(const Key('profile_language_chip_kn')));
      await t.pumpAndSettle();
      expect(selectedCode, 'kn');

      // Tap Marathi
      await t.tap(find.byKey(const Key('profile_language_chip_mr')));
      await t.pumpAndSettle();
      expect(selectedCode, 'mr');
    });

    testWidgets('renders all 6 languages in Wrap choice-chip mode', (t) async {
      String? selectedCode = 'en';

      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => LanguageChips(
                threeColumns: false,
                selected: selectedCode ?? 'en',
                onSelected: (code) => setState(() => selectedCode = code),
              ),
            ),
          ),
        ),
      );

      for (final l in profileLanguages) {
        expect(
          find.byKey(Key('profile_language_chip_${l.code}')),
          findsOneWidget,
        );
        expect(find.text(l.label), findsOneWidget);
      }

      // Tap Telugu
      await t.tap(find.byKey(const Key('profile_language_chip_te')));
      await t.pumpAndSettle();
      expect(selectedCode, 'te');
    });
  });
}
