import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/core/widgets/sn_bottom_sheet.dart';

void main() {
  testWidgets('sheet opened from a nested navigator covers the shell nav', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: const SizedBox(
            key: Key('fake_nav'),
            height: 80,
            child: ColoredBox(color: Colors.teal),
          ),
          body: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Builder(
                builder: (ctx) => TextButton(
                  key: const Key('open'),
                  onPressed: () => showSnBottomSheet<void>(
                    ctx,
                    builder: (sheet) => ListTile(
                      key: const Key('opt'),
                      title: const Text('Take photo'),
                      onTap: () => Navigator.of(sheet).pop(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    final nav = tester.getRect(find.byKey(const Key('fake_nav')));
    final opt = tester.getRect(find.byKey(const Key('opt')));
    // Sheet is on the root navigator: the nav is behind the barrier and the option is clear of it.
    expect(find.byKey(const Key('fake_nav')).hitTestable(), findsNothing);
    expect(opt.bottom, lessThanOrEqualTo(nav.bottom));
    await tester.tap(find.byKey(const Key('opt')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opt')), findsNothing);
  });
}
