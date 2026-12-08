import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/core/widgets/common.dart';
import 'package:rentacarph_mobile/core/widgets/php_format.dart';

void main() {
  testWidgets('pickup and return each open their Cebu date and time pickers', (
    tester,
  ) async {
    final pickup = DateTime.now().toUtc().add(const Duration(days: 2));
    final end = pickup.add(const Duration(days: 1));
    (DateTime, DateTime)? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RentalDates(pickup, end, (a, b) => selection = (a, b)),
        ),
      ),
    );
    for (final (label, value) in [('Pickup', pickup), ('Return', end)]) {
      final tile = find.widgetWithText(DateSelector, label);
      for (final cue in [
        find.text('Tap to select'),
        find.text(dateLabel(value)),
        find.byIcon(TablerIcons.calendar_month),
        find.byIcon(TablerIcons.calendar_event),
      ]) {
        expect(find.descendant(of: tile, matching: cue), findsOneWidget);
      }
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final (start, finish) = selection!;
      expect(dateLabel(start), dateLabel(pickup));
      expect(dateLabel(finish), dateLabel(end));
      selection = null;
    }
  });
}
