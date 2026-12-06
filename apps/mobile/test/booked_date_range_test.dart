import 'package:flutter_test/flutter_test.dart';
import 'package:rentacarph_mobile/core/config/cebu_time.dart';
import 'package:rentacarph_mobile/data/models/booked_date_range.dart';

void main() {
  test('Cebu calendar blocks both booking endpoints and intervening days', () {
    final booked = BookedDateRange(
      DateTime.parse('2026-12-09T17:00:00Z'),
      DateTime.parse('2026-12-11T17:00:00Z'),
    );

    for (final day in [10, 11, 12]) {
      expect(booked.containsDay(DateTime(2026, 12, day)), isTrue);
    }
    expect(booked.containsDay(DateTime(2026, 12, 9)), isFalse);
    expect(booked.containsDay(DateTime(2026, 12, 13)), isFalse);
    expect(
      booked.overlapsRange(
        cebuInstant(2026, 12, 9, 9),
        cebuInstant(2026, 12, 13, 9),
      ),
      isTrue,
    );
    expect(
      booked.overlapsRange(
        cebuInstant(2026, 12, 9, 9),
        cebuInstant(2026, 12, 10, 9),
      ),
      isTrue,
    );
    expect(
      booked.overlapsRange(
        cebuInstant(2026, 12, 12, 20),
        cebuInstant(2026, 12, 13, 9),
      ),
      isTrue,
    );
    expect(
      booked.overlapsRange(
        cebuInstant(2026, 12, 13, 9),
        cebuInstant(2026, 12, 14, 9),
      ),
      isFalse,
    );
  });
}
