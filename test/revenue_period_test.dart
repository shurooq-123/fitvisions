import 'package:fitvisions/screens/revenue_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Revenue filters include the last day and exclude next midnight', () {
    final date = DateTime(2024, 2, 29, 17);
    expect(revenuePeriod('All dates', date, null), isNull);
    final day = revenuePeriod('Daily', date, null)!;
    expect(day.start, DateTime(2024, 2, 29));
    expect(day.end, DateTime(2024, 3));
    final week = revenuePeriod('Weekly', date, null)!;
    expect(week.start, DateTime(2024, 2, 26));
    expect(week.end, DateTime(2024, 3, 4));
    expect(revenuePeriod('Monthly', date, null)!.end, DateTime(2024, 3));
    expect(revenuePeriod('Annually', date, null)!.end, DateTime(2025));
    final custom = DateTimeRange(start: date, end: DateTime(2024, 12, 31));
    expect(revenuePeriod('Custom range', date, custom)!.end, DateTime(2025));
  });
}
