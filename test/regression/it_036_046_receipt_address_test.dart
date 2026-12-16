// IT-036: only a successful payment shows the tick on the receipt.
// IT-046: the requirement wizard shows a saved address's area, once.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/router/routes.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/payment/domain/payment.dart';
import 'package:sevanest_customer/features/payment/presentation/widgets/transaction_parts.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/widgets/discover_chrome.dart';

import '../helpers/discover_harness.dart';

void main() {
  group('IT-036 receipt badge', () {
    for (final status in PaymentStatus.values) {
      testWidgets(status.name, (t) async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DiscoverClock(
                clock: ValueNotifier(0),
                child: ReceiptHero(
                  name: 'Sunita K.',
                  gradient: const [Colors.teal, Colors.blue],
                  status: status,
                  statusLabel: status.name,
                  amount: '₹499',
                  subtitle: 'Cook',
                ),
              ),
            ),
          ),
        );
        expect(find.text(status.name), findsOneWidget);
        expect(
          find.byIcon(Icons.check_rounded),
          status == PaymentStatus.succeeded ? findsOneWidget : findsNothing,
        );
        expect(
          find.byIcon(Icons.close_rounded),
          status == PaymentStatus.failed ? findsOneWidget : findsNothing,
        );
      });
    }
  });

  group('IT-046 address area in the wizard', () {
    const labelled = Address(
      id: 'lbl',
      label: 'Home',
      line: 'Flat 402, Sai Residency',
      area: 'Madhapur',
      city: 'Hyderabad',
      pincode: '500081',
      isDefault: true,
    );
    const unlabelled = Address(
      id: 'bare',
      line: 'Plot 18',
      area: 'Gachibowli',
      city: 'Hyderabad',
      pincode: '500032',
    );
    const noArea = Address(
      id: 'none',
      label: 'Office',
      line: 'Tower B',
      area: '',
      city: 'Hyderabad',
      pincode: '500033',
    );

    testWidgets('shown once, and empty parts leave no stray commas', (t) async {
      final env = await launchDiscover(
        t,
        addresses: const [labelled, unlabelled, noArea],
        height: 1400,
      );
      env.draftNotifier
        ..setService('cook')
        ..setEngagement(EngagementType.fullTime);
      await env.go(Routes.discoverLocation);

      Finder inCard(String id, String text) => find.descendant(
        of: find.byKey(Key('discover_address_$id')),
        matching: find.textContaining(text),
      );
      expect(
        inCard('lbl', 'Flat 402, Sai Residency, Madhapur, Hyderabad 500081'),
        findsOneWidget,
      );
      // No label: the area is the title, so the detail does not repeat it.
      expect(inCard('bare', 'Gachibowli'), findsOneWidget);
      expect(inCard('bare', 'Plot 18, Hyderabad 500032'), findsOneWidget);
      expect(inCard('none', 'Tower B, Hyderabad 500033'), findsOneWidget);
    });
  });
}
