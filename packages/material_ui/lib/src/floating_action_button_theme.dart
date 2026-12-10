// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'floating_action_button.dart';
/// @docImport 'ink_well.dart';
/// @docImport 'material.dart';
/// @docImport 'theme.dart';
/// @docImport 'theme_data.dart';
library;

import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'style_variant_lookup.dart';
import 'theme.dart';
import 'theme_data.dart';

// Examples can assume:
// late BuildContext context;

// TODO(elliette): Use this enum for the Material 3 Expressive floating action
// button menu, which can open from a floating action button of any of these
// sizes, https://github.com/flutter/flutter/issues/184939.
/// The sizes of Material 3 Expressive extended floating action buttons.
///
/// Used by [FloatingActionButton.extendedSizeVariant] and
/// [FloatingActionButtonThemeData.extendedSizeVariant] when the floating
/// action button is using [StyleVariant.material3Expressive].
///
/// Each size matches the height of a [FloatingActionButton] size:
///
///  * [small] matches the default [FloatingActionButton] (56.0 logical
///    pixels).
///  * [medium] matches [FloatingActionButton.medium] (80.0 logical pixels).
///  * [large] matches [FloatingActionButton.large] (96.0 logical pixels).
///
/// [small] is larger than [FloatingActionButton.small], which is 40.0 logical
/// pixels.
///
/// See also:
///
///  * The [extended floating action button specs](https://m3.material.io/components/extended-fab/specs).
enum FloatingActionButtonSizeVariant {
  /// A small extended floating action button, 56.0 logical pixels tall.
  ///
  /// This is the default size.
  small,

  /// A medium extended floating action button, 80.0 logical pixels tall.
  medium,

  /// A large extended floating action button, 96.0 logical pixels tall.
  large,
}

/// Defines default property values for descendant [FloatingActionButton]
/// widgets.
///
/// Descendant widgets obtain the current [FloatingActionButtonThemeData] object
/// using [FloatingActionButtonTheme.of]. Instances of
/// [FloatingActionButtonThemeData] can be customized with
/// [FloatingActionButtonThemeData.copyWith].
///
/// Typically a [FloatingActionButtonThemeData] is specified as part of the
/// overall [Theme] with [ThemeData.floatingActionButtonTheme].
///
/// All [FloatingActionButtonThemeData] properties are `null` by default.
/// When null, the [FloatingActionButton] provides its own defaults.
///
/// See also:
///
///  * [ThemeData], which describes the overall theme information for the
///    application.
@immutable
class FloatingActionButtonThemeData with Diagnosticable {
  /// Creates a theme that can be used for [ThemeData.floatingActionButtonTheme] and
  /// [FloatingActionButtonTheme].
  const FloatingActionButtonThemeData({
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.disabledElevation,
    this.highlightElevation,
    this.shape,
    this.enableFeedback,
    this.iconSize,
    this.sizeConstraints,
    this.smallSizeConstraints,
    this.mediumSizeConstraints,
    this.largeSizeConstraints,
    this.extendedSizeConstraints,
    this.extendedIconLabelSpacing,
    this.extendedPadding,
    this.extendedTextStyle,
    this.extendedSizeVariant,
    this.mouseCursor,
    this.variant,
  });

  /// Color to be used for the unselected, enabled [FloatingActionButton]'s
  /// foreground.
  final Color? foregroundColor;

  /// Color to be used for the unselected, enabled [FloatingActionButton]'s
  /// background.
  final Color? backgroundColor;

  /// The color to use for filling the button when the button has input focus.
  final Color? focusColor;

  /// The color to use for filling the button when the button has a pointer
  /// hovering over it.
  final Color? hoverColor;

  /// The splash color for this [FloatingActionButton]'s [InkWell].
  final Color? splashColor;

  /// The z-coordinate to be used for the unselected, enabled
  /// [FloatingActionButton]'s elevation foreground.
  final double? elevation;

  /// The z-coordinate at which to place this button relative to its parent when
  /// the button has the input focus.
  ///
  /// This controls the size of the shadow below the floating action button.
  final double? focusElevation;

  /// The z-coordinate at which to place this button relative to its parent when
  /// the button is enabled and has a pointer hovering over it.
  ///
  /// This controls the size of the shadow below the floating action button.
  final double? hoverElevation;

  /// The z-coordinate to be used for the disabled [FloatingActionButton]'s
  /// elevation foreground.
  final double? disabledElevation;

  /// The z-coordinate to be used for the selected, enabled
  /// [FloatingActionButton]'s elevation foreground.
  final double? highlightElevation;

  /// The shape to be used for the floating action button's [Material].
  ///
  /// In Material 3 Expressive, this must be an [OutlinedBorder].
  final ShapeBorder? shape;

  /// If specified, defines the feedback property for [FloatingActionButton].
  ///
  /// If [FloatingActionButton.enableFeedback] is provided, [enableFeedback] is
  /// ignored.
  final bool? enableFeedback;

  /// Overrides the default icon size for the [FloatingActionButton];
  final double? iconSize;

  /// Overrides the default size constraints for the [FloatingActionButton].
  final BoxConstraints? sizeConstraints;

  /// Overrides the default size constraints for [FloatingActionButton.small].
  final BoxConstraints? smallSizeConstraints;

  /// Overrides the default size constraints for [FloatingActionButton.medium].
  final BoxConstraints? mediumSizeConstraints;

  /// Overrides the default size constraints for [FloatingActionButton.large].
  final BoxConstraints? largeSizeConstraints;

  /// Overrides the default size constraints for [FloatingActionButton.extended].
  final BoxConstraints? extendedSizeConstraints;

  /// The spacing between the icon and the label for an extended
  /// [FloatingActionButton].
  final double? extendedIconLabelSpacing;

  /// The padding for an extended [FloatingActionButton]'s content.
  final EdgeInsetsGeometry? extendedPadding;

  /// The text style for an extended [FloatingActionButton]'s label.
  final TextStyle? extendedTextStyle;

  /// The default Material 3 Expressive size of extended
  /// [FloatingActionButton]s.
  ///
  /// If null, [FloatingActionButtonSizeVariant.small] is used.
  ///
  /// This is only used when the floating action button is using
  /// [StyleVariant.material3Expressive]. Otherwise, it's ignored.
  ///
  /// See also:
  ///
  ///  * [FloatingActionButton.extendedSizeVariant], which overrides this value
  ///    for a single extended floating action button.
  final FloatingActionButtonSizeVariant? extendedSizeVariant;

  /// {@macro material_ui.RawMaterialButton.mouseCursor}
  ///
  /// If specified, overrides the default value of [FloatingActionButton.mouseCursor].
  final WidgetStateProperty<MouseCursor?>? mouseCursor;

  /// The style variant of Material Design used by [FloatingActionButton].
  ///
  /// Set this to [StyleVariant.material3Expressive] to opt floating action
  /// buttons into the Material 3 Expressive style. This has no effect when
  /// [ThemeData.useMaterial3] is false.
  ///
  /// If null, the variant is inherited from the closest enclosing
  /// [FloatingActionButtonTheme] that specifies one, and then from
  /// [ThemeData.floatingActionButtonTheme]. If none of them specify a variant,
  /// [FloatingActionButton] uses [StyleVariant.material3]. To keep a subtree on
  /// Material 3 when an ancestor opts into Material 3 Expressive, set this to
  /// [StyleVariant.material3].
  ///
  /// An enclosing [FloatingActionButtonTheme] takes precedence over
  /// [ThemeData.floatingActionButtonTheme], even when a closer [Theme]
  /// specifies a different variant. This matches
  /// [FloatingActionButtonTheme.of], which only uses
  /// [ThemeData.floatingActionButtonTheme] when there is no enclosing
  /// [FloatingActionButtonTheme]. To change the variant of a subtree, wrap it
  /// in a [FloatingActionButtonTheme].
  ///
  /// [FloatingActionButton.medium] always uses the Material 3 Expressive
  /// style, whatever the variant.
  ///
  /// See also:
  ///
  ///  * [FloatingActionButtonTheme.variantOf], which returns the variant that
  ///    applies at a given location.
  final StyleVariant? variant;

  /// Creates a copy of this object with the given fields replaced with the
  /// new values.
  FloatingActionButtonThemeData copyWith({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? focusColor,
    Color? hoverColor,
    Color? splashColor,
    double? elevation,
    double? focusElevation,
    double? hoverElevation,
    double? disabledElevation,
    double? highlightElevation,
    ShapeBorder? shape,
    bool? enableFeedback,
    double? iconSize,
    BoxConstraints? sizeConstraints,
    BoxConstraints? smallSizeConstraints,
    BoxConstraints? mediumSizeConstraints,
    BoxConstraints? largeSizeConstraints,
    BoxConstraints? extendedSizeConstraints,
    double? extendedIconLabelSpacing,
    EdgeInsetsGeometry? extendedPadding,
    TextStyle? extendedTextStyle,
    FloatingActionButtonSizeVariant? extendedSizeVariant,
    WidgetStateProperty<MouseCursor?>? mouseCursor,
    StyleVariant? variant,
  }) {
    return FloatingActionButtonThemeData(
      foregroundColor: foregroundColor ?? this.foregroundColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      focusColor: focusColor ?? this.focusColor,
      hoverColor: hoverColor ?? this.hoverColor,
      splashColor: splashColor ?? this.splashColor,
      elevation: elevation ?? this.elevation,
      focusElevation: focusElevation ?? this.focusElevation,
      hoverElevation: hoverElevation ?? this.hoverElevation,
      disabledElevation: disabledElevation ?? this.disabledElevation,
      highlightElevation: highlightElevation ?? this.highlightElevation,
      shape: shape ?? this.shape,
      enableFeedback: enableFeedback ?? this.enableFeedback,
      iconSize: iconSize ?? this.iconSize,
      sizeConstraints: sizeConstraints ?? this.sizeConstraints,
      smallSizeConstraints: smallSizeConstraints ?? this.smallSizeConstraints,
      mediumSizeConstraints: mediumSizeConstraints ?? this.mediumSizeConstraints,
      largeSizeConstraints: largeSizeConstraints ?? this.largeSizeConstraints,
      extendedSizeConstraints: extendedSizeConstraints ?? this.extendedSizeConstraints,
      extendedIconLabelSpacing: extendedIconLabelSpacing ?? this.extendedIconLabelSpacing,
      extendedPadding: extendedPadding ?? this.extendedPadding,
      extendedTextStyle: extendedTextStyle ?? this.extendedTextStyle,
      extendedSizeVariant: extendedSizeVariant ?? this.extendedSizeVariant,
      mouseCursor: mouseCursor ?? this.mouseCursor,
      variant: variant ?? this.variant,
    );
  }

  /// Linearly interpolate between two floating action button themes.
  ///
  /// If both arguments are null then null is returned.
  ///
  /// {@macro dart.ui.shadow.lerp}
  static FloatingActionButtonThemeData? lerp(
    FloatingActionButtonThemeData? a,
    FloatingActionButtonThemeData? b,
    double t,
  ) {
    if (identical(a, b)) {
      return a;
    }
    return FloatingActionButtonThemeData(
      foregroundColor: Color.lerp(a?.foregroundColor, b?.foregroundColor, t),
      backgroundColor: Color.lerp(a?.backgroundColor, b?.backgroundColor, t),
      focusColor: Color.lerp(a?.focusColor, b?.focusColor, t),
      hoverColor: Color.lerp(a?.hoverColor, b?.hoverColor, t),
      splashColor: Color.lerp(a?.splashColor, b?.splashColor, t),
      elevation: lerpDouble(a?.elevation, b?.elevation, t),
      focusElevation: lerpDouble(a?.focusElevation, b?.focusElevation, t),
      hoverElevation: lerpDouble(a?.hoverElevation, b?.hoverElevation, t),
      disabledElevation: lerpDouble(a?.disabledElevation, b?.disabledElevation, t),
      highlightElevation: lerpDouble(a?.highlightElevation, b?.highlightElevation, t),
      shape: ShapeBorder.lerp(a?.shape, b?.shape, t),
      enableFeedback: t < 0.5 ? a?.enableFeedback : b?.enableFeedback,
      iconSize: lerpDouble(a?.iconSize, b?.iconSize, t),
      sizeConstraints: BoxConstraints.lerp(a?.sizeConstraints, b?.sizeConstraints, t),
      smallSizeConstraints: BoxConstraints.lerp(
        a?.smallSizeConstraints,
        b?.smallSizeConstraints,
        t,
      ),
      mediumSizeConstraints: BoxConstraints.lerp(
        a?.mediumSizeConstraints,
        b?.mediumSizeConstraints,
        t,
      ),
      largeSizeConstraints: BoxConstraints.lerp(
        a?.largeSizeConstraints,
        b?.largeSizeConstraints,
        t,
      ),
      extendedSizeConstraints: BoxConstraints.lerp(
        a?.extendedSizeConstraints,
        b?.extendedSizeConstraints,
        t,
      ),
      extendedIconLabelSpacing: lerpDouble(
        a?.extendedIconLabelSpacing,
        b?.extendedIconLabelSpacing,
        t,
      ),
      extendedPadding: EdgeInsetsGeometry.lerp(a?.extendedPadding, b?.extendedPadding, t),
      extendedTextStyle: TextStyle.lerp(a?.extendedTextStyle, b?.extendedTextStyle, t),
      extendedSizeVariant: t < 0.5 ? a?.extendedSizeVariant : b?.extendedSizeVariant,
      mouseCursor: t < 0.5 ? a?.mouseCursor : b?.mouseCursor,
      variant: t < 0.5 ? a?.variant : b?.variant,
    );
  }

  @override
  int get hashCode => Object.hash(
    foregroundColor,
    backgroundColor,
    focusColor,
    hoverColor,
    splashColor,
    elevation,
    focusElevation,
    hoverElevation,
    disabledElevation,
    highlightElevation,
    shape,
    enableFeedback,
    iconSize,
    sizeConstraints,
    smallSizeConstraints,
    largeSizeConstraints,
    extendedSizeConstraints,
    extendedIconLabelSpacing,
    extendedPadding,
    Object.hash(
      extendedTextStyle,
      extendedSizeVariant,
      mouseCursor,
      mediumSizeConstraints,
      variant,
    ),
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is FloatingActionButtonThemeData &&
        other.foregroundColor == foregroundColor &&
        other.backgroundColor == backgroundColor &&
        other.focusColor == focusColor &&
        other.hoverColor == hoverColor &&
        other.splashColor == splashColor &&
        other.elevation == elevation &&
        other.focusElevation == focusElevation &&
        other.hoverElevation == hoverElevation &&
        other.disabledElevation == disabledElevation &&
        other.highlightElevation == highlightElevation &&
        other.shape == shape &&
        other.enableFeedback == enableFeedback &&
        other.iconSize == iconSize &&
        other.sizeConstraints == sizeConstraints &&
        other.smallSizeConstraints == smallSizeConstraints &&
        other.mediumSizeConstraints == mediumSizeConstraints &&
        other.largeSizeConstraints == largeSizeConstraints &&
        other.extendedSizeConstraints == extendedSizeConstraints &&
        other.extendedIconLabelSpacing == extendedIconLabelSpacing &&
        other.extendedPadding == extendedPadding &&
        other.extendedTextStyle == extendedTextStyle &&
        other.extendedSizeVariant == extendedSizeVariant &&
        other.mouseCursor == mouseCursor &&
        other.variant == variant;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties.add(ColorProperty('foregroundColor', foregroundColor, defaultValue: null));
    properties.add(ColorProperty('backgroundColor', backgroundColor, defaultValue: null));
    properties.add(ColorProperty('focusColor', focusColor, defaultValue: null));
    properties.add(ColorProperty('hoverColor', hoverColor, defaultValue: null));
    properties.add(ColorProperty('splashColor', splashColor, defaultValue: null));
    properties.add(DoubleProperty('elevation', elevation, defaultValue: null));
    properties.add(DoubleProperty('focusElevation', focusElevation, defaultValue: null));
    properties.add(DoubleProperty('hoverElevation', hoverElevation, defaultValue: null));
    properties.add(DoubleProperty('disabledElevation', disabledElevation, defaultValue: null));
    properties.add(DoubleProperty('highlightElevation', highlightElevation, defaultValue: null));
    properties.add(DiagnosticsProperty<ShapeBorder>('shape', shape, defaultValue: null));
    properties.add(DiagnosticsProperty<bool>('enableFeedback', enableFeedback, defaultValue: null));
    properties.add(DoubleProperty('iconSize', iconSize, defaultValue: null));
    properties.add(
      DiagnosticsProperty<BoxConstraints>('sizeConstraints', sizeConstraints, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<BoxConstraints>(
        'smallSizeConstraints',
        smallSizeConstraints,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<BoxConstraints>(
        'mediumSizeConstraints',
        mediumSizeConstraints,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<BoxConstraints>(
        'largeSizeConstraints',
        largeSizeConstraints,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<BoxConstraints>(
        'extendedSizeConstraints',
        extendedSizeConstraints,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('extendedIconLabelSpacing', extendedIconLabelSpacing, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<EdgeInsetsGeometry>(
        'extendedPadding',
        extendedPadding,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>('extendedTextStyle', extendedTextStyle, defaultValue: null),
    );
    properties.add(
      EnumProperty<FloatingActionButtonSizeVariant>(
        'extendedSizeVariant',
        extendedSizeVariant,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<MouseCursor?>>(
        'mouseCursor',
        mouseCursor,
        defaultValue: null,
      ),
    );
    properties.add(EnumProperty<StyleVariant>('variant', variant, defaultValue: null));
  }
}

/// An inherited widget that defines the configuration for
/// [FloatingActionButton]s in this widget's subtree.
///
/// Values specified here are used for [FloatingActionButton] properties that are not
/// given an explicit non-null value.
class FloatingActionButtonTheme extends InheritedTheme {
  /// Creates a floating action button theme that controls the configurations for
  /// [FloatingActionButton]s in its widget subtree.
  const FloatingActionButtonTheme({super.key, required this.data, required super.child});

  /// The properties for descendant [FloatingActionButton] widgets.
  final FloatingActionButtonThemeData data;

  /// The closest instance of this class's [data] value that encloses the given
  /// context.
  ///
  /// If there is no ancestor, it returns [ThemeData.floatingActionButtonTheme]. Applications
  /// can assume that the returned value will not be null.
  ///
  /// The returned [FloatingActionButtonThemeData.variant] is the value
  /// specified by that theme, which can be null even when an ancestor
  /// specifies a variant. Use [variantOf] to get the variant that applies at
  /// the given [context].
  ///
  /// Typical usage is as follows:
  ///
  /// ```dart
  /// FloatingActionButtonThemeData theme = FloatingActionButtonTheme.of(context);
  /// ```
  static FloatingActionButtonThemeData of(BuildContext context) {
    final FloatingActionButtonTheme? fabTheme = context
        .dependOnInheritedWidgetOfExactType<FloatingActionButtonTheme>();
    return fabTheme?.data ?? Theme.of(context).floatingActionButtonTheme;
  }

  /// Returns the [StyleVariant] that [FloatingActionButton]s use at the given
  /// [context].
  ///
  /// The closest enclosing [FloatingActionButtonTheme] whose
  /// [FloatingActionButtonThemeData.variant] is non-null determines the
  /// variant, so a [FloatingActionButtonTheme] that doesn't specify a variant
  /// inherits it from its ancestors. If none of the enclosing
  /// [FloatingActionButtonTheme]s specify a variant, the variant of
  /// [ThemeData.floatingActionButtonTheme] is used. If that is also null,
  /// [StyleVariant.material3] is returned.
  ///
  /// Typical usage is as follows:
  ///
  /// ```dart
  /// final StyleVariant variant = FloatingActionButtonTheme.variantOf(context);
  /// ```
  static StyleVariant variantOf(BuildContext context) {
    return resolveStyleVariant<FloatingActionButtonTheme>(
      context,
      inheritedComponentVariant: (FloatingActionButtonTheme theme) => theme.data.variant,
      themeDataComponentVariant: (ThemeData theme) => theme.floatingActionButtonTheme.variant,
    );
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return FloatingActionButtonTheme(data: data, child: child);
  }

  @override
  bool updateShouldNotify(FloatingActionButtonTheme oldWidget) => data != oldWidget.data;
}
