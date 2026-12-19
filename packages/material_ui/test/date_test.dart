// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DateUtils', () {
    test('dateOnly keeps a UTC date in UTC', () {
      final DateTime result = DateUtils.dateOnly(DateTime.utc(1970, 1, 1, 23, 59));
      expect(result.isUtc, isTrue);
      expect(result, DateTime.utc(1970));
      expect(DateUtils.dateOnly(DateTime.utc(1970)).toUtc(), DateTime.utc(1970));
    });

    test('dateOnly keeps a local date in local time', () {
      final DateTime result = DateUtils.dateOnly(DateTime(1970, 1, 1, 23, 59));
      expect(result.isUtc, isFalse);
      expect(result, DateTime(1970));
    });

    test('datesOnly keeps UTC dates in UTC', () {
      final DateTimeRange result = DateUtils.datesOnly(
        DateTimeRange(start: DateTime.utc(1970, 1, 1, 23), end: DateTime.utc(1970, 1, 2, 1)),
      );
      expect(result.start.isUtc, isTrue);
      expect(result.end.isUtc, isTrue);
      expect(result, DateTimeRange(start: DateTime.utc(1970), end: DateTime.utc(1970, 1, 2)));
    });

    test('datesOnly keeps local dates in local time', () {
      final DateTimeRange result = DateUtils.datesOnly(
        DateTimeRange(start: DateTime(1970, 1, 1, 23), end: DateTime(1970, 1, 2, 1)),
      );
      expect(result, DateTimeRange(start: DateTime(1970), end: DateTime(1970, 1, 2)));
    });

    test('datesOnly of a range with one UTC and one local date returns local dates', () {
      // At UTC+8 the UTC start would otherwise land after the local end, which
      // the DateTimeRange constructor rejects.
      final DateTimeRange result = DateUtils.datesOnly(
        DateTimeRange(start: DateTime.utc(2023, 1, 2, 1), end: DateTime(2023, 1, 2, 10)),
      );
      expect(result.start.isUtc, isFalse);
      expect(result.end.isUtc, isFalse);
      expect(result, DateTimeRange(start: DateTime(2023, 1, 2), end: DateTime(2023, 1, 2)));
    });

    test('addDaysToDate keeps a UTC date in UTC', () {
      final DateTime result = DateUtils.addDaysToDate(DateTime.utc(2026, 1, 31, 23), 1);
      expect(result.isUtc, isTrue);
      expect(result, DateTime.utc(2026, 2));
      expect(DateUtils.addDaysToDate(DateTime.utc(2026, 3, 1, 12), -1), DateTime.utc(2026, 2, 28));
    });

    test('addDaysToDate keeps a local date in local time', () {
      final DateTime result = DateUtils.addDaysToDate(DateTime(2026, 1, 31, 23), 1);
      expect(result.isUtc, isFalse);
      expect(result, DateTime(2026, 2));
    });

    test('addMonthsToMonthDate keeps a UTC date in UTC', () {
      final DateTime result = DateUtils.addMonthsToMonthDate(DateTime.utc(2026, 12, 31, 23), 1);
      expect(result.isUtc, isTrue);
      expect(result, DateTime.utc(2027));
      expect(DateUtils.addMonthsToMonthDate(DateTime.utc(2026, 1, 15), -1), DateTime.utc(2025, 12));
    });

    test('addMonthsToMonthDate keeps a local date in local time', () {
      final DateTime result = DateUtils.addMonthsToMonthDate(DateTime(2026, 12, 31, 23), 1);
      expect(result.isUtc, isFalse);
      expect(result, DateTime(2027));
    });

    test('isSameDay and isSameMonth read each date in its own time zone', () {
      expect(DateUtils.isSameDay(DateTime.utc(2026, 1, 1, 23), DateTime(2026)), isTrue);
      expect(DateUtils.isSameDay(DateTime(2026), DateTime.utc(2026, 1, 1, 23)), isTrue);
      expect(DateUtils.isSameDay(DateTime.utc(2026, 1, 1, 23), DateTime(2026, 1, 2)), isFalse);
      expect(DateUtils.isSameMonth(DateTime.utc(2026, 1, 31, 23), DateTime(2026)), isTrue);
      expect(DateUtils.isSameMonth(DateTime.utc(2026, 1, 31, 23), DateTime(2026, 2)), isFalse);
    });
  });

  group('GregorianCalendarDelegate', () {
    const delegate = GregorianCalendarDelegate();

    test('returns local dates, also for a UTC argument', () {
      expect(delegate.getDay(2026, 1, 31), DateTime(2026, 1, 31));
      expect(delegate.getMonth(2026, 1), DateTime(2026));
      expect(delegate.dateOnly(DateTime.utc(2026, 1, 31, 23)), delegate.getDay(2026, 1, 31));
      expect(delegate.addDaysToDate(DateTime.utc(2026, 1, 31, 23), 1), delegate.getDay(2026, 2, 1));
      expect(
        delegate.addMonthsToMonthDate(DateTime.utc(2026, 12, 31, 23), 1),
        delegate.getMonth(2027, 1),
      );
      expect(
        delegate.datesOnly(
          DateTimeRange(start: DateTime.utc(2026, 1, 1, 23), end: DateTime.utc(2026, 1, 31, 23)),
        ),
        DateTimeRange(start: delegate.getDay(2026, 1, 1), end: delegate.getDay(2026, 1, 31)),
      );
    });

    testWidgets('CalendarDatePicker can select the first and last day of a UTC range', (
      WidgetTester tester,
    ) async {
      DateTime? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: CalendarDatePicker(
              initialDate: DateTime.utc(2026, 1, 15),
              firstDate: DateTime.utc(2026),
              lastDate: DateTime.utc(2026, 1, 31),
              onDateChanged: (DateTime value) => selected = value,
            ),
          ),
        ),
      );

      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      expect(selected, DateTime(2026));

      await tester.tap(find.text('31'));
      await tester.pumpAndSettle();
      expect(selected, DateTime(2026, 1, 31));
    });
  });
}
