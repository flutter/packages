// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui/src/l10n/plural_rules.dart' as plural_rules;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl4x/datetime_format.dart' hide Locale;
import 'package:intl4x/locale.dart' as intl_locale;
import 'package:intl4x/number_format.dart' hide Locale;

void main() {
  testWidgets('pins Gregorian calendar for fa and th locales', (WidgetTester tester) async {
    final CupertinoLocalizations fa = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('fa'),
    );
    expect(fa.datePickerYear(2024), '۲۰۲۴');
    expect(fa.datePickerMonth(1), contains('ژانویه'));
    expect(fa.datePickerMonth(1), isNot(contains('دی')));
    expect(fa.datePickerDayOfMonth(1), '۱');

    final CupertinoLocalizations th = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('th'),
    );
    expect(th.datePickerYear(2024), '2024');
    expect(th.datePickerYear(2024), isNot(contains('พ.ศ.')));
  });

  testWidgets('datePickerDayOfMonth maps weekdays and day 31 accurately', (
    WidgetTester tester,
  ) async {
    final CupertinoLocalizations localizations = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('en', 'US'),
    );
    const expectedWeekdays = <int, String>{
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    for (final MapEntry<int, String> entry in expectedWeekdays.entries) {
      expect(localizations.datePickerDayOfMonth(1, entry.key), contains(entry.value));
    }
    expect(localizations.datePickerDayOfMonth(31), '31');
  });

  testWidgets('datePickerStandaloneMonth preserves ka Mkhedruli and az dotted I', (
    WidgetTester tester,
  ) async {
    final CupertinoLocalizations ka = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('ka'),
    );
    final String kaJanuary = ka.datePickerStandaloneMonth(1);
    expect(kaJanuary, startsWith('ი'));
    expect(kaJanuary, isNot(startsWith('Ი')));
    expect(ka.datePickerStandaloneMonth(1), kaJanuary);

    final CupertinoLocalizations az = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('az'),
    );
    expect(az.datePickerStandaloneMonth(6), 'İyun');
    // Headless Chrome's Intl.DateTimeFormat omits `ka` ('January') and `az` ('M06').
  }, skip: kIsWeb);

  testWidgets('datePickerMonth strips leading hyphens and Catalan prefixes', (
    WidgetTester tester,
  ) async {
    final CupertinoLocalizations esHn = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('es', 'HN'),
    );
    expect(esHn.datePickerMonth(1), 'enero');

    final CupertinoLocalizations uz = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('uz'),
    );
    if (!kIsWeb) {
      // Headless Chrome's Intl.DateTimeFormat omits Uzbek (`uz`) and falls
      // back to root ('M01').
      expect(uz.datePickerMonth(1), 'yanvar');
    }

    final CupertinoLocalizations ky = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('ky'),
    );
    expect(ky.datePickerMonth(1), isNotEmpty);
    expect(ky.datePickerMonth(1), isNot(startsWith('-')));

    final CupertinoLocalizations ug = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('ug'),
    );
    expect(ug.datePickerMonth(1), isNotEmpty);
    expect(ug.datePickerMonth(1), isNot(startsWith('-')));

    final CupertinoLocalizations ca = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('ca'),
    );
    expect(ca.datePickerMonth(1), 'gener');
    expect(ca.datePickerMonth(4), 'abril');
    expect(ca.datePickerMonth(8), 'agost');
    expect(ca.datePickerMonth(10), 'octubre');
  });

  testWidgets('preserves regional subtags via localeName', (WidgetTester tester) async {
    final CupertinoLocalizations deAt = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('de', 'AT'),
    );
    expect(deAt.datePickerMonth(1), 'Jänner');

    final CupertinoLocalizations arLb = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('ar', 'LB'),
    );
    expect(arLb.datePickerMonth(1), 'كانون الثاني');
  });

  testWidgets('canonicalizes legacy tl locale to fil', (WidgetTester tester) async {
    final CupertinoLocalizations tl = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('tl'),
    );
    final String january = tl.datePickerMonth(1);
    expect(january, isNot('M01'));
    expect(january, 'Enero');
  });

  testWidgets('falls back cleanly for malformed locale subtags', (WidgetTester tester) async {
    final CupertinoLocalizations enUsa = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('en', 'USA'),
    );
    expect(enUsa.datePickerYear(2024), '2024');
    expect(enUsa.datePickerMonth(1), 'January');
  });

  testWidgets('stub zone returns non-empty months without reading or poisoning cache', (
    WidgetTester tester,
  ) async {
    final CupertinoLocalizations localizations = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('fi'),
    );
    const stubZoneValues = <Object, Object>{#test.allowFormatting: false};

    final String stubMonth = runZoned<String>(
      () => localizations.datePickerMonth(1),
      zoneValues: stubZoneValues,
    );
    final String stubStandaloneMonth = runZoned<String>(
      () => localizations.datePickerStandaloneMonth(1),
      zoneValues: stubZoneValues,
    );
    expect(stubMonth, isNotEmpty);
    expect(stubStandaloneMonth, isNotEmpty);
    expect(stubMonth, contains('//'));
    expect(stubStandaloneMonth, contains('//'));

    const realZoneValues = <Object, Object>{#test.allowFormatting: true};

    final String realMonth = runZoned<String>(
      () => localizations.datePickerMonth(1),
      zoneValues: realZoneValues,
    );
    final String realStandaloneMonth = runZoned<String>(
      () => localizations.datePickerStandaloneMonth(1),
      zoneValues: realZoneValues,
    );
    expect(realMonth, isNot(contains('//')));
    expect(realStandaloneMonth, isNot(contains('//')));
    expect(realMonth, 'tammikuuta');
    expect(realStandaloneMonth, 'Tammikuu');

    final String stubMonthAfterReal = runZoned<String>(
      () => localizations.datePickerMonth(1),
      zoneValues: stubZoneValues,
    );
    final String stubStandaloneAfterReal = runZoned<String>(
      () => localizations.datePickerStandaloneMonth(1),
      zoneValues: stubZoneValues,
    );
    expect(stubMonthAfterReal, contains('//'));
    expect(stubStandaloneAfterReal, contains('//'));
  }, skip: const bool.fromEnvironment('intl4x.brittle_i18n_testing'));

  testWidgets('datePickerMinute zero-pads single-digit minutes', (WidgetTester tester) async {
    final CupertinoLocalizations localizations = await GlobalCupertinoLocalizations.delegate.load(
      const Locale('en', 'US'),
    );
    expect(localizations.datePickerMinute(5), '05');
    expect(localizations.datePickerMinute(15), '15');
  });

  test('pluralLogic matches exact values, fallbacks, doubles, and legacy locales', () {
    expect(
      plural_rules.pluralLogic(0, zero: 'z', one: 'o', two: 't', other: 'x', locale: 'en'),
      'z',
    );
    expect(
      plural_rules.pluralLogic(1, zero: 'z', one: 'o', two: 't', other: 'x', locale: 'en'),
      'o',
    );
    expect(
      plural_rules.pluralLogic(2, zero: 'z', one: 'o', two: 't', other: 'x', locale: 'en'),
      't',
    );
    expect(
      plural_rules.pluralLogic(3, zero: 'z', one: 'o', two: 't', other: 'x', locale: 'en'),
      'x',
    );

    expect(plural_rules.pluralLogic(2, one: 'o', few: 'f', other: 'x', locale: 'sr_Latn'), 'f');
    expect(plural_rules.pluralLogic(3, one: 'o', few: 'f', other: 'x', locale: 'sr_Latn'), 'f');

    expect(plural_rules.pluralLogic(102, two: 't', few: 'f', other: 'x', locale: 'sl'), 't');
    expect(plural_rules.pluralLogic(102, few: 'f', other: 'x', locale: 'sl'), 'f');
    expect(plural_rules.pluralLogic(102, other: 'x', locale: 'sl'), 'x');

    expect(
      plural_rules.pluralLogic(21, one: 'o', few: 'f', many: 'm', other: 'x', locale: 'ru'),
      'o',
    );
    expect(
      plural_rules.pluralLogic(21.0, one: 'o', few: 'f', many: 'm', other: 'x', locale: 'ru'),
      'o',
    );

    expect(
      plural_rules.pluralLogic(double.nan, zero: 'z', one: 'o', other: 'x', locale: 'en'),
      'x',
    );
    expect(
      plural_rules.pluralLogic(double.infinity, zero: 'z', one: 'o', other: 'x', locale: 'en'),
      'x',
    );

    expect(plural_rules.pluralLogic(2, one: 'o', other: 'x', locale: 'C'), 'x');
    expect(plural_rules.pluralLogic(2, one: 'o', other: 'x', locale: ''), 'x');

    final String iwResult = plural_rules.pluralLogic(
      2,
      one: 'o',
      few: 'f',
      other: 'x',
      locale: 'iw',
    );
    final String heResult = plural_rules.pluralLogic(
      2,
      one: 'o',
      few: 'f',
      other: 'x',
      locale: 'he',
    );
    expect(iwResult, 'f');
    expect(iwResult, heResult);
  });

  test('subclassing CupertinoLocalizationEn with intl4x formatters', () {
    final intl_locale.Locale intlLocale = intl_locale.Locale.parse('en-US');
    final custom = _CustomCupertinoLocalizationEn(
      fullYearFormat: DateTimeFormat.year(locale: intlLocale, yearStyle: YearStyle.full),
      dayFormat: DateTimeFormat.day(locale: intlLocale),
      weekdayFormat: DateTimeFormat.weekday(locale: intlLocale, length: DateTimeLength.medium),
      mediumDateFormat: DateTimeFormat.monthDayWeekday(
        locale: intlLocale,
        length: DateTimeLength.medium,
      ),
      singleDigitHourFormat: NumberFormat(
        locale: intlLocale,
        minimumIntegerDigits: 2,
        useGrouping: Grouping.never,
      ),
      singleDigitMinuteFormat: NumberFormat(locale: intlLocale, useGrouping: Grouping.never),
      doubleDigitMinuteFormat: NumberFormat(
        locale: intlLocale,
        minimumIntegerDigits: 2,
        useGrouping: Grouping.never,
      ),
      singleDigitSecondFormat: NumberFormat(locale: intlLocale, useGrouping: Grouping.never),
      decimalFormat: NumberFormat(locale: intlLocale),
    );
    expect(custom.todayLabel, 'Custom Today');
    expect(custom.datePickerYear(2024), '2024');
    expect(custom.datePickerMonth(1), 'January');
    expect(custom.datePickerMinute(5), '05');
  });
}

class _CustomCupertinoLocalizationEn extends CupertinoLocalizationEn {
  const _CustomCupertinoLocalizationEn({
    required super.fullYearFormat,
    required super.dayFormat,
    required super.weekdayFormat,
    required super.mediumDateFormat,
    required super.singleDigitHourFormat,
    required super.singleDigitMinuteFormat,
    required super.doubleDigitMinuteFormat,
    required super.singleDigitSecondFormat,
    required super.decimalFormat,
  });

  @override
  String get todayLabel => 'Custom Today';
}
