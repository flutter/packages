// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:intl4x/datetime_format.dart';

import 'locale_utils.dart';

/// A sentinel-based date parser for compact date strings.
///
/// Replaces `package:intl`'s `DateFormat.parseStrict` until `package:intl4x`
/// provides localized parsing or `formatToParts()`.
// TODO(mosuem): Replace with localized date parsing or formatToParts() once
// available in package:intl4x. Sentinel parsing returns null for non-Gregorian
// calendars and numbering systems outside `_decimalZeroCodeUnits`, and requires
// exact literal separators (for example U+200F in `ar`),
// https://github.com/flutter/flutter/pull/198125.
abstract final class DateParser {
  static final DateTime _sentinel = DateTime.utc(2026, 12, 17);
  static final Expando<_CachedDatePattern> _patternCache = Expando<_CachedDatePattern>();

  // Zero code units (in strictly ascending order) for contiguous BMP Unicode
  // decimal digit blocks matching package:intl4x's NumberingSystem, covering
  // built-in locales such as `as`, `bn`, `fa`, `mr`, `my`, `ne`, `ps`, `ar-EG`,
  // `ar-SA`, and `ur-IN`.
  static const List<int> _decimalZeroCodeUnits = <int>[
    0x0660, // Arabic-Indic
    0x06F0, // Extended Arabic-Indic
    0x0966, // Devanagari
    0x09E6, // Bengali
    0x0A66, // Gurmukhi
    0x0AE6, // Gujarati
    0x0B66, // Odia
    0x0BE6, // Tamil
    0x0C66, // Telugu
    0x0CE6, // Kannada
    0x0D66, // Malayalam
    0x0E50, // Thai
    0x0ED0, // Lao
    0x0F20, // Tibetan
    0x1040, // Myanmar
    0x17E0, // Khmer
    0x1810, // Mongolian
    0x1946, // Limbu
    0x1B50, // Balinese
    0xFF10, // Fullwidth
  ];

  /// Parses a compact date string using a sentinel date to infer field order
  /// and literal separators, returning a local [DateTime].
  ///
  /// When [formatter] uses a two-digit year, two-digit year inputs are expanded
  /// relative to [currentYear] (defaulting to `DateTime.now().year`) within the
  /// window `(currentYear - 80, currentYear + 20]`.
  static DateTime? parse(String? input, DateTimeFormatter formatter, {int? currentYear}) {
    if (input == null || input.isEmpty) {
      return null;
    }

    final _DatePattern? pattern = _patternFor(formatter);
    if (pattern == null) {
      return null;
    }

    final String normalizedInput = _normalizeDigits(input);
    final RegExpMatch? match = pattern.regex.firstMatch(normalizedInput);
    if (match == null) {
      return null;
    }

    final String? rawYear = match.group(pattern.yearGroup);
    final String? rawMonth = match.group(pattern.monthGroup);
    final String? rawDay = match.group(pattern.dayGroup);
    if (rawYear == null || rawMonth == null || rawDay == null) {
      return null;
    }

    final int? parsedYear = int.tryParse(rawYear, radix: 10);
    final int? month = int.tryParse(rawMonth, radix: 10);
    final int? day = int.tryParse(rawDay, radix: 10);
    if (parsedYear == null || month == null || day == null) {
      return null;
    }

    final int year = pattern.hasTwoDigitYear && rawYear.length == 2
        ? _expandTwoDigitYear(parsedYear, currentYear ?? DateTime.now().year)
        : parsedYear;

    if (year < 1 || year > 9999 || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }

    try {
      final utc = DateTime.utc(year, month, day);
      if (utc.year != year || utc.month != month || utc.day != day) {
        return null;
      }
      return DateTime(year, month, day);
    } on ArgumentError {
      return null;
    }
  }

  static _DatePattern? _patternFor(DateTimeFormatter formatter) {
    if (isFormattingStubbed) {
      return _extractPattern(formatter);
    }
    final _CachedDatePattern? cached = _patternCache[formatter];
    if (cached != null) {
      return cached.pattern;
    }
    final _DatePattern? extracted = _extractPattern(formatter);
    _patternCache[formatter] = _CachedDatePattern(extracted);
    return extracted;
  }

  static _DatePattern? _extractPattern(DateTimeFormatter formatter) {
    final String formattedSentinel = _normalizeDigits(formatter.format(_sentinel));

    final int mIndex = formattedSentinel.indexOf('12');
    final int dIndex = formattedSentinel.indexOf('17');
    int yIndex = formattedSentinel.indexOf('2026');
    var yLength = 4;
    var hasTwoDigitYear = false;
    if (yIndex == -1) {
      yIndex = formattedSentinel.indexOf('26');
      yLength = 2;
      hasTwoDigitYear = true;
    }

    if (yIndex == -1 || mIndex == -1 || dIndex == -1) {
      return null;
    }

    final fields = <_FieldSpan>[
      _FieldSpan('y', yIndex, yIndex + yLength),
      _FieldSpan('M', mIndex, mIndex + 2),
      _FieldSpan('d', dIndex, dIndex + 2),
    ]..sort((_FieldSpan a, _FieldSpan b) => a.index.compareTo(b.index));

    final _FieldSpan f0 = fields[0];
    final _FieldSpan f1 = fields[1];
    final _FieldSpan f2 = fields[2];
    if (f0.end > f1.index || f1.end > f2.index) {
      return null;
    }

    final String prefix = formattedSentinel.substring(0, f0.index);
    final String sep1 = formattedSentinel.substring(f0.end, f1.index);
    final String sep2 = formattedSentinel.substring(f1.end, f2.index);
    final String suffix = formattedSentinel.substring(f2.end);

    final regex = RegExp(
      '^${RegExp.escape(prefix)}${f0.capture}'
      '${RegExp.escape(sep1)}${f1.capture}'
      '${RegExp.escape(sep2)}${f2.capture}'
      '${RegExp.escape(suffix)}\$',
    );

    return _DatePattern(
      regex: regex,
      yearGroup: fields.indexWhere((_FieldSpan f) => f.type == 'y') + 1,
      monthGroup: fields.indexWhere((_FieldSpan f) => f.type == 'M') + 1,
      dayGroup: fields.indexWhere((_FieldSpan f) => f.type == 'd') + 1,
      hasTwoDigitYear: hasTwoDigitYear,
    );
  }

  static String _normalizeDigits(String input) {
    List<int>? buffer;
    for (var i = 0; i < input.length; i++) {
      final int unit = input.codeUnitAt(i);
      if (unit >= 0x0660) {
        for (final int zero in _decimalZeroCodeUnits) {
          if (unit >= zero && unit <= zero + 9) {
            buffer ??= List<int>.of(input.codeUnits);
            buffer[i] = 0x30 + (unit - zero);
            break;
          }
          if (unit < zero) {
            break;
          }
        }
      }
    }
    return buffer == null ? input : String.fromCharCodes(buffer);
  }

  static int _expandTwoDigitYear(int year, int currentYear) {
    final int century = (currentYear ~/ 100) * 100;
    int expanded = century + year;
    if (expanded - currentYear > 20) {
      expanded -= 100;
    } else if (expanded - currentYear <= -80) {
      expanded += 100;
    }
    return expanded;
  }
}

class _CachedDatePattern {
  const _CachedDatePattern(this.pattern);

  final _DatePattern? pattern;
}

class _DatePattern {
  const _DatePattern({
    required this.regex,
    required this.yearGroup,
    required this.monthGroup,
    required this.dayGroup,
    required this.hasTwoDigitYear,
  });

  final RegExp regex;
  final int yearGroup;
  final int monthGroup;
  final int dayGroup;
  final bool hasTwoDigitYear;
}

class _FieldSpan {
  const _FieldSpan(this.type, this.index, this.end);

  final String type;
  final int index;
  final int end;

  String get capture => type == 'y' ? r'(\d{1,4})' : r'(\d{1,2})';
}
