// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl4x/case_mapping.dart' hide Locale;
import 'package:intl4x/datetime_format.dart' hide Locale;
import 'package:intl4x/locale.dart' as intl_locale;
import 'package:intl4x/number_format.dart' hide Locale;

import 'l10n/generated_cupertino_localizations.dart';
import 'l10n/locale_utils.dart';
import 'l10n/plural_rules.dart' as plural_rules;
import 'localizations.dart';

// Examples can assume:
// import 'package:flutter_localizations/flutter_localizations.dart';
// import 'package:cupertino_ui/cupertino_ui.dart';

/// Implementation of localized strings for Cupertino widgets using the `intl4x`
/// package for date and time formatting.
///
/// Further localization of strings beyond date time formatting are provided
/// by language specific subclasses of [GlobalCupertinoLocalizations].
///
/// ## Supported languages
///
/// This class supports locales with the following [Locale.languageCode]s:
///
/// {@macro flutter.localizations.cupertino.languages}
///
/// This list is available programmatically via [kCupertinoSupportedLanguages].
///
/// ## Sample code
///
/// To include the localizations provided by this class in a [CupertinoApp],
/// add [GlobalCupertinoLocalizations.delegates] to
/// [CupertinoApp.localizationsDelegates], and specify the locales your
/// app supports with [CupertinoApp.supportedLocales]:
///
/// ```dart
/// const CupertinoApp(
///   localizationsDelegates: GlobalCupertinoLocalizations.delegates,
///   supportedLocales: <Locale>[
///     Locale('en', 'US'), // American English
///     Locale('he', 'IL'), // Israeli Hebrew
///     // ...
///   ],
///   // ...
/// )
/// ```
///
/// See also:
///
///  * [DefaultCupertinoLocalizations], which provides US English localizations
///    for Cupertino widgets.
abstract class GlobalCupertinoLocalizations implements CupertinoLocalizations {
  /// Initializes an object that defines the Cupertino widgets' localized
  /// strings for the given `localeName`.
  ///
  /// The remaining `*Format` arguments use `package:intl4x` to provide
  /// [DateTimeFormatterStandalone], [DateTimeFormatter], and [NumberFormat]
  /// configurations for the `localeName`. [datePickerMonth] and
  /// [datePickerStandaloneMonth] derive their locale from `localeName` because
  /// `package:intl4x` formatters do not currently expose their configured
  /// locale.
  const GlobalCupertinoLocalizations({
    required this._localeName,
    required this._fullYearFormat,
    required this._dayFormat,
    required this._weekdayFormat,
    required this._mediumDateFormat,
    required this._singleDigitHourFormat,
    required this._singleDigitMinuteFormat,
    required this._doubleDigitMinuteFormat,
    required this._singleDigitSecondFormat,
    required this._decimalFormat,
  });

  final String _localeName;
  final DateTimeFormatterStandalone _fullYearFormat;
  final DateTimeFormatter _dayFormat;
  final DateTimeFormatter _weekdayFormat;
  final DateTimeFormatter _mediumDateFormat;
  final NumberFormat _singleDigitHourFormat;
  final NumberFormat _singleDigitMinuteFormat;
  final NumberFormat _doubleDigitMinuteFormat;
  final NumberFormat _singleDigitSecondFormat;
  final NumberFormat _decimalFormat;

  @override
  String datePickerYear(int yearIndex) {
    return _fullYearFormat.format(DateTime.utc(yearIndex));
  }

  static final Map<String, List<String>> _monthsCache = <String, List<String>>{};
  static final Map<String, List<String>> _standaloneMonthsCache = <String, List<String>>{};
  static final RegExp _monthTrimPattern = RegExp(
    r'^[\s,.\-\u200f\u200e\u202f\u200b\u200c\u200d]+|[\s,.\-\u200f\u200e\u202f\u200b\u200c\u200d]+$',
  );
  static final RegExp _monthPrefixPattern = RegExp(r"^(?:de\s+|d[’'])");

  List<String> _getMonths() {
    // TODO(mosuem): Replace with in-context month symbols or formatToParts()
    // once available in intl4x/icu4x; regex stripping still has known
    // limitations for eu, lt, he, mn, and zh,
    // https://github.com/flutter/flutter/pull/198125.
    final bool stubbed = isFormattingStubbed;
    if (!stubbed) {
      final List<String>? cached = _monthsCache[_localeName];
      if (cached != null) {
        return cached;
      }
    }
    final intl_locale.Locale intlLocale = parseIntlLocale(_localeName, gregorian: true);
    final DateTimeFormatter mdFormatter = DateTimeFormat.monthDay(
      locale: intlLocale,
      length: DateTimeLength.long,
    );
    final DateTimeFormatter dFormatter = DateTimeFormat.day(locale: intlLocale);
    final months = List<String>.unmodifiable(
      List<String>.generate(12, (int index) {
        final date = DateTime.utc(2026, index + 1, 15);
        final String mdStr = mdFormatter.format(date);
        final String dStr = dFormatter.format(date);
        if (mdStr == dStr) {
          return mdStr;
        }
        final String stripped = mdStr
            .replaceAll(dStr, '')
            .replaceAll(_monthTrimPattern, '')
            .replaceFirst(_monthPrefixPattern, '');
        return stripped.isEmpty ? mdStr : stripped;
      }),
    );
    if (!stubbed && _monthsCache.length < maxLocaleCacheEntries) {
      _monthsCache[_localeName] = months;
    }
    return months;
  }

  List<String> _getStandaloneMonths() {
    // TODO(mosuem): Replace with TitlecaseMapper / toBeginningOfSentenceCase
    // once exposed in intl4x, and track upstream Greek (el) genitive standalone
    // months, https://github.com/flutter/flutter/pull/198125.
    final bool stubbed = isFormattingStubbed;
    if (!stubbed) {
      final List<String>? cached = _standaloneMonthsCache[_localeName];
      if (cached != null) {
        return cached;
      }
    }
    final intl_locale.Locale intlLocale = parseIntlLocale(_localeName, gregorian: true);
    final DateTimeFormatterStandalone formatter = DateTimeFormat.month(
      locale: intlLocale,
      length: DateTimeLength.long,
    );
    final months = List<String>.unmodifiable(
      List<String>.generate(12, (int index) {
        final String month = formatter.format(DateTime.utc(2026, index + 1));
        if (month.isEmpty) {
          return month;
        }
        final int firstRune = month.runes.first;
        // Georgian Mkhedruli (U+10D0..U+10FA) has no titlecase; uppercasing
        // yields all-caps Mtavruli instead of preserving Mkhedruli.
        if (firstRune >= 0x10D0 && firstRune <= 0x10FA) {
          return month;
        }
        final firstChar = String.fromCharCode(firstRune);
        return firstChar.toLocaleUpperCase(intlLocale) + month.substring(firstChar.length);
      }),
    );
    if (!stubbed && _standaloneMonthsCache.length < maxLocaleCacheEntries) {
      _standaloneMonthsCache[_localeName] = months;
    }
    return months;
  }

  @override
  String datePickerMonth(int monthIndex) {
    return _getMonths()[monthIndex - 1];
  }

  @override
  String datePickerStandaloneMonth(int monthIndex) {
    return _getStandaloneMonths()[monthIndex - 1];
  }

  @override
  String datePickerDayOfMonth(int dayIndex, [int? weekDay]) {
    // January 2024 starts on a Monday and has 31 days; using a four-digit year
    // avoids ECMA-262 mapping years 0..99 to 1900..1999 on web.
    return weekDay != null
        ? '${_weekdayFormat.format(DateTime.utc(2024, 1, weekDay))} ${_dayFormat.format(DateTime.utc(2024, 1, dayIndex))}'
        : _dayFormat.format(DateTime.utc(2024, 1, dayIndex));
  }

  @override
  String datePickerMediumDate(DateTime date) {
    return _mediumDateFormat.format(date);
  }

  @override
  String datePickerHour(int hour) {
    return _singleDigitHourFormat.format(hour);
  }

  @override
  String datePickerMinute(int minute) {
    return _doubleDigitMinuteFormat.format(minute);
  }

  /// Subclasses should provide the optional zero pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelZero => null;

  /// Subclasses should provide the optional one pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelOne => null;

  /// Subclasses should provide the optional two pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelTwo => null;

  /// Subclasses should provide the optional few pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelFew => null;

  /// Subclasses should provide the optional many pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelMany => null;

  /// Subclasses should provide the required other pluralization of [datePickerHourSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerHourSemanticsLabelOther;

  @override
  String? datePickerHourSemanticsLabel(int hour) {
    return plural_rules
        .pluralLogic(
          hour,
          zero: datePickerHourSemanticsLabelZero,
          one: datePickerHourSemanticsLabelOne,
          two: datePickerHourSemanticsLabelTwo,
          few: datePickerHourSemanticsLabelFew,
          many: datePickerHourSemanticsLabelMany,
          other: datePickerHourSemanticsLabelOther,
          locale: _localeName,
        )
        ?.replaceFirst(r'$hour', _decimalFormat.format(hour));
  }

  /// Subclasses should provide the optional zero pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelZero => null;

  /// Subclasses should provide the optional one pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelOne => null;

  /// Subclasses should provide the optional two pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelTwo => null;

  /// Subclasses should provide the optional few pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelFew => null;

  /// Subclasses should provide the optional many pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelMany => null;

  /// Subclasses should provide the required other pluralization of [datePickerMinuteSemanticsLabel] based on the ARB file.
  @protected
  String? get datePickerMinuteSemanticsLabelOther;

  @override
  String? datePickerMinuteSemanticsLabel(int minute) {
    return plural_rules
        .pluralLogic(
          minute,
          zero: datePickerMinuteSemanticsLabelZero,
          one: datePickerMinuteSemanticsLabelOne,
          two: datePickerMinuteSemanticsLabelTwo,
          few: datePickerMinuteSemanticsLabelFew,
          many: datePickerMinuteSemanticsLabelMany,
          other: datePickerMinuteSemanticsLabelOther,
          locale: _localeName,
        )
        ?.replaceFirst(r'$minute', _decimalFormat.format(minute));
  }

  /// A string describing the [DatePickerDateOrder] enum value.
  ///
  /// Subclasses should provide this string value based on the ARB file for
  /// the locale.
  ///
  /// See also:
  ///
  ///  * [datePickerDateOrder], which provides the [DatePickerDateOrder]
  ///    enum value for [CupertinoLocalizations] based on this string value
  @protected
  String get datePickerDateOrderString;

  @override
  DatePickerDateOrder get datePickerDateOrder {
    switch (datePickerDateOrderString) {
      case 'dmy':
        return DatePickerDateOrder.dmy;
      case 'mdy':
        return DatePickerDateOrder.mdy;
      case 'ymd':
        return DatePickerDateOrder.ymd;
      case 'ydm':
        return DatePickerDateOrder.ydm;
      default:
        assert(
          false,
          'Failed to load DatePickerDateOrder $datePickerDateOrderString for '
          "locale $_localeName.\nNon conforming string for $_localeName's "
          '.arb file',
        );
        return DatePickerDateOrder.mdy;
    }
  }

  /// A string describing the [DatePickerDateTimeOrder] enum value.
  ///
  /// Subclasses should provide this string value based on the ARB file for
  /// the locale.
  ///
  /// See also:
  ///
  ///  * [datePickerDateTimeOrder], which provides the [DatePickerDateTimeOrder]
  ///    enum value for [CupertinoLocalizations] based on this string value.
  @protected
  String get datePickerDateTimeOrderString;

  @override
  DatePickerDateTimeOrder get datePickerDateTimeOrder {
    switch (datePickerDateTimeOrderString) {
      case 'date_time_dayPeriod':
        return DatePickerDateTimeOrder.date_time_dayPeriod;
      case 'date_dayPeriod_time':
        return DatePickerDateTimeOrder.date_dayPeriod_time;
      case 'time_dayPeriod_date':
        return DatePickerDateTimeOrder.time_dayPeriod_date;
      case 'dayPeriod_time_date':
        return DatePickerDateTimeOrder.dayPeriod_time_date;
      default:
        assert(
          false,
          'Failed to load DatePickerDateTimeOrder $datePickerDateTimeOrderString '
          "for locale $_localeName.\nNon conforming string for $_localeName's "
          '.arb file',
        );
        return DatePickerDateTimeOrder.date_time_dayPeriod;
    }
  }

  /// The raw version of [tabSemanticsLabel], with `$tabIndex` and `$tabCount` verbatim
  /// in the string.
  @protected
  String get tabSemanticsLabelRaw;

  @override
  String tabSemanticsLabel({required int tabIndex, required int tabCount}) {
    assert(tabIndex >= 1);
    assert(tabCount >= 1);
    final String template = tabSemanticsLabelRaw;
    return template
        .replaceFirst(r'$tabIndex', _decimalFormat.format(tabIndex))
        .replaceFirst(r'$tabCount', _decimalFormat.format(tabCount));
  }

  @override
  String timerPickerHour(int hour) {
    return _singleDigitHourFormat.format(hour);
  }

  @override
  String timerPickerMinute(int minute) {
    return _singleDigitMinuteFormat.format(minute);
  }

  @override
  String timerPickerSecond(int second) {
    return _singleDigitSecondFormat.format(second);
  }

  /// Subclasses should provide the optional zero pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelZero => null;

  /// Subclasses should provide the optional one pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelOne => null;

  /// Subclasses should provide the optional two pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelTwo => null;

  /// Subclasses should provide the optional few pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelFew => null;

  /// Subclasses should provide the optional many pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelMany => null;

  /// Subclasses should provide the required other pluralization of [timerPickerHourLabel] based on the ARB file.
  @protected
  String? get timerPickerHourLabelOther;

  @override
  String? timerPickerHourLabel(int hour) {
    return plural_rules
        .pluralLogic(
          hour,
          zero: timerPickerHourLabelZero,
          one: timerPickerHourLabelOne,
          two: timerPickerHourLabelTwo,
          few: timerPickerHourLabelFew,
          many: timerPickerHourLabelMany,
          other: timerPickerHourLabelOther,
          locale: _localeName,
        )
        ?.replaceFirst(r'$hour', _decimalFormat.format(hour));
  }

  @override
  List<String> get timerPickerHourLabels => <String>[
    ?timerPickerHourLabelZero,
    ?timerPickerHourLabelOne,
    ?timerPickerHourLabelTwo,
    ?timerPickerHourLabelFew,
    ?timerPickerHourLabelMany,
    ?timerPickerHourLabelOther,
  ];

  /// Subclasses should provide the optional zero pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelZero => null;

  /// Subclasses should provide the optional one pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelOne => null;

  /// Subclasses should provide the optional two pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelTwo => null;

  /// Subclasses should provide the optional few pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelFew => null;

  /// Subclasses should provide the optional many pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelMany => null;

  /// Subclasses should provide the required other pluralization of [timerPickerMinuteLabel] based on the ARB file.
  @protected
  String? get timerPickerMinuteLabelOther;

  @override
  String? timerPickerMinuteLabel(int minute) {
    return plural_rules
        .pluralLogic(
          minute,
          zero: timerPickerMinuteLabelZero,
          one: timerPickerMinuteLabelOne,
          two: timerPickerMinuteLabelTwo,
          few: timerPickerMinuteLabelFew,
          many: timerPickerMinuteLabelMany,
          other: timerPickerMinuteLabelOther,
          locale: _localeName,
        )
        ?.replaceFirst(r'$minute', _decimalFormat.format(minute));
  }

  @override
  List<String> get timerPickerMinuteLabels => <String>[
    ?timerPickerMinuteLabelZero,
    ?timerPickerMinuteLabelOne,
    ?timerPickerMinuteLabelTwo,
    ?timerPickerMinuteLabelFew,
    ?timerPickerMinuteLabelMany,
    ?timerPickerMinuteLabelOther,
  ];

  /// Subclasses should provide the optional zero pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelZero => null;

  /// Subclasses should provide the optional one pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelOne => null;

  /// Subclasses should provide the optional two pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelTwo => null;

  /// Subclasses should provide the optional few pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelFew => null;

  /// Subclasses should provide the optional many pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelMany => null;

  /// Subclasses should provide the required other pluralization of [timerPickerSecondLabel] based on the ARB file.
  @protected
  String? get timerPickerSecondLabelOther;

  @override
  String? timerPickerSecondLabel(int second) {
    return plural_rules
        .pluralLogic(
          second,
          zero: timerPickerSecondLabelZero,
          one: timerPickerSecondLabelOne,
          two: timerPickerSecondLabelTwo,
          few: timerPickerSecondLabelFew,
          many: timerPickerSecondLabelMany,
          other: timerPickerSecondLabelOther,
          locale: _localeName,
        )
        ?.replaceFirst(r'$second', _decimalFormat.format(second));
  }

  @override
  List<String> get timerPickerSecondLabels => <String>[
    ?timerPickerSecondLabelZero,
    ?timerPickerSecondLabelOne,
    ?timerPickerSecondLabelTwo,
    ?timerPickerSecondLabelFew,
    ?timerPickerSecondLabelMany,
    ?timerPickerSecondLabelOther,
  ];

  /// A [LocalizationsDelegate] for [CupertinoLocalizations].
  ///
  /// Most internationalized apps will use [GlobalCupertinoLocalizations.delegates]
  /// as the value of [CupertinoApp.localizationsDelegates] to include
  /// the localizations for both the cupertino and widget libraries.
  static const LocalizationsDelegate<CupertinoLocalizations> delegate =
      _GlobalCupertinoLocalizationsDelegate();

  /// A value for [CupertinoApp.localizationsDelegates] that's typically used by
  /// internationalized apps.
  ///
  /// ## Sample code
  ///
  /// To include the localizations provided by this class and by
  /// [GlobalWidgetsLocalizations] in a [CupertinoApp],
  /// use [GlobalCupertinoLocalizations.delegates] as the value of
  /// [CupertinoApp.localizationsDelegates], and specify the locales your
  /// app supports with [CupertinoApp.supportedLocales]:
  ///
  /// ```dart
  /// const CupertinoApp(
  ///   localizationsDelegates: GlobalCupertinoLocalizations.delegates,
  ///   supportedLocales: <Locale>[
  ///     Locale('en', 'US'), // English
  ///     Locale('he', 'IL'), // Hebrew
  ///   ],
  ///   // ...
  /// )
  /// ```
  static const List<LocalizationsDelegate<dynamic>> delegates = <LocalizationsDelegate<dynamic>>[
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];
}

class _GlobalCupertinoLocalizationsDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _GlobalCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => kCupertinoSupportedLanguages.contains(locale.languageCode);

  static final Map<Locale, Future<CupertinoLocalizations>> _loadedTranslations =
      <Locale, Future<CupertinoLocalizations>>{};

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    assert(isSupported(locale));
    return _loadedTranslations.putIfAbsent(locale, () {
      final intl_locale.Locale intlLocale = parseIntlLocale(
        locale.toLanguageTag(),
        gregorian: true,
      );

      final DateTimeFormatterStandalone fullYearFormat = DateTimeFormat.year(
        locale: intlLocale,
        yearStyle: YearStyle.full,
      );
      final DateTimeFormatter dayFormat = DateTimeFormat.day(locale: intlLocale);
      final DateTimeFormatter weekdayFormat = DateTimeFormat.weekday(
        locale: intlLocale,
        length: DateTimeLength.medium,
      );
      final DateTimeFormatter mediumDateFormat = DateTimeFormat.monthDayWeekday(
        locale: intlLocale,
        length: DateTimeLength.medium,
      );
      // TODO(mosuem): Consider standalone hour/minute/second DateTimeFormat if
      // added, https://github.com/flutter/flutter/pull/198125.
      // We don't want any additional decoration here. The am/pm is handled in
      // the date picker. We just want an hour/minute/second number localized.
      final singleDigitHourFormat = NumberFormat(
        locale: intlLocale,
        minimumIntegerDigits: 2,
        useGrouping: Grouping.never,
      );
      final singleDigitMinuteFormat = NumberFormat(locale: intlLocale, useGrouping: Grouping.never);
      final doubleDigitMinuteFormat = NumberFormat(
        locale: intlLocale,
        minimumIntegerDigits: 2,
        useGrouping: Grouping.never,
      );
      final singleDigitSecondFormat = NumberFormat(locale: intlLocale, useGrouping: Grouping.never);
      final decimalFormat = NumberFormat(locale: intlLocale);

      return SynchronousFuture<CupertinoLocalizations>(
        getCupertinoTranslation(
          locale,
          fullYearFormat,
          dayFormat,
          weekdayFormat,
          mediumDateFormat,
          singleDigitHourFormat,
          singleDigitMinuteFormat,
          doubleDigitMinuteFormat,
          singleDigitSecondFormat,
          decimalFormat,
        )!,
      );
    });
  }

  @override
  bool shouldReload(_GlobalCupertinoLocalizationsDelegate old) => false;

  @override
  String toString() =>
      'GlobalCupertinoLocalizations.delegate(${kCupertinoSupportedLanguages.length} locales)';
}
