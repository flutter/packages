// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:test/test.dart';

import '../data/color_role.dart';
import '../data/shape_struct.dart';
import '../data/typescale.dart';
import '../data/typescale_emphasized.dart';
import '../templates/action_chip_template.dart';
import '../templates/app_bar_template.dart';
import '../templates/badge_template.dart';
import '../templates/banner_template.dart';
import '../templates/bottom_app_bar_template.dart';
import '../templates/bottom_sheet_template.dart';
import '../templates/button_template.dart';
import '../templates/card_template.dart';
import '../templates/checkbox_template.dart';
import '../templates/chip_template.dart';
import '../templates/color_scheme_template.dart';
import '../templates/date_picker_template.dart';
import '../templates/dialog_template.dart';
import '../templates/divider_template.dart';
import '../templates/drawer_template.dart';
import '../templates/expansion_tile_template.dart';
import '../templates/fab_template.dart';
import '../templates/filter_chip_template.dart';
import '../templates/icon_button_template.dart' as icon_button;
import '../templates/input_chip_template.dart';
import '../templates/input_decorator_template.dart';
import '../templates/list_tile_template.dart';
import '../templates/loading_indicator_template.dart';
import '../templates/menu_template.dart';
import '../templates/motion_template.dart';
import '../templates/navigation_bar_template.dart';
import '../templates/navigation_drawer_template.dart';
import '../templates/navigation_rail_template.dart';
import '../templates/popup_menu_template.dart';
import '../templates/progress_indicator_template.dart';
import '../templates/radio_template.dart';
import '../templates/range_slider_template.dart';
import '../templates/search_bar_template.dart';
import '../templates/search_view_template.dart';
import '../templates/segmented_button_template.dart';
import '../templates/slider_template.dart';
import '../templates/snackbar_template.dart';
import '../templates/switch_template.dart';
import '../templates/tabs_template.dart';
import '../templates/template.dart';
import '../templates/text_field_template.dart';
import '../templates/time_picker_template.dart';
import '../templates/typography_template.dart';
import 'test_fixtures/test_templates.dart';

void main() {
  Directory? tempDir;
  String testPath() => tempDir!.path;

  group('gen_defaults templates', () {
    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('gen_defaults');
    });

    tearDown(() {
      tempDir!.deleteSync(recursive: true);
    });

    for (final isM3E in <bool>[true, false]) {
      TokenTemplate buttonTemplate() =>
          isM3E ? IconButtonTemplateM3E(testPath()) : IconButtonTemplateM3(testPath());

      String filePath() {
        final fileName = 'icon_button_defaults_m3${isM3E ? 'e' : ''}.g.dart';
        return '${testPath()}/$fileName';
      }

      group(isM3E ? 'M3E Template' : 'M3 Template', () {
        test(
          'will generate a part file ending in icon_button_defaults_m3${isM3E ? 'e' : ''}.g.dart',
          () {
            buttonTemplate().generateFile(verbose: true);
            expect(File(filePath()).existsSync(), isTrue);
          },
        );

        test('will generate a file with the correct header text', () {
          buttonTemplate().generateFile(verbose: true);
          final String fileContents = File(filePath()).readAsStringSync();
          expect(fileContents, contains(_fileHeader));
        });

        test('will generate a file with the expected contents', () {
          buttonTemplate().generateFile(verbose: true);
          final String fileContents = File(filePath()).readAsStringSync();
          expect(
            fileContents,
            contains(isM3E ? _buttonExpressiveDefaultsClass : _buttonDefaultsClass),
          );
        });

        test('will completely overwrite any previous code', () {
          final file = File(filePath());
          const randomText = 'Pre-existing random text.';
          file.writeAsStringSync(randomText);

          buttonTemplate().generateFile(verbose: true);
          final String fileContents = file.readAsStringSync();
          expect(fileContents, isNot(contains(randomText)));
        });
      });
    }

    test('color generates color expression', () {
      final template = IconButtonTemplateM3(testPath());
      expect(template.color(TokenColorRole.onSurface), '_colors.onSurface');
      expect(template.color(TokenColorRole.inverseOnSurface), '_colors.onInverseSurface');
      expect(template.color(TokenColorRole.onSurface, '_customColors'), '_customColors.onSurface');
      // A null role means that the component has no token for this color.
      expect(template.color(null), 'Colors.transparent');
    });

    test('textStyle generates text name', () {
      final template = IconButtonTemplateM3(testPath());
      expect(
        template.textStyle(TokenTypescale.titleMedium, '_textTheme'),
        '_textTheme.titleMedium',
      );
      expect(
        template.textStyle(TokenTypescaleEmphasized.titleMedium, '_textTheme'),
        '_textTheme.titleMediumEmphasized',
      );
    });

    // M3 templates intentionally keep the deprecated withOpacity output until
    // all existing M3 templates have migrated to the new generator.
    test('M3 colorWithOpacity generates color expression with opacity', () {
      final template = IconButtonTemplateM3(testPath());
      expect(
        template.colorWithOpacity(TokenColorRole.onSurface, 0.12),
        '_colors.onSurface.withOpacity(0.12)',
      );
      expect(
        template.colorWithOpacity(TokenColorRole.inverseOnSurface, 0.12),
        '_colors.onInverseSurface.withOpacity(0.12)',
      );
      expect(template.colorWithOpacity(TokenColorRole.onSurface, 1.0), '_colors.onSurface');
      expect(
        template.colorWithOpacity(TokenColorRole.onSurface, 0.12, '_customColors'),
        '_customColors.onSurface.withOpacity(0.12)',
      );
      expect(template.colorWithOpacity(null, 0.12), 'Colors.transparent');
    });

    test('M3E colorWithOpacity uses withValues', () {
      final template = IconButtonTemplateM3E(testPath());
      expect(
        template.colorWithOpacity(TokenColorRole.onSurface, 0.12),
        '_colors.onSurface.withValues(alpha: 0.12)',
      );
      expect(
        template.colorWithOpacity(TokenColorRole.inverseOnSurface, 0.12),
        '_colors.onInverseSurface.withValues(alpha: 0.12)',
      );
      expect(
        template.colorWithOpacity(TokenColorRole.inverseOnSurface, 1.0),
        '_colors.onInverseSurface',
      );
      expect(template.colorWithOpacity(null, 0.12), 'Colors.transparent');
    });

    test('border generates border expression', () {
      final template = IconButtonTemplateM3(testPath());
      expect(template.border('_colors.outline'), 'BorderSide(color: _colors.outline)');
      expect(
        template.border('_colors.outline', width: 2.0),
        'BorderSide(width: 2.0, color: _colors.outline)',
      );
      expect(template.border('_colors.outline', width: 1.0), 'BorderSide(color: _colors.outline)');
      expect(
        template.border('Colors.transparent', width: 2.0, prefix: 'const '),
        'const BorderSide(width: 2.0, color: Colors.transparent)',
      );
    });

    test('shape generates shape expressions', () {
      final template = IconButtonTemplateM3(testPath());
      expect(
        template.shape(
          const ShapeStruct(
            family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
            topLeft: 8.0,
            topRight: 8.0,
            bottomLeft: 8.0,
            bottomRight: 8.0,
          ),
        ),
        'const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8.0)))',
      );
      expect(
        template.shape(
          const ShapeStruct(
            family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
            topLeft: 8.0,
            topRight: 8.0,
            bottomLeft: 4.0,
            bottomRight: 4.0,
          ),
        ),
        'const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(8.0), bottom: Radius.circular(4.0)))',
      );
      expect(
        template.shape(
          const ShapeStruct(
            family: 'SHAPE_FAMILY_CIRCULAR',
            topLeft: 0.0,
            topRight: 0.0,
            bottomLeft: 0.0,
            bottomRight: 0.0,
          ),
        ),
        'const StadiumBorder()',
      );
    });

    test('shape throws UnsupportedError for unsupported shape family', () {
      final template = IconButtonTemplateM3(testPath());
      expect(
        () => template.shape(
          const ShapeStruct(
            family: 'SHAPE_FAMILY_UNKNOWN',
            topLeft: 0.0,
            topRight: 0.0,
            bottomLeft: 0.0,
            bottomRight: 0.0,
          ),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (UnsupportedError e) => e.message,
            'message',
            'Unsupported shape family type: SHAPE_FAMILY_UNKNOWN',
          ),
        ),
      );
    });

    test('ActionChipTemplateM3 emits M3 ActionChip defaults from tokens', () {
      final String contents = _generateContents(const ActionChipTemplateM3());
      expect(contents, contains('class _ActionChipDefaultsM3 extends ChipThemeData'));
      expect(
        contents,
        contains(
          'shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8.0)))',
        ),
      );
      expect(contents, contains('showCheckmark: true'));
      expect(contents, contains('double? get elevation => _chipVariant == _ChipVariant.flat'));
      expect(contents, contains('? 0.0'));
      expect(contents, contains(': isEnabled ? 1.0 : 0.0;'));
      expect(contents, contains('double? get pressElevation => 1.0;'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.12)'));
      expect(contents, contains('size: 18.0'));
    });

    test('AppBarTemplateM3 emits M3 AppBar defaults from tokens', () {
      final String contents = _generateContents(const AppBarTemplateM3());
      expect(contents, contains('class _AppBarDefaultsM3 extends AppBarThemeData'));
      expect(contents, contains('scrolledUnderElevation: 3.0'));
      expect(contents, contains('toolbarHeight: 64.0'));
      expect(contents, contains('Color? get backgroundColor => _colors.surface'));
      expect(contents, contains('Color? get foregroundColor => _colors.onSurface'));
      expect(contents, contains('color: _colors.onSurfaceVariant'));
      expect(contents, contains('static const double expandedHeight = 112.0'));
      expect(contents, contains('static const double expandedHeight = 152.0'));
    });

    test('BadgeTemplateM3 emits M3 Badge defaults from badge tokens', () {
      final String contents = _generateContents(const BadgeTemplateM3());
      expect(contents, contains('class _BadgeDefaultsM3 extends BadgeThemeData'));
      expect(contents, contains('smallSize: 6.0'));
      expect(contents, contains('largeSize: 16.0'));
      expect(contents, contains('padding: const EdgeInsets.symmetric(horizontal: 4)'));
      expect(contents, contains('alignment: AlignmentDirectional.topEnd'));
      expect(contents, contains('Color? get backgroundColor => _colors.error'));
      expect(contents, contains('Color? get textColor => _colors.onError'));
      expect(
        contents,
        contains('TextStyle? get textStyle => Theme.of(context).textTheme.labelSmall'),
      );
    });

    test('BannerTemplateM3 emits M3 Banner defaults from banner tokens', () {
      final String contents = const BannerTemplateM3().generateContents('_BannerDefaultsM3');
      expect(contents, contains('class _BannerDefaultsM3 extends MaterialBannerThemeData'));
      expect(contents, contains('elevation: 1.0'));
      expect(contents, contains('Color? get backgroundColor => _colors.surfaceContainerLow'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(contents, contains('Color? get dividerColor => _colors.outlineVariant'));
      expect(contents, contains('TextStyle? get contentTextStyle => _textTheme.bodyMedium'));
    });

    test('BottomAppBarTemplateM3 emits M3 BottomAppBar defaults from tokens', () {
      final String contents = const BottomAppBarTemplateM3().generateContents(
        '_BottomAppBarDefaultsM3',
      );
      expect(contents, contains('class _BottomAppBarDefaultsM3 extends BottomAppBarThemeData'));
      expect(contents, contains('elevation: 3.0'));
      expect(contents, contains('height: 80.0'));
      expect(contents, contains('shape: const AutomaticNotchedShape(RoundedRectangleBorder())'));
      expect(contents, contains('Color? get color => _colors.surfaceContainer'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(contents, contains('Color? get shadowColor => Colors.transparent'));
    });

    test('BottomSheetTemplateM3 emits M3 BottomSheet defaults from tokens', () {
      final String contents = const BottomSheetTemplateM3().generateContents(
        '_BottomSheetDefaultsM3',
      );
      expect(contents, contains('class _BottomSheetDefaultsM3 extends BottomSheetThemeData'));
      expect(contents, contains('elevation: 1.0'));
      expect(contents, contains('modalElevation: 1.0'));
      expect(
        contents,
        contains(
          'shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)))',
        ),
      );
      expect(contents, contains('Color? get backgroundColor => _colors.surfaceContainerLow'));
      expect(contents, contains('Color? get dragHandleColor => _colors.onSurfaceVariant'));
      expect(contents, contains('Size? get dragHandleSize => const Size(32.0, 4.0)'));
    });

    test('ButtonTemplateM3 maps supported button names to parent files', () {
      expect(const ButtonTemplateM3('Elevated Button').parentFilePath, 'elevated_button.dart');
      expect(const ButtonTemplateM3('Filled Button').parentFilePath, 'filled_button.dart');
      expect(const ButtonTemplateM3('Filled Tonal Button').parentFilePath, 'filled_button.dart');
      expect(const ButtonTemplateM3('Outlined Button').parentFilePath, 'outlined_button.dart');
      expect(const ButtonTemplateM3('Text Button').parentFilePath, 'text_button.dart');
    });

    test('ButtonTemplateM3 emits classes for supported button names', () {
      const expectedClasses = <String, String>{
        'Elevated Button': '_ElevatedButtonDefaultsM3',
        'Filled Button': '_FilledButtonDefaultsM3',
        'Filled Tonal Button': '_FilledTonalButtonDefaultsM3',
        'Outlined Button': '_OutlinedButtonDefaultsM3',
        'Text Button': '_TextButtonDefaultsM3',
      };

      for (final MapEntry<String, String> entry in expectedClasses.entries) {
        final String contents = _generateContents(ButtonTemplateM3(entry.key));
        expect(contents, contains('class ${entry.value} extends ButtonStyle'));
      }
    });

    test('ButtonTemplateM3 emits M3 ElevatedButton defaults from tokens', () {
      const template = ButtonTemplateM3('Elevated Button');
      expect(template.name, 'Elevated Button');
      expect(template.parentFilePath, 'elevated_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _ElevatedButtonDefaultsM3 extends ButtonStyle'));
      expect(
        contents,
        contains('MaterialStatePropertyAll<TextStyle?>(Theme.of(context).textTheme.labelLarge)'),
      );
      expect(contents, contains('return _colors.surfaceContainerLow;'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.38);'));
      expect(contents, contains('return 3.0;'));
      expect(contents, contains('const MaterialStatePropertyAll<Size>(Size(64.0, 40.0))'));
      expect(contents, contains('const MaterialStatePropertyAll<double>(18.0)'));
      expect(contents, contains('const MaterialStatePropertyAll<OutlinedBorder>(StadiumBorder())'));
    });

    test('FabTemplateM3E emits M3E floating action button defaults from tokens', () {
      const template = FabTemplateM3E();
      expect(template.parentFilePath, 'floating_action_button.dart');
      expect(template.outputFileName, 'fab_defaults_m3e.g.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FABDefaultsM3E extends ButtonStyle'));
      expect(contents, contains('WidgetStatePropertyAll<Color?>(_colors.primaryContainer)'));
      expect(contents, contains('WidgetState.any: _colors.onPrimaryContainer,'));
      expect(
        contents,
        contains(
          'final Color? foreground = WidgetStateProperty.resolveAs<Color?>(_foregroundColor, states);',
        ),
      );
      expect(
        contents,
        contains('return (foreground ?? _colors.onPrimaryContainer).withValues(alpha: 0.1);'),
      );
      expect(
        contents,
        contains('return (foreground ?? _colors.onPrimaryContainer).withValues(alpha: 0.08);'),
      );
      expect(contents, contains('_FloatingActionButtonType.regular  => const Size(56.0, 56.0)'));
      expect(contents, contains('_FloatingActionButtonType.small    => const Size(40.0, 40.0)'));
      expect(contents, contains('_FloatingActionButtonType.medium   => const Size(80.0, 80.0)'));
      expect(contents, contains('_FloatingActionButtonType.large    => const Size(96.0, 96.0)'));
      expect(contents, contains('_FloatingActionButtonType.medium   => 28.0'));
      expect(contents, contains('Radius.circular(20.0)'));
      expect(contents, contains('WidgetState.hovered: 8.0,'));
      expect(contents, contains('_textTheme.titleMedium'));
      expect(contents, contains('final FloatingActionButtonSizeVariant _extendedSize;'));
      expect(
        contents,
        contains(
          'static double extendedIconLabelSpacingOf(FloatingActionButtonSizeVariant size) => switch (size) {',
        ),
      );
      // Extended floating action button sizes: icon-label space, label text,
      // padding, minimum size (square), icon size, and corner radius.
      for (final expected in <String>[
        'FloatingActionButtonSizeVariant.small  => 8.0,',
        'FloatingActionButtonSizeVariant.medium => 12.0,',
        'FloatingActionButtonSizeVariant.large  => 16.0,',
        'FloatingActionButtonSizeVariant.small  => _textTheme.titleMedium,',
        'FloatingActionButtonSizeVariant.medium => _textTheme.titleLarge,',
        'FloatingActionButtonSizeVariant.large  => _textTheme.headlineSmall,',
        'FloatingActionButtonSizeVariant.small  => const EdgeInsetsDirectional.only(start: 16.0, end: 16.0),',
        'FloatingActionButtonSizeVariant.medium => const EdgeInsetsDirectional.only(start: 26.0, end: 26.0),',
        'FloatingActionButtonSizeVariant.large  => const EdgeInsetsDirectional.only(start: 28.0, end: 28.0),',
        'FloatingActionButtonSizeVariant.small  => const Size(56.0, 56.0),',
        'FloatingActionButtonSizeVariant.medium => const Size(80.0, 80.0),',
        'FloatingActionButtonSizeVariant.large  => const Size(96.0, 96.0),',
        'FloatingActionButtonSizeVariant.medium => const Size.fromHeight(80.0),',
        'FloatingActionButtonSizeVariant.medium => 28.0,',
        'FloatingActionButtonSizeVariant.large  => 36.0,',
        'Radius.circular(20.0)',
      ]) {
        expect(contents, contains(expected));
      }
      expect(contents, contains('VisualDensity? get visualDensity => VisualDensity.standard;'));
    });

    test('FabTemplateM3 does not define medium floating action button defaults', () {
      final String contents = _generateContents(const FabTemplateM3());
      expect(
        contents,
        contains('_FloatingActionButtonType.medium   => throw StateError(_mediumError)'),
      );
    });

    test('ButtonTemplateM3E emits M3E ElevatedButton defaults from tokens', () {
      const template = ButtonTemplateM3E('Elevated Button');
      expect(template.name, 'Elevated Button');
      expect(template.parentFilePath, 'elevated_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _ElevatedButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, contains('final bool toggleable;'));
      expect(contents, contains('ButtonSizeVariant get sizeVariant'));
      expect(contents, contains('ButtonShapeVariant get shapeVariant'));
      expect(contents, contains('ButtonSizeVariant.xSmall => const Size(64.0, 32.0)'));
      expect(contents, contains('ButtonSizeVariant.xLarge => 40.0'));
      expect(contents, contains('static double iconLabelSpace(ButtonSizeVariant sizeVariant)'));
      expect(
        contents,
        contains('ButtonSizeVariant.medium => const EdgeInsets.symmetric(horizontal: 24.0)'),
      );
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.onPrimary;'));
      expect(contents, contains('states.contains(WidgetState.selected)'));
      expect(contents, contains('states.contains(WidgetState.pressed)'));
    });

    test('ButtonTemplateM3E emits M3E FilledButton defaults from tokens', () {
      const template = ButtonTemplateM3E('Filled Button');
      expect(template.parentFilePath, 'filled_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.onPrimary;'));
      // Unselected toggle buttons.
      expect(contents, contains('return _colors.surfaceContainer;'));
      expect(contents, contains('return _colors.onSurfaceVariant;'));
      expect(contents, contains('return _colors.onSurfaceVariant.withValues(alpha: 0.08);'));
      // Buttons that are not toggleable.
      expect(contents, contains('return _colors.onPrimary.withValues(alpha: 0.08);'));
      expect(contents, contains('return 0.0;'));
    });

    test('ButtonTemplateM3E emits M3E filled tonal button defaults from tokens', () {
      const template = ButtonTemplateM3E('Filled Tonal Button');
      expect(template.parentFilePath, 'filled_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledTonalButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, contains('return _colors.secondaryContainer;'));
      expect(contents, contains('return _colors.onSecondaryContainer;'));
      // Selected toggle buttons.
      expect(contents, contains('return _colors.secondary;'));
      expect(contents, contains('return _colors.onSecondary;'));
      expect(contents, contains('return _colors.onSecondary.withValues(alpha: 0.08);'));
    });

    test('ButtonTemplateM3E emits M3E OutlinedButton defaults from tokens', () {
      const template = ButtonTemplateM3E('Outlined Button');
      expect(template.parentFilePath, 'outlined_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _OutlinedButtonDefaultsM3E extends ButtonStyle'));
      // The container is transparent, except for selected toggle buttons.
      expect(contents, contains('return Colors.transparent;'));
      expect(contents, contains('return _colors.inverseSurface;'));
      expect(contents, contains('return _colors.onSurface.withValues(alpha: 0.1);'));
      expect(contents, contains('return _colors.onSurfaceVariant;'));
      expect(contents, contains('return _colors.onInverseSurface;'));
      // The outline width depends on the size, and selected toggle buttons have
      // no outline.
      expect(contents, contains('WidgetStateProperty<BorderSide?>? get side'));
      expect(contents, contains('return BorderSide.none;'));
      expect(contents, contains('return BorderSide(color: _colors.outlineVariant, width: width);'));
      expect(contents, contains('ButtonSizeVariant.medium => 1.0'));
      expect(contents, contains('ButtonSizeVariant.large => 2.0'));
      expect(contents, contains('ButtonSizeVariant.xLarge => 3.0'));
      expect(contents, contains('return 0.0;'));
    });

    test('ButtonTemplateM3E emits M3E TextButton defaults from tokens', () {
      const template = ButtonTemplateM3E('Text Button');
      expect(template.parentFilePath, 'text_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _TextButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, contains('return _colors.onSurface.withValues(alpha: 0.1);'));
      expect(contents, contains('return Colors.transparent;'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.primary.withValues(alpha: 0.08);'));
      // Text buttons have no selected or unselected tokens, so they can't be
      // toggle buttons. They also have no outline.
      expect(contents, isNot(contains('WidgetState.selected')));
      expect(contents, isNot(contains('toggleable')));
      expect(contents, isNot(contains('get side')));
    });

    test('ButtonTemplateM3E throws for unknown button names', () {
      expect(
        () => const ButtonTemplateM3E('Unknown Button').parentFilePath,
        throwsUnsupportedError,
      );
    });

    test('ButtonTemplateM3 emits M3 FilledButton defaults from tokens', () {
      const template = ButtonTemplateM3('Filled Button');
      expect(template.parentFilePath, 'filled_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.onPrimary;'));
      expect(contents, contains('return _colors.onPrimary.withOpacity(0.1);'));
      expect(contents, contains('return 1.0;'));
      expect(contents, contains('// No default side'));
    });

    test('ButtonTemplateM3 emits M3 FilledButton.tonal() defaults from tokens', () {
      const template = ButtonTemplateM3('Filled Tonal Button');
      expect(template.parentFilePath, 'filled_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledTonalButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.secondaryContainer;'));
      expect(contents, contains('return _colors.onSecondaryContainer;'));
      expect(contents, contains('return _colors.onSecondaryContainer.withOpacity(0.1);'));
      expect(contents, contains('return 1.0;'));
      expect(contents, contains('// No default side'));
    });

    test('ButtonTemplateM3 emits M3 OutlinedButton defaults from tokens', () {
      const template = ButtonTemplateM3('Outlined Button');
      expect(template.parentFilePath, 'outlined_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _OutlinedButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('const MaterialStatePropertyAll<Color>(Colors.transparent)'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.primary.withOpacity(0.1);'));
      expect(contents, contains('const MaterialStatePropertyAll<double>(0.0)'));
      expect(contents, contains('return BorderSide(color: _colors.outline);'));
    });

    test('ButtonTemplateM3 emits M3 TextButton defaults from tokens', () {
      const template = ButtonTemplateM3('Text Button');
      expect(template.parentFilePath, 'text_button.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _TextButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('const MaterialStatePropertyAll<Color>(Colors.transparent)'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.primary.withOpacity(0.1);'));
      expect(contents, contains('const MaterialStatePropertyAll<double>(0.0)'));
      expect(contents, contains('// No default side'));
    });

    test('CardTemplateM3 emits M3 Card defaults from tokens', () {
      const template = CardTemplateM3('Card');
      expect(template.parentFilePath, 'card.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _CardDefaultsM3 extends CardThemeData'));
      expect(contents, contains('clipBehavior: Clip.none'));
      expect(contents, contains('elevation: 1.0'));
      expect(contents, contains('margin: const EdgeInsets.all(4.0)'));
      expect(contents, contains('Color? get color => _colors.surfaceContainerLow'));
      expect(contents, contains('Color? get shadowColor => _colors.shadow'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(
        contents,
        contains(
          'const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12.0)))',
        ),
      );
    });

    test('CardTemplateM3 emits M3 Card.filled() defaults from tokens', () {
      const template = CardTemplateM3('Filled Card');
      expect(template.parentFilePath, 'card.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledCardDefaultsM3 extends CardThemeData'));
      expect(contents, contains('elevation: 0.0'));
      expect(contents, contains('Color? get color => _colors.surfaceContainerHighest'));
      expect(contents, contains('Color? get shadowColor => _colors.shadow'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(
        contents,
        contains(
          'const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12.0)))',
        ),
      );
    });

    test('CardTemplateM3 emits M3 Card.outlined() defaults from tokens', () {
      const template = CardTemplateM3('Outlined Card');
      expect(template.parentFilePath, 'card.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _OutlinedCardDefaultsM3 extends CardThemeData'));
      expect(contents, contains('elevation: 0.0'));
      expect(contents, contains('Color? get color => _colors.surface'));
      expect(contents, contains('Color? get shadowColor => _colors.shadow'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(
        contents,
        contains(
          'const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12.0))).copyWith',
        ),
      );
      expect(contents, contains('side: BorderSide(color: _colors.outlineVariant)'));
    });

    test('CheckboxTemplateM3 emits M3 Checkbox defaults from tokens', () {
      final String contents = _generateContents(const CheckboxTemplateM3());
      expect(contents, contains('class _CheckboxDefaultsM3 extends CheckboxThemeData'));
      expect(contents, contains('WidgetStateBorderSide? get side'));
      expect(contents, contains('return const BorderSide(width: 2.0, color: Colors.transparent);'));
      expect(
        contents,
        contains('return BorderSide(width: 2.0, color: _colors.onSurface.withOpacity(0.38));'),
      );
      expect(contents, contains('return const BorderSide(width: 0.0, color: Colors.transparent);'));
      expect(contents, contains('return BorderSide(width: 2.0, color: _colors.error);'));
      expect(contents, contains('WidgetStateProperty<Color> get fillColor'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.38);'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('WidgetStateProperty<Color> get checkColor'));
      expect(contents, contains('return _colors.surface;'));
      expect(contents, contains('return _colors.onError;'));
      expect(contents, contains('return _colors.onPrimary;'));
      expect(contents, contains('WidgetStateProperty<Color> get overlayColor'));
      expect(contents, contains('return _colors.error.withOpacity(0.1);'));
      expect(contents, contains('return _colors.primary.withOpacity(0.08);'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.1);'));
      expect(contents, contains('double get splashRadius => 40.0 / 2'));
      expect(contents, contains('VisualDensity get visualDensity => VisualDensity.standard'));
      expect(
        contents,
        contains(
          'const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(2.0)))',
        ),
      );
    });

    test('ChipTemplateM3 emits M3 Chip defaults from tokens', () {
      final String contents = const ChipTemplateM3().generateContents('_ChipDefaultsM3');
      expect(contents, contains('class _ChipDefaultsM3 extends ChipThemeData'));
      expect(contents, contains('elevation: 0.0'));
      expect(
        contents,
        contains(
          'shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8.0)))',
        ),
      );
      expect(contents, contains('Color? get shadowColor => Colors.transparent'));
      expect(contents, contains('Color? get surfaceTintColor => Colors.transparent'));
      expect(contents, contains('BorderSide(color: _colors.onSurface.withOpacity(0.12))'));
      expect(contents, contains('size: 18.0'));
    });

    test('ColorSchemeTemplateM3 emits M3 ColorScheme defaults from tokens', () {
      final String contents = const ColorSchemeTemplateM3().generateContents('');

      expect(contents, contains('const ColorScheme _colorSchemeLightM3 = ColorScheme('));
      expect(contents, contains('const ColorScheme _colorSchemeDarkM3 = ColorScheme('));
      expect(
        contents,
        contains('const ColorScheme _colorSchemeLightMediumContrastM3 = ColorScheme('),
      );
      expect(
        contents,
        contains('const ColorScheme _colorSchemeLightHighContrastM3 = ColorScheme('),
      );
      expect(
        contents,
        contains('const ColorScheme _colorSchemeDarkMediumContrastM3 = ColorScheme('),
      );
      expect(contents, contains('const ColorScheme _colorSchemeDarkHighContrastM3 = ColorScheme('));
      expect(contents, isNot(contains('_colorSchemeLightM3E')));
    });

    test('DatePickerTemplateM3 emits M3 DatePicker defaults from tokens', () {
      final String contents = _generateContents(const DatePickerTemplateM3());
      expect(contents, contains('class _DatePickerDefaultsM3 extends DatePickerThemeData'));
      expect(
        contents,
        contains(
          'shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(28.0)))',
        ),
      );
      expect(
        contents,
        contains('Color? get subHeaderForegroundColor => _colors.onSurface.withOpacity(0.6);'),
      );
      expect(contents, contains('_colors.onSurface.withOpacity(0.38)'));
      expect(contents, contains('_colors.onPrimaryContainer.withOpacity(0.1)'));
    });

    test('DialogTemplateM3 emits M3 Dialog defaults from tokens', () {
      final String contents = _generateContents(const DialogTemplateM3());
      expect(contents, contains('class _DialogDefaultsM3 extends DialogThemeData'));
      expect(
        contents,
        contains(
          'shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(28.0)))',
        ),
      );
      expect(contents, contains('Color? get backgroundColor => _colors.surfaceContainerHigh'));

      final String fullscreenContents = _generateContents(const DialogFullscreenTemplateM3());
      expect(
        fullscreenContents,
        allOf(
          contains('class _DialogFullscreenDefaultsM3 extends DialogThemeData'),
          contains('Color? get backgroundColor => Theme.of(context).colorScheme.surface'),
        ),
      );
    });

    test('DividerTemplateM3 emits M3 Divider defaults from tokens', () {
      final String contents = _generateContents(const DividerTemplateM3());
      expect(contents, contains('class _DividerDefaultsM3 extends DividerThemeData'));
      expect(contents, contains('thickness: 1.0'));
      expect(
        contents,
        contains('Color? get color => Theme.of(context).colorScheme.outlineVariant;'),
      );
    });

    test('DrawerTemplateM3 emits M3 Drawer defaults from tokens', () {
      final String contents = _generateContents(const DrawerTemplateM3());
      expect(contents, contains('class _DrawerDefaultsM3 extends DrawerThemeData'));
      expect(contents, contains('elevation: 1.0'));
      expect(
        contents,
        contains('Color? get backgroundColor => Theme.of(context).colorScheme.surfaceContainerLow'),
      );
      expect(contents, contains('ShapeBorder? get endShape => RoundedRectangleBorder('));
    });

    test('ExpansionTileTemplateM3 emits M3 ExpansionTile defaults from tokens', () {
      final String contents = _generateContents(const ExpansionTileTemplateM3());
      expect(contents, contains('class _ExpansionTileDefaultsM3 extends ExpansionTileThemeData'));
      expect(contents, contains('Color? get textColor => _colors.onSurface'));
      expect(contents, contains('Color? get iconColor => _colors.primary'));
      expect(contents, contains('Color? get collapsedIconColor => _colors.onSurfaceVariant'));
    });

    test('FabTemplateM3 emits M3 Fab defaults from tokens', () {
      const template = FabTemplateM3();
      expect(template.className, '_FABDefaultsM3');

      final String contents = _generateContents(template);
      expect(contents, contains('Color? get backgroundColor => _colors.primaryContainer'));
      expect(contents, contains(RegExp(r'_FloatingActionButtonType\.large\s+=> 36\.0')));
      expect(contents, contains('TextStyle? get extendedTextStyle => _textTheme.labelLarge'));
    });

    test('FilterChipTemplateM3 emits M3 ChoiceChip defaults from tokens', () {
      const template = FilterChipTemplateM3('Choice Chip');
      expect(template.parentFilePath, 'choice_chip.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _ChoiceChipDefaultsM3 extends ChipThemeData'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.12)'));
      expect(contents, contains('_colors.surfaceContainerLow'));
      expect(contents, contains('BorderSide(color: _colors.outlineVariant)'));
    });

    test('FilterChipTemplateM3 emits M3 FilterChip defaults from tokens', () {
      const template = FilterChipTemplateM3('Filter Chip');
      expect(template.parentFilePath, 'filter_chip.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _FilterChipDefaultsM3 extends ChipThemeData'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.12)'));
      expect(contents, contains('_colors.surfaceContainerLow'));
      expect(contents, contains('BorderSide(color: _colors.outlineVariant)'));
    });

    test('FilterChipTemplateM3 throws for unknown chip names', () {
      expect(
        () => const FilterChipTemplateM3('Unknown Chip').parentFilePath,
        throwsUnsupportedError,
      );
    });

    test('IconButtonTemplateM3 emits M3 IconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3('Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _IconButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.38);'));
      expect(contents, contains('return _colors.primary;'));
      expect(contents, contains('return _colors.primary.withOpacity(0.1);'));
    });

    test('IconButtonTemplateM3 emits M3 FilledIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3('Filled Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledIconButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.12);'));
      expect(contents, contains('return _colors.surfaceContainerHighest;'));
      expect(contents, contains('return _colors.primary.withOpacity(0.1);'));
    });

    test('IconButtonTemplateM3 emits M3 FilledTonalIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3('Filled Tonal Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledTonalIconButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.secondaryContainer;'));
      expect(contents, contains('return _colors.onSurfaceVariant;'));
      expect(contents, contains('return _colors.onSecondaryContainer.withOpacity(0.1);'));
    });

    test('IconButtonTemplateM3 emits M3 OutlinedIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3('Outlined Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _OutlinedIconButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('return _colors.inverseSurface;'));
      expect(contents, contains('return _colors.onInverseSurface.withOpacity(0.1);'));
      expect(contents, contains('return BorderSide(color: _colors.onSurface.withOpacity(0.12));'));
    });

    test('IconButtonTemplateM3E emits M3E IconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3E('Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _IconButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, isNot(contains('class _FilledIconButtonDefaultsM3E extends ButtonStyle')));
      expect(contents, contains('const WidgetStatePropertyAll<Color?>(Colors.transparent)'));
    });

    test('IconButtonTemplateM3E emits M3E FilledIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3E('Filled Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledIconButtonDefaultsM3E extends ButtonStyle'));
      expect(
        contents,
        isNot(contains('class _FilledTonalIconButtonDefaultsM3E extends ButtonStyle')),
      );
      expect(contents, contains('return _colors.primary;'));
    });

    test('IconButtonTemplateM3E emits M3E FilledTonalIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3E('Filled Tonal Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _FilledTonalIconButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, isNot(contains('class _OutlinedIconButtonDefaultsM3E extends ButtonStyle')));
      expect(contents, contains('return _colors.secondaryContainer;'));
    });

    test('IconButtonTemplateM3E emits M3E OutlinedIconButton defaults from tokens', () {
      const template = icon_button.IconButtonTemplateM3E('Outlined Icon Button');
      final String contents = _generateContents(template);
      expect(contents, contains('class _OutlinedIconButtonDefaultsM3E extends ButtonStyle'));
      expect(contents, isNot(contains('class _IconButtonDefaultsM3E extends ButtonStyle')));
      expect(contents, contains('WidgetStateProperty<BorderSide?>? get side'));
    });

    test('IconButtonTemplateM3E emits M3E color opacity with withValues', () {
      for (final name in <String>[
        'Icon Button',
        'Filled Icon Button',
        'Filled Tonal Icon Button',
        'Outlined Icon Button',
      ]) {
        final String contents = _generateContents(icon_button.IconButtonTemplateM3E(name));
        expect(contents, contains('.withValues(alpha:'));
        expect(contents, isNot(contains('.withOpacity(')));
      }
    });

    test('InputChipTemplateM3 emits M3 InputChip defaults from tokens', () {
      final String contents = _generateContents(const InputChipTemplateM3());
      expect(contents, contains('class _InputChipDefaultsM3 extends ChipThemeData'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.12)'));
      expect(contents, contains('return _colors.secondaryContainer'));
      expect(contents, contains('BorderSide(color: _colors.outlineVariant)'));
    });

    test('InputDecoratorTemplateM3 emits M3 InputDecorator defaults from tokens', () {
      final String contents = _generateContents(const InputDecoratorTemplateM3());
      expect(
        contents,
        contains('class _InputDecoratorDefaultsM3 extends InputDecorationThemeData'),
      );
      expect(contents, contains('_colors.onSurface.withOpacity(0.04)'));
      expect(contents, contains('_colors.surfaceContainerHighest'));
      expect(contents, contains('BorderSide(color: _colors.outline)'));
      expect('BorderSide(width: 2.0, color: _colors.primary)'.allMatches(contents), hasLength(2));
    });

    test('ListTileTemplateM3 emits M3 ListTile defaults from tokens', () {
      const template = ListTileTemplateM3();
      final String contents = _generateContents(template);
      expect(template.className, '_ListTileDefaultsM3');
      expect(template.outputFileName, 'list_tile_defaults_m3.g.dart');
      expect(contents, contains('contentPadding: const EdgeInsetsDirectional.only'));
      expect(contents, contains('minLeadingWidth: 24.0'));
      expect(
        contents,
        contains(
          'TextStyle? get titleTextStyle => _textTheme.bodyLarge!.copyWith(color: _colors.onSurface)',
        ),
      );
      expect(contents, contains('Color? get selectedColor => _colors.primary;'));
    });

    test('LoadingIndicatorTemplateM3E emits M3E LoadingIndicator defaults from tokens', () {
      const template = LoadingIndicatorTemplateM3E();
      final String contents = _generateContents(template);
      expect(template.outputFileName, 'loading_indicator_defaults_m3e.g.dart');
      expect(
        contents,
        contains('class _LoadingIndicatorDefaultsM3E extends LoadingIndicatorThemeData'),
      );
      expect(
        contents,
        contains('class _ContainedLoadingIndicatorDefaultsM3E extends LoadingIndicatorThemeData'),
      );
      expect(contents, contains('containerShape: const StadiumBorder()'));
      expect(contents, contains('Color? get color => _colors.primary;'));
      expect(contents, contains('Color? get color => _colors.onPrimaryContainer;'));
      expect(contents, contains('Color? get containerColor => _colors.primaryContainer;'));
      expect(contents, contains('BoxConstraints get constraints => const BoxConstraints('));
      expect(contents, contains('minWidth: 48.0,'));
      expect(contents, contains('minHeight: 48.0,'));
      expect(contents, contains('static const double activeIndicatorScale = 38.0 / 48.0;'));
    });

    test('MenuTemplateM3 emits M3 Menu defaults from tokens', () {
      final String contents = _generateContents(const MenuTemplateM3());
      expect(contents, contains('class _MenuBarDefaultsM3 extends MenuStyle'));
      expect(contents, contains('class _MenuButtonDefaultsM3 extends ButtonStyle'));
      expect(contents, contains('class _MenuDefaultsM3 extends MenuStyle'));
      expect(contents, contains('MaterialStatePropertyAll<Color?>(_colors.surfaceContainer)'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.38);'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.1);'));
    });

    test('MotionTemplateM3 emits M3 Motion defaults from tokens', () {
      final String contents = _generateContents(const MotionTemplateM3());
      expect(contents, contains('short1 = Duration(milliseconds: 50)'));
      expect(contents, contains('extralong4 = Duration(milliseconds: 1000)'));
      expect(contents, contains('emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15)'));
      expect(contents, contains('legacy = Cubic(0.4, 0.0, 0.2, 1.0)'));
    });

    test('MotionTemplateM3E emits M3E motion springs from tokens', () {
      const template = MotionTemplateM3E();
      final String contents = _generateContents(template);
      expect(template.className, isEmpty);
      expect(template.outputFileName, 'motion_defaults_m3e.g.dart');
      expect(template.parentFilePath, 'motion.dart');
      expect(contents, contains('abstract final class Springs'));
      expect(
        contents,
        contains(
          'standardDefaultSpatial = SpringDescription(mass: 1.0, stiffness: 700.0, damping: 47.62352359916263)',
        ),
      );
      expect(
        contents,
        contains(
          'expressiveFastSpatial = SpringDescription(mass: 1.0, stiffness: 800.0, damping: 33.94112549695428)',
        ),
      );
    });

    test('NavigationBarTemplateM3 emits M3 NavigationBar defaults from tokens', () {
      const template = NavigationBarTemplateM3();
      final String contents = _generateContents(template);
      expect(contents, contains('class _NavigationBarDefaultsM3 extends NavigationBarThemeData'));
      expect(contents, contains('height: 80.0'));
      expect(contents, contains('_colors.surfaceContainer'));
      expect(contents, contains('_colors.onSurfaceVariant.withOpacity(0.38)'));
      expect(contents, contains('ShapeBorder? get indicatorShape => const StadiumBorder()'));
    });

    test('NavigationDrawerTemplateM3 emits M3 NavigationDrawer defaults from tokens', () {
      const template = NavigationDrawerTemplateM3();
      final String contents = _generateContents(template);
      expect(
        contents,
        contains('class _NavigationDrawerDefaultsM3 extends NavigationDrawerThemeData'),
      );
      expect(contents, contains('indicatorSize: const Size(336.0, 56.0)'));
      expect(contents, contains('_colors.surfaceContainerLow'));
      expect(contents, contains('_colors.onSurfaceVariant.withOpacity(0.38)'));
      expect(contents, contains('_textTheme.labelLarge!'));
    });

    test('NavigationRailTemplateM3 emits M3 NavigationRail defaults from tokens', () {
      const template = NavigationRailTemplateM3();
      final String contents = _generateContents(template);
      expect(contents, contains('class _NavigationRailDefaultsM3 extends NavigationRailThemeData'));
      expect(contents, contains('minWidth: 80.0'));
      expect(contents, contains('Color? get backgroundColor => _colors.surface'));
      expect(contents, contains('color: _colors.onSurfaceVariant'));
      expect(contents, contains('ShapeBorder? get indicatorShape => const StadiumBorder()'));
    });

    test('PopupMenuTemplateM3 emits M3 PopupMenu defaults from tokens', () {
      final String contents = _generateContents(const PopupMenuTemplateM3());
      expect(contents, contains('super(elevation: 3.0)'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.38)'));
      expect(contents, contains('Color? get color => _colors.surfaceContainer;'));
      expect(
        contents,
        contains(
          'ShapeBorder? get shape => const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4.0)))',
        ),
      );
    });

    test('ProgressIndicatorTemplateM3 emits M3 ProgressIndicator defaults from tokens', () {
      final String contents = _generateContents(const ProgressIndicatorTemplateM3());
      expect(
        contents,
        contains('class _CircularProgressIndicatorDefaultsM3 extends ProgressIndicatorThemeData'),
      );
      expect(contents, contains('Color get color => _colors.primary'));
      expect(
        contents,
        contains(
          'Color? get circularTrackColor => indeterminate ? null : _colors.secondaryContainer',
        ),
      );
      expect(contents, contains('double get strokeWidth => 4.0'));
      expect(
        contents,
        contains('double? get strokeAlign => CircularProgressIndicator.strokeAlignInside;'),
      );
      expect(contents, contains('double? get trackGap => 4.0'));
      expect(
        contents,
        contains('EdgeInsetsGeometry? get circularTrackPadding => const EdgeInsets.all(4.0)'),
      );
      expect(
        contents,
        contains('class _LinearProgressIndicatorDefaultsM3 extends ProgressIndicatorThemeData'),
      );
      expect(contents, contains('Color get linearTrackColor => _colors.secondaryContainer'));
      expect(contents, contains('double get linearMinHeight => 4.0'));
      expect(
        contents,
        contains(
          'BorderRadius get borderRadius => const BorderRadius.all(Radius.circular(4.0 / 2))',
        ),
      );
      expect(contents, contains('Color get stopIndicatorColor => _colors.primary'));
      expect(contents, contains('double? get stopIndicatorRadius => 4.0 / 2'));
    });

    test('RadioTemplateM3 emits M3 Radio defaults from tokens', () {
      final String contents = _generateContents(const RadioTemplateM3());
      expect(contents, contains('class _RadioDefaultsM3 extends RadioThemeData'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.38)'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.1)'));
      expect(contents, contains('_colors.onSurfaceVariant'));
    });

    test('RangeSliderTemplateM3 emits M3 RangeSlider defaults from tokens', () {
      const template = RangeSliderTemplateM3();
      final String contents = _generateContents(template);
      expect(contents, contains('class _RangeSliderDefaultsM3 extends SliderThemeData'));
      expect(
        contents,
        contains('Color? get disabledActiveTrackColor => _colors.onSurface.withOpacity(0.38);'),
      );
      expect(
        contents,
        contains('Color? get activeTickMarkColor => _colors.onPrimary.withOpacity(1.0);'),
      );
      expect(contents, contains('Theme.of(context).textTheme.labelLarge!.copyWith'));
    });

    test('SearchBarTemplateM3 emits M3 SearchBar defaults from tokens', () {
      final String contents = _generateContents(const SearchBarTemplateM3());
      expect(contents, contains('class _SearchBarDefaultsM3 extends SearchBarThemeData'));
      expect(contents, contains('_colors.surfaceContainerHigh'));
      expect(contents, contains('_colors.onSurface.withOpacity(0.1)'));
      expect(contents, contains('const MaterialStatePropertyAll<OutlinedBorder>(StadiumBorder())'));
    });

    test('SearchViewTemplateM3 emits M3 SearchView defaults from tokens', () {
      final String contents = _generateContents(const SearchViewTemplateM3());
      expect(contents, contains('class _SearchViewDefaultsM3 extends SearchViewThemeData'));
      expect(contents, contains('Color? get backgroundColor => _colors.surfaceContainerHigh'));
      expect(contents, contains('static double fullScreenBarHeight = 72.0'));
      expect(
        contents,
        contains(
          'TextStyle? get headerHintStyle => _textTheme.bodyLarge?.copyWith(color: _colors.onSurfaceVariant)',
        ),
      );
      expect(contents, contains('Color? get dividerColor => _colors.outline'));
    });

    test('SegmentedButtonTemplateM3 emits M3 SegmentedButton defaults from tokens', () {
      const template = SegmentedButtonTemplateM3();
      expect(template.parentFilePath, 'segmented_button.dart');
      expect(template.outputFileName, 'segmented_button_defaults_m3.g.dart');

      final String contents = _generateContents(template);
      expect(
        contents,
        contains('class _SegmentedButtonDefaultsM3 extends SegmentedButtonThemeData'),
      );
      expect(contents, contains('WidgetStatePropertyAll<TextStyle?>(_theme.textTheme.labelLarge)'));
      expect(contents, contains('return _colors.secondaryContainer;'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.38);'));
      expect(contents, contains('return _colors.onSecondaryContainer;'));
      expect(contents, contains('return _colors.onSurface;'));
      expect(contents, contains('return _colors.onSecondaryContainer.withOpacity(0.1);'));
      expect(contents, contains('return _colors.onSecondaryContainer.withOpacity(0.08);'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.1);'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.08);'));
      expect(contents, contains('const WidgetStatePropertyAll<double?>(18.0)'));
      expect(contents, contains('return BorderSide(color: _colors.onSurface.withOpacity(0.12));'));
      expect(contents, contains('return BorderSide(color: _colors.outline);'));
      expect(contents, contains('const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder())'));
      expect(contents, contains('const WidgetStatePropertyAll<Size?>(Size.fromHeight(40.0))'));
      expect(contents, contains('Widget? get selectedIcon => const Icon(Icons.check)'));
      expect(
        contents,
        contains('WidgetState.selected & WidgetState.pressed: selected?.withOpacity(0.1)'),
      );
      expect(contents, contains('WidgetState.hovered: unselected?.withOpacity(0.08)'));
    });

    test('SliderTemplateM3 emits M3 Slider defaults from tokens', () {
      const template = SliderTemplateM3();
      expect(template.parentFilePath, 'slider.dart');
      expect(template.outputFileName, 'slider_defaults_m3.g.dart');

      final String contents = _generateContents(template);
      expect(contents, contains('class _SliderDefaultsM3 extends SliderThemeData'));
      expect(contents, contains('super(trackHeight: 16.0)'));
      expect(contents, contains('Color? get activeTrackColor => _colors.primary'));
      expect(contents, contains('Color? get inactiveTrackColor => _colors.secondaryContainer'));
      expect(
        contents,
        contains('Color? get secondaryActiveTrackColor => _colors.primary.withOpacity(0.54)'),
      );
      expect(
        contents,
        contains('Color? get disabledActiveTrackColor => _colors.onSurface.withOpacity(0.38)'),
      );
      expect(
        contents,
        contains('Color? get disabledInactiveTrackColor => _colors.onSurface.withOpacity(0.12)'),
      );
      expect(
        contents,
        contains(
          'Color? get disabledSecondaryActiveTrackColor => _colors.onSurface.withOpacity(0.38)',
        ),
      );
      expect(
        contents,
        contains('Color? get activeTickMarkColor => _colors.onPrimary.withOpacity(1.0)'),
      );
      expect(
        contents,
        contains(
          'Color? get inactiveTickMarkColor => _colors.onSecondaryContainer.withOpacity(1.0)',
        ),
      );
      expect(
        contents,
        contains('Color? get disabledActiveTickMarkColor => _colors.onInverseSurface'),
      );
      expect(contents, contains('Color? get disabledInactiveTickMarkColor => _colors.onSurface'));
      expect(contents, contains('Color? get thumbColor => _colors.primary'));
      expect(
        contents,
        contains('Color? get disabledThumbColor => _colors.onSurface.withOpacity(0.38)'),
      );
      expect(contents, contains('return _colors.primary.withOpacity(0.1);'));
      expect(contents, contains('return _colors.primary.withOpacity(0.08);'));
      expect(contents, contains('Theme.of(context).textTheme.labelLarge!.copyWith('));
      expect(contents, contains('color: _colors.onInverseSurface'));
      expect(contents, contains('Color? get valueIndicatorColor => _colors.inverseSurface'));
      expect(contents, contains('const RoundSliderTickMarkShape(tickMarkRadius: 4.0 / 2)'));
      expect(contents, contains('return const Size(4.0, 44.0);'));
      expect(contents, contains('return const Size(2.0, 44.0);'));
      expect(contents, contains('double? get trackGap => 6.0'));
    });

    test('SnackbarTemplateM3 emits M3 Snackbar defaults from tokens', () {
      final String contents = const SnackbarTemplateM3().generateContents('_SnackbarDefaultsM3');
      expect(contents, contains('class _SnackbarDefaultsM3 extends SnackBarThemeData'));
      expect(contents, contains('Color get backgroundColor => _colors.inverseSurface'));
      expect(
        contents,
        contains(
          'ShapeBorder get shape => const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4.0)))',
        ),
      );
      expect(contents, contains('double get elevation => 6.0'));
      expect(contents, contains('SnackBarBehavior get behavior => SnackBarBehavior.fixed'));
      expect(contents, contains('Color? get closeIconColor => _colors.onInverseSurface'));
      expect(contents, contains('double get actionOverflowThreshold => 0.25'));
    });

    test('SwitchTemplateM3 emits M3 Switch defaults from tokens', () {
      final String contents = _generateContents(const SwitchTemplateM3());
      expect(contents, contains('class _SwitchDefaultsM3 extends SwitchThemeData'));
      expect(contents, contains('return _colors.surface;'));
      expect(contents, contains('return _colors.onSurface.withOpacity(0.12)'));
      expect(contents, contains('class _SwitchConfigM3 with _SwitchConfig'));
      expect(contents, contains('return _colors.onPrimaryContainer'));
      expect(contents, contains('double get trackWidth => 52.0'));
    });

    test('TabsTemplateM3 emits M3 Tabs defaults from tokens', () {
      final String contents = const TabsTemplateM3().generateContents('');
      expect(contents, contains('class _TabsPrimaryDefaultsM3 extends TabBarThemeData'));
      expect(contents, contains('Color? get indicatorColor => _colors.primary;'));
      expect(contents, contains('Color? get labelColor => _colors.primary;'));

      expect(contents, contains('class _TabsSecondaryDefaultsM3 extends TabBarThemeData'));
      expect(contents, contains('Color? get indicatorColor => _colors.primary;'));
      expect(contents, contains('Color? get labelColor => _colors.onSurface;'));
    });

    test('TextFieldTemplateM3 emits M3 TextField defaults from tokens', () {
      final String contents = _generateContents(const TextFieldTemplateM3());
      expect(contents, contains('TextStyle? _m3StateInputStyle(BuildContext context)'));
      expect(contents, contains('Theme.of(context).textTheme.bodyLarge!.color?.withOpacity(0.38)'));
      expect(
        contents,
        contains(
          'TextStyle _m3InputStyle(BuildContext context) => Theme.of(context).textTheme.bodyLarge!',
        ),
      );
      expect(
        contents,
        contains(
          'Theme.of(context).textTheme.bodySmall!.copyWith(color: Theme.of(context).colorScheme.error)',
        ),
      );
    });

    test('TimePickerTemplateM3 emits M3 TimePicker defaults from tokens', () {
      const template = TimePickerTemplateM3();
      final String contents = _generateContents(template);
      expect(contents, contains('class _TimePickerDefaultsM3 extends _TimePickerDefaults'));
      expect(
        contents,
        contains('''
  Size get dayPeriodPortraitSize {
    return const Size(52.0, 80.0);
  }'''),
      );

      expect(
        contents,
        contains('''
  double get dotRadius {
    return 48.0 / 2;
  }'''),
      );

      expect(
        contents,
        contains('''
  ShapeBorder get hourMinuteShape {
    return const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8.0)));
  }'''),
      );
    });

    test('TypographyTemplateM3 emits M3 Typography defaults from tokens', () {
      const template = TypographyTemplateM3();
      final String contents = _generateContents(template);
      expect(contents, contains('abstract final class _M3Typography'));
      expect(contents, contains('displayLarge: TextStyle('));
      expect(contents, contains("debugLabel: 'englishLike displayLarge 2021'"));
      expect(contents, contains('static const TextTheme englishLike = TextTheme('));
      expect(contents, contains('static const TextTheme dense = TextTheme('));
      expect(contents, contains('static const TextTheme tall = TextTheme('));
      expect(
        contents,
        contains(
          "displayLarge: TextStyle(debugLabel: 'englishLike displayLarge 2021', inherit: false, "
          'fontSize: 57.0, fontWeight: FontWeight.w400, letterSpacing: -0.25, height: 1.12, '
          'textBaseline: TextBaseline.alphabetic, leadingDistribution: TextLeadingDistribution.even)',
        ),
      );
      expect(contents, contains("debugLabel: 'dense bodySmall 2021'"));
      expect(contents, contains('textBaseline: TextBaseline.ideographic'));
      expect(contents, contains('fontWeight: FontWeight.w500'));
    });

    test('TypographyTemplateM3E emits M3E Typography defaults from tokens', () {
      const template = TypographyTemplateM3E();
      final String contents = _generateContents(template);
      expect(contents, contains('abstract final class _M3ETypography'));
      expect(contents, contains('static const TextTheme englishLike = TextTheme('));
      expect(contents, contains('static const TextTheme dense = TextTheme('));
      expect(contents, contains('static const TextTheme tall = TextTheme('));
      expect(
        contents,
        contains(
          "displayLarge: TextStyle(debugLabel: 'englishLike displayLarge 2025', inherit: false, "
          'fontSize: 57.0, fontWeight: FontWeight.w400, letterSpacing: -0.25, height: 1.12, '
          'textBaseline: TextBaseline.alphabetic, leadingDistribution: TextLeadingDistribution.even)',
        ),
      );
      expect(
        contents,
        contains(
          "displayLargeEmphasized: TextStyle(debugLabel: 'englishLike displayLargeEmphasized 2025', "
          'inherit: false, fontSize: 57.0, fontWeight: FontWeight.w500, letterSpacing: -0.25, '
          'height: 1.12, textBaseline: TextBaseline.alphabetic, '
          'leadingDistribution: TextLeadingDistribution.even)',
        ),
      );
      expect(contents, contains("debugLabel: 'dense bodySmallEmphasized 2025'"));
      expect(contents, contains("debugLabel: 'tall labelSmallEmphasized 2025'"));
      expect(contents, isNot(contains('2021')));
    });

    test('will run dart format over the generated file', () {
      final template = UnformattedTemplate(testPath());
      template.generateFile();

      final file = File('${testPath()}/unformatted_defaults_m3.g.dart');
      expect(file.readAsStringSync(), contains(formattedClass));
    });

    test('throws AssertionError if class name is not defined in generateContents', () {
      final template = InvalidTemplate(testPath());
      expect(
        () => template.generateFile(),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message,
            'message',
            contains('Make sure you are utilizing the passed `className` parameter,'),
          ),
        ),
      );
    });

    test('throws AssertionError if name is not in Spaced / TitleCase', () {
      final template = SnakeCaseNameTemplate(testPath());
      expect(
        () => template.generateFile(),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message,
            'message',
            contains('must use spaces and capitalized words'),
          ),
        ),
      );
    });
  });
}

String _generateContents(TokenTemplate template) => template.generateContents(template.className);

const _fileHeader = '''
// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Do not edit by hand. The code is generated from data in the Material
// Design token database by the script:
//   packages/material_ui/tool/gen_defaults/bin/gen_defaults.dart.
''';

const _buttonExpressiveDefaultsClass = '''
class _IconButtonDefaultsM3E {
  static const double height = 40.0;
  static const double borderRadius = 8.0;
}
''';

const _buttonDefaultsClass = '''
class _IconButtonDefaultsM3 {
  _IconButtonDefaultsM3(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  static const double height = 40.0;
  static const double borderRadius = 8.0;
  Color get iconColor => _colors.onSurfaceVariant;
  Color get disabledIconColor => _colors.onSurface.withOpacity(0.38);
  Color get hoveredStateLayerColor =>
      _colors.onSurfaceVariant.withOpacity(0.08);
  OutlinedBorder get shape => const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(8.0)),
  );
}
''';

const formattedClass = '''
class _UnformattedDefaultsM3 {
  final int x = 1;
  final String y = 'hello';
}
''';
