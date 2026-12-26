// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:intl4x/datetime_format.dart' show Calendar;
import 'package:intl4x/locale.dart' show Locale;

const bool _allowBrittleI18nTesting = bool.fromEnvironment('intl4x.brittle_i18n_testing');

final RegExp _subtagSeparator = RegExp(r'[-_]');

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

/// Parses [localeTag] (with either `_` or `-` separators) into a canonicalized
/// `intl4x` [Locale], falling back to its language subtag and finally `en` if
/// parsing fails.
///
/// Optionally pins [Calendar.gregorian].
Locale parseIntlLocale(String localeTag, {bool gregorian = false}) {
  Locale? parsed = Locale.tryParse(localeTag);
  if (parsed == null) {
    final int separator = localeTag.indexOf(_subtagSeparator);
    if (separator > 0) {
      parsed = Locale.tryParse(localeTag.substring(0, separator));
    }
  }
  final Locale canonical = (parsed ?? Locale.parse('en')).canonicalized;
  return gregorian ? canonical.withCalendar(Calendar.gregorian) : canonical;
}
