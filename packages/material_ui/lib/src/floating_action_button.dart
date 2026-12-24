// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'elevated_button.dart';
/// @docImport 'ink_well.dart';
/// @docImport 'material.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'button.dart';
import 'button_style.dart';
import 'button_style_button.dart';
import 'color_scheme.dart';
import 'colors.dart';
import 'constants.dart';
import 'floating_action_button_theme.dart';
import 'ink_well.dart';
import 'scaffold.dart';
import 'text_theme.dart';
import 'theme.dart';
import 'theme_data.dart';
import 'tooltip.dart';

part 'generated/fab_defaults_m3.g.dart';
part 'generated/fab_defaults_m3e.g.dart';

class _DefaultHeroTag {
  const _DefaultHeroTag();
  @override
  String toString() => '<default FloatingActionButton tag>';
}

enum _FloatingActionButtonType { regular, small, medium, large, extended }

/// A Material Design floating action button.
///
/// A floating action button is a circular icon button that hovers over content
/// to promote a primary action in the application. Floating action buttons are
/// most commonly used in the [Scaffold.floatingActionButton] field.
///
/// Learn more about [FloatingActionButton] on the [Flutter YouTube channel](https://www.youtube.com/watch?v=2uaoEDOgk_I).
///
/// Use at most a single floating action button per screen. Floating action
/// buttons should be used for positive actions such as "create", "share", or
/// "navigate". (If more than one floating action button is used within a
/// [Route], then make sure that each button has a unique [heroTag], otherwise
/// an exception will be thrown.)
///
/// If the [onPressed] callback is null, then the button will be disabled and
/// will not react to touch. It is highly discouraged to disable a floating
/// action button as there is no indication to the user that the button is
/// disabled. Consider changing the [backgroundColor] if disabling the floating
/// action button.
///
/// <callout-box>
///
/// This example shows a [FloatingActionButton] in its usual position within a
/// [Scaffold]. Pressing the button cycles it through a few variations in its
/// [foregroundColor], [backgroundColor], and [shape]. The button automatically
/// animates its segue from one set of visual parameters to another.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/floating_action_button/floating_action_button.0.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This sample shows the Material 3 and Material 3 Expressive
/// [FloatingActionButton] sizes, including [FloatingActionButton.medium],
/// which is new in Material 3 Expressive, as described in:
/// https://m3.material.io/components/floating-action-button/overview.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/floating_action_button/floating_action_button.1.dart#body}
///
/// </callout-box>
///
/// ## Material 3 Expressive
///
/// To use the Material 3 Expressive style, set
/// [FloatingActionButtonThemeData.variant] to
/// [StyleVariant.material3Expressive].
/// [FloatingActionButton.medium] always uses the Material 3 Expressive style.
/// In Material 3 Expressive, use [FloatingActionButton.extendedSizeVariant] to
/// choose the size of an extended floating action button.
///
/// Material 3 Expressive floating action buttons have six color styles. To use
/// one, set [backgroundColor] and [foregroundColor] to its pair of
/// [ColorScheme] colors:
///
///  * Primary container (the default): [ColorScheme.primaryContainer] and
///    [ColorScheme.onPrimaryContainer].
///  * Secondary container: [ColorScheme.secondaryContainer] and
///    [ColorScheme.onSecondaryContainer].
///  * Tertiary container: [ColorScheme.tertiaryContainer] and
///    [ColorScheme.onTertiaryContainer].
///  * Primary: [ColorScheme.primary] and [ColorScheme.onPrimary].
///  * Secondary: [ColorScheme.secondary] and [ColorScheme.onSecondary].
///  * Tertiary: [ColorScheme.tertiary] and [ColorScheme.onTertiary].
///
/// The surface color style is no longer recommended in Material 3 Expressive.
///
/// <callout-box>
///
/// This sample compares the Material 3 and Material 3 Expressive
/// [FloatingActionButton] color styles, as described in:
/// https://m3.material.io/components/floating-action-button/overview.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/floating_action_button/floating_action_button.2.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This sample shows the Material 3 Expressive extended floating action button
/// sizes, chosen with [FloatingActionButton.extendedSizeVariant], and the
/// Material 3 extended floating action button. Turning off "Extended" hides
/// the labels, as described in:
/// https://m3.material.io/components/extended-fab/overview.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/floating_action_button/floating_action_button.3.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * [Scaffold], in which floating action buttons typically live.
///  * [ElevatedButton], a filled button with a shadow.
///  * <https://material.io/design/components/buttons-floating-action-button.html>
///  * <https://m3.material.io/components/floating-action-button>
class FloatingActionButton extends StatelessWidget {
  /// Creates a circular floating action button.
  ///
  /// If you are building an app for Material 3 Expressive,
  /// [FloatingActionButton.medium] is the recommended size for compact and
  /// medium windows. See the
  /// [floating action button guidelines](https://m3.material.io/components/floating-action-button/guidelines).
  ///
  /// The [elevation], [highlightElevation], and [disabledElevation] parameters,
  /// if specified, must be non-negative.
  const FloatingActionButton({
    super.key,
    this.child,
    this.tooltip,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.heroTag = const _DefaultHeroTag(),
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    required this.onPressed,
    this.mouseCursor,
    this.mini = false,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.isExtended = false,
    this.enableFeedback,
  }) : assert(elevation == null || elevation >= 0.0),
       assert(focusElevation == null || focusElevation >= 0.0),
       assert(hoverElevation == null || hoverElevation >= 0.0),
       assert(highlightElevation == null || highlightElevation >= 0.0),
       assert(disabledElevation == null || disabledElevation >= 0.0),
       _floatingActionButtonType = mini
           ? _FloatingActionButtonType.small
           : _FloatingActionButtonType.regular,
       _extendedLabel = null,
       extendedIconLabelSpacing = null,
       extendedPadding = null,
       extendedTextStyle = null,
       extendedSizeVariant = null;

  /// Creates a small circular floating action button.
  ///
  /// Small floating action buttons are 40.0 by 40.0 logical pixels. They're
  /// smaller than a small [FloatingActionButton.extended], which is 56.0
  /// logical pixels tall, the same height as the default
  /// [FloatingActionButton].
  ///
  /// In Material 3 Expressive, the small floating action button is no longer
  /// recommended. Use a larger size, such as [FloatingActionButton.medium],
  /// instead. See the
  /// [floating action button guidelines](https://m3.material.io/components/floating-action-button/guidelines).
  ///
  /// This constructor overrides the default size constraints of the floating
  /// action button.
  ///
  /// The [elevation], [focusElevation], [hoverElevation], [highlightElevation],
  /// and [disabledElevation] parameters, if specified, must be non-negative.
  const FloatingActionButton.small({
    super.key,
    this.child,
    this.tooltip,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.heroTag = const _DefaultHeroTag(),
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    required this.onPressed,
    this.mouseCursor,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.enableFeedback,
  }) : assert(elevation == null || elevation >= 0.0),
       assert(focusElevation == null || focusElevation >= 0.0),
       assert(hoverElevation == null || hoverElevation >= 0.0),
       assert(highlightElevation == null || highlightElevation >= 0.0),
       assert(disabledElevation == null || disabledElevation >= 0.0),
       _floatingActionButtonType = _FloatingActionButtonType.small,
       mini = true,
       isExtended = false,
       _extendedLabel = null,
       extendedIconLabelSpacing = null,
       extendedPadding = null,
       extendedTextStyle = null,
       extendedSizeVariant = null;

  /// Creates a medium circular floating action button.
  ///
  /// Medium floating action buttons are 80.0 by 80.0 logical pixels. This is
  /// the recommended size for compact and medium windows. See the
  /// [floating action button guidelines](https://m3.material.io/components/floating-action-button/guidelines).
  ///
  /// This is a Material 3 Expressive constructor. It always uses the Material 3
  /// Expressive style, even when [FloatingActionButtonThemeData.variant] isn't
  /// [StyleVariant.material3Expressive] or [ThemeData.useMaterial3] is false.
  ///
  /// This constructor overrides the default size constraints of the floating
  /// action button. Use [FloatingActionButtonThemeData.mediumSizeConstraints]
  /// to override its size from a theme.
  ///
  /// The [elevation], [focusElevation], [hoverElevation], [highlightElevation],
  /// and [disabledElevation] parameters, if specified, must be non-negative.
  const FloatingActionButton.medium({
    super.key,
    this.child,
    this.tooltip,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.heroTag = const _DefaultHeroTag(),
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    required this.onPressed,
    this.mouseCursor,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.enableFeedback,
  }) : assert(elevation == null || elevation >= 0.0),
       assert(focusElevation == null || focusElevation >= 0.0),
       assert(hoverElevation == null || hoverElevation >= 0.0),
       assert(highlightElevation == null || highlightElevation >= 0.0),
       assert(disabledElevation == null || disabledElevation >= 0.0),
       _floatingActionButtonType = _FloatingActionButtonType.medium,
       mini = false,
       isExtended = false,
       _extendedLabel = null,
       extendedIconLabelSpacing = null,
       extendedPadding = null,
       extendedTextStyle = null,
       extendedSizeVariant = null;

  /// Creates a large circular floating action button.
  ///
  /// This constructor overrides the default size constraints of the floating
  /// action button.
  ///
  /// The [elevation], [focusElevation], [hoverElevation], [highlightElevation],
  /// and [disabledElevation] parameters, if specified, must be non-negative.
  const FloatingActionButton.large({
    super.key,
    this.child,
    this.tooltip,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.heroTag = const _DefaultHeroTag(),
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    required this.onPressed,
    this.mouseCursor,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.enableFeedback,
  }) : assert(elevation == null || elevation >= 0.0),
       assert(focusElevation == null || focusElevation >= 0.0),
       assert(hoverElevation == null || hoverElevation >= 0.0),
       assert(highlightElevation == null || highlightElevation >= 0.0),
       assert(disabledElevation == null || disabledElevation >= 0.0),
       _floatingActionButtonType = _FloatingActionButtonType.large,
       mini = false,
       isExtended = false,
       _extendedLabel = null,
       extendedIconLabelSpacing = null,
       extendedPadding = null,
       extendedTextStyle = null,
       extendedSizeVariant = null;

  /// Creates a wider [StadiumBorder]-shaped floating action button with
  /// an optional [icon] and a [label].
  ///
  /// In Material 3 Expressive, extended floating action buttons come in three
  /// sizes: small (the default), medium and large. Use [extendedSizeVariant]
  /// to choose one. The small extended floating action button is the same
  /// height as the default [FloatingActionButton]. See the
  /// [extended floating action button guidelines](https://m3.material.io/components/extended-fab/guidelines).
  ///
  /// The [elevation], [highlightElevation], and [disabledElevation] parameters,
  /// if specified, must be non-negative.
  ///
  /// See also:
  ///  * <https://m3.material.io/components/extended-fab>
  const FloatingActionButton.extended({
    super.key,
    this.tooltip,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.heroTag = const _DefaultHeroTag(),
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.splashColor,
    this.highlightElevation,
    this.disabledElevation,
    required this.onPressed,
    this.mouseCursor,
    this.shape,
    this.isExtended = true,
    this.materialTapTargetSize,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.extendedIconLabelSpacing,
    this.extendedPadding,
    this.extendedTextStyle,
    this.extendedSizeVariant,
    Widget? icon,
    required Widget label,
    this.enableFeedback,
  }) : assert(elevation == null || elevation >= 0.0),
       assert(focusElevation == null || focusElevation >= 0.0),
       assert(hoverElevation == null || hoverElevation >= 0.0),
       assert(highlightElevation == null || highlightElevation >= 0.0),
       assert(disabledElevation == null || disabledElevation >= 0.0),
       mini = false,
       _floatingActionButtonType = _FloatingActionButtonType.extended,
       child = icon,
       _extendedLabel = label;

  /// The widget below this widget in the tree.
  ///
  /// Typically an [Icon].
  final Widget? child;

  /// Text that describes the action that will occur when the button is pressed.
  ///
  /// This text is displayed when the user long-presses on the button and is
  /// used for accessibility.
  final String? tooltip;

  /// The default foreground color for icons and text within the button.
  ///
  /// If this property is null, then the ambient
  /// [FloatingActionButtonThemeData.foregroundColor] is used. If that property is also
  /// null, then the [ColorScheme.onPrimaryContainer] color of [ThemeData.colorScheme]
  /// is used. If [ThemeData.useMaterial3] is set to false, then the
  /// [ColorScheme.onSecondary] color of [ThemeData.colorScheme] is used.
  ///
  /// In Material 3 Expressive, the default [splashColor], [focusColor], and
  /// [hoverColor] are derived from this color.
  final Color? foregroundColor;

  /// The button's background color.
  ///
  /// If this property is null, then the ambient
  /// [FloatingActionButtonThemeData.backgroundColor] is used. If that property is also
  /// null, then the [ColorScheme.primaryContainer] color of [ThemeData.colorScheme]
  /// is used. If [ThemeData.useMaterial3] is set to false, then the
  /// [ColorScheme.secondary] color of [ThemeData.colorScheme] is used.
  final Color? backgroundColor;

  /// The color to use for filling the button when the button has input focus.
  ///
  /// In Material3, defaults to [ColorScheme.onPrimaryContainer] with opacity 0.1.
  /// In Material 2, it defaults to [ThemeData.focusColor] for the current theme.
  /// In Material 3 Expressive, defaults to the effective [foregroundColor] with
  /// opacity 0.1.
  final Color? focusColor;

  /// The color to use for filling the button when the button has a pointer
  /// hovering over it.
  ///
  /// Defaults to [ThemeData.hoverColor] for the current theme in Material 2. In
  /// Material 3, defaults to [ColorScheme.onPrimaryContainer] with opacity 0.08.
  /// In Material 3 Expressive, defaults to the effective [foregroundColor] with
  /// opacity 0.08.
  final Color? hoverColor;

  /// The splash color for this [FloatingActionButton]'s [InkWell].
  ///
  /// If null, [FloatingActionButtonThemeData.splashColor] is used, if that is
  /// null, [ThemeData.splashColor] is used in Material 2; [ColorScheme.onPrimaryContainer]
  /// with opacity 0.1 is used in Material 3. In Material 3 Expressive, the
  /// effective [foregroundColor] with opacity 0.1 is used.
  final Color? splashColor;

  /// The tag to apply to the button's [Hero] widget.
  ///
  /// Defaults to a tag that matches other floating action buttons.
  ///
  /// Set this to null explicitly if you don't want the floating action button to
  /// have a hero tag.
  ///
  /// If this is not explicitly set, then there can only be one
  /// [FloatingActionButton] per route (that is, per screen), since otherwise
  /// there would be a tag conflict (multiple heroes on one route can't have the
  /// same tag). The Material Design specification recommends only using one
  /// floating action button per screen.
  final Object? heroTag;

  /// The callback that is called when the button is tapped or otherwise activated.
  ///
  /// If this is set to null, the button will be disabled.
  final VoidCallback? onPressed;

  /// {@macro material_ui.RawMaterialButton.mouseCursor}
  ///
  /// If this property is null, [FloatingActionButtonThemeData.mouseCursor] is used.
  /// If that is null, [WidgetStateMouseCursor.adaptiveClickable] will be used.
  final MouseCursor? mouseCursor;

  /// The z-coordinate at which to place this button relative to its parent.
  ///
  /// This controls the size of the shadow below the floating action button.
  ///
  /// Defaults to 6, the appropriate elevation for floating action buttons. The
  /// value is always non-negative.
  ///
  /// See also:
  ///
  ///  * [highlightElevation], the elevation when the button is pressed.
  ///  * [disabledElevation], the elevation when the button is disabled.
  final double? elevation;

  /// The z-coordinate at which to place this button relative to its parent when
  /// the button has the input focus.
  ///
  /// This controls the size of the shadow below the floating action button.
  ///
  /// Defaults to 6, the appropriate elevation for floating action buttons
  /// while they have focus. The value is always non-negative.
  ///
  /// See also:
  ///
  ///  * [elevation], the default elevation.
  ///  * [highlightElevation], the elevation when the button is pressed.
  ///  * [disabledElevation], the elevation when the button is disabled.
  final double? focusElevation;

  /// The z-coordinate at which to place this button relative to its parent when
  /// the button is enabled and has a pointer hovering over it.
  ///
  /// This controls the size of the shadow below the floating action button.
  ///
  /// Defaults to 8, the appropriate elevation for floating action buttons while
  /// they have a pointer hovering over them. The value is always non-negative.
  ///
  /// See also:
  ///
  ///  * [elevation], the default elevation.
  ///  * [highlightElevation], the elevation when the button is pressed.
  ///  * [disabledElevation], the elevation when the button is disabled.
  final double? hoverElevation;

  /// The z-coordinate at which to place this button relative to its parent when
  /// the user is touching the button.
  ///
  /// This controls the size of the shadow below the floating action button.
  ///
  /// In Material 3 and Material 3 Expressive, defaults to 6. In Material 2,
  /// defaults to 12. The value is always non-negative.
  ///
  /// See also:
  ///
  ///  * [elevation], the default elevation.
  final double? highlightElevation;

  /// The z-coordinate at which to place this button when the button is disabled
  /// ([onPressed] is null).
  ///
  /// This controls the size of the shadow below the floating action button.
  ///
  /// Defaults to the same value as [elevation]. Setting this to zero makes the
  /// floating action button work similar to an [ElevatedButton] but the titular
  /// "floating" effect is lost. The value is always non-negative.
  ///
  /// See also:
  ///
  ///  * [elevation], the default elevation.
  ///  * [highlightElevation], the elevation when the button is pressed.
  final double? disabledElevation;

  /// Controls the size of this button.
  ///
  /// By default, floating action buttons are non-mini and have a height and
  /// width of 56.0 logical pixels. Mini floating action buttons have a height
  /// and width of 40.0 logical pixels with a layout width and height of 48.0
  /// logical pixels. (The extra 4 pixels of padding on each side are added as a
  /// result of the floating action button having [MaterialTapTargetSize.padded]
  /// set on the underlying [RawMaterialButton.materialTapTargetSize].)
  final bool mini;

  /// The shape of the button's [Material].
  ///
  /// The button's highlight and splash are clipped to this shape. If the
  /// button has an elevation, then its drop shadow is defined by this
  /// shape as well.
  ///
  /// In Material 3 Expressive, this must be an [OutlinedBorder].
  final ShapeBorder? shape;

  /// {@macro cupertino_ui.Material.clipBehavior}
  ///
  /// Defaults to [Clip.none].
  final Clip clipBehavior;

  /// True if this is an "extended" floating action button.
  ///
  /// Typically "extended" buttons have a [StadiumBorder] [shape]
  /// and have been created with the [FloatingActionButton.extended]
  /// constructor.
  ///
  /// The [Scaffold] animates the appearance of ordinary floating
  /// action buttons with scale and rotation transitions. Extended
  /// floating action buttons are scaled and faded in.
  final bool isExtended;

  /// {@macro flutter.widgets.Focus.focusNode}
  final FocusNode? focusNode;

  /// {@macro flutter.widgets.Focus.autofocus}
  final bool autofocus;

  /// Configures the minimum size of the tap target.
  ///
  /// Defaults to [ThemeData.materialTapTargetSize].
  ///
  /// See also:
  ///
  ///  * [MaterialTapTargetSize], for a description of how this affects tap targets.
  final MaterialTapTargetSize? materialTapTargetSize;

  /// Whether detected gestures should provide acoustic and/or haptic feedback.
  ///
  /// For example, on Android a tap will produce a clicking sound and a
  /// long-press will produce a short vibration, when feedback is enabled.
  ///
  /// If null, [FloatingActionButtonThemeData.enableFeedback] is used.
  /// If both are null, then default value is true.
  ///
  /// See also:
  ///
  ///  * [Feedback] for providing platform-specific feedback to certain actions.
  final bool? enableFeedback;

  /// The spacing between the icon and the label for an extended
  /// [FloatingActionButton].
  ///
  /// If null, [FloatingActionButtonThemeData.extendedIconLabelSpacing] is used.
  /// If that is also null, the default is used:
  ///
  ///  * In Material 2 and Material 3, the default is 8.0.
  ///  * In Material 3 Expressive, the default depends on
  ///    [extendedSizeVariant]: 8.0 for small, 12.0 for medium, and 16.0 for
  ///    large.
  final double? extendedIconLabelSpacing;

  /// The padding for an extended [FloatingActionButton]'s content.
  ///
  /// If null, [FloatingActionButtonThemeData.extendedPadding] is used. If that
  /// is also null, the default is used:
  ///
  ///  * In Material 2 and Material 3, the default is
  ///    `EdgeInsetsDirectional.only(start: 16.0, end: 20.0)` if an icon is
  ///    provided, and `EdgeInsetsDirectional.only(start: 20.0, end: 20.0)` if
  ///    not.
  ///  * In Material 3 Expressive, the default depends on
  ///    [extendedSizeVariant]: 16.0 on each side for small, 26.0 on each side
  ///    for medium, and 28.0 on each side for large.
  final EdgeInsetsGeometry? extendedPadding;

  /// The text style for an extended [FloatingActionButton]'s label.
  ///
  /// If null, [FloatingActionButtonThemeData.extendedTextStyle] is used. If
  /// that is also null, the default is used:
  ///
  ///  * In Material 2, [TextTheme.labelLarge] with a letter spacing of 1.2.
  ///  * In Material 3, [TextTheme.labelLarge].
  ///  * In Material 3 Expressive, the default depends on [extendedSizeVariant]:
  ///    [TextTheme.titleMedium] for small, [TextTheme.titleLarge] for medium,
  ///    and [TextTheme.headlineSmall] for large.
  final TextStyle? extendedTextStyle;

  /// The Material 3 Expressive size of this extended floating action button.
  ///
  /// If null, [FloatingActionButtonThemeData.extendedSizeVariant] is used. If
  /// that is also null, [FloatingActionButtonSizeVariant.small] is used.
  ///
  /// This is only used when the floating action button is using
  /// [StyleVariant.material3Expressive]. Otherwise, it's ignored. It's always
  /// null for floating action buttons that aren't extended.
  final FloatingActionButtonSizeVariant? extendedSizeVariant;

  final _FloatingActionButtonType _floatingActionButtonType;

  final Widget? _extendedLabel;

  @override
  Widget build(BuildContext context) {
    final bool useMaterial3Expressive =
        _floatingActionButtonType == _FloatingActionButtonType.medium ||
        (Theme.of(context).useMaterial3 &&
            FloatingActionButtonTheme.variantOf(context) == StyleVariant.material3Expressive);
    Widget result = useMaterial3Expressive
        ? _buildMaterial3Expressive(context)
        : _buildRawMaterialButton(context);

    if (tooltip != null) {
      result = Tooltip(message: tooltip, child: result);
    }

    if (heroTag != null) {
      result = Hero(tag: heroTag!, child: result);
    }

    return MergeSemantics(child: result);
  }

  Widget _buildMaterial3Expressive(BuildContext context) {
    assert(
      shape == null || shape is OutlinedBorder,
      'In Material 3 Expressive, FloatingActionButton.shape must be an OutlinedBorder.',
    );
    final FloatingActionButtonThemeData floatingActionButtonTheme = FloatingActionButtonTheme.of(
      context,
    );
    final isExtendedType = _floatingActionButtonType == _FloatingActionButtonType.extended;
    final FloatingActionButtonSizeVariant extendedSize =
        extendedSizeVariant ??
        floatingActionButtonTheme.extendedSizeVariant ??
        FloatingActionButtonSizeVariant.small;
    Widget? resolvedChild = child;
    if (isExtendedType) {
      final double iconLabelSpacing =
          extendedIconLabelSpacing ??
          floatingActionButtonTheme.extendedIconLabelSpacing ??
          _FABDefaultsM3E.extendedIconLabelSpacingOf(extendedSize);
      resolvedChild = _ChildOverflowBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ?child,
            if (child != null && isExtended) SizedBox(width: iconLabelSpacing),
            if (isExtended) _extendedLabel!,
          ],
        ),
      );
    }
    return _FloatingActionButtonM3E(
      type: _floatingActionButtonType,
      extendedSize: extendedSize,
      foregroundColor: foregroundColor,
      onPressed: onPressed,
      style: _styleM3E(
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
        focusColor: focusColor,
        hoverColor: hoverColor,
        splashColor: splashColor,
        elevation: elevation,
        focusElevation: focusElevation,
        hoverElevation: hoverElevation,
        highlightElevation: highlightElevation,
        // As in Material 3, a disabledElevation from the theme takes precedence
        // over the widget's elevation.
        disabledElevation:
            disabledElevation ??
            (floatingActionButtonTheme.disabledElevation == null ? elevation : null),
        shape: shape,
        padding: isExtendedType ? extendedPadding : null,
        textStyle: isExtendedType ? extendedTextStyle : null,
        mouseCursor: mouseCursor == null
            ? null
            : WidgetStateProperty.resolveWith(
                (Set<WidgetState> states) =>
                    WidgetStateProperty.resolveAs<MouseCursor?>(mouseCursor, states),
              ),
        tapTargetSize: materialTapTargetSize,
        enableFeedback: enableFeedback,
      ),
      focusNode: focusNode,
      autofocus: autofocus,
      clipBehavior: clipBehavior,
      child: resolvedChild,
    );
  }

  Widget _buildRawMaterialButton(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final FloatingActionButtonThemeData floatingActionButtonTheme = FloatingActionButtonTheme.of(
      context,
    );
    final FloatingActionButtonThemeData defaults = theme.useMaterial3
        ? _FABDefaultsM3(context, _floatingActionButtonType, child != null)
        : _FABDefaultsM2(context, _floatingActionButtonType, child != null);

    final Color foregroundColor =
        this.foregroundColor ??
        floatingActionButtonTheme.foregroundColor ??
        defaults.foregroundColor!;
    final Color backgroundColor =
        this.backgroundColor ??
        floatingActionButtonTheme.backgroundColor ??
        defaults.backgroundColor!;
    final Color focusColor =
        this.focusColor ?? floatingActionButtonTheme.focusColor ?? defaults.focusColor!;
    final Color hoverColor =
        this.hoverColor ?? floatingActionButtonTheme.hoverColor ?? defaults.hoverColor!;
    final Color splashColor =
        this.splashColor ?? floatingActionButtonTheme.splashColor ?? defaults.splashColor!;
    final double elevation =
        this.elevation ?? floatingActionButtonTheme.elevation ?? defaults.elevation!;
    final double focusElevation =
        this.focusElevation ?? floatingActionButtonTheme.focusElevation ?? defaults.focusElevation!;
    final double hoverElevation =
        this.hoverElevation ?? floatingActionButtonTheme.hoverElevation ?? defaults.hoverElevation!;
    final double disabledElevation =
        this.disabledElevation ??
        floatingActionButtonTheme.disabledElevation ??
        defaults.disabledElevation ??
        elevation;
    final double highlightElevation =
        this.highlightElevation ??
        floatingActionButtonTheme.highlightElevation ??
        defaults.highlightElevation!;
    final MaterialTapTargetSize materialTapTargetSize =
        this.materialTapTargetSize ?? theme.materialTapTargetSize;
    final bool enableFeedback =
        this.enableFeedback ?? floatingActionButtonTheme.enableFeedback ?? defaults.enableFeedback!;
    final double iconSize = floatingActionButtonTheme.iconSize ?? defaults.iconSize!;
    final TextStyle extendedTextStyle =
        (this.extendedTextStyle ??
                floatingActionButtonTheme.extendedTextStyle ??
                defaults.extendedTextStyle!)
            .copyWith(color: foregroundColor);
    final ShapeBorder shape = this.shape ?? floatingActionButtonTheme.shape ?? defaults.shape!;

    BoxConstraints sizeConstraints;
    Widget? resolvedChild = child != null
        ? IconTheme.merge(
            data: IconThemeData(size: iconSize),
            child: child!,
          )
        : child;
    switch (_floatingActionButtonType) {
      case _FloatingActionButtonType.regular:
        sizeConstraints = floatingActionButtonTheme.sizeConstraints ?? defaults.sizeConstraints!;
      case _FloatingActionButtonType.small:
        sizeConstraints =
            floatingActionButtonTheme.smallSizeConstraints ?? defaults.smallSizeConstraints!;
      case _FloatingActionButtonType.medium:
        // FloatingActionButton.medium always uses _buildMaterial3Expressive, so
        // this is never reached.
        throw StateError(
          'FloatingActionButton.medium always uses the Material 3 Expressive style.',
        );
      case _FloatingActionButtonType.large:
        sizeConstraints =
            floatingActionButtonTheme.largeSizeConstraints ?? defaults.largeSizeConstraints!;
      case _FloatingActionButtonType.extended:
        sizeConstraints =
            floatingActionButtonTheme.extendedSizeConstraints ?? defaults.extendedSizeConstraints!;
        final double iconLabelSpacing =
            extendedIconLabelSpacing ?? floatingActionButtonTheme.extendedIconLabelSpacing ?? 8.0;
        final EdgeInsetsGeometry padding =
            extendedPadding ??
            floatingActionButtonTheme.extendedPadding ??
            defaults.extendedPadding!;
        resolvedChild = _ChildOverflowBox(
          child: Padding(
            padding: padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ?child,
                if (child != null && isExtended) SizedBox(width: iconLabelSpacing),
                if (isExtended) _extendedLabel!,
              ],
            ),
          ),
        );
    }

    return RawMaterialButton(
      onPressed: onPressed,
      mouseCursor: _EffectiveMouseCursor(mouseCursor, floatingActionButtonTheme.mouseCursor),
      elevation: elevation,
      focusElevation: focusElevation,
      hoverElevation: hoverElevation,
      highlightElevation: highlightElevation,
      disabledElevation: disabledElevation,
      constraints: sizeConstraints,
      materialTapTargetSize: materialTapTargetSize,
      fillColor: backgroundColor,
      focusColor: focusColor,
      hoverColor: hoverColor,
      splashColor: splashColor,
      textStyle: extendedTextStyle,
      shape: shape,
      clipBehavior: clipBehavior,
      focusNode: focusNode,
      autofocus: autofocus,
      enableFeedback: enableFeedback,
      child: resolvedChild,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(ObjectFlagProperty<VoidCallback>('onPressed', onPressed, ifNull: 'disabled'));
    properties.add(StringProperty('tooltip', tooltip, defaultValue: null));
    properties.add(ColorProperty('foregroundColor', foregroundColor, defaultValue: null));
    properties.add(ColorProperty('backgroundColor', backgroundColor, defaultValue: null));
    properties.add(ColorProperty('focusColor', focusColor, defaultValue: null));
    properties.add(ColorProperty('hoverColor', hoverColor, defaultValue: null));
    properties.add(ColorProperty('splashColor', splashColor, defaultValue: null));
    properties.add(ObjectFlagProperty<Object>('heroTag', heroTag, ifPresent: 'hero'));
    properties.add(DoubleProperty('elevation', elevation, defaultValue: null));
    properties.add(DoubleProperty('focusElevation', focusElevation, defaultValue: null));
    properties.add(DoubleProperty('hoverElevation', hoverElevation, defaultValue: null));
    properties.add(DoubleProperty('highlightElevation', highlightElevation, defaultValue: null));
    properties.add(DoubleProperty('disabledElevation', disabledElevation, defaultValue: null));
    properties.add(DiagnosticsProperty<ShapeBorder>('shape', shape, defaultValue: null));
    properties.add(DiagnosticsProperty<FocusNode>('focusNode', focusNode, defaultValue: null));
    properties.add(FlagProperty('isExtended', value: isExtended, ifTrue: 'extended'));
    properties.add(
      EnumProperty<FloatingActionButtonSizeVariant>(
        'extendedSizeVariant',
        extendedSizeVariant,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<MaterialTapTargetSize>(
        'materialTapTargetSize',
        materialTapTargetSize,
        defaultValue: null,
      ),
    );
  }
}

// Converts the flat floating action button properties, which are used by the
// widget and by FloatingActionButtonThemeData, into a ButtonStyle for
// _FloatingActionButtonM3E.
ButtonStyle _styleM3E({
  Color? foregroundColor,
  Color? backgroundColor,
  Color? focusColor,
  Color? hoverColor,
  Color? splashColor,
  double? elevation,
  double? focusElevation,
  double? hoverElevation,
  double? highlightElevation,
  double? disabledElevation,
  ShapeBorder? shape,
  double? iconSize,
  BoxConstraints? sizeConstraints,
  EdgeInsetsGeometry? padding,
  TextStyle? textStyle,
  WidgetStateProperty<MouseCursor?>? mouseCursor,
  MaterialTapTargetSize? tapTargetSize,
  bool? enableFeedback,
}) {
  final bool hasOverlayColor = focusColor != null || hoverColor != null || splashColor != null;
  final bool hasElevation =
      elevation != null ||
      focusElevation != null ||
      hoverElevation != null ||
      highlightElevation != null ||
      disabledElevation != null;
  return ButtonStyle(
    backgroundColor: ButtonStyleButton.allOrNull<Color>(backgroundColor),
    foregroundColor: foregroundColor == null
        ? null
        : WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                WidgetStateProperty.resolveAs<Color?>(foregroundColor, states),
          ),
    overlayColor: hasOverlayColor
        ? WidgetStateProperty.resolveWith((Set<WidgetState> states) {
            if (states.contains(WidgetState.pressed)) {
              return splashColor;
            }
            if (states.contains(WidgetState.hovered)) {
              return hoverColor;
            }
            if (states.contains(WidgetState.focused)) {
              return focusColor;
            }
            return null;
          })
        : null,
    elevation: hasElevation
        ? WidgetStateProperty.resolveWith((Set<WidgetState> states) {
            if (states.contains(WidgetState.disabled)) {
              return disabledElevation;
            }
            if (states.contains(WidgetState.pressed)) {
              return highlightElevation;
            }
            if (states.contains(WidgetState.hovered)) {
              return hoverElevation;
            }
            if (states.contains(WidgetState.focused)) {
              return focusElevation;
            }
            return elevation;
          })
        : null,
    shape: shape is OutlinedBorder
        ? WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                WidgetStateProperty.resolveAs<OutlinedBorder?>(shape, states),
          )
        : null,
    iconSize: ButtonStyleButton.allOrNull<double>(iconSize),
    minimumSize: ButtonStyleButton.allOrNull<Size>(sizeConstraints?.smallest),
    maximumSize: ButtonStyleButton.allOrNull<Size>(sizeConstraints?.biggest),
    padding: ButtonStyleButton.allOrNull<EdgeInsetsGeometry>(padding),
    textStyle: ButtonStyleButton.allOrNull<TextStyle>(textStyle),
    mouseCursor: mouseCursor,
    tapTargetSize: tapTargetSize,
    enableFeedback: enableFeedback,
  );
}

// The Material 3 Expressive floating action button.
class _FloatingActionButtonM3E extends ButtonStyleButton {
  const _FloatingActionButtonM3E({
    required this.type,
    required this.extendedSize,
    required this.foregroundColor,
    required super.onPressed,
    required super.style,
    required super.focusNode,
    required super.autofocus,
    required Clip super.clipBehavior,
    required super.child,
  }) : super(onLongPress: null, onHover: null, onFocusChange: null);

  final _FloatingActionButtonType type;

  // The size of an extended floating action button. Not used by other types.
  final FloatingActionButtonSizeVariant extendedSize;

  // The foreground color specified on the FloatingActionButton, which the
  // default state layer colors are derived from.
  final Color? foregroundColor;

  @override
  ButtonStyle defaultStyleOf(BuildContext context) {
    // The default state layer colors are derived from the effective foreground
    // color here, rather than in _styleM3E, so that explicit splashColor,
    // hoverColor, and focusColor values from the theme still take precedence
    // over a foregroundColor specified on the widget.
    return _FABDefaultsM3E(
      context,
      type,
      foregroundColor ?? FloatingActionButtonTheme.of(context).foregroundColor,
      extendedSize,
    );
  }

  @override
  ButtonStyle? themeStyleOf(BuildContext context) {
    final FloatingActionButtonThemeData theme = FloatingActionButtonTheme.of(context);
    assert(
      theme.shape == null || theme.shape is OutlinedBorder,
      'In Material 3 Expressive, FloatingActionButtonThemeData.shape must be an OutlinedBorder.',
    );
    final isExtended = type == _FloatingActionButtonType.extended;
    return _styleM3E(
      foregroundColor: theme.foregroundColor,
      backgroundColor: theme.backgroundColor,
      focusColor: theme.focusColor,
      hoverColor: theme.hoverColor,
      splashColor: theme.splashColor,
      elevation: theme.elevation,
      focusElevation: theme.focusElevation,
      hoverElevation: theme.hoverElevation,
      highlightElevation: theme.highlightElevation,
      disabledElevation: theme.disabledElevation ?? theme.elevation,
      shape: theme.shape,
      iconSize: theme.iconSize,
      sizeConstraints: switch (type) {
        _FloatingActionButtonType.regular => theme.sizeConstraints,
        _FloatingActionButtonType.small => theme.smallSizeConstraints,
        _FloatingActionButtonType.medium => theme.mediumSizeConstraints,
        _FloatingActionButtonType.large => theme.largeSizeConstraints,
        _FloatingActionButtonType.extended => theme.extendedSizeConstraints,
      },
      padding: isExtended ? theme.extendedPadding : null,
      textStyle: isExtended ? theme.extendedTextStyle : null,
      mouseCursor: theme.mouseCursor,
      enableFeedback: theme.enableFeedback,
    );
  }
}

// This WidgetStateProperty is passed along to RawMaterialButton which
// resolves the property against WidgetState.pressed, WidgetState.hovered,
// WidgetState.focused, WidgetState.disabled.
class _EffectiveMouseCursor extends WidgetStateMouseCursor {
  const _EffectiveMouseCursor(this.widgetCursor, this.themeCursor);

  final MouseCursor? widgetCursor;
  final WidgetStateProperty<MouseCursor?>? themeCursor;

  @override
  MouseCursor resolve(Set<WidgetState> states) {
    return WidgetStateProperty.resolveAs<MouseCursor?>(widgetCursor, states) ??
        themeCursor?.resolve(states) ??
        WidgetStateMouseCursor.adaptiveClickable.resolve(states);
  }

  @override
  String get debugDescription => 'WidgetStateMouseCursor(FloatActionButton)';
}

// This widget's size matches its child's size unless its constraints
// force it to be larger or smaller. The child is centered.
//
// Used to encapsulate extended FABs whose size is fixed, using Row
// and MainAxisSize.min, to be as wide as their label and icon.
class _ChildOverflowBox extends SingleChildRenderObjectWidget {
  const _ChildOverflowBox({super.child});

  @override
  _RenderChildOverflowBox createRenderObject(BuildContext context) {
    return _RenderChildOverflowBox(textDirection: Directionality.of(context));
  }

  @override
  void updateRenderObject(BuildContext context, _RenderChildOverflowBox renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderChildOverflowBox extends RenderAligningShiftedBox {
  _RenderChildOverflowBox({super.textDirection}) : super(alignment: Alignment.center);

  @override
  double computeMinIntrinsicWidth(double height) => 0.0;

  @override
  double computeMinIntrinsicHeight(double width) => 0.0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (child != null) {
      final Size childSize = child!.getDryLayout(const BoxConstraints());
      return Size(
        math.max(constraints.minWidth, math.min(constraints.maxWidth, childSize.width)),
        math.max(constraints.minHeight, math.min(constraints.maxHeight, childSize.height)),
      );
    } else {
      return constraints.biggest;
    }
  }

  @override
  void performLayout() {
    final BoxConstraints constraints = this.constraints;
    if (child != null) {
      child!.layout(const BoxConstraints(), parentUsesSize: true);
      size = Size(
        math.max(constraints.minWidth, math.min(constraints.maxWidth, child!.size.width)),
        math.max(constraints.minHeight, math.min(constraints.maxHeight, child!.size.height)),
      );
      alignChild();
    } else {
      size = constraints.biggest;
    }
  }
}

// Hand coded defaults based on Material Design 2.
class _FABDefaultsM2 extends FloatingActionButtonThemeData {
  _FABDefaultsM2(BuildContext context, this.type, this.hasChild)
    : _theme = Theme.of(context),
      _colors = Theme.of(context).colorScheme,
      super(
        elevation: 6,
        focusElevation: 6,
        hoverElevation: 8,
        highlightElevation: 12,
        enableFeedback: true,
        sizeConstraints: const BoxConstraints.tightFor(width: 56.0, height: 56.0),
        smallSizeConstraints: const BoxConstraints.tightFor(width: 40.0, height: 40.0),
        largeSizeConstraints: const BoxConstraints.tightFor(width: 96.0, height: 96.0),
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 48.0),
        extendedIconLabelSpacing: 8.0,
      );

  final _FloatingActionButtonType type;
  final bool hasChild;
  final ThemeData _theme;
  final ColorScheme _colors;

  bool get _isExtended => type == _FloatingActionButtonType.extended;
  bool get _isLarge => type == _FloatingActionButtonType.large;

  @override
  Color? get foregroundColor => _colors.onSecondary;
  @override
  Color? get backgroundColor => _colors.secondary;
  @override
  Color? get focusColor => _theme.focusColor;
  @override
  Color? get hoverColor => _theme.hoverColor;
  @override
  Color? get splashColor => _theme.splashColor;
  @override
  ShapeBorder? get shape => _isExtended ? const StadiumBorder() : const CircleBorder();
  @override
  double? get iconSize => _isLarge ? 36.0 : 24.0;

  @override
  EdgeInsetsGeometry? get extendedPadding =>
      EdgeInsetsDirectional.only(start: hasChild && _isExtended ? 16.0 : 20.0, end: 20.0);
  @override
  TextStyle? get extendedTextStyle => _theme.textTheme.labelLarge!.copyWith(letterSpacing: 1.2);
}
