// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
}
