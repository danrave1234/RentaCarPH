import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/core/widgets/curved_crimson_header.dart';
import 'package:rentacarph_mobile/core/widgets/rentacar_logo.dart';
import 'package:rentacarph_mobile/core/widgets/responsive.dart';

void main() {
  testWidgets('both tablet margins scroll the list and collapse the header', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    const content = SizedBox(key: Key('content'), height: 2000);
    await tester.pumpWidget(
      MaterialApp(
        home: HeaderScaffold(
          header: const CurvedCrimsonHeader(
            'Fleet',
            subtitle: 'Available cars',
          ),
          body: Builder(
            builder: (context) => ListView(
              controller: scroll,
              padding: responsivePadding(context),
              children: const [content],
            ),
          ),
        ),
      ),
    );

    final header = find.byType(CurvedCrimsonHeader);
    final expanded = tester.getSize(header).height;
    final card = tester.getRect(find.byKey(content.key!));
    expect(card.left, 180 + inset.left);
    expect(card.right, 1020 - inset.right);
    for (final x in [12.0, 1188.0]) {
      expect(scroll.offset, 0);
      expect(tester.getSize(header).height, expanded);
      await tester.dragFrom(Offset(x, 600), const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0), reason: 'Drag at x=$x');
      expect(tester.getSize(header).height, lessThan(expanded));
      expect(tester.getTopLeft(header).dy, 0);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('header animates across the two scroll thresholds', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HeaderScaffold(
          header: const CurvedCrimsonHeader(
            'Fleet',
            subtitle: 'Available cars',
          ),
          body: ListView(
            controller: scroll,
            children: const [SizedBox(height: 2000)],
          ),
        ),
      ),
    );
    final header = find.byType(CurvedCrimsonHeader);
    final expanded = tester.getSize(header).height;
    double logoHeight() =>
        tester.widget<RentaCarLogo>(find.byType(RentaCarLogo)).height;
    expect(logoHeight(), 32);

    scroll.jumpTo(24);
    await tester.pumpAndSettle();
    expect(tester.getSize(header).height, expanded);
    scroll.jumpTo(25);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(logoHeight(), greaterThan(24));
    expect(logoHeight(), lessThan(32));
    await tester.pumpAndSettle();
    final collapsed = tester.getSize(header).height;
    expect(collapsed, lessThan(expanded));
    expect(logoHeight(), 24);
    expect(find.text('Available cars').hitTestable(), findsNothing);

    scroll.jumpTo(9);
    await tester.pumpAndSettle();
    expect(tester.getSize(header).height, collapsed);
    scroll.jumpTo(8);
    await tester.pumpAndSettle();
    expect(tester.getSize(header).height, expanded);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(logoHeight(), 32);
    expect(find.text('Available cars').hitTestable(), findsOneWidget);
  });

  testWidgets('pushed header body consumes the bottom system inset once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    tester.view.viewPadding = const FakeViewPadding(bottom: 32);
    tester.view.padding = const FakeViewPadding(bottom: 32);
    addTearDown(tester.view.reset);
    const body = SizedBox.expand(key: Key('body'));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HeaderScaffold(
                    header: CurvedCrimsonHeader('Details'),
                    body: body,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final content = find.byKey(body.key!);
    expect(tester.getRect(content).bottom, 768);
    expect(MediaQuery.paddingOf(tester.element(content)).bottom, 0);
  });
}
