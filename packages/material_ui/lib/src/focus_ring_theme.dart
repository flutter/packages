// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'color_scheme.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'material.dart';
import 'theme.dart';

// Dimensions from Jetpack Compose Material 3
// RippleDefaults.InsetFocusRingThemeConfiguration
// (compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/Ripple.kt).
const double _kFocusRingOuterInset = 0.0;
const double _kFocusRingOuterWidth = 2.0;
const double _kFocusRingInnerInset = 1.0;
const double _kFocusRingInnerWidth = 3.0;
const double _kFocusRingThickness =
    (_kFocusRingOuterInset + _kFocusRingOuterWidth) >
        (_kFocusRingInnerInset + _kFocusRingInnerWidth)
    ? (_kFocusRingOuterInset + _kFocusRingOuterWidth)
    : (_kFocusRingInnerInset + _kFocusRingInnerWidth);

/// Defines default color values for descendant keyboard focus rings.
///
/// Descendant widgets obtain the current [FocusRingThemeData] object using
/// [FocusRingTheme.of]. Instances of [FocusRingThemeData] can be customized
/// with [FocusRingThemeData.copyWith].
///
/// Individual unset properties fall back per-field across the nearest
/// [FocusRingTheme], [ThemeData.focusRingTheme], and [ColorScheme] defaults.
@immutable
class FocusRingThemeData with Diagnosticable {
  /// Creates a [FocusRingThemeData].
  const FocusRingThemeData({this.outerColor, this.innerColor});

  /// The color of the outer focus ring stroke.
  ///
  /// When null, falls back to [ThemeData.focusRingTheme], then
  /// [ColorScheme.secondary].
  final Color? outerColor;

  /// The color of the inner focus ring stroke.
  ///
  /// When null, falls back to [ThemeData.focusRingTheme], then
  /// [ColorScheme.onSecondary].
  final Color? innerColor;

  /// Creates a copy of this object with the given fields replaced with new values.
  FocusRingThemeData copyWith({Color? outerColor, Color? innerColor}) {
    return FocusRingThemeData(
      outerColor: outerColor ?? this.outerColor,
      innerColor: innerColor ?? this.innerColor,
    );
  }

  /// Linearly interpolates between two [FocusRingThemeData] objects.
  static FocusRingThemeData lerp(FocusRingThemeData? a, FocusRingThemeData? b, double t) {
    if (identical(a, b)) {
      return a ?? const FocusRingThemeData();
    }
    return FocusRingThemeData(
      outerColor: Color.lerp(a?.outerColor, b?.outerColor, t),
      innerColor: Color.lerp(a?.innerColor, b?.innerColor, t),
    );
  }

  @override
  int get hashCode => Object.hash(outerColor, innerColor);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is FocusRingThemeData &&
        other.outerColor == outerColor &&
        other.innerColor == innerColor;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(ColorProperty('outerColor', outerColor, defaultValue: null));
    properties.add(ColorProperty('innerColor', innerColor, defaultValue: null));
  }
}

/// Applies a [FocusRingThemeData] to descendant Material widgets.
///
/// Descendant widgets obtain the current theme's [FocusRingThemeData] object
/// using [FocusRingTheme.of]. When a widget uses [FocusRingTheme.of], it is
/// automatically rebuilt if the theme later changes.
class FocusRingTheme extends InheritedTheme {
  /// Applies the given focus ring theme [data] to [child].
  const FocusRingTheme({super.key, required this.data, required super.child});

  /// Specifies the focus ring configuration for descendant widgets.
  final FocusRingThemeData data;

  /// Returns the [FocusRingThemeData] from the closest instance of this class
  /// that encloses the given [context], or [ThemeData.focusRingTheme] if none
  /// exists.
  static FocusRingThemeData of(BuildContext context) {
    final FocusRingTheme? result = context.dependOnInheritedWidgetOfExactType<FocusRingTheme>();
    return result?.data ?? Theme.of(context).focusRingTheme;
  }

  /// Creates a [FocusRingTheme] that merges the nearest [FocusRingTheme]
  /// ancestor's data with the given non-null parameters.
  static Widget merge({Key? key, Color? outerColor, Color? innerColor, required Widget child}) {
    return Builder(
      builder: (BuildContext context) {
        final FocusRingThemeData parent = FocusRingTheme.of(context);
        return FocusRingTheme(
          key: key,
          data: FocusRingThemeData(
            outerColor: outerColor ?? parent.outerColor,
            innerColor: innerColor ?? parent.innerColor,
          ),
          child: child,
        );
      },
    );
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return FocusRingTheme(data: data, child: child);
  }

  @override
  bool updateShouldNotify(FocusRingTheme oldWidget) => data != oldWidget.data;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    data.debugFillProperties(properties);
  }
}

/// Resolves focus ring stroke colors per field across the nearest
/// [FocusRingTheme], [ThemeData.focusRingTheme], and [ColorScheme] defaults.
@internal
({Color outerColor, Color innerColor}) resolveFocusRingColors(BuildContext context) {
  final ThemeData theme = Theme.of(context);
  final FocusRingThemeData localTheme = FocusRingTheme.of(context);
  return (
    outerColor:
        localTheme.outerColor ?? theme.focusRingTheme.outerColor ?? theme.colorScheme.secondary,
    innerColor:
        localTheme.innerColor ?? theme.focusRingTheme.innerColor ?? theme.colorScheme.onSecondary,
  );
}

/// Internal scope passed from container controls to their descendant
/// `InkResponse` to customize focus ring bounds, outward inflation, or border
/// inset.
@internal
class FocusRingScope extends InheritedWidget {
  /// Forces the descendant `InkResponse` to frame its own widget bounds as a
  /// rectangle instead of using `getRectCallback` or `customBorder`.
  const FocusRingScope.rectangle({super.key, required super.child})
    : useWidgetBounds = true,
      outset = false,
      borderInset = 0.0,
      _isReset = false;

  /// Inflates the descendant `InkResponse`'s shape outward by the ring
  /// thickness so both inset strokes sit just outside small controls.
  const FocusRingScope.outset({super.key, required super.child})
    : useWidgetBounds = false,
      outset = true,
      borderInset = 0.0,
      _isReset = false;

  /// Insets the descendant `InkResponse`'s ring base shape inward by
  /// [borderInset] so the ring paints inside the control's foreground border.
  const FocusRingScope.borderInset({super.key, required this.borderInset, required super.child})
    : useWidgetBounds = false,
      outset = false,
      _isReset = false;

  /// Clears any ancestor [FocusRingScope] so nested controls do not inherit
  /// an enclosing container's focus ring configuration.
  const FocusRingScope.reset({super.key, required super.child})
    : useWidgetBounds = false,
      outset = false,
      borderInset = 0.0,
      _isReset = true;

  /// Whether the `InkResponse` should use its own rectangular widget bounds
  /// instead of `getRectCallback`, `customBorder`, or `borderRadius`.
  final bool useWidgetBounds;

  /// Whether the focus ring base shape should be inflated outward by the ring
  /// thickness before painting the two inset strokes.
  final bool outset;

  /// Inward distance by which to deflate the focus ring base shape to clear an
  /// enclosing foreground border.
  final double borderInset;

  final bool _isReset;

  /// Wraps [child] in [FocusRingScope.borderInset] when [showFocusRing] is
  /// true so border changes update the inset in place without remounting
  /// descendants.
  static Widget wrapWithBorderInset({
    required bool showFocusRing,
    required ShapeBorder? shape,
    required Widget child,
  }) {
    if (!showFocusRing) {
      return child;
    }
    final double inset;
    // Shapes that are not OutlinedBorder get no inset.
    if (shape is OutlinedBorder &&
        shape.side.style != BorderStyle.none &&
        shape.side.width > 0.0 &&
        shape.side.color.a > 0.0) {
      inset = math.max(0.0, shape.side.strokeInset);
    } else {
      inset = 0.0;
    }
    return FocusRingScope.borderInset(borderInset: inset, child: child);
  }

  /// Returns the enclosing [FocusRingScope] unless reset by a barrier.
  static FocusRingScope? maybeOf(BuildContext context) {
    final FocusRingScope? scope = context.dependOnInheritedWidgetOfExactType<FocusRingScope>();
    if (scope == null || scope._isReset) {
      return null;
    }
    return scope;
  }

  @override
  bool updateShouldNotify(FocusRingScope oldWidget) {
    return oldWidget.useWidgetBounds != useWidgetBounds ||
        oldWidget.outset != outset ||
        oldWidget.borderInset != borderInset ||
        oldWidget._isReset != _isReset;
  }
}

Radius _adjustFocusRingRadius(Radius corner, double delta) {
  if (corner == Radius.zero) {
    return Radius.zero;
  }
  return Radius.elliptical(math.max(0.0, corner.x + delta), math.max(0.0, corner.y + delta));
}

BorderRadius _adjustBorderRadius(BorderRadius resolved, double delta) {
  return BorderRadius.only(
    topLeft: _adjustFocusRingRadius(resolved.topLeft, delta),
    topRight: _adjustFocusRingRadius(resolved.topRight, delta),
    bottomLeft: _adjustFocusRingRadius(resolved.bottomLeft, delta),
    bottomRight: _adjustFocusRingRadius(resolved.bottomRight, delta),
  );
}

void _paintFocusRingStroke({
  required Canvas canvas,
  required Rect baseRect,
  required Color color,
  required double width,
  required double centerDelta,
  required double borderInset,
  required ShapeBorder? customBorder,
  required BorderRadius? borderRadius,
  required TextDirection? textDirection,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
  final Rect targetRect = baseRect.inflate(centerDelta);

  if (customBorder != null) {
    switch (customBorder) {
      case RoundedRectangleBorder(:final BorderRadiusGeometry borderRadius):
        final BorderRadius resolved = borderRadius.resolve(textDirection);
        final BorderRadius adjusted = _adjustBorderRadius(resolved, centerDelta - borderInset);
        canvas.drawRRect(adjusted.toRRect(targetRect), paint);
      case StadiumBorder():
        canvas.drawRRect(
          RRect.fromRectAndRadius(targetRect, Radius.circular(targetRect.shortestSide / 2.0)),
          paint,
        );
      case CircleBorder(:final double eccentricity) when eccentricity == 0.0:
        canvas.drawCircle(targetRect.center, targetRect.shortestSide / 2.0, paint);
      case BeveledRectangleBorder(:final BorderRadiusGeometry borderRadius):
        final BorderRadius resolved = borderRadius.resolve(textDirection);
        final BorderRadius adjusted = _adjustBorderRadius(
          resolved,
          centerDelta * (2.0 - math.sqrt2) - borderInset,
        );
        final Path path = BeveledRectangleBorder(borderRadius: adjusted)
            .getOuterPath(targetRect, textDirection: textDirection);
        canvas.drawPath(path, paint);
      case ContinuousRectangleBorder(:final BorderRadiusGeometry borderRadius)
          when borderInset != 0.0:
        final BorderRadius resolved = borderRadius.resolve(textDirection);
        final BorderRadius adjusted = _adjustBorderRadius(resolved, -borderInset);
        final Path path = ContinuousRectangleBorder(borderRadius: adjusted)
            .getOuterPath(targetRect, textDirection: textDirection);
        canvas.drawPath(path, paint);
      default:
        canvas.drawPath(customBorder.getOuterPath(targetRect, textDirection: textDirection), paint);
    }
    return;
  }

  if (borderRadius != null && borderRadius != BorderRadius.zero) {
    final BorderRadius adjusted = _adjustBorderRadius(borderRadius, centerDelta - borderInset);
    canvas.drawRRect(adjusted.toRRect(targetRect), paint);
    return;
  }

  canvas.drawRect(targetRect, paint);
}

void _paintTwoColorFocusRing({
  required Canvas canvas,
  required Rect rect,
  required Color outerColor,
  required Color innerColor,
  required BoxShape shape,
  required BorderRadius? borderRadius,
  required ShapeBorder? customBorder,
  required double? radius,
  required bool outset,
  required double borderInset,
  required TextDirection? textDirection,
}) {
  if (rect.width <= 0.0 || rect.height <= 0.0) {
    return;
  }

  const double innerCenterDelta = -(_kFocusRingInnerInset + _kFocusRingInnerWidth / 2.0);
  const double outerCenterDelta = -(_kFocusRingOuterInset + _kFocusRingOuterWidth / 2.0);

  if (customBorder == null && shape == BoxShape.circle) {
    final double baseRadius =
        (radius ?? Material.defaultSplashRadius) -
        (outset ? 0.0 : borderInset) +
        (outset ? _kFocusRingThickness : 0.0);
    if (baseRadius <= _kFocusRingThickness) {
      return;
    }
    final innerPaint = Paint()
      ..color = innerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _kFocusRingInnerWidth;
    final outerPaint = Paint()
      ..color = outerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _kFocusRingOuterWidth;
    canvas.drawCircle(rect.center, baseRadius + innerCenterDelta, innerPaint);
    canvas.drawCircle(rect.center, baseRadius + outerCenterDelta, outerPaint);
    return;
  }

  final Rect baseRect = outset ? rect.inflate(_kFocusRingThickness) : rect.deflate(borderInset);
  if (baseRect.width <= 0.0 ||
      baseRect.height <= 0.0 ||
      baseRect.shortestSide <= 2.0 * _kFocusRingThickness) {
    return;
  }

  // Paint the inner stroke first so the outer stroke cleanly overlaps its outer half.
  _paintFocusRingStroke(
    canvas: canvas,
    baseRect: baseRect,
    color: innerColor,
    width: _kFocusRingInnerWidth,
    centerDelta: innerCenterDelta,
    borderInset: borderInset,
    customBorder: customBorder,
    borderRadius: borderRadius,
    textDirection: textDirection,
  );
  _paintFocusRingStroke(
    canvas: canvas,
    baseRect: baseRect,
    color: outerColor,
    width: _kFocusRingOuterWidth,
    centerDelta: outerCenterDelta,
    borderInset: borderInset,
    customBorder: customBorder,
    borderRadius: borderRadius,
    textDirection: textDirection,
  );
}

/// Signature returning an optional bounding rectangle for focus ring painting.
@internal
typedef FocusRingRectResolver = Rect? Function();

/// Custom painter that paints a two-color Material 3 focus ring when [visible]
/// is true.
@internal
class FocusRingPainter extends CustomPainter {
  /// Creates a focus ring painter.
  const FocusRingPainter({
    required this.visible,
    required this.outerColor,
    required this.innerColor,
    required this.shape,
    this.borderRadius,
    this.customBorder,
    this.radius,
    required this.outset,
    required this.borderInset,
    this.textDirection,
    this.rectResolver,
  });

  /// Whether the focus ring is currently visible.
  final bool visible;

  /// Resolved color of the outer focus ring stroke.
  final Color outerColor;

  /// Resolved color of the inner focus ring stroke.
  final Color innerColor;

  /// Base highlight shape used when [customBorder] is null.
  final BoxShape shape;

  /// Optional corner radii for rectangular rings.
  final BorderRadius? borderRadius;

  /// Optional border shape override.
  final ShapeBorder? customBorder;

  /// Optional circle radius for [BoxShape.circle].
  final double? radius;

  /// Whether the ring base shape is inflated outward by the ring thickness.
  final bool outset;

  /// Inward extent of the control's foreground border.
  final double borderInset;

  /// Text direction used when resolving directional shapes.
  final TextDirection? textDirection;

  /// Optional callback returning custom bounds in the painter's coordinates.
  final FocusRingRectResolver? rectResolver;

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible) {
      return;
    }
    final Rect rect = rectResolver?.call() ?? (Offset.zero & size);
    _paintTwoColorFocusRing(
      canvas: canvas,
      rect: rect,
      outerColor: outerColor,
      innerColor: innerColor,
      shape: shape,
      borderRadius: borderRadius,
      customBorder: customBorder,
      radius: radius,
      outset: outset,
      borderInset: borderInset,
      textDirection: textDirection,
    );
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) {
    if (!visible && !oldDelegate.visible) {
      return false;
    }
    return oldDelegate.visible != visible ||
        oldDelegate.outerColor != outerColor ||
        oldDelegate.innerColor != innerColor ||
        oldDelegate.shape != shape ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.customBorder != customBorder ||
        oldDelegate.radius != radius ||
        oldDelegate.outset != outset ||
        oldDelegate.borderInset != borderInset ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.rectResolver != rectResolver;
  }
}
