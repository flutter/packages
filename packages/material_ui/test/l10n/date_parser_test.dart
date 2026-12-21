// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl4x/datetime_format.dart' hide Locale;
import 'package:intl4x/locale.dart' as intl_locale;
import 'package:material_ui/src/l10n/date_parser.dart';

DateTimeFormatter _compactFormatter(String localeTag, {bool fullYear = true}) {
  return DateTimeFormat.yearMonthDay(
    locale: intl_locale.Locale.parse(localeTag),
    length: DateTimeLength.short,
    yearStyle: fullYear ? YearStyle.full : null,
  );
}

void main() {
  group(DateParser, () {
    test('returns a local DateTime', () {
      final DateTimeFormatter formatter = _compactFormatter('en-US');
      final DateTime? parsed = DateParser.parse('03/15/2024', formatter);
      expect(parsed, DateTime(2024, 3, 15));
      expect(parsed, isNot(DateTime.utc(2024, 3, 15)));
      expect(parsed!.isUtc, isFalse);
    });

    test('rejects invalid inputs, malformed separators, and out-of-range dates', () {
      final DateTimeFormatter formatter = _compactFormatter('en-US');
      const invalidInputs = <String?>[
        null,
        '',
        'abc01xyz15!@#2020',
        '01-15-2020',
        ' 01/15/2020 ',
        '01/15/2020 trailing',
        '01/15/2020\n',
        '-1/15/2020',
        '01/15/-2020',
        '02/30/2024',
        '13/01/2024',
        '01/15/0000',
        '01/15/10000',
      ];
      for (final input in invalidInputs) {
        expect(DateParser.parse(input, formatter), isNull, reason: 'Expected null for $input');
      }
    });

    test('does not expand 2-digit years for 4-digit year formatters', () {
      final DateTimeFormatter formatter = _compactFormatter('en-US');
      expect(DateParser.parse('01/02/20', formatter), DateTime(20, 1, 2));
    });

    test('round-trips 4-digit years across locales', () {
      const locales = <String>['en-US', 'de-DE', 'ko', 'th-u-ca-gregory'];
      final dates = <DateTime>[
        DateTime(1920),
        DateTime(2047),
        DateTime(2048),
        DateTime(2049),
        DateTime(2050),
      ];
      for (final locale in locales) {
        final DateTimeFormatter formatter = _compactFormatter(locale);
        for (final date in dates) {
          final String formatted = formatter.format(date);
          final DateTime? parsed = DateParser.parse(formatted, formatter);
          expect(parsed, date, reason: 'locale=$locale formatted=$formatted');
          expect(parsed!.isUtc, isFalse, reason: 'locale=$locale formatted=$formatted');
        }
      }
    });

    test('expands 2-digit years with symmetric century wrap for 2-digit formatters', () {
      final DateTimeFormatter formatter = _compactFormatter('en-US', fullYear: false);
      expect(DateParser.parse('01/02/46', formatter, currentYear: 2026), DateTime(2046, 1, 2));
      expect(DateParser.parse('01/02/47', formatter, currentYear: 2026), DateTime(1947, 1, 2));
      expect(DateParser.parse('01/02/05', formatter, currentYear: 2099), DateTime(2105, 1, 2));
      expect(DateParser.parse('01/02/19', formatter, currentYear: 2099), DateTime(2119, 1, 2));
      expect(DateParser.parse('01/02/20', formatter, currentYear: 2099), DateTime(2020, 1, 2));
    });

    test('round-trips non-Latin decimal digit locales with Gregorian calendar', () {
      const locales = <String>[
        'as',
        'bn',
        'fa-u-ca-gregory',
        'mr',
        'my',
        'ne',
        'ps-u-ca-gregory',
        'ar-EG',
        'ar-SA',
        'ur-IN',
      ];
      final date = DateTime(2026, 3, 15);
      for (final locale in locales) {
        final DateTimeFormatter formatter = _compactFormatter(locale);
        final String formatted = formatter.format(date);
        expect(
          DateParser.parse(formatted, formatter),
          date,
          reason: 'locale=$locale formatted=$formatted',
        );
      }
    });

    test('does not match normal dates or poison cache in stub-mode zone', () {
      final DateTimeFormatter formatter = _compactFormatter('en-US');
      runZoned<void>(() {
        expect(DateParser.parse('01/02/03', formatter), isNull);
        expect(DateParser.parse('10/05/2023', formatter), isNull);
      }, zoneValues: const <Object, Object>{#test.allowFormatting: false});

      runZoned<void>(() {
        expect(DateParser.parse('10/05/2023', formatter), DateTime(2023, 10, 5));
      }, zoneValues: const <Object, Object>{#test.allowFormatting: true});

      runZoned<void>(() {
        expect(DateParser.parse('10/05/2023', formatter), isNull);
      }, zoneValues: const <Object, Object>{#test.allowFormatting: false});
    }, skip: const bool.fromEnvironment('intl4x.brittle_i18n_testing'));
  });
}
