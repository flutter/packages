// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/icons/icons.adaptive.snippet.0.dart'
    as example;

void main() {
  testWidgets(
    'Icons.adaptive.share uses ios_share on Apple platforms',
    (WidgetTester tester) async {
      await tester.pumpWidget(const example.ExampleApp());
      expect(find.byIcon(Icons.ios_share), findsOneWidget);
      expect(find.byIcon(Icons.share), findsNothing);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'Icons.adaptive.share uses share on non-Apple platforms',
    (WidgetTester tester) async {
      await tester.pumpWidget(const example.ExampleApp());
      expect(find.byIcon(Icons.share), findsOneWidget);
      expect(find.byIcon(Icons.ios_share), findsNothing);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.fuchsia,
      TargetPlatform.linux,
      TargetPlatform.windows,
    }),
  );
}
