// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl4x/datetime_format.dart' hide Locale;
import 'package:intl4x/locale.dart' as intl_locale;
import 'package:intl4x/number_format.dart' hide Locale;
import 'package:material_ui/material_ui.dart';
import 'package:material_ui/src/l10n/plural_rules.dart';

class _CustomMaterialLocalizationEn extends MaterialLocalizationEn {
  const _CustomMaterialLocalizationEn({
    required super.fullYearFormat,
    required super.compactDateFormat,
    required super.shortDateFormat,
    required super.mediumDateFormat,
    required super.longDateFormat,
    required super.yearMonthFormat,
    required super.shortMonthDayFormat,
    required super.decimalFormat,
    required super.twoDigitZeroPaddedFormat,
  });

  @override
  String get okButtonLabel => 'Confirm';
}

void main() {
  group(GlobalMaterialLocalizations, () {
    test('formatCompactDate uses 4-digit years and round-trips via parseCompactDate', () async {
      final expected = <Locale, Object>{
        const Locale('en', 'US'): '12/17/2026',
        const Locale('de', 'DE'): '17.12.2026',
        // ICU4X 2.4.0 (CLDR 49) formats `ko` as '2026/12/17'; older browser ICU
        // (CLDR 48) uses '2026. 12. 17.'.
        const Locale('ko'): anyOf(<String>['2026/12/17', '2026. 12. 17.']),
        const Locale('th'): '17/12/2026',
      };
      for (final MapEntry<Locale, Object> entry in expected.entries) {
        final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
          entry.key,
        );
        expect(
          localizations.formatCompactDate(DateTime(2026, 12, 17)),
          entry.value,
          reason: 'locale=${entry.key}',
        );
        for (final date in <DateTime>[DateTime(1920), DateTime(2049)]) {
          final String formatted = localizations.formatCompactDate(date);
          final DateTime? parsed = localizations.parseCompactDate(formatted);
          expect(parsed, date, reason: 'locale=${entry.key} formatted=$formatted');
        }
      }
    });

    test('parseCompactDate returns a local DateTime', () async {
      final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
        const Locale('en', 'US'),
      );
      final DateTime? parsed = localizations.parseCompactDate('12/17/2026');
      expect(parsed, DateTime(2026, 12, 17));
      expect(parsed, isNot(DateTime.utc(2026, 12, 17)));
      expect(parsed!.isUtc, isFalse);
    });

    testWidgets('InputDatePickerFormField accepts exact firstDate and lastDate', (
      WidgetTester tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      final firstDate = DateTime(2024, 3, 15);
      final lastDate = DateTime(2024, 3, 20);
      DateTime? savedDate;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Material(
            child: Form(
              key: formKey,
              child: InputDatePickerFormField(
                firstDate: firstDate,
                lastDate: lastDate,
                onDateSaved: (DateTime value) {
                  savedDate = value;
                },
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), '03/15/2024');
      await tester.pump();
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();
      expect(savedDate, firstDate);
      expect(savedDate!.isUtc, isFalse);

      await tester.enterText(find.byType(TextFormField), '03/20/2024');
      await tester.pump();
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();
      expect(savedDate, lastDate);
      expect(savedDate!.isUtc, isFalse);
    });

    test('pins Gregorian calendar for fa, ps, and th', () async {
      final MaterialLocalizations fa = await GlobalMaterialLocalizations.delegate.load(
        const Locale('fa'),
      );
      expect(fa.formatYear(DateTime(2018)), '۲۰۱۸');

      if (!kIsWeb) {
        // Headless Chrome's Intl.DateTimeFormat omits Pashto (`ps`) and falls
        // back to Latin digits ('2018').
        final MaterialLocalizations ps = await GlobalMaterialLocalizations.delegate.load(
          const Locale('ps'),
        );
        expect(ps.formatYear(DateTime(2018)), '۲۰۱۸');
      }

      final MaterialLocalizations th = await GlobalMaterialLocalizations.delegate.load(
        const Locale('th'),
      );
      expect(th.formatYear(DateTime(2018)), '2018');
    });

    test('uses regional subtag for firstDayOfWeekIndex', () async {
      final expected = <Locale, int>{
        const Locale('en', 'US'): 0,
        const Locale('en', 'DE'): 1,
        const Locale('ar', 'SA'): 0,
        const Locale('ar', 'AE'): 1,
        const Locale('sw', 'KE'): 0,
        const Locale('tl', 'PH'): 0,
      };
      for (final MapEntry<Locale, int> entry in expected.entries) {
        final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
          entry.key,
        );
        expect(localizations.firstDayOfWeekIndex, entry.value, reason: 'locale=${entry.key}');
      }
    });

    test('canonicalizes legacy tl locale to fil', () async {
      final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
        const Locale('tl'),
      );
      final String monthYear = localizations.formatMonthYear(DateTime(2018, 8));
      expect(monthYear, contains('Agosto'));
      expect(monthYear, isNot(contains('M08')));
    });

    test('uses sr plural rules for sr_Latn', () async {
      final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
        const Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn'),
      );
      expect(localizations.selectedRowCountTitle(2), 'Izabrane su 2 stavke');
    });

    test('loads malformed subtags cleanly without throwing', () async {
      final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
        const Locale('en', 'USA'),
      );
      expect(localizations.formatYear(DateTime(2018)), '2018');
      expect(localizations.narrowWeekdays, hasLength(7));
    });

    test('narrowWeekdays in stub-mode zone does not poison cache', () async {
      final MaterialLocalizations localizations = await GlobalMaterialLocalizations.delegate.load(
        const Locale('fi'),
      );
      runZoned<void>(() {
        expect(localizations.narrowWeekdays, everyElement('2'));
      }, zoneValues: const <Object, Object>{#test.allowFormatting: false});

      runZoned<void>(() {
        expect(localizations.narrowWeekdays, <String>['s', 'm', 't', 'k', 't', 'p', 'l']);
      }, zoneValues: const <Object, Object>{#test.allowFormatting: true});
    }, skip: const bool.fromEnvironment('intl4x.brittle_i18n_testing'));

    test('supports subclassing MaterialLocalizationEn with intl4x formatters', () {
      final intl_locale.Locale locale = intl_locale.Locale.parse('en-US');
      final localizations = _CustomMaterialLocalizationEn(
        fullYearFormat: DateTimeFormat.year(locale: locale, yearStyle: YearStyle.full),
        compactDateFormat: DateTimeFormat.yearMonthDay(
          locale: locale,
          length: DateTimeLength.short,
          yearStyle: YearStyle.full,
        ),
        shortDateFormat: DateTimeFormat.yearMonthDay(locale: locale, length: DateTimeLength.medium),
        mediumDateFormat: DateTimeFormat.monthDayWeekday(
          locale: locale,
          length: DateTimeLength.medium,
        ),
        longDateFormat: DateTimeFormat.yearMonthDayWeekday(
          locale: locale,
          length: DateTimeLength.long,
        ),
        yearMonthFormat: DateTimeFormat.yearMonth(locale: locale, length: DateTimeLength.long),
        shortMonthDayFormat: DateTimeFormat.monthDay(locale: locale, length: DateTimeLength.medium),
        decimalFormat: NumberFormat(locale: locale),
        twoDigitZeroPaddedFormat: NumberFormat(
          locale: locale,
          minimumIntegerDigits: 2,
          useGrouping: Grouping.never,
        ),
      );
      expect(localizations.okButtonLabel, 'Confirm');
      expect(localizations.formatYear(DateTime(2026)), '2026');
      expect(localizations.formatCompactDate(DateTime(2026, 12, 17)), '12/17/2026');
    });
  });

  group('pluralLogic', () {
    test('checks exact 0, 1, and 2 matches before CLDR categories', () {
      expect(
        pluralLogic(0, zero: 'zero', one: 'one', two: 'two', other: 'other', locale: 'en'),
        'zero',
      );
      expect(
        pluralLogic(1, zero: 'zero', one: 'one', two: 'two', other: 'other', locale: 'en'),
        'one',
      );
      expect(
        pluralLogic(2, zero: 'zero', one: 'one', two: 'two', other: 'other', locale: 'en'),
        'two',
      );
    });

    test('falls back two -> few -> other for sl 102', () {
      expect(pluralLogic(102, two: 'two', few: 'few', other: 'other', locale: 'sl'), 'two');
      expect(pluralLogic(102, few: 'few', other: 'other', locale: 'sl'), 'few');
      expect(pluralLogic(102, other: 'other', locale: 'sl'), 'other');
    });

    test('truncates integer-valued doubles for ru', () {
      expect(
        pluralLogic(21.0, one: 'one', few: 'few', many: 'many', other: 'other', locale: 'ru'),
        'one',
      );
    });

    test('returns other for non-finite values', () {
      expect(pluralLogic(double.nan, one: 'one', other: 'other', locale: 'en'), 'other');
      expect(pluralLogic(double.infinity, one: 'one', other: 'other', locale: 'en'), 'other');
    });

    test('falls back cleanly for malformed locales', () {
      expect(pluralLogic(21, one: 'one', other: 'other', locale: 'not-a-valid-locale'), 'other');
      expect(pluralLogic(5, one: 'one', other: 'other', locale: '!!!'), 'other');
    });

    test('canonicalizes iw to he', () {
      expect(pluralLogic(2, few: 'few', other: 'other', locale: 'iw'), 'few');
    });
  });
}
