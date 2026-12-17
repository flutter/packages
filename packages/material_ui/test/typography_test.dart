// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Typography is defined for all target platforms', () {
    for (final TargetPlatform platform in TargetPlatform.values) {
      final typography = Typography.material2018(platform: platform);
      expect(typography, isNotNull, reason: 'null typography for $platform');
      expect(typography.black, isNotNull, reason: 'null black typography for $platform');
      expect(typography.white, isNotNull, reason: 'null white typography for $platform');
    }
  });

  test('Typography lerp special cases', () {
    final typography = Typography();
    expect(identical(Typography.lerp(typography, typography, 0.5), typography), true);
  });

  test('Typography on non-Apple platforms defaults to the correct font', () {
    expect(Typography.material2018().black.titleLarge!.fontFamily, 'Roboto');
    expect(
      Typography.material2018(platform: TargetPlatform.fuchsia).black.titleLarge!.fontFamily,
      'Roboto',
    );
    expect(
      Typography.material2018(platform: TargetPlatform.linux).black.titleLarge!.fontFamily,
      'Roboto',
    );
    expect(
      Typography.material2018(platform: TargetPlatform.linux).black.titleLarge!.fontFamilyFallback,
      <String>['Ubuntu', 'Adwaita Sans', 'Cantarell', 'DejaVu Sans', 'Liberation Sans', 'Arial'],
    );
    expect(
      Typography.material2018(platform: TargetPlatform.windows).black.titleLarge!.fontFamily,
      'Segoe UI',
    );
    expect(Typography.material2018().white.titleLarge!.fontFamily, 'Roboto');
    expect(
      Typography.material2018(platform: TargetPlatform.fuchsia).white.titleLarge!.fontFamily,
      'Roboto',
    );
    expect(
      Typography.material2018(platform: TargetPlatform.linux).white.titleLarge!.fontFamily,
      'Roboto',
    );
    expect(
      Typography.material2018(platform: TargetPlatform.linux).white.titleLarge!.fontFamilyFallback,
      <String>['Ubuntu', 'Adwaita Sans', 'Cantarell', 'DejaVu Sans', 'Liberation Sans', 'Arial'],
    );
    expect(
      Typography.material2018(platform: TargetPlatform.windows).white.titleLarge!.fontFamily,
      'Segoe UI',
    );
  });

  // Ref: https://developer.apple.com/design/human-interface-guidelines/typography/
  final Matcher isSanFranciscoDisplayFont = predicate((TextStyle s) {
    return s.fontFamily == 'CupertinoSystemDisplay';
  }, 'Uses SF Display font');

  final Matcher isSanFranciscoTextFont = predicate((TextStyle s) {
    return s.fontFamily == 'CupertinoSystemText';
  }, 'Uses SF Text font');

  final Matcher isMacOSSanFranciscoMetaFont = predicate((TextStyle s) {
    return s.fontFamily == '.AppleSystemUIFont';
  }, 'Uses macOS system meta-font');

  test('Typography on iOS defaults to the correct SF font family based on size', () {
    final typography = Typography.material2018(platform: TargetPlatform.iOS);
    for (final textTheme in <TextTheme>[typography.black, typography.white]) {
      expect(textTheme.displayLarge, isSanFranciscoDisplayFont);
      expect(textTheme.displayMedium, isSanFranciscoDisplayFont);
      expect(textTheme.displaySmall, isSanFranciscoDisplayFont);
      expect(textTheme.headlineLarge, isSanFranciscoDisplayFont);
      expect(textTheme.headlineMedium, isSanFranciscoDisplayFont);
      expect(textTheme.headlineSmall, isSanFranciscoDisplayFont);
      expect(textTheme.titleLarge, isSanFranciscoDisplayFont);
      expect(textTheme.titleMedium, isSanFranciscoTextFont);
      expect(textTheme.titleSmall, isSanFranciscoTextFont);
      expect(textTheme.bodyLarge, isSanFranciscoTextFont);
      expect(textTheme.bodyMedium, isSanFranciscoTextFont);
      expect(textTheme.bodySmall, isSanFranciscoTextFont);
      expect(textTheme.labelLarge, isSanFranciscoTextFont);
      expect(textTheme.labelMedium, isSanFranciscoTextFont);
      expect(textTheme.labelSmall, isSanFranciscoTextFont);
    }
  });

  test('Typography on macOS defaults to the system UI meta-font', () {
    final typography = Typography.material2018(platform: TargetPlatform.macOS);
    for (final textTheme in <TextTheme>[typography.black, typography.white]) {
      expect(textTheme.displayLarge, isMacOSSanFranciscoMetaFont);
      expect(textTheme.displayMedium, isMacOSSanFranciscoMetaFont);
      expect(textTheme.displaySmall, isMacOSSanFranciscoMetaFont);
      expect(textTheme.headlineLarge, isMacOSSanFranciscoMetaFont);
      expect(textTheme.headlineMedium, isMacOSSanFranciscoMetaFont);
      expect(textTheme.headlineSmall, isMacOSSanFranciscoMetaFont);
      expect(textTheme.titleLarge, isMacOSSanFranciscoMetaFont);
      expect(textTheme.titleMedium, isMacOSSanFranciscoMetaFont);
      expect(textTheme.titleSmall, isMacOSSanFranciscoMetaFont);
      expect(textTheme.bodyLarge, isMacOSSanFranciscoMetaFont);
      expect(textTheme.bodyMedium, isMacOSSanFranciscoMetaFont);
      expect(textTheme.bodySmall, isMacOSSanFranciscoMetaFont);
      expect(textTheme.labelLarge, isMacOSSanFranciscoMetaFont);
      expect(textTheme.labelMedium, isMacOSSanFranciscoMetaFont);
      expect(textTheme.labelSmall, isMacOSSanFranciscoMetaFont);
    }
  });

  testWidgets('Typography implements debugFillProperties', (WidgetTester tester) async {
    final builder = DiagnosticPropertiesBuilder();
    Typography.material2014(
      black: Typography.blackCupertino,
      white: Typography.whiteCupertino,
      englishLike: Typography.englishLike2018,
      dense: Typography.dense2018,
      tall: Typography.tall2018,
    ).debugFillProperties(builder);

    final List<String> nonDefaultPropertyNames = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.name!)
        .toList();

    expect(nonDefaultPropertyNames, <String>['black', 'white', 'englishLike', 'dense', 'tall']);
  });

  test('Default Typography debugFillProperties', () {
    final builder = DiagnosticPropertiesBuilder();
    ThemeData.fallback().typography.debugFillProperties(builder);

    final List<String> nonDefaultPropertyNames = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.name!)
        .toList();

    expect(nonDefaultPropertyNames, isEmpty);
  });

  test('Can lerp between different typographies', () {
    final all = <Typography>[
      for (final TargetPlatform platform in TargetPlatform.values)
        Typography.material2014(platform: platform),
      for (final TargetPlatform platform in TargetPlatform.values)
        Typography.material2018(platform: platform),
      for (final TargetPlatform platform in TargetPlatform.values)
        Typography.material2021(platform: platform),
    ];

    for (final fromTypography in all) {
      for (final toTypography in all) {
        Typography.lerp(fromTypography, toTypography, 0.5);
      }
    }
  });

  test('englishLike2018 TextTheme matches Material Design spec', () {
    // Check the default material text theme against the style values
    // shown https://material.io/design/typography/#type-scale.

    final TextTheme theme = Typography.englishLike2018.merge(Typography.blackMountainView);
    const FontWeight light = FontWeight.w300;
    const FontWeight regular = FontWeight.w400;
    const FontWeight medium = FontWeight.w500;

    // Display Large Roboto light 96 -1.5
    expect(theme.displayLarge!.fontFamily, 'Roboto');
    expect(theme.displayLarge!.fontWeight, light);
    expect(theme.displayLarge!.fontSize, 96);
    expect(theme.displayLarge!.letterSpacing, -1.5);

    // Display Medium Roboto light 60 -0.5
    expect(theme.displayMedium!.fontFamily, 'Roboto');
    expect(theme.displayMedium!.fontWeight, light);
    expect(theme.displayMedium!.fontSize, 60);
    expect(theme.displayMedium!.letterSpacing, -0.5);

    // Display Small Roboto regular 48 0
    expect(theme.displaySmall!.fontFamily, 'Roboto');
    expect(theme.displaySmall!.fontWeight, regular);
    expect(theme.displaySmall!.fontSize, 48);
    expect(theme.displaySmall!.letterSpacing, 0);

    // Headline Large (from Material 3 for backwards compatibility) Roboto regular 40 0.25
    expect(theme.headlineLarge!.fontFamily, 'Roboto');
    expect(theme.headlineLarge!.fontWeight, regular);
    expect(theme.headlineLarge!.fontSize, 40);
    expect(theme.headlineLarge!.letterSpacing, 0.25);

    // Headline Medium Roboto regular 34 0.25
    expect(theme.headlineMedium!.fontFamily, 'Roboto');
    expect(theme.headlineMedium!.fontWeight, regular);
    expect(theme.headlineMedium!.fontSize, 34);
    expect(theme.headlineMedium!.letterSpacing, 0.25);

    // Headline Small Roboto regular 24 0
    expect(theme.headlineSmall!.fontFamily, 'Roboto');
    expect(theme.headlineSmall!.fontWeight, regular);
    expect(theme.headlineSmall!.fontSize, 24);
    expect(theme.headlineSmall!.letterSpacing, 0);

    // Title Large Roboto medium 20 0.15
    expect(theme.titleLarge!.fontFamily, 'Roboto');
    expect(theme.titleLarge!.fontWeight, medium);
    expect(theme.titleLarge!.fontSize, 20);
    expect(theme.titleLarge!.letterSpacing, 0.15);

    // Title Medium Roboto regular 16 0.15
    expect(theme.titleMedium!.fontFamily, 'Roboto');
    expect(theme.titleMedium!.fontWeight, regular);
    expect(theme.titleMedium!.fontSize, 16);
    expect(theme.titleMedium!.letterSpacing, 0.15);

    // Title Small Roboto medium 14 0.1
    expect(theme.titleSmall!.fontFamily, 'Roboto');
    expect(theme.titleSmall!.fontWeight, medium);
    expect(theme.titleSmall!.fontSize, 14);
    expect(theme.titleSmall!.letterSpacing, 0.1);

    // Body Large Roboto regular 16 0.5
    expect(theme.bodyLarge!.fontFamily, 'Roboto');
    expect(theme.bodyLarge!.fontWeight, regular);
    expect(theme.bodyLarge!.fontSize, 16);
    expect(theme.bodyLarge!.letterSpacing, 0.5);

    // Body Medium Roboto regular 14 0.25
    expect(theme.bodyMedium!.fontFamily, 'Roboto');
    expect(theme.bodyMedium!.fontWeight, regular);
    expect(theme.bodyMedium!.fontSize, 14);
    expect(theme.bodyMedium!.letterSpacing, 0.25);

    // Body Small Roboto regular 12 0.4
    expect(theme.bodySmall!.fontFamily, 'Roboto');
    expect(theme.bodySmall!.fontWeight, regular);
    expect(theme.bodySmall!.fontSize, 12);
    expect(theme.bodySmall!.letterSpacing, 0.4);

    // Label Large Roboto medium 14 1.25
    expect(theme.labelLarge!.fontFamily, 'Roboto');
    expect(theme.labelLarge!.fontWeight, medium);
    expect(theme.labelLarge!.fontSize, 14);
    expect(theme.labelLarge!.letterSpacing, 1.25);

    // Label Medium (from Material 3 for backwards compatibility) Roboto regular 11 1.5
    expect(theme.labelMedium!.fontFamily, 'Roboto');
    expect(theme.labelMedium!.fontWeight, regular);
    expect(theme.labelMedium!.fontSize, 11);
    expect(theme.labelMedium!.letterSpacing, 1.5);

    // Label Small Roboto regular 10 1.5
    expect(theme.labelSmall!.fontFamily, 'Roboto');
    expect(theme.labelSmall!.fontWeight, regular);
    expect(theme.labelSmall!.fontSize, 10);
    expect(theme.labelSmall!.letterSpacing, 1.5);
  });

  test('englishLike2021 TextTheme matches Material Design 3 spec', () {
    // Check the default material text theme against the style values
    // shown https://m3.material.io/styles/typography/tokens.
    //
    // This may need to be updated if the token values change.
    final TextTheme theme = Typography.englishLike2021.merge(Typography.blackMountainView);

    // Display large
    expect(theme.displayLarge!.fontFamily, 'Roboto');
    expect(theme.displayLarge!.fontSize, 57.0);
    expect(theme.displayLarge!.fontWeight, FontWeight.w400);
    expect(theme.displayLarge!.letterSpacing, -0.25);
    expect(theme.displayLarge!.height, 1.12);
    expect(theme.displayLarge!.textBaseline, TextBaseline.alphabetic);
    expect(theme.displayLarge!.leadingDistribution, TextLeadingDistribution.even);

    // Display medium
    expect(theme.displayMedium!.fontFamily, 'Roboto');
    expect(theme.displayMedium!.fontSize, 45.0);
    expect(theme.displayMedium!.fontWeight, FontWeight.w400);
    expect(theme.displayMedium!.letterSpacing, 0.0);
    expect(theme.displayMedium!.height, 1.16);
    expect(theme.displayMedium!.textBaseline, TextBaseline.alphabetic);
    expect(theme.displayMedium!.leadingDistribution, TextLeadingDistribution.even);

    // Display small
    expect(theme.displaySmall!.fontFamily, 'Roboto');
    expect(theme.displaySmall!.fontSize, 36.0);
    expect(theme.displaySmall!.fontWeight, FontWeight.w400);
    expect(theme.displaySmall!.letterSpacing, 0.0);
    expect(theme.displaySmall!.height, 1.22);
    expect(theme.displaySmall!.textBaseline, TextBaseline.alphabetic);
    expect(theme.displaySmall!.leadingDistribution, TextLeadingDistribution.even);

    // Headline large
    expect(theme.headlineLarge!.fontFamily, 'Roboto');
    expect(theme.headlineLarge!.fontSize, 32.0);
    expect(theme.headlineLarge!.fontWeight, FontWeight.w400);
    expect(theme.headlineLarge!.letterSpacing, 0.0);
    expect(theme.headlineLarge!.height, 1.25);
    expect(theme.headlineLarge!.textBaseline, TextBaseline.alphabetic);
    expect(theme.headlineLarge!.leadingDistribution, TextLeadingDistribution.even);

    // Headline medium
    expect(theme.headlineMedium!.fontFamily, 'Roboto');
    expect(theme.headlineMedium!.fontSize, 28.0);
    expect(theme.headlineMedium!.fontWeight, FontWeight.w400);
    expect(theme.headlineMedium!.letterSpacing, 0.0);
    expect(theme.headlineMedium!.height, 1.29);
    expect(theme.headlineMedium!.textBaseline, TextBaseline.alphabetic);
    expect(theme.headlineMedium!.leadingDistribution, TextLeadingDistribution.even);

    // Headline small
    expect(theme.headlineSmall!.fontFamily, 'Roboto');
    expect(theme.headlineSmall!.fontSize, 24.0);
    expect(theme.headlineSmall!.fontWeight, FontWeight.w400);
    expect(theme.headlineSmall!.letterSpacing, 0.0);
    expect(theme.headlineSmall!.height, 1.33);
    expect(theme.headlineSmall!.textBaseline, TextBaseline.alphabetic);
    expect(theme.headlineSmall!.leadingDistribution, TextLeadingDistribution.even);

    // Title large
    expect(theme.titleLarge!.fontFamily, 'Roboto');
    expect(theme.titleLarge!.fontSize, 22.0);
    expect(theme.titleLarge!.fontWeight, FontWeight.w400);
    expect(theme.titleLarge!.letterSpacing, 0.0);
    expect(theme.titleLarge!.height, 1.27);
    expect(theme.titleLarge!.textBaseline, TextBaseline.alphabetic);
    expect(theme.titleLarge!.leadingDistribution, TextLeadingDistribution.even);

    // Title medium
    expect(theme.titleMedium!.fontFamily, 'Roboto');
    expect(theme.titleMedium!.fontSize, 16.0);
    expect(theme.titleMedium!.fontWeight, FontWeight.w500);
    expect(theme.titleMedium!.letterSpacing, 0.15);
    expect(theme.titleMedium!.height, 1.50);
    expect(theme.titleMedium!.textBaseline, TextBaseline.alphabetic);
    expect(theme.titleMedium!.leadingDistribution, TextLeadingDistribution.even);

    // Title small
    expect(theme.titleSmall!.fontFamily, 'Roboto');
    expect(theme.titleSmall!.fontSize, 14.0);
    expect(theme.titleSmall!.fontWeight, FontWeight.w500);
    expect(theme.titleSmall!.letterSpacing, 0.1);
    expect(theme.titleSmall!.height, 1.43);
    expect(theme.titleSmall!.textBaseline, TextBaseline.alphabetic);
    expect(theme.titleSmall!.leadingDistribution, TextLeadingDistribution.even);

    // Label large
    expect(theme.labelLarge!.fontFamily, 'Roboto');
    expect(theme.labelLarge!.fontSize, 14.0);
    expect(theme.labelLarge!.fontWeight, FontWeight.w500);
    expect(theme.labelLarge!.letterSpacing, 0.1);
    expect(theme.labelLarge!.height, 1.43);
    expect(theme.labelLarge!.textBaseline, TextBaseline.alphabetic);
    expect(theme.labelLarge!.leadingDistribution, TextLeadingDistribution.even);

    // Label medium
    expect(theme.labelMedium!.fontFamily, 'Roboto');
    expect(theme.labelMedium!.fontSize, 12.0);
    expect(theme.labelMedium!.fontWeight, FontWeight.w500);
    expect(theme.labelMedium!.letterSpacing, 0.5);
    expect(theme.labelMedium!.height, 1.33);
    expect(theme.labelMedium!.textBaseline, TextBaseline.alphabetic);
    expect(theme.labelMedium!.leadingDistribution, TextLeadingDistribution.even);

    // Label small
    expect(theme.labelSmall!.fontFamily, 'Roboto');
    expect(theme.labelSmall!.fontSize, 11.0);
    expect(theme.labelSmall!.fontWeight, FontWeight.w500);
    expect(theme.labelSmall!.letterSpacing, 0.5);
    expect(theme.labelSmall!.height, 1.45);
    expect(theme.labelSmall!.textBaseline, TextBaseline.alphabetic);
    expect(theme.labelSmall!.leadingDistribution, TextLeadingDistribution.even);

    // Body large
    expect(theme.bodyLarge!.fontFamily, 'Roboto');
    expect(theme.bodyLarge!.fontSize, 16.0);
    expect(theme.bodyLarge!.fontWeight, FontWeight.w400);
    expect(theme.bodyLarge!.letterSpacing, 0.5);
    expect(theme.bodyLarge!.height, 1.50);
    expect(theme.bodyLarge!.textBaseline, TextBaseline.alphabetic);
    expect(theme.bodyLarge!.leadingDistribution, TextLeadingDistribution.even);

    // Body medium
    expect(theme.bodyMedium!.fontFamily, 'Roboto');
    expect(theme.bodyMedium!.fontSize, 14.0);
    expect(theme.bodyMedium!.fontWeight, FontWeight.w400);
    expect(theme.bodyMedium!.letterSpacing, 0.25);
    expect(theme.bodyMedium!.height, 1.43);
    expect(theme.bodyMedium!.textBaseline, TextBaseline.alphabetic);
    expect(theme.bodyMedium!.leadingDistribution, TextLeadingDistribution.even);

    // Body small
    expect(theme.bodySmall!.fontFamily, 'Roboto');
    expect(theme.bodySmall!.fontSize, 12.0);
    expect(theme.bodySmall!.fontWeight, FontWeight.w400);
    expect(theme.bodySmall!.letterSpacing, 0.4);
    expect(theme.bodySmall!.height, 1.33);
    expect(theme.bodySmall!.textBaseline, TextBaseline.alphabetic);
    expect(theme.bodySmall!.leadingDistribution, TextLeadingDistribution.even);
  });

  test('Default M3 light textTheme styles all use onSurface', () {
    final theme = ThemeData();
    final TextTheme textTheme = theme.textTheme;
    final Color dark = theme.colorScheme.onSurface;
    expect(textTheme.displayLarge!.color, dark);
    expect(textTheme.displayMedium!.color, dark);
    expect(textTheme.displaySmall!.color, dark);
    expect(textTheme.headlineLarge!.color, dark);
    expect(textTheme.headlineMedium!.color, dark);
    expect(textTheme.headlineSmall!.color, dark);
    expect(textTheme.titleLarge!.color, dark);
    expect(textTheme.titleMedium!.color, dark);
    expect(textTheme.titleSmall!.color, dark);
    expect(textTheme.bodyLarge!.color, dark);
    expect(textTheme.bodyMedium!.color, dark);
    expect(textTheme.bodySmall!.color, dark);
    expect(textTheme.labelLarge!.color, dark);
    expect(textTheme.labelMedium!.color, dark);
    expect(textTheme.labelSmall!.color, dark);
  });

  test('Default M3 dark textTheme styles all use onSurface', () {
    final theme = ThemeData(brightness: Brightness.dark);
    final TextTheme textTheme = theme.textTheme;
    final Color light = theme.colorScheme.onSurface;
    expect(textTheme.displayLarge!.color, light);
    expect(textTheme.displayMedium!.color, light);
    expect(textTheme.displaySmall!.color, light);
    expect(textTheme.headlineLarge!.color, light);
    expect(textTheme.headlineMedium!.color, light);
    expect(textTheme.headlineSmall!.color, light);
    expect(textTheme.titleLarge!.color, light);
    expect(textTheme.titleMedium!.color, light);
    expect(textTheme.titleSmall!.color, light);
    expect(textTheme.bodyLarge!.color, light);
    expect(textTheme.bodyMedium!.color, light);
    expect(textTheme.bodySmall!.color, light);
    expect(textTheme.labelLarge!.color, light);
    expect(textTheme.labelMedium!.color, light);
    expect(textTheme.labelSmall!.color, light);
  });

  group('Typography.material2021 deprecated black and white', () {
    const lightScheme = ColorScheme.light(onSurface: Color(0xFF000001), surface: Color(0xFFFFFFF1));
    const custom = TextTheme(
      bodyMedium: TextStyle(
        fontFamily: 'Custom',
        color: Color(0xFFFF0000),
        decorationColor: Color(0xFF00FF00),
      ),
    );

    test('keep non-color properties but replace colors from the color scheme', () {
      final typography = Typography.material2021(
        colorScheme: lightScheme,
        // ignore: deprecated_member_use_from_same_package
        black: custom,
        // ignore: deprecated_member_use_from_same_package
        white: custom,
      );
      expect(typography.black.bodyMedium!.fontFamily, 'Custom');
      expect(typography.black.bodyMedium!.color, lightScheme.onSurface);
      expect(typography.black.bodyMedium!.decorationColor, lightScheme.onSurface);
      expect(typography.white.bodyMedium!.fontFamily, 'Custom');
      expect(typography.white.bodyMedium!.color, lightScheme.surface);
      expect(typography.white.bodyMedium!.decorationColor, lightScheme.surface);
    });

    test('copyWith can be used to customize colors instead', () {
      final base = Typography.material2021(colorScheme: lightScheme);
      final Typography typography = base.copyWith(
        black: base.black.merge(custom),
        white: base.white.merge(custom),
      );
      expect(typography.black.bodyMedium!.fontFamily, 'Custom');
      expect(typography.black.bodyMedium!.color, const Color(0xFFFF0000));
      expect(typography.white.bodyMedium!.color, const Color(0xFFFF0000));
      // Styles that are not overridden keep the generated values.
      expect(typography.black.bodyLarge!.fontFamily, 'Roboto');
      expect(typography.black.bodyLarge!.color, lightScheme.onSurface);
    });
  });

  test('Typography.material2021 colors black and white text themes from the colorScheme', () {
    const lightScheme = ColorScheme.light(onSurface: Color(0xFF000001), surface: Color(0xFFFFFFF1));
    const darkScheme = ColorScheme.dark(onSurface: Color(0xFFFFFFF2), surface: Color(0xFF000002));

    void expectUniform(TextTheme theme, Color color) {
      final styles = <TextStyle?>[
        theme.displayLarge,
        theme.displayMedium,
        theme.displaySmall,
        theme.headlineLarge,
        theme.headlineMedium,
        theme.headlineSmall,
        theme.titleLarge,
        theme.titleMedium,
        theme.titleSmall,
        theme.bodyLarge,
        theme.bodyMedium,
        theme.bodySmall,
        theme.labelLarge,
        theme.labelMedium,
        theme.labelSmall,
      ];
      for (final style in styles) {
        expect(style!.color, color);
        expect(style.decorationColor, color);
      }
    }

    final light = Typography.material2021(colorScheme: lightScheme);
    expectUniform(light.black, lightScheme.onSurface);
    expectUniform(light.white, lightScheme.surface);

    final dark = Typography.material2021(colorScheme: darkScheme);
    expectUniform(dark.black, darkScheme.surface);
    expectUniform(dark.white, darkScheme.onSurface);
  });

  test('Typography.material2021 uses the provided geometry text themes', () {
    const englishLike = TextTheme(bodyMedium: TextStyle(fontSize: 1.0));
    const dense = TextTheme(bodyMedium: TextStyle(fontSize: 2.0));
    const tall = TextTheme(bodyMedium: TextStyle(fontSize: 3.0));

    final typography = Typography.material2021(englishLike: englishLike, dense: dense, tall: tall);
    expect(typography.englishLike, englishLike);
    expect(typography.dense, dense);
    expect(typography.tall, tall);

    final defaults = Typography.material2021();
    expect(defaults.englishLike, Typography.englishLike2021);
    expect(defaults.dense, Typography.dense2021);
    expect(defaults.tall, Typography.tall2021);
  });

  group('Typography.material2025', () {
    const lightScheme = ColorScheme.light(onSurface: Color(0xFF000001), surface: Color(0xFFFFFFF1));
    const darkScheme = ColorScheme.dark(onSurface: Color(0xFFFFFFF2), surface: Color(0xFF000002));

    for (final TargetPlatform platform in TargetPlatform.values) {
      for (final colorScheme in <ColorScheme>[lightScheme, darkScheme]) {
        group('on $platform with ${colorScheme.brightness}', () {
          // Each pair of corresponding material2021 and material2025 text themes.
          List<(String, TextTheme, TextTheme)> textThemePairs() {
            final m3 = Typography.material2021(platform: platform, colorScheme: colorScheme);
            final m3e = Typography.material2025(platform: platform, colorScheme: colorScheme);
            return <(String, TextTheme, TextTheme)>[
              ('black', m3.black, m3e.black),
              ('white', m3.white, m3e.white),
              ('englishLike', m3.englishLike, m3e.englishLike),
              ('dense', m3.dense, m3e.dense),
              ('tall', m3.tall, m3e.tall),
            ];
          }

          test('matches material2021 baseline styles', () {
            for (final (String name, TextTheme m3Theme, TextTheme m3eTheme) in textThemePairs()) {
              final List<TextStyle?> m3Baseline = _baselineStyles(m3Theme);
              final List<TextStyle?> m3eBaseline = _baselineStyles(m3eTheme);
              for (var i = 0; i < m3Baseline.length; i++) {
                expect(m3Baseline[i], isNotNull, reason: name);
                // TextStyle equality ignores debugLabel, which differs between
                // the two versions.
                expect(m3eBaseline[i], m3Baseline[i], reason: name);
              }
            }
          });

          test('adds emphasized styles that material2021 does not have', () {
            for (final (String name, TextTheme m3Theme, TextTheme m3eTheme) in textThemePairs()) {
              expect(_emphasizedStyles(m3Theme), everyElement(isNull), reason: name);
              expect(_emphasizedStyles(m3eTheme), everyElement(isNotNull), reason: name);
            }
          });
        });
      }
    }

    test('emphasized styles inherit the font of their baseline style', () {
      for (final TargetPlatform platform in TargetPlatform.values) {
        final typography = Typography.material2025(platform: platform);
        for (final theme in <TextTheme>[typography.black, typography.white]) {
          final List<TextStyle?> baseline = _baselineStyles(theme);
          final List<TextStyle?> emphasized = _emphasizedStyles(theme);
          for (var i = 0; i < baseline.length; i++) {
            expect(emphasized[i], baseline[i], reason: '$platform');
          }
        }
      }
    });

    test('emphasized geometry matches the baseline geometry with a heavier weight', () {
      for (final theme in <TextTheme>[
        Typography.englishLike2025,
        Typography.dense2025,
        Typography.tall2025,
      ]) {
        final List<TextStyle?> baseline = _baselineStyles(theme);
        final List<TextStyle?> emphasized = _emphasizedStyles(theme);
        for (var i = 0; i < baseline.length; i++) {
          final TextStyle base = baseline[i]!;
          final TextStyle emph = emphasized[i]!;
          expect(emph.fontSize, base.fontSize, reason: emph.debugLabel);
          expect(emph.height, base.height, reason: emph.debugLabel);
          expect(emph.letterSpacing, base.letterSpacing, reason: emph.debugLabel);
          expect(emph.textBaseline, base.textBaseline, reason: emph.debugLabel);
          expect(emph.leadingDistribution, base.leadingDistribution, reason: emph.debugLabel);
          expect(
            emph.fontWeight!.value,
            greaterThan(base.fontWeight!.value),
            reason: emph.debugLabel,
          );
        }
      }
    });

    test('englishLike2025 emphasized styles match Material 3 Expressive spec', () {
      const TextTheme theme = Typography.englishLike2025;
      expect(theme.displayLargeEmphasized!.fontWeight, FontWeight.w500);
      expect(theme.headlineMediumEmphasized!.fontWeight, FontWeight.w500);
      expect(theme.titleLargeEmphasized!.fontWeight, FontWeight.w500);
      expect(theme.titleMediumEmphasized!.fontWeight, FontWeight.w700);
      expect(theme.titleSmallEmphasized!.fontWeight, FontWeight.w700);
      expect(theme.bodyLargeEmphasized!.fontWeight, FontWeight.w500);
      expect(theme.labelLargeEmphasized!.fontWeight, FontWeight.w700);
      expect(theme.labelSmallEmphasized!.fontSize, 11.0);
      expect(theme.labelSmallEmphasized!.height, 1.45);
    });

    test('colors black and white text themes from the colorScheme', () {
      void expectUniform(TextTheme theme, Color color) {
        for (final style in <TextStyle?>[..._baselineStyles(theme), ..._emphasizedStyles(theme)]) {
          expect(style!.color, color);
          expect(style.decorationColor, color);
        }
      }

      final light = Typography.material2025(colorScheme: lightScheme);
      expectUniform(light.black, lightScheme.onSurface);
      expectUniform(light.white, lightScheme.surface);

      final dark = Typography.material2025(colorScheme: darkScheme);
      expectUniform(dark.black, darkScheme.surface);
      expectUniform(dark.white, darkScheme.onSurface);
    });

    test('defaults the typeface based on the platform', () {
      final expected = <TargetPlatform, TextTheme>{
        TargetPlatform.android: Typography.mountainView,
        TargetPlatform.fuchsia: Typography.mountainView,
        TargetPlatform.iOS: Typography.cupertino,
        TargetPlatform.linux: Typography.helsinki,
        TargetPlatform.macOS: Typography.redwoodCity,
        TargetPlatform.windows: Typography.redmond,
      };
      for (final TargetPlatform platform in TargetPlatform.values) {
        final typography = Typography.material2025(platform: platform);
        final List<TextStyle?> actual = _baselineStyles(typography.black);
        final List<TextStyle?> typeface = _baselineStyles(expected[platform]!);
        for (var i = 0; i < actual.length; i++) {
          expect(actual[i]!.fontFamily, typeface[i]!.fontFamily, reason: '$platform');
          expect(
            actual[i]!.fontFamilyFallback,
            typeface[i]!.fontFamilyFallback,
            reason: '$platform',
          );
        }
      }
    });

    test('uses the provided typeface for non-color properties', () {
      const typeface = TextTheme(
        bodyMedium: TextStyle(
          fontFamily: 'Custom',
          color: Color(0xFFFF0000),
          decorationColor: Color(0xFF00FF00),
        ),
        titleMedium: TextStyle(fontFamily: 'CustomTitle'),
        titleMediumEmphasized: TextStyle(fontFamily: 'CustomEmphasized'),
      );

      // The typeface takes precedence over the platform's typeface.
      for (final TargetPlatform platform in TargetPlatform.values) {
        expect(
          Typography.material2025(
            platform: platform,
            typeface: typeface,
          ).black.bodyMedium!.fontFamily,
          'Custom',
          reason: '$platform',
        );
      }

      // The typeface is used even when platform is null.
      final typography = Typography.material2025(
        platform: null,
        colorScheme: lightScheme,
        typeface: typeface,
      );

      expect(typography.black.bodyMedium!.fontFamily, 'Custom');
      expect(typography.black.bodyMedium!.color, lightScheme.onSurface);
      expect(typography.black.bodyMedium!.decorationColor, lightScheme.onSurface);
      expect(typography.white.bodyMedium!.fontFamily, 'Custom');
      expect(typography.white.bodyMedium!.color, lightScheme.surface);
      expect(typography.white.bodyMedium!.decorationColor, lightScheme.surface);

      // A null emphasized style falls back to its baseline style.
      expect(typography.black.bodyMediumEmphasized!.fontFamily, 'Custom');
      expect(typography.black.bodyMediumEmphasized!.color, lightScheme.onSurface);
      // A provided emphasized style is kept, even when its baseline style is
      // also provided.
      expect(typography.black.titleMedium!.fontFamily, 'CustomTitle');
      expect(typography.black.titleMediumEmphasized!.fontFamily, 'CustomEmphasized');
      expect(typography.black.titleMediumEmphasized!.color, lightScheme.onSurface);
      // Styles that are null in both the baseline and emphasized variants stay null.
      expect(typography.black.bodyLarge, isNull);
      expect(typography.black.bodyLargeEmphasized, isNull);
    });

    test('uses the provided geometry text themes', () {
      const englishLike = TextTheme(bodyMedium: TextStyle(fontSize: 1.0));
      const dense = TextTheme(bodyMedium: TextStyle(fontSize: 2.0));
      const tall = TextTheme(bodyMedium: TextStyle(fontSize: 3.0));

      final typography = Typography.material2025(
        englishLike: englishLike,
        dense: dense,
        tall: tall,
      );
      expect(typography.englishLike, englishLike);
      expect(typography.dense, dense);
      expect(typography.tall, tall);

      final defaults = Typography.material2025();
      expect(defaults.englishLike, Typography.englishLike2025);
      expect(defaults.dense, Typography.dense2025);
      expect(defaults.tall, Typography.tall2025);
    });

    test('is not the default ThemeData typography', () {
      final theme = ThemeData();
      expect(theme.typography, Typography.material2021(colorScheme: theme.colorScheme));
      for (final TargetPlatform platform in TargetPlatform.values) {
        final platformTheme = ThemeData(platform: platform);
        expect(
          platformTheme.typography,
          Typography.material2021(platform: platform, colorScheme: platformTheme.colorScheme),
          reason: '$platform',
        );
        expect(
          _emphasizedStyles(platformTheme.textTheme),
          everyElement(isNull),
          reason: '$platform',
        );
      }
    });

    test('provides emphasized styles when used as the ThemeData typography', () {
      final colorScheme = ColorScheme.fromSeed(seedColor: const Color(0xff6750a4));
      final theme = ThemeData(
        colorScheme: colorScheme,
        typography: Typography.material2025(colorScheme: colorScheme),
      );

      // Geometry is merged into the text theme when it is localized.
      final TextTheme textTheme = ThemeData.localize(theme, theme.typography.englishLike).textTheme;
      for (final TextStyle? style in _emphasizedStyles(textTheme)) {
        expect(style, isNotNull);
        expect(style!.color, theme.colorScheme.onSurface);
        expect(style.fontFamily, 'Roboto');
      }
      expect(textTheme.titleMediumEmphasized!.fontSize, 16.0);
      expect(textTheme.titleMediumEmphasized!.fontWeight, FontWeight.w700);
    });

    test('default ThemeData keeps a custom baseline TextTheme unchanged', () {
      // Regression test for https://github.com/flutter/flutter/issues/198069.
      final TextTheme baselineTextTheme = Typography.material2021().black
          .merge(Typography.englishLike2021)
          .apply(fontFamily: 'Custom');
      final theme = ThemeData(textTheme: baselineTextTheme);
      expect(theme.textTheme, baselineTextTheme);
    });

    test('lerps to and from material2021', () {
      final m3 = Typography.material2021(colorScheme: lightScheme);
      final m3e = Typography.material2025(colorScheme: lightScheme);

      for (final t in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
        for (final (Typography a, Typography b) in <(Typography, Typography)>[
          (m3, m3e),
          (m3e, m3),
        ]) {
          final Typography lerped = Typography.lerp(a, b, t);
          for (final (TextTheme lerpedTheme, TextTheme m3Theme) in <(TextTheme, TextTheme)>[
            (lerped.black, m3.black),
            (lerped.white, m3.white),
            (lerped.englishLike, m3.englishLike),
          ]) {
            // The baseline styles are identical, so they are unchanged by lerping.
            expect(_baselineStyles(lerpedTheme), _baselineStyles(m3Theme), reason: 't = $t');
          }
        }
      }

      // Emphasized styles animate between null and the material2025 styles.
      expect(
        _emphasizedStyles(Typography.lerp(m3, m3e, 1.0).englishLike),
        _emphasizedStyles(m3e.englishLike),
      );
      expect(
        _emphasizedStyles(Typography.lerp(m3e, m3, 0.0).englishLike),
        _emphasizedStyles(m3e.englishLike),
      );
    });

    test('ThemeData lerps to and from material2021', () {
      final m3Theme = ThemeData(typography: Typography.material2021());
      final m3eTheme = ThemeData(typography: Typography.material2025());

      for (final t in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
        final ThemeData lerped = ThemeData.lerp(m3Theme, m3eTheme, t);
        expect(
          _baselineStyles(lerped.textTheme),
          _baselineStyles(m3Theme.textTheme),
          reason: 't = $t',
        );
      }
      expect(
        _emphasizedStyles(ThemeData.lerp(m3Theme, m3eTheme, 1.0).textTheme),
        _emphasizedStyles(m3eTheme.textTheme),
      );
    });

    test('ThemeData.textTheme overrides do not apply to emphasized styles', () {
      // ThemeData merges a custom text theme field by field, so overriding a
      // baseline style does not change its emphasized variant.
      final customTextTheme = ThemeData(
        typography: Typography.material2025(),
        textTheme: const TextTheme(bodyMedium: TextStyle(fontFamily: 'Custom')),
      );
      expect(customTextTheme.textTheme.bodyMedium!.fontFamily, 'Custom');
      expect(customTextTheme.textTheme.bodyMediumEmphasized!.fontFamily, 'Roboto');
    });

    test('ThemeData fontFamily and fontFamilyFallback apply to emphasized styles', () {
      const fontFamilyFallback = <String>['CustomFallback1', 'CustomFallback2'];
      for (final TargetPlatform platform in TargetPlatform.values) {
        final theme = ThemeData(
          platform: platform,
          typography: Typography.material2025(platform: platform),
          fontFamily: 'Custom',
          fontFamilyFallback: fontFamilyFallback,
        );
        final List<TextStyle?> baseline = _baselineStyles(theme.textTheme);
        final List<TextStyle?> emphasized = _emphasizedStyles(theme.textTheme);
        for (var i = 0; i < baseline.length; i++) {
          expect(baseline[i]!.fontFamily, 'Custom', reason: '$platform');
          expect(baseline[i]!.fontFamilyFallback, fontFamilyFallback, reason: '$platform');
          expect(emphasized[i]!.fontFamily, baseline[i]!.fontFamily, reason: '$platform');
          expect(
            emphasized[i]!.fontFamilyFallback,
            baseline[i]!.fontFamilyFallback,
            reason: '$platform',
          );
        }
      }
    });
  });
}

List<TextStyle?> _baselineStyles(TextTheme theme) => <TextStyle?>[
  theme.displayLarge,
  theme.displayMedium,
  theme.displaySmall,
  theme.headlineLarge,
  theme.headlineMedium,
  theme.headlineSmall,
  theme.titleLarge,
  theme.titleMedium,
  theme.titleSmall,
  theme.bodyLarge,
  theme.bodyMedium,
  theme.bodySmall,
  theme.labelLarge,
  theme.labelMedium,
  theme.labelSmall,
];

List<TextStyle?> _emphasizedStyles(TextTheme theme) => <TextStyle?>[
  theme.displayLargeEmphasized,
  theme.displayMediumEmphasized,
  theme.displaySmallEmphasized,
  theme.headlineLargeEmphasized,
  theme.headlineMediumEmphasized,
  theme.headlineSmallEmphasized,
  theme.titleLargeEmphasized,
  theme.titleMediumEmphasized,
  theme.titleSmallEmphasized,
  theme.bodyLargeEmphasized,
  theme.bodyMediumEmphasized,
  theme.bodySmallEmphasized,
  theme.labelLargeEmphasized,
  theme.labelMediumEmphasized,
  theme.labelSmallEmphasized,
];
