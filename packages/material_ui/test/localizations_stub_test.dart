// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl4x/datetime_format.dart' hide Locale;
import 'package:intl4x/locale.dart' as intl_locale;
import 'package:material_ui/material_ui.dart';
import 'package:material_ui/src/l10n/date_parser.dart';

void main() {
  test('DateParser does not match normal dates or poison cache in stub-mode zone', () {
    final DateTimeFormatter formatter = DateTimeFormat.yearMonthDay(
      locale: intl_locale.Locale.parse('en-US'),
      length: DateTimeLength.short,
      yearStyle: YearStyle.full,
    );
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
}
