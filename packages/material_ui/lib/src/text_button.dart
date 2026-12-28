// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'elevated_button.dart';
/// @docImport 'filled_button.dart';
/// @docImport 'material.dart';
/// @docImport 'outlined_button.dart';
library;

import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'button_style.dart';
import 'button_style_button.dart';
import 'color_scheme.dart';
import 'colors.dart';
import 'constants.dart';
import 'ink_ripple.dart';
import 'ink_well.dart';
import 'material_state.dart';
import 'text_button_theme.dart';
import 'theme.dart';
import 'theme_data.dart';

part 'generated/text_button_defaults_m3.g.dart';
part 'generated/text_button_defaults_m3e.g.dart';

/// A Material Design "Text Button".
///
/// Use text buttons on toolbars, in dialogs, or inline with other
/// content but offset from that content with padding so that the
/// button's presence is obvious. Text buttons do not have visible
/// borders and must therefore rely on their position relative to
/// other content for context. In dialogs and cards, they should be
/// grouped together in one of the bottom corners. Avoid using text
/// buttons where they would blend in with other content, for example
/// in the middle of lists.
///
/// A text button is a label [child] displayed on a (zero elevation)
/// [Material] widget. The label's [Text] and [Icon] widgets are
/// displayed in the [style]'s [ButtonStyle.foregroundColor]. The
/// button reacts to touches by filling with the [style]'s
/// [ButtonStyle.overlayColor].
///
/// The text button's default style is defined by [defaultStyleOf].
/// The style of this text button can be overridden with its [style]
/// parameter. The style of all text buttons in a subtree can be
/// overridden with the [TextButtonTheme] and the style of all of the
/// text buttons in an app can be overridden with the [Theme]'s
/// [ThemeData.textButtonTheme] property.
///
/// The static [styleFrom] method is a convenient way to create a
/// text button [ButtonStyle] from simple values.
///
/// If the [onPressed] and [onLongPress] callbacks are null, then this
/// button is disabled and doesn't react to touch.
///
/// To use the Material 3 Expressive style, set
/// [TextButtonThemeData.variant] to [StyleVariant.material3Expressive]. The
/// Expressive size and shape variants can then be selected with
/// [ButtonStyle.sizeVariant] and [ButtonStyle.shapeVariant]. Material 3
/// Expressive doesn't define selected colors for text buttons, so unlike the
/// other common buttons, [TextButton] doesn't support toggle buttons.
///
/// <callout-box>
///
/// This sample shows various ways to configure TextButtons, from the
/// simplest default appearance to versions that don't resemble
/// Material Design at all.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/text_button/text_button.0.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This sample demonstrates using the [statesController] parameter to create a button
/// that adds support for [WidgetState.selected].
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/text_button/text_button.1.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * [ElevatedButton], a filled button with a shadow.
///  * [FilledButton], a filled button that uses a primary fill color.
///  * [FilledButton.tonal], a filled button variant that uses a secondary fill color.
///  * [OutlinedButton], a button with an outlined border and no fill color.
///  * <https://material.io/design/components/buttons.html>
///  * <https://m3.material.io/components/buttons>
class TextButton extends ButtonStyleButton {
  /// Create a [TextButton].
  const TextButton({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.focusNode,
    super.autofocus = false,
    super.clipBehavior,
    super.statesController,
    super.isSemanticButton,
    required Widget super.child,
  }) : _addPadding = false;

  /// Create a text button from a pair of widgets that serve as the button's
  /// [icon] and [label].
  ///
  /// The icon and label are arranged in a row and padded by 12 logical pixels
  /// at the start, and 16 at the end, with an 8 pixel gap in between. If
  /// [ThemeData.useMaterial3] is false, the padding is 8 at both ends.
  ///
  /// With the Material 3 Expressive style, the padding and the gap between the
  /// icon and the label depend on [ButtonStyle.sizeVariant]. See
  /// [defaultStyleOf].
  ///
  /// If [icon] is null, this constructor will create a [TextButton]
  /// that doesn't display an icon.
  ///
  /// {@macro material_ui.ButtonStyle.iconAlignment}
  ///
  TextButton.icon({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.focusNode,
    super.autofocus = false,
    super.clipBehavior = Clip.none,
    super.statesController,
    Widget? icon,
    required Widget label,
    IconAlignment? iconAlignment,
  }) : _addPadding = icon != null,
       super(
         child: icon != null
             ? _TextButtonWithIconChild(
                 label: label,
                 icon: icon,
                 buttonStyle: style,
                 iconAlignment: iconAlignment,
               )
             : label,
       );

  final bool _addPadding;

  /// A static convenience method that constructs a text button
  /// [ButtonStyle] given simple values.
  ///
  /// The [foregroundColor] and [disabledForegroundColor] colors are used
  /// to create a [WidgetStateProperty] [ButtonStyle.foregroundColor], and
  /// a derived [ButtonStyle.overlayColor] if [overlayColor] isn't specified.
  ///
  /// The [backgroundColor] and [disabledBackgroundColor] colors are
  /// used to create a [WidgetStateProperty] [ButtonStyle.backgroundColor].
  ///
  /// Similarly, the [enabledMouseCursor] and [disabledMouseCursor]
  /// parameters are used to construct [ButtonStyle.mouseCursor].
  ///
  /// The [iconColor], [disabledIconColor] are used to construct
  /// [ButtonStyle.iconColor] and [iconSize] is used to construct
  /// [ButtonStyle.iconSize].
  ///
  /// If [iconColor] is null, the button icon will use [foregroundColor]. If [foregroundColor] is also
  /// null, the button icon will use the default icon color.
  ///
  /// If [overlayColor] is specified and its value is [Colors.transparent]
  /// then the pressed/focused/hovered highlights are effectively defeated.
  /// Otherwise a [WidgetStateProperty] with the same opacities as the
  /// default is created.
  ///
  /// All of the other parameters are either used directly or used to
  /// create a [WidgetStateProperty] with a single value for all
  /// states.
  ///
  /// The [sizeVariant] and [shapeVariant] parameters are Material 3 Expressive
  /// options. They provide extra-small through extra-large sizes and round or
  /// square shapes through [ButtonStyle.sizeVariant] and
  /// [ButtonStyle.shapeVariant].
  ///
  /// When [TextButtonThemeData.variant] is
  /// [StyleVariant.material3Expressive] and these properties are null,
  /// Material 3 Expressive [TextButton] defaults use
  /// [ButtonSizeVariant.small] and [ButtonShapeVariant.round].
  ///
  /// All parameters default to null. By default this method returns
  /// a [ButtonStyle] that doesn't override anything.
  ///
  /// For example, to override the default text and icon colors for a
  /// [TextButton], as well as its overlay color, with all of the
  /// standard opacity adjustments for the pressed, focused, and
  /// hovered states, one could write:
  ///
  /// ```dart
  /// TextButton(
  ///   style: TextButton.styleFrom(foregroundColor: Colors.green),
  ///   child: const Text('Give Kate a mix tape'),
  ///   onPressed: () {
  ///     // ...
  ///   },
  /// ),
  /// ```
  static ButtonStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? disabledForegroundColor,
    Color? disabledBackgroundColor,
    Color? shadowColor,
    Color? surfaceTintColor,
    Color? iconColor,
    double? iconSize,
    IconAlignment? iconAlignment,
    Color? disabledIconColor,
    Color? overlayColor,
    double? elevation,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    Size? fixedSize,
    Size? maximumSize,
    BorderSide? side,
    OutlinedBorder? shape,
    MouseCursor? enabledMouseCursor,
    MouseCursor? disabledMouseCursor,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    Duration? animationDuration,
    bool? enableFeedback,
    AlignmentGeometry? alignment,
    InteractiveInkFeatureFactory? splashFactory,
    ButtonLayerBuilder? backgroundBuilder,
    ButtonLayerBuilder? foregroundBuilder,
    ButtonSizeVariant? sizeVariant,
    ButtonShapeVariant? shapeVariant,
  }) {
    final WidgetStateProperty<Color?>? backgroundColorProp = switch ((
      backgroundColor,
      disabledBackgroundColor,
    )) {
      (_?, null) => MaterialStatePropertyAll<Color?>(backgroundColor),
      (_, _) => ButtonStyleButton.defaultColor(backgroundColor, disabledBackgroundColor),
    };
    final WidgetStateProperty<Color?>? iconColorProp = switch ((iconColor, disabledIconColor)) {
      (_?, null) => MaterialStatePropertyAll<Color?>(iconColor),
      (_, _) => ButtonStyleButton.defaultColor(iconColor, disabledIconColor),
    };
    final WidgetStateProperty<Color?>? overlayColorProp = switch ((foregroundColor, overlayColor)) {
      (null, null) => null,
      (_, Color(a: 0.0)) => WidgetStatePropertyAll<Color?>(overlayColor),
      (_, final Color color) || (final Color color, _) => WidgetStateProperty<Color?>.fromMap(
        <WidgetState, Color?>{
          WidgetState.pressed: color.withOpacity(0.1),
          WidgetState.hovered: color.withOpacity(0.08),
          WidgetState.focused: color.withOpacity(0.1),
        },
      ),
    };

    return ButtonStyle(
      textStyle: ButtonStyleButton.allOrNull<TextStyle>(textStyle),
      foregroundColor: ButtonStyleButton.defaultColor(foregroundColor, disabledForegroundColor),
      backgroundColor: backgroundColorProp,
      overlayColor: overlayColorProp,
      shadowColor: ButtonStyleButton.allOrNull<Color>(shadowColor),
      surfaceTintColor: ButtonStyleButton.allOrNull<Color>(surfaceTintColor),
      iconColor: iconColorProp,
      iconSize: ButtonStyleButton.allOrNull<double>(iconSize),
      iconAlignment: iconAlignment,
      elevation: ButtonStyleButton.allOrNull<double>(elevation),
      padding: ButtonStyleButton.allOrNull<EdgeInsetsGeometry>(padding),
      minimumSize: ButtonStyleButton.allOrNull<Size>(minimumSize),
      fixedSize: ButtonStyleButton.allOrNull<Size>(fixedSize),
      maximumSize: ButtonStyleButton.allOrNull<Size>(maximumSize),
      side: ButtonStyleButton.allOrNull<BorderSide>(side),
      shape: ButtonStyleButton.allOrNull<OutlinedBorder>(shape),
      mouseCursor: WidgetStateProperty<MouseCursor?>.fromMap(<WidgetStatesConstraint, MouseCursor?>{
        WidgetState.disabled: disabledMouseCursor,
        WidgetState.any: enabledMouseCursor,
      }),
      visualDensity: visualDensity,
      tapTargetSize: tapTargetSize,
      animationDuration: animationDuration,
      enableFeedback: enableFeedback,
      alignment: alignment,
      splashFactory: splashFactory,
      backgroundBuilder: backgroundBuilder,
      foregroundBuilder: foregroundBuilder,
      sizeVariant: sizeVariant,
      shapeVariant: shapeVariant,
    );
  }

  /// Defines the button's default appearance.
  ///
  /// {@template material_ui.text_button.default_style_of}
  /// The button [child]'s [Text] and [Icon] widgets are rendered with
  /// the [ButtonStyle]'s foreground color. The button's [InkWell] adds
  /// the style's overlay color when the button is focused, hovered
  /// or pressed. The button's background color becomes its [Material]
  /// color and is transparent by default.
  ///
  /// All of the [ButtonStyle]'s defaults appear below.
  ///
  /// In this list "Theme.foo" is shorthand for
  /// `Theme.of(context).foo`. Color scheme values like
  /// "onSurface(0.38)" are shorthand for
  /// `onSurface.withOpacity(0.38)`. [WidgetStateProperty] valued
  /// properties that are not followed by a sublist have the same
  /// value for all states, otherwise the values are as specified for
  /// each state and "others" means all other states.
  ///
  /// The "default font size" below refers to the font size specified in the
  /// [defaultStyleOf] method (or 14.0 if unspecified), scaled by the
  /// `MediaQuery.textScalerOf(context).scale` method. And the names of the
  /// EdgeInsets constructors and `EdgeInsetsGeometry.lerp` have been abbreviated
  /// for readability.
  ///
  /// The color of the [ButtonStyle.textStyle] is not used, the
  /// [ButtonStyle.foregroundColor] color is used instead.
  /// {@endtemplate}
  ///
  /// ## Material 2 defaults
  ///
  /// * `textStyle` - Theme.textTheme.labelLarge
  /// * `backgroundColor` - transparent
  /// * `foregroundColor`
  ///   * disabled - Theme.colorScheme.onSurface(0.38)
  ///   * others - Theme.colorScheme.primary
  /// * `overlayColor`
  ///   * hovered - Theme.colorScheme.primary(0.08)
  ///   * focused or pressed - Theme.colorScheme.primary(0.1)
  /// * `shadowColor` - Theme.shadowColor
  /// * `elevation` - 0
  /// * `padding`
  ///   * `default font size <= 14` - all(8)
  ///   * `14 < default font size <= 28` - lerp(all(8), horizontal(8))
  ///   * `28 < default font size <= 42` - lerp(horizontal(8), horizontal(4))
  ///   * `42 < default font size` - horizontal(4)
  /// * `minimumSize` - Size(64, 36)
  /// * `fixedSize` - null
  /// * `maximumSize` - Size.infinite
  /// * `side` - null
  /// * `shape` - RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))
  /// * `mouseCursor` - WidgetStateMouseCursor.adaptiveClickable
  /// * `visualDensity` - theme.visualDensity
  /// * `tapTargetSize` - theme.materialTapTargetSize
  /// * `animationDuration` - kThemeChangeDuration
  /// * `enableFeedback` - true
  /// * `alignment` - Alignment.center
  /// * `splashFactory` - InkRipple.splashFactory
  ///
  /// The default padding values for the [TextButton.icon] factory are slightly different:
  ///
  /// * `padding`
  ///   * `default font size <= 14` - all(8)
  ///   * `14 < default font size <= 28` - lerp(all(8), horizontal(4))
  ///   * `28 < default font size` - horizontal(4)
  ///
  /// The default value for `side`, which defines the appearance of the button's
  /// outline, is null. That means that the outline is defined by the button
  /// shape's [OutlinedBorder.side]. Typically the default value of an
  /// [OutlinedBorder]'s side is [BorderSide.none], so an outline is not drawn.
  ///
  /// ## Material 3 defaults
  ///
  // TODO(QuncCccccc): Clean up [ThemeData.useMaterial3] once useMaterial3 is removed.
  // https://github.com/flutter/flutter/issues/197687
  /// When [ThemeData.useMaterial3] is true and [TextButtonThemeData.variant]
  /// isn't [StyleVariant.material3Expressive], the following defaults will be
  /// used:
  ///
  /// {@template material_ui.text_button.material3_defaults}
  /// * `textStyle` - Theme.textTheme.labelLarge
  /// * `backgroundColor` - transparent
  /// * `foregroundColor`
  ///   * disabled - Theme.colorScheme.onSurface(0.38)
  ///   * others - Theme.colorScheme.primary
  /// * `overlayColor`
  ///   * hovered - Theme.colorScheme.primary(0.08)
  ///   * focused or pressed - Theme.colorScheme.primary(0.1)
  ///   * others - null
  /// * `shadowColor` - Colors.transparent
  /// * `surfaceTintColor` - Colors.transparent
  /// * `elevation` - 0
  /// * `padding`
  ///   * `default font size <= 14` - (horizontal(12), vertical(8))
  ///   * `14 < default font size <= 28` - lerp((horizontal(12), vertical(8)), horizontal(8))
  ///   * `28 < default font size <= 42` - lerp(horizontal(8), horizontal(4))
  ///   * `42 < default font size` - horizontal(4)
  /// * `minimumSize` - Size(64, 40)
  /// * `fixedSize` - null
  /// * `maximumSize` - Size.infinite
  /// * `iconSize` - 18
  /// * `iconColor` - same as `foregroundColor`
  /// * `side` - null
  /// * `shape` - StadiumBorder()
  /// * `mouseCursor` - WidgetStateMouseCursor.adaptiveClickable
  /// * `visualDensity` - theme.visualDensity
  /// * `tapTargetSize` - theme.materialTapTargetSize
  /// * `animationDuration` - kThemeChangeDuration
  /// * `enableFeedback` - true
  /// * `alignment` - Alignment.center
  /// * `splashFactory` - Theme.splashFactory
  ///
  /// The default padding values for the [TextButton.icon] factory are slightly
  /// different:
  ///
  /// * `padding`
  ///   * `default font size <= 14` - start(12) end(16) vertical(8)
  ///   * `14 < default font size <= 28` - lerp(start(12) end(16) vertical(8), horizontal(4))
  ///   * `28 < default font size` - horizontal(4)
  /// {@endtemplate}
  ///
  /// ## Material 3 Expressive defaults
  ///
  // TODO(QuncCccccc): Clean up [ThemeData.useMaterial3] once useMaterial3 is removed.
  // https://github.com/flutter/flutter/issues/197687
  /// When [ThemeData.useMaterial3] is true and [TextButtonThemeData.variant] is
  /// [StyleVariant.material3Expressive], the following defaults will be used.
  /// Values listed per size are for [ButtonSizeVariant.xSmall],
  /// [ButtonSizeVariant.small], [ButtonSizeVariant.medium],
  /// [ButtonSizeVariant.large], and [ButtonSizeVariant.xLarge] respectively.
  ///
  /// * `textStyle` - based on [ButtonStyle.sizeVariant]
  ///   * xSmall or small - Theme.textTheme.labelLarge
  ///   * medium - Theme.textTheme.titleMedium
  ///   * large - Theme.textTheme.headlineSmall
  ///   * xLarge - Theme.textTheme.headlineLarge
  /// * `backgroundColor`
  ///   * disabled - Theme.colorScheme.onSurface(0.1)
  ///   * others - transparent
  /// * `foregroundColor`
  ///   * disabled - Theme.colorScheme.onSurface(0.38)
  ///   * others - Theme.colorScheme.primary
  /// * `overlayColor`
  ///   * hovered - Theme.colorScheme.primary(0.08)
  ///   * focused or pressed - Theme.colorScheme.primary(0.1)
  /// * `shadowColor` - Theme.colorScheme.shadow
  /// * `surfaceTintColor` - Colors.transparent
  /// * `elevation` - 0
  /// * `padding` - based on [ButtonStyle.sizeVariant]; horizontal(12),
  ///   horizontal(16), horizontal(24), horizontal(48), horizontal(64)
  /// * `minimumSize` - based on [ButtonStyle.sizeVariant]; Size(64, 32),
  ///   Size(64, 40), Size(64, 56), Size(64, 96), Size(64, 136)
  /// * `fixedSize` - null
  /// * `maximumSize` - Size.infinite
  /// * `iconSize` - based on [ButtonStyle.sizeVariant]; 20, 20, 24, 32, 40
  /// * `iconColor` - same as `foregroundColor`
  /// * `side` - null
  /// * `shape` - based on [ButtonStyle.sizeVariant], [ButtonStyle.shapeVariant],
  ///   and state
  ///   * pressed - RoundedRectangleBorder with radius 8, 8, 12, 16, 16
  ///   * others
  ///     * round - StadiumBorder()
  ///     * square - RoundedRectangleBorder with radius 12, 12, 16, 28, 28
  /// * `mouseCursor` - WidgetStateMouseCursor.adaptiveClickable
  /// * `visualDensity` - VisualDensity.standard
  /// * `tapTargetSize` - MaterialTapTargetSize.padded
  /// * `animationDuration` - kThemeChangeDuration
  /// * `enableFeedback` - true
  /// * `alignment` - Alignment.center
  /// * `splashFactory` - Theme.splashFactory
  /// * `sizeVariant` - ButtonSizeVariant.small
  /// * `shapeVariant` - ButtonShapeVariant.round
  ///
  /// For the [TextButton.icon] factory, the padding is the same, and the gap
  /// between the icon and the label is 4, 8, 8, 12, or 16 based on
  /// [ButtonStyle.sizeVariant].
  @override
  ButtonStyle defaultStyleOf(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool useExpressive =
        theme.useMaterial3 &&
        TextButtonTheme.variantOf(context) == StyleVariant.material3Expressive;
    if (useExpressive) {
      final TextButtonThemeData textButtonTheme = TextButtonTheme.of(context);
      final ButtonSizeVariant? effectiveSize =
          style?.sizeVariant ?? textButtonTheme.style?.sizeVariant;
      final ButtonShapeVariant? effectiveShape =
          style?.shapeVariant ?? textButtonTheme.style?.shapeVariant;
      // The Material 3 Expressive defaults use the same padding with or
      // without an icon.
      return _TextButtonDefaultsM3E(context, effectiveSize, effectiveShape);
    }

    final ButtonStyle buttonStyle = theme.useMaterial3
        ? _TextButtonDefaultsM3(context)
        : styleFrom(
            foregroundColor: colorScheme.primary,
            disabledForegroundColor: colorScheme.onSurface.withOpacity(0.38),
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: theme.shadowColor,
            elevation: 0,
            textStyle: theme.textTheme.labelLarge,
            padding: _scaledPadding(context),
            minimumSize: const Size(64, 36),
            maximumSize: Size.infinite,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
            enabledMouseCursor: kIsWeb ? SystemMouseCursors.click : SystemMouseCursors.basic,
            disabledMouseCursor: SystemMouseCursors.basic,
            visualDensity: theme.visualDensity,
            tapTargetSize: theme.materialTapTargetSize,
            animationDuration: kThemeChangeDuration,
            enableFeedback: true,
            alignment: Alignment.center,
            splashFactory: InkRipple.splashFactory,
          );

    // Only apply padding when TextButton has an Icon.
    if (_addPadding) {
      final double defaultFontSize =
          buttonStyle.textStyle?.resolve(const <WidgetState>{})?.fontSize ?? 14.0;
      final double effectiveTextScale =
          MediaQuery.textScalerOf(context).scale(defaultFontSize) / 14.0;
      final EdgeInsetsGeometry scaledPadding = ButtonStyleButton.scaledPadding(
        theme.useMaterial3
            ? const EdgeInsetsDirectional.fromSTEB(12, 8, 16, 8)
            : const EdgeInsets.all(8),
        const EdgeInsets.symmetric(horizontal: 4),
        const EdgeInsets.symmetric(horizontal: 4),
        effectiveTextScale,
      );
      return buttonStyle.copyWith(
        padding: MaterialStatePropertyAll<EdgeInsetsGeometry>(scaledPadding),
      );
    }

    return buttonStyle;
  }

  /// Returns the [TextButtonThemeData.style] of the closest
  /// [TextButtonTheme] ancestor.
  @override
  ButtonStyle? themeStyleOf(BuildContext context) {
    return TextButtonTheme.of(context).style;
  }
}

EdgeInsetsGeometry _scaledPadding(BuildContext context) {
  final ThemeData theme = Theme.of(context);
  final double defaultFontSize = theme.textTheme.labelLarge?.fontSize ?? 14.0;
  final double effectiveTextScale = MediaQuery.textScalerOf(context).scale(defaultFontSize) / 14.0;
  return ButtonStyleButton.scaledPadding(
    theme.useMaterial3
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsets.all(8),
    const EdgeInsets.symmetric(horizontal: 8),
    const EdgeInsets.symmetric(horizontal: 4),
    effectiveTextScale,
  );
}

class _TextButtonWithIconChild extends StatelessWidget {
  const _TextButtonWithIconChild({
    required this.label,
    required this.icon,
    required this.buttonStyle,
    required this.iconAlignment,
  });

  final Widget label;
  final Widget icon;
  final ButtonStyle? buttonStyle;
  final IconAlignment? iconAlignment;

  @override
  Widget build(BuildContext context) {
    final TextButtonThemeData textButtonTheme = TextButtonTheme.of(context);
    final bool useExpressive =
        Theme.of(context).useMaterial3 &&
        TextButtonTheme.variantOf(context) == StyleVariant.material3Expressive;
    final double spacing;
    if (useExpressive) {
      final ButtonSizeVariant effectiveSize =
          buttonStyle?.sizeVariant ?? textButtonTheme.style?.sizeVariant ?? ButtonSizeVariant.small;
      spacing = _TextButtonDefaultsM3E.iconLabelSpace(effectiveSize);
    } else {
      final double defaultFontSize =
          buttonStyle?.textStyle?.resolve(const <WidgetState>{})?.fontSize ?? 14.0;
      final double scale =
          clampDouble(MediaQuery.textScalerOf(context).scale(defaultFontSize) / 14.0, 1.0, 2.0) -
          1.0;
      spacing = lerpDouble(8, 4, scale)!;
    }
    final IconAlignment effectiveIconAlignment =
        iconAlignment ??
        textButtonTheme.style?.iconAlignment ??
        buttonStyle?.iconAlignment ??
        IconAlignment.start;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing,
      children: effectiveIconAlignment == IconAlignment.start
          ? <Widget>[icon, Flexible(child: label)]
          : <Widget>[Flexible(child: label), icon],
    );
  }
}
