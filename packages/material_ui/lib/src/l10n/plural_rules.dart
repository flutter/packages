// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:intl4x/plural_rules.dart';

import 'locale_utils.dart';

const double _maxExactDoubleInt = 9007199254740992;

final Map<String, PluralRules> _pluralRulesCache = <String, PluralRules>{};

/// Selects the plural form for [howMany] in [locale].
///
/// Mirrors `package:intl`'s `Intl.pluralLogic`, checking exact numeric matches
/// (`=0`, `=1`, `=2`) before falling back to CLDR plural categories via
/// `package:intl4x` (including `two` -> `few` -> `other` fallback and truncating
/// integer-valued `double`s). Unlike `Intl.pluralLogic`, [other] may be nullable
/// to match generated Cupertino getters, and negative values follow CLDR `|n|`.
// TODO(mosuem): Replace with built-in exact-match plural logic once available,
// https://github.com/flutter/flutter/pull/198125.
T pluralLogic<T extends Object?>(
  num howMany, {
  T? zero,
  T? one,
  T? two,
  T? few,
  T? many,
  required T other,
  required String locale,
}) {
  if (howMany == 0 && zero != null) {
    return zero;
  }
  if (howMany == 1 && one != null) {
    return one;
  }
  if (howMany == 2 && two != null) {
    return two;
  }
  if (!howMany.isFinite) {
    return other;
  }

  final num count =
      howMany is double &&
          howMany >= -_maxExactDoubleInt &&
          howMany <= _maxExactDoubleInt &&
          howMany == howMany.truncateToDouble()
      ? howMany.toInt()
      : howMany;

  // PluralRules.select checks `isInTest` at call time, so caching the instance
  // is safe across zones with different `#test.allowFormatting` values.
  PluralRules? rules = _pluralRulesCache[locale];
  if (rules == null) {
    Locale intlLocale = parseIntlLocale(locale);
    // TODO(mosuem): Remove once ICU4X / package:intl4x returns Serbian plural
    // categories for sr-Latn instead of always returning other,
    // https://github.com/flutter/flutter/pull/198125.
    if (intlLocale.language == 'sr' && intlLocale.script == 'Latn') {
      intlLocale = Locale.parse('sr');
    }
    rules = PluralRules(locale: intlLocale);
    if (_pluralRulesCache.length < maxLocaleCacheEntries) {
      _pluralRulesCache[locale] = rules;
    }
  }

  return rules.select(
    count,
    zero: zero,
    one: one,
    // Match Intl.pluralLogic's `two ?? few ?? other` fallback.
    two: two ?? few,
    few: few,
    many: many,
    other: other,
  );
}
