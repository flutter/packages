// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl4x/datetime_format.dart' show Calendar;
import 'package:intl4x/locale.dart' show Locale;

const bool _allowBrittleI18nTesting = bool.fromEnvironment('intl4x.brittle_i18n_testing');

/// Maximum number of entries retained in each per-locale static cache.
const int maxLocaleCacheEntries = 256;

/// Whether `package:intl4x` is currently returning deterministic test stubs
/// instead of real localized output.
///
/// Mirrors `package:intl4x`'s internal `isInTest` check so callers can avoid
/// caching stubbed values across zones with different `#test.allowFormatting`
/// settings and avoid producing empty strings when parsing stubbed output.
// TODO(mosuem): Remove once package:intl4x exposes a public test-mode check,
// https://github.com/flutter/flutter/pull/198125.
bool get isFormattingStubbed =>
    !_allowBrittleI18nTesting &&
    Zone.current[#test.declarer] != null &&
    !(Zone.current[#test.allowFormatting] as bool? ?? false);

/// Parses [localeTag] (with either `_` or `-` separators) into an `intl4x`
/// [Locale], falling back to its language subtag and finally `en` if parsing
/// fails.
///
/// Also canonicalizes legacy language subtags (`tl` -> `fil`, `iw` -> `he`,
/// `in` -> `id`, `ji` -> `yi`) because `intl4x` 1.0.1 / ICU4X does not
/// canonicalize them on native (causing fallback to `und`), and optionally
/// pins [Calendar.gregorian].
// TODO(mosuem): Replace with Locale.tryParse and upstream subtag
// canonicalization once available in package:intl4x,
// https://github.com/dart-lang/i18n/issues/900.
Locale parseIntlLocale(String localeTag, {bool gregorian = false}) {
  final String normalized = localeTag.replaceAll('_', '-');
  Locale? parsed = _tryParseLocale(normalized);
  if (parsed == null) {
    final int separator = normalized.indexOf('-');
    if (separator > 0) {
      parsed = _tryParseLocale(normalized.substring(0, separator));
    }
  }
  parsed ??= Locale.parse('en');

  final String? canonicalLanguage = switch (parsed.language) {
    'tl' => 'fil',
    'iw' => 'he',
    'in' => 'id',
    'ji' => 'yi',
    _ => null,
  };
  if (canonicalLanguage != null) {
    final String rest = parsed.toLanguageTag().substring(parsed.language.length);
    parsed = _tryParseLocale('$canonicalLanguage$rest') ?? Locale.parse(canonicalLanguage);
  }

  return gregorian ? parsed.withCalendar(Calendar.gregorian) : parsed;
}

Locale? _tryParseLocale(String tag) {
  if (tag.isEmpty) {
    return null;
  }
  try {
    return Locale.parse(tag);
  } on Exception {
    return null;
  } on Object {
    // On web, `new Intl.Locale(tag)` throws a JS RangeError rather than a Dart
    // Exception. Rethrow non-Exception errors on native so FFI or asset-loading
    // failures are not masked as invalid locales.
    if (kIsWeb) {
      return null;
    }
    rethrow;
  }
}
