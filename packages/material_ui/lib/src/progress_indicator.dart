// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'package:flutter/semantics.dart';
///
/// @docImport 'refresh_indicator.dart';
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'color_scheme.dart';
import 'material.dart';
import 'motion.dart';
import 'progress_indicator_theme.dart';
import 'shapes/corner_rounding.dart';
import 'shapes/morph.dart';
import 'shapes/rounded_polygon.dart';
import 'theme.dart';

part 'generated/circular_progress_indicator_defaults_m3e.g.dart';
part 'generated/progress_indicator_defaults_m3.g.dart';

// This value is extracted from
// https://cs.android.com/android/platform/superproject/+/master:frameworks/base/core/res/res/anim/progress_indeterminate_material.xml;drc=9cb5b4c2d93acb9d6f5e14167e265c328c487d6b
const int _kIndeterminateLinearDuration = 1800;
// This value is extracted from
// https://cs.android.com/android/platform/superproject/+/master:frameworks/base/core/res/res/anim/progress_indeterminate_rotation_material.xml;drc=077b44912b879174cec48a25307f1c19b96c2a78
const int _kIndeterminateCircularDuration = 1333 * 2222;

// The progress value below which the track gap is scaled proportionally to
// prevent a track gap from appearing at 0% progress.
const double _kTrackGapRampDownThreshold = 0.01;

enum _ActivityIndicatorType { material, adaptive, wavy }

const String _kValueControllerAssertion =
    'A progress indicator cannot have both a value and a controller.\n'
    'The "value" property is for a determinate indicator with a specific progress, '
    'while the "controller" is for controlling the animation of an indeterminate indicator.\n'
    'To resolve this, provide only one of the two properties.';

/// A base class for Material Design progress indicators.
///
/// This widget cannot be instantiated directly. For a linear progress
/// indicator, see [LinearProgressIndicator]. For a circular progress indicator,
/// see [CircularProgressIndicator].
///
/// See also:
///
///  * <https://material.io/components/progress-indicators>
abstract class ProgressIndicator extends StatefulWidget {
  /// Creates a progress indicator.
  ///
  /// {@template material_ui.ProgressIndicator.ProgressIndicator}
  /// The [value] argument can either be null for an indeterminate
  /// progress indicator, or a non-null value between 0.0 and 1.0 for a
  /// determinate progress indicator.
  ///
  /// ## Accessibility
  ///
  /// The [semanticsLabel] can be used to identify the purpose of this progress
  /// bar for screen reading software. The [semanticsValue] property may be used
  /// for determinate progress indicators to indicate how much progress has been made.
  /// {@endtemplate}
  const ProgressIndicator({
    super.key,
    this.value,
    this.backgroundColor,
    this.color,
    this.valueColor,
    this.semanticsLabel,
    this.semanticsValue,
  });

  /// If non-null, the value of this progress indicator.
  ///
  /// A value of 0.0 means no progress and 1.0 means that progress is complete.
  /// The value will be clamped to be in the range 0.0-1.0.
  ///
  /// If null, this progress indicator is indeterminate, which means the
  /// indicator displays a predetermined animation that does not indicate how
  /// much actual progress is being made.
  final double? value;

  double? get _effectiveValue => value == null ? null : clampDouble(value!, 0.0, 1.0);

  /// The progress indicator's background color.
  ///
  /// It is up to the subclass to implement this in whatever way makes sense
  /// for the given use case. See the subclass documentation for details.
  final Color? backgroundColor;

  /// {@template material_ui.progress_indicator.ProgressIndicator.color}
  /// The progress indicator's color.
  ///
  /// This is only used if [ProgressIndicator.valueColor] is null.
  /// If [ProgressIndicator.color] is also null, then the ambient
  /// [ProgressIndicatorThemeData.color] will be used. If that
  /// is null then the current theme's [ColorScheme.primary] will
  /// be used by default.
  /// {@endtemplate}
  final Color? color;

  /// The progress indicator's color as an animated value.
  ///
  /// If null, the progress indicator is rendered with [color]. If that is null,
  /// then it will use the ambient [ProgressIndicatorThemeData.color]. If that
  /// is also null then it defaults to the current theme's [ColorScheme.primary].
  final Animation<Color?>? valueColor;

  /// {@template material_ui.progress_indicator.ProgressIndicator.semanticsLabel}
  /// The [SemanticsProperties.label] for this progress indicator.
  ///
  /// This value indicates the purpose of the progress bar, and will be
  /// read out by screen readers to indicate the purpose of this progress
  /// indicator.
  /// {@endtemplate}
  final String? semanticsLabel;

  /// {@template material_ui.progress_indicator.ProgressIndicator.semanticsValue}
  /// The [SemanticsProperties.value] for this progress indicator.
  ///
  /// This will be used in conjunction with the [semanticsLabel] by
  /// screen reading software to identify the widget, and is primarily
  /// intended for use with determinate progress indicators to announce
  /// how far along they are.
  ///
  /// For determinate progress indicators, this will be defaulted to
  /// [ProgressIndicator.value] expressed as a percentage, i.e. `0.1` will
  /// become '10%'.
  /// {@endtemplate}
  final String? semanticsValue;

  Color _getValueColor(BuildContext context, {Color? defaultColor}) {
    return valueColor?.value ??
        color ??
        ProgressIndicatorTheme.of(context).color ??
        defaultColor ??
        Theme.of(context).colorScheme.primary;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(PercentProperty('value', value, showName: false, ifNull: '<indeterminate>'));
  }

  Widget _buildSemanticsWrapper({required BuildContext context, required Widget child}) {
    var isProgressBar = false;
    String? expandedSemanticsValue = semanticsValue;
    if (value != null) {
      expandedSemanticsValue ??= '${(_effectiveValue! * 100).round()}';
      isProgressBar = true;
    }
    return Semantics(
      label: semanticsLabel,
      role: isProgressBar ? SemanticsRole.progressBar : SemanticsRole.loadingSpinner,
      minValue: isProgressBar ? '0' : null,
      maxValue: isProgressBar ? '100' : null,
      value: expandedSemanticsValue,
      child: child,
    );
  }
}

class _LinearProgressIndicatorPainter extends CustomPainter {
  const _LinearProgressIndicatorPainter({
    required this.trackColor,
    required this.valueColor,
    this.value,
    required this.animationValue,
    required this.textDirection,
    required this.indicatorBorderRadius,
    required this.stopIndicatorColor,
    required this.stopIndicatorRadius,
    required this.trackGap,
  });

  final Color trackColor;
  final Color valueColor;
  final double? value;
  final double animationValue;
  final TextDirection textDirection;
  final BorderRadiusGeometry? indicatorBorderRadius;
  final Color? stopIndicatorColor;
  final double? stopIndicatorRadius;
  final double? trackGap;

  // The indeterminate progress animation displays two lines whose leading (head)
  // and trailing (tail) endpoints are defined by the following four curves.
  static const Curve line1Head = Interval(
    0.0,
    750.0 / _kIndeterminateLinearDuration,
    curve: Cubic(0.2, 0.0, 0.8, 1.0),
  );
  static const Curve line1Tail = Interval(
    333.0 / _kIndeterminateLinearDuration,
    (333.0 + 750.0) / _kIndeterminateLinearDuration,
    curve: Cubic(0.4, 0.0, 1.0, 1.0),
  );
  static const Curve line2Head = Interval(
    1000.0 / _kIndeterminateLinearDuration,
    (1000.0 + 567.0) / _kIndeterminateLinearDuration,
    curve: Cubic(0.0, 0.0, 0.65, 1.0),
  );
  static const Curve line2Tail = Interval(
    1267.0 / _kIndeterminateLinearDuration,
    (1267.0 + 533.0) / _kIndeterminateLinearDuration,
    curve: Cubic(0.10, 0.0, 0.45, 1.0),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final double effectiveTrackGap = trackGap ?? 0.0;

    void drawLinearIndicator({
      required double startFraction,
      required double endFraction,
      required Color color,
    }) {
      if (endFraction - startFraction <= 0) {
        return;
      }

      final isLtr = textDirection == TextDirection.ltr;
      final double left = (isLtr ? startFraction : 1 - endFraction) * size.width;
      final double right = (isLtr ? endFraction : 1 - startFraction) * size.width;

      final rect = Rect.fromLTRB(left, 0, right, size.height);
      final paint = Paint()..color = color;

      if (indicatorBorderRadius != null) {
        final RRect rrect = indicatorBorderRadius!.resolve(textDirection).toRRect(rect);
        canvas.drawRRect(rrect, paint);
      } else {
        canvas.drawRect(rect, paint);
      }
    }

    void drawStopIndicator() {
      // Limit the stop indicator to the height of the indicator.
      final double maxRadius = size.height / 2;
      final double radius = math.min(stopIndicatorRadius!, maxRadius);
      final indicatorPaint = Paint()..color = stopIndicatorColor!;
      final Offset position = switch (textDirection) {
        TextDirection.rtl => Offset(maxRadius, maxRadius),
        TextDirection.ltr => Offset(size.width - maxRadius, maxRadius),
      };
      canvas.drawCircle(position, radius, indicatorPaint);
    }

    // Calculates a track gap fraction that is scaled proportionally to a given
    // value.
    // This is used for a smooth transition of the track gap's size, preventing
    // it from appearing or disappearing abruptly. The returned value increases
    // linearly from 0 to the full `trackGapFraction` as `currentValue`
    // increases from 0 to `_kTrackGapRampDownThreshold`.
    double getEffectiveTrackGapFraction(double currentValue, double trackGapFraction) {
      return trackGapFraction *
          clampDouble(currentValue, 0, _kTrackGapRampDownThreshold) /
          _kTrackGapRampDownThreshold;
    }

    final double trackGapFraction = effectiveTrackGap / size.width;
    final double? effectiveValue = value == null ? null : clampDouble(value!, 0.0, 1.0);

    // Determinate progress indicator.
    if (effectiveValue != null) {
      final double trackStartFraction = trackGapFraction > 0
          ? effectiveValue + getEffectiveTrackGapFraction(effectiveValue, trackGapFraction)
          : 0;

      // Draw the track when there is still space.
      if (trackStartFraction < 1) {
        drawLinearIndicator(startFraction: trackStartFraction, endFraction: 1, color: trackColor);
      }

      // Draw the stop indicator.
      if (stopIndicatorRadius != null && stopIndicatorRadius! > 0) {
        drawStopIndicator();
      }

      // Draw the active indicator.
      if (effectiveValue > 0) {
        drawLinearIndicator(startFraction: 0, endFraction: effectiveValue, color: valueColor);
      }

      return;
    }

    // Indeterminate progress indicator.
    // For LTR text direction the `head` is the right endpoint and the `tail` is
    // the left endpoint.
    final double firstLineHead = line1Head.transform(animationValue);
    final double firstLineTail = line1Tail.transform(animationValue);
    final double secondLineHead = line2Head.transform(animationValue);
    final double secondLineTail = line2Tail.transform(animationValue);

    // Draw the track before line 1. Assuming text direction is LTR, this track
    // appears on the right side of line 1.
    if (firstLineHead < 1 - trackGapFraction) {
      final double trackStartFraction = firstLineHead > 0
          ? firstLineHead + getEffectiveTrackGapFraction(firstLineHead, trackGapFraction)
          : 0;
      drawLinearIndicator(startFraction: trackStartFraction, endFraction: 1, color: trackColor);
    }

    // Draw the line 1.
    if (firstLineHead - firstLineTail > 0) {
      drawLinearIndicator(
        startFraction: firstLineTail,
        endFraction: firstLineHead,
        color: valueColor,
      );
    }

    // Draw the track between line 1 and line 2. Assuming text direction is
    // LTR, this track appears on the left side of line 1 and on the right side
    // of line 2.
    if (firstLineTail > trackGapFraction) {
      final double trackStartFraction = secondLineHead > 0
          ? secondLineHead + getEffectiveTrackGapFraction(secondLineHead, trackGapFraction)
          : 0;
      final double trackEndFraction = firstLineTail < 1
          ? firstLineTail - getEffectiveTrackGapFraction(1 - firstLineTail, trackGapFraction)
          : 1;
      drawLinearIndicator(
        startFraction: trackStartFraction,
        endFraction: trackEndFraction,
        color: trackColor,
      );
    }

    // Draw the line 2.
    if (secondLineHead - secondLineTail > 0) {
      drawLinearIndicator(
        startFraction: secondLineTail,
        endFraction: secondLineHead,
        color: valueColor,
      );
    }

    // Draw the track after line 2. Assuming text direction is LTR, this track
    // appears on the left side of line 2.
    if (secondLineTail > trackGapFraction) {
      final double trackEndFraction = secondLineTail < 1
          ? secondLineTail - getEffectiveTrackGapFraction(1 - secondLineTail, trackGapFraction)
          : 1;
      drawLinearIndicator(startFraction: 0, endFraction: trackEndFraction, color: trackColor);
    }
  }

  @override
  bool shouldRepaint(_LinearProgressIndicatorPainter oldPainter) {
    return oldPainter.trackColor != trackColor ||
        oldPainter.valueColor != valueColor ||
        oldPainter.value != value ||
        oldPainter.animationValue != animationValue ||
        oldPainter.textDirection != textDirection ||
        oldPainter.indicatorBorderRadius != indicatorBorderRadius ||
        oldPainter.stopIndicatorColor != stopIndicatorColor ||
        oldPainter.stopIndicatorRadius != stopIndicatorRadius ||
        oldPainter.trackGap != trackGap;
  }
}

/// A Material Design linear progress indicator, also known as a progress bar.
///
/// Learn more about [LinearProgressIndicator] on the [Flutter YouTube channel](https://www.youtube.com/watch?v=O-rhXZLtpv0).
///
/// A widget that shows progress along a line. There are two kinds of linear
/// progress indicators:
///
///  * _Determinate_. Determinate progress indicators have a specific value at
///    each point in time, and the value should increase monotonically from 0.0
///    to 1.0, at which time the indicator is complete. To create a determinate
///    progress indicator, use a non-null [value] between 0.0 and 1.0.
///  * _Indeterminate_. Indeterminate progress indicators do not have a specific
///    value at each point in time and instead indicate that progress is being
///    made without indicating how much progress remains. To create an
///    indeterminate progress indicator, use a null [value].
///
/// The indicator line is displayed with [valueColor], an animated value. To
/// specify a constant color value use: `AlwaysStoppedAnimation<Color>(color)`.
///
/// The minimum height of the indicator can be specified using [minHeight].
/// The indicator can be made taller by wrapping the widget with a [SizedBox].
///
/// <callout-box>
///
/// This example showcases determinate and indeterminate [LinearProgressIndicator]s.
/// The [LinearProgressIndicator]s will use the ![updated Material 3 Design appearance](https://m3.material.io/components/progress-indicators/overview)
/// when setting the [LinearProgressIndicator.year2023] flag to false.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/linear_progress_indicator.0.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This sample shows the creation of a [LinearProgressIndicator] with a changing value.
/// When toggling the switch, [LinearProgressIndicator] uses a determinate value.
/// As described in: https://m3.material.io/components/progress-indicators/overview
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/linear_progress_indicator.1.dart#body}
///
/// </callout-box>
///
/// {@macro material_ui.ProgressIndicator.AnimationSynchronization}
///
/// See the documentation of [CircularProgressIndicator] for an example on this
/// topic.
///
/// See also:
///
///  * [CircularProgressIndicator], which shows progress along a circular arc.
///  * [RefreshIndicator], which automatically displays a [CircularProgressIndicator]
///    when the underlying vertical scrollable is overscrolled.
///  * <https://material.io/design/components/progress-indicators.html#linear-progress-indicators>
class LinearProgressIndicator extends ProgressIndicator {
  /// Creates a linear progress indicator.
  ///
  /// {@macro material_ui.ProgressIndicator.ProgressIndicator}
  const LinearProgressIndicator({
    super.key,
    super.value,
    super.backgroundColor,
    super.color,
    super.valueColor,
    this.minHeight,
    super.semanticsLabel,
    super.semanticsValue,
    this.borderRadius,
    this.stopIndicatorColor,
    this.stopIndicatorRadius,
    this.trackGap,
    @Deprecated(
      'Set this flag to false to opt into the 2024 progress indicator appearance. Defaults to true. '
      'In the future, this flag will default to false. Use ProgressIndicatorThemeData to customize individual properties. '
      'This feature was deprecated after v3.26.0-0.1.pre.',
    )
    this.year2023,
    this.controller,
  }) : assert(minHeight == null || minHeight > 0),
       assert(value == null || controller == null, _kValueControllerAssertion);

  /// {@template material_ui.LinearProgressIndicator.trackColor}
  /// Color of the track being filled by the linear indicator.
  ///
  /// If [LinearProgressIndicator.backgroundColor] is null then the
  /// ambient [ProgressIndicatorThemeData.linearTrackColor] will be used.
  /// If that is null, then the ambient theme's [ColorScheme.background]
  /// will be used to draw the track.
  /// {@endtemplate}
  @override
  Color? get backgroundColor => super.backgroundColor;

  /// {@template material_ui.LinearProgressIndicator.minHeight}
  /// The minimum height of the line used to draw the linear indicator.
  ///
  /// If [LinearProgressIndicator.minHeight] is null then it will use the
  /// ambient [ProgressIndicatorThemeData.linearMinHeight]. If that is null
  /// it will use 4dp.
  /// {@endtemplate}
  final double? minHeight;

  /// The border radius of both the indicator and the track.
  ///
  /// If null, then the [ProgressIndicatorThemeData.borderRadius] will be used.
  /// If that is also null, then defaults to radius of 2, which produces a
  /// rounded shape with a rounded indicator. If [ThemeData.useMaterial3] is false,
  /// then defaults to [BorderRadius.zero], which produces a rectangular shape
  /// with a rectangular indicator.
  final BorderRadiusGeometry? borderRadius;

  /// The color of the stop indicator.
  ///
  /// If [year2023] is true or [ThemeData.useMaterial3] is false, then no stop
  /// indicator will be drawn.
  ///
  /// If null, then the [ProgressIndicatorThemeData.stopIndicatorColor] will be used.
  /// If that is null, then the [ColorScheme.primary] will be used.
  final Color? stopIndicatorColor;

  /// The radius of the stop indicator.
  ///
  /// If [year2023] is true or [ThemeData.useMaterial3] is false, then no stop
  /// indicator will be drawn.
  ///
  /// Set [stopIndicatorRadius] to 0 to hide the stop indicator.
  ///
  /// If null, then the [ProgressIndicatorThemeData.stopIndicatorRadius] will be used.
  /// If that is null, then defaults to 2.
  final double? stopIndicatorRadius;

  /// The gap between the indicator and the track.
  ///
  /// If [year2023] is true or [ThemeData.useMaterial3] is false, then no track
  /// gap will be drawn.
  ///
  /// Set [trackGap] to 0 to hide the track gap.
  ///
  /// If null, then the [ProgressIndicatorThemeData.trackGap] will be used.
  /// If that is null, then defaults to 4.
  final double? trackGap;

  /// When true, the [LinearProgressIndicator] will use the 2023 Material Design 3
  /// appearance.
  ///
  /// If null, then the [ProgressIndicatorThemeData.year2023] will be used.
  /// If that is null, then defaults to true.
  ///
  /// If this is set to false, the [LinearProgressIndicator] will use the
  /// latest Material Design 3 appearance, which was introduced in December 2023.
  ///
  /// If [ThemeData.useMaterial3] is false, then this property is ignored.
  @Deprecated(
    'Set this flag to false to opt into the 2024 progress indicator appearance. Defaults to true. '
    'In the future, this flag will default to false. Use ProgressIndicatorThemeData to customize individual properties. '
    'This feature was deprecated after v3.27.0-0.1.pre.',
  )
  final bool? year2023;

  /// {@template material_ui.ProgressIndicator.controller}
  /// An optional [AnimationController] that controls the animation of this
  /// indeterminate progress indicator.
  ///
  /// This controller is only used when the indicator is indeterminate (i.e.,
  /// when [value] is null). If this property is non-null, [value] must be null.
  ///
  /// The controller's value is expected to be a linear progression from 0.0 to
  /// 1.0, which represents one full cycle of the indeterminate animation.
  ///
  /// If this controller is null (and [value] is also null), the widget will
  /// look for a [ProgressIndicatorThemeData.controller]. If that is also null,
  /// the widget will create and manage its own internal [AnimationController]
  /// to drive the default indeterminate animation.
  /// {@endtemplate}
  ///
  /// See also:
  ///
  ///  * [LinearProgressIndicator.defaultAnimationDuration], default duration
  ///    for one full cycle of the indeterminate animation.
  final AnimationController? controller;

  /// The default duration for one full cycle of the indeterminate animation.
  ///
  /// This duration is used when the widget creates its own [AnimationController]
  /// because no [controller] was provided, either directly or through a
  /// [ProgressIndicatorTheme].
  static const Duration defaultAnimationDuration = Duration(
    milliseconds: _kIndeterminateLinearDuration,
  );

  @override
  State<LinearProgressIndicator> createState() => _LinearProgressIndicatorState();
}

class _LinearProgressIndicatorState extends State<LinearProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _internalController;

  @override
  void initState() {
    super.initState();
    _internalController = AnimationController(
      duration: LinearProgressIndicator.defaultAnimationDuration,
      vsync: this,
    );
    _updateControllerAnimatingStatus();
  }

  @override
  void didUpdateWidget(LinearProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateControllerAnimatingStatus();
  }

  @override
  void dispose() {
    _internalController.dispose();
    super.dispose();
  }

  AnimationController get _controller =>
      widget.controller ??
      context.getInheritedWidgetOfExactType<ProgressIndicatorTheme>()?.data.controller ??
      context.findAncestorWidgetOfExactType<Theme>()?.data.progressIndicatorTheme.controller ??
      _internalController;

  void _updateControllerAnimatingStatus() {
    if (widget._effectiveValue == null && !_internalController.isAnimating) {
      _internalController.repeat();
    } else if (widget._effectiveValue != null && _internalController.isAnimating) {
      _internalController.stop();
    }
  }

  Widget _buildIndicator(BuildContext context, double animationValue, TextDirection textDirection) {
    final ProgressIndicatorThemeData indicatorTheme = ProgressIndicatorTheme.of(context);
    final bool year2023 = widget.year2023 ?? indicatorTheme.year2023 ?? true;
    final ProgressIndicatorThemeData defaults = switch (Theme.of(context).useMaterial3) {
      true =>
        year2023
            ? _LinearProgressIndicatorDefaultsM3Year2023(context)
            : _LinearProgressIndicatorDefaultsM3(context),
      false => _LinearProgressIndicatorDefaultsM2(context),
    };
    final Color trackColor =
        widget.backgroundColor ?? indicatorTheme.linearTrackColor ?? defaults.linearTrackColor!;
    final double minHeight =
        widget.minHeight ?? indicatorTheme.linearMinHeight ?? defaults.linearMinHeight!;
    final BorderRadiusGeometry? borderRadius =
        widget.borderRadius ?? indicatorTheme.borderRadius ?? defaults.borderRadius;
    final Color? stopIndicatorColor = !year2023
        ? widget.stopIndicatorColor ??
              indicatorTheme.stopIndicatorColor ??
              defaults.stopIndicatorColor
        : null;
    final double? stopIndicatorRadius = !year2023
        ? widget.stopIndicatorRadius ??
              indicatorTheme.stopIndicatorRadius ??
              defaults.stopIndicatorRadius
        : null;
    final double? trackGap = !year2023
        ? widget.trackGap ?? indicatorTheme.trackGap ?? defaults.trackGap
        : null;

    Widget result = ConstrainedBox(
      constraints: BoxConstraints(minWidth: double.infinity, minHeight: minHeight),
      child: CustomPaint(
        painter: _LinearProgressIndicatorPainter(
          trackColor: trackColor,
          valueColor: widget._getValueColor(context, defaultColor: defaults.color),
          value: widget._effectiveValue, // may be null
          animationValue: animationValue, // ignored if widget._effectiveValue is not null
          textDirection: textDirection,
          indicatorBorderRadius: borderRadius,
          stopIndicatorColor: stopIndicatorColor,
          stopIndicatorRadius: stopIndicatorRadius,
          trackGap: trackGap,
        ),
      ),
    );

    // Clip is only needed with indeterminate progress indicators
    if (borderRadius != null && widget._effectiveValue == null) {
      result = ClipRRect(borderRadius: borderRadius, child: result);
    }

    return widget._buildSemanticsWrapper(context: context, child: result);
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection textDirection = Directionality.of(context);

    if (widget._effectiveValue != null) {
      return _buildIndicator(context, _controller.value, textDirection);
    }

    return AnimatedBuilder(
      animation: _controller.view,
      builder: (BuildContext context, Widget? child) {
        return _buildIndicator(context, _controller.value, textDirection);
      },
    );
  }
}

class _CircularProgressIndicatorPainter extends CustomPainter {
  _CircularProgressIndicatorPainter({
    this.trackColor,
    required this.valueColor,
    required this.value,
    required this.headValue,
    required this.tailValue,
    required this.offsetValue,
    required this.rotationValue,
    required this.strokeWidth,
    required this.strokeAlign,
    this.strokeCap,
    this.trackGap,
    this.year2023 = true,
  }) : arcStart = value != null
           ? _startAngle
           : _startAngle +
                 tailValue * 3 / 2 * math.pi +
                 rotationValue * math.pi * 2.0 +
                 offsetValue * 0.5 * math.pi,
       arcSweep = value != null
           ? clampDouble(value, 0.0, 1.0) * _sweep
           : math.max(headValue * 3 / 2 * math.pi - tailValue * 3 / 2 * math.pi, _epsilon);

  final Color? trackColor;
  final Color valueColor;
  final double? value;
  final double headValue;
  final double tailValue;
  final double offsetValue;
  final double rotationValue;
  final double strokeWidth;
  final double strokeAlign;
  final double arcStart;
  final double arcSweep;
  final StrokeCap? strokeCap;
  final double? trackGap;
  final bool year2023;

  static const double _twoPi = math.pi * 2.0;
  static const double _epsilon = .001;
  // Canvas.drawArc(r, 0, 2*PI) doesn't draw anything, so just get close.
  static const double _sweep = _twoPi - _epsilon;
  static const double _startAngle = -math.pi / 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = valueColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    // Use the negative operator as intended to keep the exposed constant value
    // as users are already familiar with.
    final double strokeOffset = strokeWidth / 2 * -strokeAlign;
    final arcBaseOffset = Offset(strokeOffset, strokeOffset);
    final arcActualSize = Size(size.width - strokeOffset * 2, size.height - strokeOffset * 2);
    final bool hasGap = trackGap != null && trackGap! > 0;

    if (trackColor != null) {
      final backgroundPaint = Paint()
        ..color = trackColor!
        ..strokeWidth = strokeWidth
        ..strokeCap = strokeCap ?? StrokeCap.round
        ..style = PaintingStyle.stroke;
      // If hasGap is true, draw the background arc with a gap.
      if (hasGap && value != null && value! > _epsilon) {
        final double arcRadius = arcActualSize.shortestSide / 2;
        final double strokeRadius = strokeWidth / arcRadius;
        final double gapRadius = trackGap! / arcRadius;
        final double startGap = strokeRadius + gapRadius;
        final double endGap = value! < _epsilon ? startGap : startGap * 2;
        final double startSweep = (-math.pi / 2.0) + startGap;
        final double endSweep = math.max(
          0.0,
          _twoPi - clampDouble(value!, 0.0, 1.0) * _twoPi - endGap,
        );
        // Flip the canvas for the background arc.
        canvas.save();
        canvas.scale(-1, 1);
        canvas.translate(-size.width, 0);
        canvas.drawArc(arcBaseOffset & arcActualSize, startSweep, endSweep, false, backgroundPaint);
        // Restore the canvas to draw the foreground arc.
        canvas.restore();
      } else {
        canvas.drawArc(arcBaseOffset & arcActualSize, 0, _sweep, false, backgroundPaint);
      }
    }

    if (year2023) {
      if (value == null && strokeCap == null) {
        // Indeterminate
        paint.strokeCap = StrokeCap.square;
      } else {
        // Butt when determinate (value != null) && strokeCap == null;
        paint.strokeCap = strokeCap ?? StrokeCap.butt;
      }
    } else {
      paint.strokeCap = strokeCap ?? StrokeCap.round;
    }

    canvas.drawArc(arcBaseOffset & arcActualSize, arcStart, arcSweep, false, paint);
  }

  @override
  bool shouldRepaint(_CircularProgressIndicatorPainter oldPainter) {
    return oldPainter.trackColor != trackColor ||
        oldPainter.valueColor != valueColor ||
        oldPainter.value != value ||
        oldPainter.headValue != headValue ||
        oldPainter.tailValue != tailValue ||
        oldPainter.offsetValue != offsetValue ||
        oldPainter.rotationValue != rotationValue ||
        oldPainter.strokeWidth != strokeWidth ||
        oldPainter.strokeAlign != strokeAlign ||
        oldPainter.strokeCap != strokeCap ||
        oldPainter.trackGap != trackGap ||
        oldPainter.year2023 != year2023;
  }
}

/// A Material Design circular progress indicator, which spins to indicate that
/// the application is busy.
///
/// Learn more about [CircularProgressIndicator] on the [Flutter YouTube channel](https://www.youtube.com/watch?v=O-rhXZLtpv0).
///
/// A widget that shows progress along a circle. There are two kinds of circular
/// progress indicators:
///
///  * _Determinate_. Determinate progress indicators have a specific value at
///    each point in time, and the value should increase monotonically from 0.0
///    to 1.0, at which time the indicator is complete. To create a determinate
///    progress indicator, use a non-null [value] between 0.0 and 1.0.
///  * _Indeterminate_. Indeterminate progress indicators do not have a specific
///    value at each point in time and instead indicate that progress is being
///    made without indicating how much progress remains. To create an
///    indeterminate progress indicator, use a null [value].
///
/// The indicator arc is displayed with [valueColor], an animated value. To
/// specify a constant color use: `AlwaysStoppedAnimation<Color>(color)`.
///
/// <callout-box>
///
/// This example showcases determinate and indeterminate [CircularProgressIndicator]s.
/// The [CircularProgressIndicator]s will use the ![updated Material 3 Design appearance](https://m3.material.io/components/progress-indicators/overview)
/// when setting the [CircularProgressIndicator.year2023] flag to false.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/circular_progress_indicator.0.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This sample shows the creation of a [CircularProgressIndicator] with a changing value.
/// When toggling the switch, [CircularProgressIndicator] uses a determinate value.
/// As described in: https://m3.material.io/components/progress-indicators/overview
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/circular_progress_indicator.1.dart#body}
///
/// </callout-box>
///
/// {@template material_ui.ProgressIndicator.AnimationSynchronization}
/// ## Animation synchronization
///
/// When multiple [CircularProgressIndicator]s or [LinearProgressIndicator]s are
/// animating on screen simultaneously (e.g., in a list of loading items), their
/// uncoordinated animations can appear visually cluttered. To address this, the
/// animation of an indicator can be driven by a custom [AnimationController].
///
/// This allows multiple indicators to be synchronized to a single animation
/// source. The most convenient way to achieve this for a group of indicators is
/// by providing a controller via [ProgressIndicatorTheme] (see
/// [ProgressIndicatorThemeData.controller]). All [CircularProgressIndicator]s
/// or [LinearProgressIndicator]s within that theme's subtree will then share
/// the same animation, resulting in a more coordinated and visually pleasing
/// effect.
///
/// Alternatively, a specific [AnimationController] can be passed directly to the
/// [controller] property of an individual indicator.
/// {@endtemplate}
///
/// <callout-box>
///
/// This sample demonstrates how to synchronize the indeterminate animations
/// of multiple [CircularProgressIndicator]s using a [Theme].
///
/// Tapping the buttons adds or removes indicators. By default, they all
/// share a [ProgressIndicatorThemeData.controller], which keeps their
/// animations in sync.
///
/// Tapping the "Toggle" button sets the theme's controller to null.
/// This forces each indicator to create its own internal controller,
/// causing their animations to become desynchronized.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/circular_progress_indicator.2.dart#body}
///
/// </callout-box>
///
/// ## Wavy indicator
///
/// [CircularProgressIndicator.wavy] creates the Material 3 Expressive wavy
/// circular progress indicator, whose active indicator is a wave that travels
/// along the ring. The wave is configured with [waveAmplitude], [wavelength],
/// and [waveSpeed].
///
/// A determinate wavy indicator is flat when its [value] is at most 0.1 or at
/// least 0.95. An indeterminate one always waves.
///
/// <callout-box>
///
/// This sample shows determinate and indeterminate wavy
/// [CircularProgressIndicator]s.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/progress_indicator/circular_progress_indicator.3.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * [LinearProgressIndicator], which displays progress along a line.
///  * [RefreshIndicator], which automatically displays a [CircularProgressIndicator]
///    when the underlying vertical scrollable is overscrolled.
///  * <https://material.io/design/components/progress-indicators.html#circular-progress-indicators>
class CircularProgressIndicator extends ProgressIndicator {
  /// Creates a circular progress indicator.
  ///
  /// {@macro material_ui.ProgressIndicator.ProgressIndicator}
  const CircularProgressIndicator({
    super.key,
    super.value,
    super.backgroundColor,
    super.color,
    super.valueColor,
    this.strokeWidth,
    this.strokeAlign,
    super.semanticsLabel,
    super.semanticsValue,
    this.strokeCap,
    this.constraints,
    this.trackGap,
    @Deprecated(
      'Set this flag to false to opt into the 2024 progress indicator appearance. Defaults to true. '
      'In the future, this flag will default to false. Use ProgressIndicatorThemeData to customize individual properties. '
      'This feature was deprecated after v3.27.0-0.1.pre.',
    )
    this.year2023,
    this.padding,
    this.controller,
  }) : assert(value == null || controller == null, _kValueControllerAssertion),
       waveAmplitude = null,
       wavelength = null,
       waveSpeed = null,
       _indicatorType = _ActivityIndicatorType.material;

  /// Creates an adaptive progress indicator that is a
  /// [CupertinoActivityIndicator] on [TargetPlatform.iOS] &
  /// [TargetPlatform.macOS] and a [CircularProgressIndicator] in material
  /// theme/non-Apple platforms.
  ///
  /// The [valueColor], [strokeWidth], [strokeAlign], [strokeCap],
  /// [semanticsLabel], [semanticsValue], [trackGap], [year2023] will be
  /// ignored on iOS & macOS.
  ///
  /// {@macro material_ui.ProgressIndicator.ProgressIndicator}
  const CircularProgressIndicator.adaptive({
    super.key,
    super.value,
    super.backgroundColor,
    super.valueColor,
    this.strokeWidth,
    super.semanticsLabel,
    super.semanticsValue,
    this.strokeCap,
    this.strokeAlign,
    this.constraints,
    this.trackGap,
    @Deprecated(
      'Set this flag to false to opt into the 2024 progress indicator appearance. Defaults to true. '
      'In the future, this flag will default to false. Use ProgressIndicatorThemeData to customize individual properties. '
      'This feature was deprecated after v3.27.0-0.2.pre.',
    )
    this.year2023,
    this.padding,
    this.controller,
  }) : assert(value == null || controller == null, _kValueControllerAssertion),
       waveAmplitude = null,
       wavelength = null,
       waveSpeed = null,
       _indicatorType = _ActivityIndicatorType.adaptive;

  /// Creates a Material 3 Expressive wavy circular progress indicator.
  ///
  /// The active indicator is a wave that is configured with [waveAmplitude],
  /// [wavelength], and [waveSpeed].
  ///
  /// {@macro material_ui.ProgressIndicator.ProgressIndicator}
  const CircularProgressIndicator.wavy({
    super.key,
    super.value,
    super.backgroundColor,
    super.color,
    super.valueColor,
    this.strokeWidth,
    this.strokeAlign,
    super.semanticsLabel,
    super.semanticsValue,
    this.strokeCap,
    this.constraints,
    this.trackGap,
    this.padding,
    this.controller,
    this.waveAmplitude,
    this.wavelength,
    this.waveSpeed,
  }) : assert(value == null || controller == null, _kValueControllerAssertion),
       assert(strokeWidth == null || strokeWidth >= 0),
       assert(trackGap == null || trackGap >= 0),
       assert(waveAmplitude == null || (waveAmplitude >= 0 && waveAmplitude < double.infinity)),
       assert(wavelength == null || (wavelength > 0 && wavelength < double.infinity)),
       assert(waveSpeed == null || (waveSpeed >= 0 && waveSpeed < double.infinity)),
       year2023 = null,
       _indicatorType = _ActivityIndicatorType.wavy;

  final _ActivityIndicatorType _indicatorType;

  /// {@template material_ui.CircularProgressIndicator.trackColor}
  /// Color of the circular track being filled by the circular indicator.
  ///
  /// If [CircularProgressIndicator.backgroundColor] is null then the
  /// ambient [ProgressIndicatorThemeData.circularTrackColor] will be used.
  /// If that is null, then the track will not be painted.
  ///
  /// A [CircularProgressIndicator.wavy] always paints its track, and defaults
  /// to [ColorScheme.secondaryContainer].
  /// {@endtemplate}
  @override
  Color? get backgroundColor => super.backgroundColor;

  /// The width of the line used to draw the circle.
  final double? strokeWidth;

  /// The relative position of the stroke on a [CircularProgressIndicator].
  ///
  /// Values typically range from -1.0 ([strokeAlignInside], inside stroke)
  /// to 1.0 ([strokeAlignOutside], outside stroke),
  /// without any bound constraints (e.g., a value of -2.0 is not typical, but allowed).
  /// A value of 0 ([strokeAlignCenter]) will center the border
  /// on the edge of the widget.
  ///
  /// If [year2023] is true, then the default value is [strokeAlignCenter].
  /// Otherwise, the default value is [strokeAlignInside].
  ///
  /// For a [CircularProgressIndicator.wavy], the default value is
  /// [strokeAlignInside].
  final double? strokeAlign;

  /// The progress indicator's line ending.
  ///
  /// This determines the shape of the stroke ends of the progress indicator.
  /// By default, [strokeCap] is null.
  /// When [value] is null (indeterminate), the stroke ends are set to
  /// [StrokeCap.square]. When [value] is not null, the stroke
  /// ends are set to [StrokeCap.butt].
  ///
  /// Setting [strokeCap] to [StrokeCap.round] will result in a rounded end.
  /// Setting [strokeCap] to [StrokeCap.butt] with [value] == null will result
  /// in a slightly different indeterminate animation; the indicator completely
  /// disappears and reappears on its minimum value.
  /// Setting [strokeCap] to [StrokeCap.square] with [value] != null will
  /// result in a different display of [value]. The indicator will start
  /// drawing from slightly less than the start, and end slightly after
  /// the end. This will produce an alternative result, as the
  /// default behavior, for example, that a [value] of 0.5 starts at 90 degrees
  /// and ends at 270 degrees. With [StrokeCap.square], it could start 85
  /// degrees and end at 275 degrees.
  ///
  /// For a [CircularProgressIndicator.wavy], the stroke cap only sets the shape
  /// of the ends, which never extend past the positions that they represent.
  /// [StrokeCap.round], the default, rounds the ends, while [StrokeCap.butt]
  /// and [StrokeCap.square] both leave them flat.
  final StrokeCap? strokeCap;

  /// Defines minimum and maximum sizes for a [CircularProgressIndicator].
  ///
  /// If null, then the [ProgressIndicatorThemeData.constraints] will be used.
  /// Otherwise, defaults to a minimum width and height of 36 pixels.
  ///
  /// For a [CircularProgressIndicator.wavy], defaults to a minimum width and
  /// height of 48 pixels.
  final BoxConstraints? constraints;

  /// The gap between the active indicator and the background track.
  ///
  /// If [year2023] is true or [ThemeData.useMaterial3] is false, then no track
  /// gap will be drawn.
  ///
  /// Set [trackGap] to 0 to hide the track gap.
  ///
  /// If null, then the [ProgressIndicatorThemeData.trackGap] will be used.
  /// If that is null, then defaults to 4.
  ///
  /// A [CircularProgressIndicator.wavy] draws the track gap regardless of
  /// [year2023] and [ThemeData.useMaterial3].
  final double? trackGap;

  /// When true, the [CircularProgressIndicator] will use the 2023 Material Design 3
  /// appearance.
  ///
  /// If null, then the [ProgressIndicatorThemeData.year2023] will be used.
  /// If that is null, then defaults to true.
  ///
  /// If this is set to false, the [CircularProgressIndicator] will use the
  /// latest Material Design 3 appearance, which was introduced in December 2023.
  ///
  /// If [ThemeData.useMaterial3] is false, then this property is ignored.
  ///
  /// A [CircularProgressIndicator.wavy] ignores this property and
  /// [ProgressIndicatorThemeData.year2023].
  @Deprecated(
    'Set this flag to false to opt into the 2024 progress indicator appearance. Defaults to true. '
    'In the future, this flag will default to false. Use ProgressIndicatorThemeData to customize individual properties. '
    'This feature was deprecated after v3.27.0-0.2.pre.',
  )
  final bool? year2023;

  /// The padding around the indicator track.
  ///
  /// If null, then the [ProgressIndicatorThemeData.circularTrackPadding] will be
  /// used. If that is null and [year2023] is false, then defaults to `EdgeInsets.all(4.0)`
  /// padding. Otherwise, defaults to zero padding.
  ///
  /// A [CircularProgressIndicator.wavy] defaults to zero padding.
  final EdgeInsetsGeometry? padding;

  /// {@macro material_ui.ProgressIndicator.controller}
  ///
  /// For a [CircularProgressIndicator.wavy], the indeterminate animation
  /// repeats 494 times as the controller's value goes from 0.0 to 1.0, which
  /// takes about 6 seconds per repetition at [defaultAnimationDuration].
  ///
  /// See also:
  ///
  ///  * [CircularProgressIndicator.defaultAnimationDuration], default duration
  ///    for one full cycle of the indeterminate animation.
  final AnimationController? controller;

  /// The amplitude of the wave of a [CircularProgressIndicator.wavy], in
  /// logical pixels.
  ///
  /// The peaks of the wave are on the track, and the troughs are about twice
  /// the amplitude closer to the center. The depth of the troughs is
  /// approximate: it is the most accurate when the amplitude is about a tenth
  /// of the [wavelength], and it levels off at roughly 40% of the wavelength.
  ///
  /// A value of 0 makes the active indicator flat.
  ///
  /// If null, then the [ProgressIndicatorThemeData.circularWaveAmplitude] will
  /// be used. If that is null, then defaults to 1.6.
  ///
  /// This property is only used by [CircularProgressIndicator.wavy].
  final double? waveAmplitude;

  /// The wavelength of the wave of a [CircularProgressIndicator.wavy], in
  /// logical pixels.
  ///
  /// The wavelength is the distance between two adjacent peaks, measured along
  /// the ring. The rendered wavelength is adjusted so that a whole number of
  /// waves, at least 5 and at most 200, fits around the ring.
  ///
  /// If null, then the [ProgressIndicatorThemeData.circularWavelength] will be
  /// used. If that is null, then defaults to 15.
  ///
  /// This property is only used by [CircularProgressIndicator.wavy].
  final double? wavelength;

  /// The speed of the wave of a [CircularProgressIndicator.wavy], in logical
  /// pixels per second along the ring.
  ///
  /// A value of 0 stops the wave.
  ///
  /// If null, then the [ProgressIndicatorThemeData.circularWaveSpeed] will be
  /// used. If that is null, then defaults to the [wavelength], which moves the
  /// wave by one wavelength per second.
  ///
  /// This property is only used by [CircularProgressIndicator.wavy].
  final double? waveSpeed;

  /// The indicator stroke is drawn fully inside of the indicator path.
  ///
  /// This is a constant for use with [strokeAlign].
  static const double strokeAlignInside = -1.0;

  /// The indicator stroke is drawn on the center of the indicator path,
  /// with half of the [strokeWidth] on the inside, and the other half
  /// on the outside of the path.
  ///
  /// This is a constant for use with [strokeAlign].
  ///
  /// This is the default value for [strokeAlign].
  static const double strokeAlignCenter = 0.0;

  /// The indicator stroke is drawn on the outside of the indicator path.
  ///
  /// This is a constant for use with [strokeAlign].
  static const double strokeAlignOutside = 1.0;

  /// The default duration for one full cycle of the indeterminate animation.
  ///
  /// During this period, the indicator completes several full rotations.
  ///
  /// This duration is used when the widget creates its own [AnimationController]
  /// because no [controller] was provided, either directly or through a
  /// [ProgressIndicatorTheme].
  static const Duration defaultAnimationDuration = Duration(
    milliseconds: _kIndeterminateCircularDuration,
  );

  @override
  State<CircularProgressIndicator> createState() => _CircularProgressIndicatorState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('waveAmplitude', waveAmplitude, defaultValue: null));
    properties.add(DoubleProperty('wavelength', wavelength, defaultValue: null));
    properties.add(DoubleProperty('waveSpeed', waveSpeed, defaultValue: null));
  }
}

class _CircularProgressIndicatorState extends State<CircularProgressIndicator>
    with SingleTickerProviderStateMixin {
  static const int _pathCount = _kIndeterminateCircularDuration ~/ 1333;
  static const int _rotationCount = _kIndeterminateCircularDuration ~/ 2222;

  static final Animatable<double> _strokeHeadTween = CurveTween(
    curve: const Interval(0.0, 0.5, curve: Curves.fastOutSlowIn),
  ).chain(CurveTween(curve: const SawTooth(_pathCount)));
  static final Animatable<double> _strokeTailTween = CurveTween(
    curve: const Interval(0.5, 1.0, curve: Curves.fastOutSlowIn),
  ).chain(CurveTween(curve: const SawTooth(_pathCount)));
  static final Animatable<double> _offsetTween = CurveTween(curve: const SawTooth(_pathCount));
  static final Animatable<double> _rotationTween = CurveTween(
    curve: const SawTooth(_rotationCount),
  );

  // The indeterminate animation of the wavy indicator takes 6000 ms in
  // Material Components for Android:
  // https://github.com/material-components/material-components-android/blob/master/lib/java/com/google/android/material/progressindicator/CircularIndeterminateRetreatAnimatorDelegate.java
  // The duration of the controller isn't a multiple of that, so the animation
  // repeats the nearest whole number of times per run of the controller.
  static const int _wavyCycleCount = (_kIndeterminateCircularDuration + 3000) ~/ 6000;

  late final AnimationController _internalController;

  @override
  void initState() {
    super.initState();
    _internalController = AnimationController(
      duration: CircularProgressIndicator.defaultAnimationDuration,
      vsync: this,
    );
    _updateControllerAnimatingStatus();
  }

  @override
  void didUpdateWidget(CircularProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateControllerAnimatingStatus();
  }

  @override
  void dispose() {
    _internalController.dispose();
    super.dispose();
  }

  AnimationController get _controller =>
      widget.controller ??
      context.getInheritedWidgetOfExactType<ProgressIndicatorTheme>()?.data.controller ??
      context.findAncestorWidgetOfExactType<Theme>()?.data.progressIndicatorTheme.controller ??
      _internalController;

  void _updateControllerAnimatingStatus() {
    if (widget._effectiveValue == null && !_internalController.isAnimating) {
      _internalController.repeat();
    } else if (widget._effectiveValue != null && _internalController.isAnimating) {
      _internalController.stop();
    }
  }

  Widget _buildCupertinoIndicator(BuildContext context) {
    final Color? tickColor = widget.backgroundColor;
    final double? value = widget._effectiveValue;
    if (value == null) {
      return CupertinoActivityIndicator(key: widget.key, color: tickColor);
    }
    return CupertinoActivityIndicator.partiallyRevealed(
      key: widget.key,
      color: tickColor,
      progress: value,
    );
  }

  Widget _buildMaterialIndicator(
    BuildContext context,
    double headValue,
    double tailValue,
    double offsetValue,
    double rotationValue,
  ) {
    final ProgressIndicatorThemeData indicatorTheme = ProgressIndicatorTheme.of(context);
    final bool year2023 = widget.year2023 ?? indicatorTheme.year2023 ?? true;
    final ProgressIndicatorThemeData defaults = switch (Theme.of(context).useMaterial3) {
      true =>
        year2023
            ? _CircularProgressIndicatorDefaultsM3Year2023(
                context,
                indeterminate: widget._effectiveValue == null,
              )
            : _CircularProgressIndicatorDefaultsM3(
                context,
                indeterminate: widget._effectiveValue == null,
              ),
      false => _CircularProgressIndicatorDefaultsM2(
        context,
        indeterminate: widget._effectiveValue == null,
      ),
    };
    final Color? trackColor =
        widget.backgroundColor ?? indicatorTheme.circularTrackColor ?? defaults.circularTrackColor;
    final double strokeWidth =
        widget.strokeWidth ?? indicatorTheme.strokeWidth ?? defaults.strokeWidth!;
    final double strokeAlign =
        widget.strokeAlign ?? indicatorTheme.strokeAlign ?? defaults.strokeAlign!;
    final StrokeCap? strokeCap = widget.strokeCap ?? indicatorTheme.strokeCap;
    final BoxConstraints constraints =
        widget.constraints ?? indicatorTheme.constraints ?? defaults.constraints!;
    final double? trackGap = year2023
        ? null
        : widget.trackGap ?? indicatorTheme.trackGap ?? defaults.trackGap;
    final EdgeInsetsGeometry? effectivePadding =
        widget.padding ?? indicatorTheme.circularTrackPadding ?? defaults.circularTrackPadding;

    Widget result = ConstrainedBox(
      constraints: constraints,
      child: CustomPaint(
        painter: _CircularProgressIndicatorPainter(
          trackColor: trackColor,
          valueColor: widget._getValueColor(context, defaultColor: defaults.color),
          value: widget._effectiveValue, // may be null
          headValue:
              headValue, // remaining arguments are ignored if widget._effectiveValue is not null
          tailValue: tailValue,
          offsetValue: offsetValue,
          rotationValue: rotationValue,
          strokeWidth: strokeWidth,
          strokeAlign: strokeAlign,
          strokeCap: strokeCap,
          trackGap: trackGap,
          year2023: year2023,
        ),
      ),
    );

    if (effectivePadding != null) {
      result = Padding(padding: effectivePadding, child: result);
    }

    return widget._buildSemanticsWrapper(context: context, child: result);
  }

  Widget _buildWavyIndicator(BuildContext context) {
    final ProgressIndicatorThemeData indicatorTheme = ProgressIndicatorTheme.of(context);
    final defaults = _WavyCircularProgressIndicatorDefaultsM3E(context);

    // ProgressIndicatorThemeData doesn't validate its values, so negative ones
    // are clamped to zero.
    final double strokeWidth = math.max(
      widget.strokeWidth ?? indicatorTheme.strokeWidth ?? defaults.strokeWidth,
      0,
    );
    final double trackGap = math.max(
      widget.trackGap ?? indicatorTheme.trackGap ?? defaults.trackGap,
      0,
    );
    final double waveAmplitude = math.max(
      widget.waveAmplitude ??
          indicatorTheme.circularWaveAmplitude ??
          defaults.circularWaveAmplitude,
      0,
    );
    final double wavelength = math.max(
      widget.wavelength ?? indicatorTheme.circularWavelength ?? defaults.circularWavelength,
      0,
    );
    final double waveSpeed = math.max(
      widget.waveSpeed ?? indicatorTheme.circularWaveSpeed ?? wavelength,
      0,
    );

    final Widget result = Padding(
      padding:
          widget.padding ?? indicatorTheme.circularTrackPadding ?? defaults.circularTrackPadding,
      child: ConstrainedBox(
        constraints: widget.constraints ?? indicatorTheme.constraints ?? defaults.constraints,
        child: _WavyCircularProgressIndicator(
          value: widget._effectiveValue,
          animation: _controller,
          cycleCount: _wavyCycleCount,
          color: widget._getValueColor(context, defaultColor: defaults.color),
          trackColor:
              widget.backgroundColor ??
              indicatorTheme.circularTrackColor ??
              defaults.circularTrackColor,
          strokeWidth: strokeWidth,
          strokeAlign: widget.strokeAlign ?? indicatorTheme.strokeAlign ?? defaults.strokeAlign,
          strokeCap: widget.strokeCap ?? indicatorTheme.strokeCap ?? defaults.strokeCap,
          trackGap: trackGap,
          waveAmplitude: waveAmplitude,
          wavelength: wavelength,
          waveSpeed: waveSpeed,
        ),
      ),
    );

    return widget._buildSemanticsWrapper(context: context, child: result);
  }

  Widget _buildAnimation() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return _buildMaterialIndicator(
          context,
          _strokeHeadTween.evaluate(_controller),
          _strokeTailTween.evaluate(_controller),
          _offsetTween.evaluate(_controller),
          _rotationTween.evaluate(_controller),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext context) {
        switch (widget._indicatorType) {
          case _ActivityIndicatorType.material:
            if (widget._effectiveValue != null) {
              return _buildMaterialIndicator(context, 0.0, 0.0, 0, 0.0);
            }
            return _buildAnimation();
          case _ActivityIndicatorType.adaptive:
            final ThemeData theme = Theme.of(context);
            switch (theme.platform) {
              case TargetPlatform.iOS:
              case TargetPlatform.macOS:
                return _buildCupertinoIndicator(context);
              case TargetPlatform.android:
              case TargetPlatform.fuchsia:
              case TargetPlatform.linux:
              case TargetPlatform.windows:
                if (widget._effectiveValue != null) {
                  return _buildMaterialIndicator(context, 0.0, 0.0, 0, 0.0);
                }
                return _buildAnimation();
            }
          case _ActivityIndicatorType.wavy:
            // The wavy indicator repaints without rebuilding, so a change of
            // the value color has to trigger a rebuild.
            return AnimatedBuilder(
              animation: widget.valueColor ?? kAlwaysCompleteAnimation,
              builder: (BuildContext context, Widget? child) => _buildWavyIndicator(context),
            );
        }
      },
    );
  }
}

/// Paints the track and the active indicator of a
/// [CircularProgressIndicator.wavy].
///
/// Also animates the travel of the wave and the change of its amplitude. The
/// size, the padding, and the semantics are handled by
/// [_CircularProgressIndicatorState], which passes resolved values to this
/// widget.
///
/// The geometry and the motion of the wavy circular progress indicator follow
/// the Compose Material 3 and the Material Components for Android
/// implementations:
/// https://cs.android.com/androidx/platform/frameworks/support/+/androidx-main:compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/WavyProgressIndicator.kt
/// https://github.com/material-components/material-components-android/blob/master/lib/java/com/google/android/material/progressindicator/CircularDrawingDelegate.java
class _WavyCircularProgressIndicator extends StatefulWidget {
  /// Creates a widget that paints a wavy circular progress indicator.
  const _WavyCircularProgressIndicator({
    required this.value,
    required this.animation,
    required this.cycleCount,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
    required this.strokeAlign,
    required this.strokeCap,
    required this.trackGap,
    required this.waveAmplitude,
    required this.wavelength,
    required this.waveSpeed,
  }) : assert(value == null || (value >= 0 && value <= 1)),
       assert(cycleCount > 0),
       assert(strokeWidth >= 0),
       assert(trackGap >= 0),
       assert(waveAmplitude >= 0),
       assert(wavelength >= 0),
       assert(waveSpeed >= 0);

  /// The progress in the range of 0.0 to 1.0, or null for an indeterminate
  /// indicator.
  final double? value;

  /// The animation which drives the indeterminate indicator.
  final Animation<double> animation;

  /// How many times the indeterminate indicator plays while [animation] runs
  /// from 0.0 to 1.0.
  final int cycleCount;

  /// The color of the active indicator.
  final Color color;

  /// The color of the track.
  final Color trackColor;

  /// The width of the active indicator and of the track.
  final double strokeWidth;

  /// The stroke alignment, as in [CircularProgressIndicator.strokeAlign].
  final double strokeAlign;

  /// The shape of the ends of the active indicator and of the track.
  final StrokeCap strokeCap;

  /// The gap between the active indicator and the track.
  final double trackGap;

  /// The amplitude of the wave, in logical pixels.
  final double waveAmplitude;

  /// The distance between two adjacent peaks of the wave, in logical pixels.
  final double wavelength;

  /// The speed of the wave along the ring, in logical pixels per second.
  final double waveSpeed;

  @override
  State<_WavyCircularProgressIndicator> createState() => _WavyCircularProgressIndicatorState();
}

class _WavyCircularProgressIndicatorState extends State<_WavyCircularProgressIndicator>
    with TickerProviderStateMixin {
  // A determinate indicator is flat when its value is at or outside of these
  // bounds.
  static const double _waveProgressMin = 0.1;
  static const double _waveProgressMax = 0.95;

  final _WavyCircularProgressIndicatorShapes _shapes = _WavyCircularProgressIndicatorShapes();

  final _WavyCircularProgressIndicatorDrawingCache _drawingCache =
      _WavyCircularProgressIndicatorDrawingCache();

  /// Ticks while the wave is moving.
  ///
  /// The duration of a wave cycle depends on the size of the ring, which is
  /// only known when painting, so this only accumulates [_waveDistance].
  Ticker? _waveClock;

  /// How far the wave has traveled along the ring, in logical pixels.
  ///
  /// This is accumulated on every tick, so that changing the speed doesn't
  /// change the distance that is already covered.
  final ValueNotifier<double> _waveDistance = ValueNotifier<double>(0);

  /// The elapsed time of [_waveClock] at its previous tick.
  Duration _lastTick = Duration.zero;

  late final AnimationController _amplitudeController;
  late final CurvedAnimation _amplitudeFraction;

  /// Whether the active indicator waves at the current value.
  bool get _isWaving {
    final double? value = widget.value;
    return value == null || (value > _waveProgressMin && value < _waveProgressMax);
  }

  @override
  void initState() {
    super.initState();
    _amplitudeController = AnimationController(
      vsync: this,
      duration: Durations.long2,
      value: _isWaving ? 1 : 0,
    )..addStatusListener(_handleAmplitudeStatusChanged);
    _amplitudeFraction = CurvedAnimation(
      parent: _amplitudeController,
      curve: Easing.standard,
      // Flipped because a reverse curve is evaluated as the value of the
      // controller falls from 1 to 0: the wave flattens slowly at first.
      reverseCurve: Easing.emphasizedAccelerate.flipped,
    );
    _updateWaveClock();
  }

  @override
  void didUpdateWidget(_WavyCircularProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateAmplitude();
    _updateWaveClock();
  }

  @override
  void dispose() {
    _waveClock?.dispose();
    _waveDistance.dispose();
    _amplitudeFraction.dispose();
    _amplitudeController.dispose();
    super.dispose();
  }

  void _handleAmplitudeStatusChanged(AnimationStatus status) {
    _updateWaveClock();
  }

  void _updateAmplitude() {
    if (widget.waveAmplitude == 0) {
      final double target = _isWaving ? 1 : 0;
      if (_amplitudeController.isAnimating || _amplitudeController.value != target) {
        _amplitudeController.value = target;
      }
      return;
    }

    if (_isWaving) {
      if (!_amplitudeController.isForwardOrCompleted) {
        _amplitudeController.forward();
      }
    } else if (_amplitudeController.isForwardOrCompleted) {
      _amplitudeController.reverse();
    }
  }

  void _updateWaveClock() {
    // The wave keeps moving while it flattens.
    final bool isMoving =
        widget.waveAmplitude > 0 && widget.waveSpeed > 0 && !_amplitudeController.isDismissed;

    if (!isMoving) {
      _waveClock?.stop();
      return;
    }

    final Ticker clock = _waveClock ??= createTicker(_handleWaveTick);
    if (!clock.isActive) {
      _lastTick = Duration.zero;
      clock.start();
    }
  }

  void _handleWaveTick(Duration elapsed) {
    final double seconds = (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    _waveDistance.value += seconds * widget.waveSpeed;
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WavyCircularProgressIndicatorPainter(
        shapes: _shapes,
        cache: _drawingCache,
        value: widget.value,
        animation: widget.animation,
        cycleCount: widget.cycleCount,
        color: widget.color,
        trackColor: widget.trackColor,
        strokeWidth: widget.strokeWidth,
        strokeAlign: widget.strokeAlign,
        strokeCap: widget.strokeCap,
        trackGap: widget.trackGap,
        waveAmplitude: widget.waveAmplitude,
        amplitudeFraction: _amplitudeFraction,
        wavelength: widget.wavelength,
        waveDistance: _waveDistance,
      ),
    );
  }
}

class _WavyCircularProgressIndicatorPainter extends CustomPainter {
  _WavyCircularProgressIndicatorPainter({
    required this.shapes,
    required this.cache,
    required this.value,
    required this.animation,
    required this.cycleCount,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
    required this.strokeAlign,
    required this.strokeCap,
    required this.trackGap,
    required this.waveAmplitude,
    required this.amplitudeFraction,
    required this.wavelength,
    required this.waveDistance,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           if (value == null) animation,
           amplitudeFraction,
           waveDistance,
         ]),
       );

  // The indeterminate indicator makes three full turns per cycle.
  static const double _globalRotation = 3 * 2 * math.pi;

  // It also advances by a quarter turn four times per cycle, each time over a
  // twelfth of the cycle.
  static const int _rotationStepCount = 4;
  static const double _rotationStep = math.pi / 2;
  static const double _rotationStepDuration = 1 / 12;
  static const double _rotationStepInterval = 1 / _rotationStepCount;

  // The bounds of the indeterminate sweep, as fractions of the ring.
  static const double _sweepMin = 0.1;
  static const double _sweepMax = 0.87;

  // The angle that the indeterminate indicator starts at, clockwise from 12
  // o'clock.
  static const double _startOffset = math.pi / 2;

  final _WavyCircularProgressIndicatorShapes shapes;
  final _WavyCircularProgressIndicatorDrawingCache cache;
  final double? value;
  final Animation<double> animation;
  final int cycleCount;
  final Color color;
  final Color trackColor;
  final double strokeWidth;
  final double strokeAlign;
  final StrokeCap strokeCap;
  final double trackGap;
  final double waveAmplitude;
  final Animation<double> amplitudeFraction;
  final double wavelength;
  final ValueListenable<double> waveDistance;

  // The fraction of the ring that the indeterminate active indicator covers
  // at `t`, the elapsed fraction of its cycle.
  static double _sweep(double t) {
    // The sweep grows over the first half of the cycle and shrinks over the
    // second, with the same easing.
    final bool growing = t <= 0.5;
    final double eased = Easing.standard.transform(growing ? t * 2 : (t - 0.5) * 2);
    const double range = _sweepMax - _sweepMin;
    return growing ? _sweepMin + range * eased : _sweepMax - range * eased;
  }

  // The stepped part of the indeterminate rotation at `t`, the elapsed
  // fraction of the cycle.
  static double _steppedRotation(double t) {
    final int step = math.min((t / _rotationStepInterval).floor(), _rotationStepCount - 1);
    final double fraction = clampDouble(
      (t - step * _rotationStepInterval) / _rotationStepDuration,
      0,
      1,
    );
    return (step + Easing.standard.transform(fraction)) * _rotationStep;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double progress;
    final double rotation;
    if (value case final double value) {
      progress = value;
      rotation = 0;
    } else {
      final double t = (animation.value * cycleCount) % 1.0;
      progress = _sweep(t);
      rotation = t * _globalRotation + _steppedRotation(t) + _startOffset;
    }

    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 + strokeWidth / 2 * strokeAlign;
    if (radius <= 0) {
      // The stroke leaves no room for a ring.
      cache.clear();
      return;
    }

    shapes.update(radius: radius, wavelength: wavelength, amplitude: waveAmplitude);

    // The traveled distance as a fraction of a lap. Whole wave cycles are
    // dropped, as the ring looks the same after each of them.
    final double waveOffset =
        (waveDistance.value / (2 * math.pi * radius)) % (1 / shapes.vertexCount);

    cache.update(
      shapes: shapes,
      center: center,
      radius: radius,
      progress: progress,
      amplitudeFraction: waveAmplitude > 0 ? amplitudeFraction.value : 0,
      waveOffset: waveOffset,
      trackGap: trackGap,
      strokeWidth: strokeWidth,
      roundEnds: strokeCap == StrokeCap.round,
    );

    if (rotation != 0) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(rotation)
        ..translate(-center.dx, -center.dy);
    }

    _paintSegment(canvas, cache.track, trackColor);
    _paintSegment(canvas, cache.activeIndicator, color);

    if (rotation != 0) {
      canvas.restore();
    }
  }

  void _paintSegment(Canvas canvas, _WavyCircularProgressIndicatorSegment segment, Color color) {
    if (segment.path case final Path path) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          // The path is inset by the radius of its round ends, which the caps
          // restore.
          ..strokeCap = strokeCap == StrokeCap.round ? StrokeCap.round : StrokeCap.butt,
      );
    } else if (segment.dotCenter case final Offset dotCenter) {
      canvas.drawCircle(dotCenter, segment.dotRadius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_WavyCircularProgressIndicatorPainter oldDelegate) {
    return oldDelegate.shapes != shapes ||
        oldDelegate.cache != cache ||
        oldDelegate.value != value ||
        oldDelegate.animation != animation ||
        oldDelegate.cycleCount != cycleCount ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.strokeAlign != strokeAlign ||
        oldDelegate.strokeCap != strokeCap ||
        oldDelegate.trackGap != trackGap ||
        oldDelegate.waveAmplitude != waveAmplitude ||
        oldDelegate.amplitudeFraction != amplitudeFraction ||
        oldDelegate.wavelength != wavelength ||
        oldDelegate.waveDistance != waveDistance;
  }
}

/// The shapes that the ring is drawn from.
///
/// The active indicator is a [Morph] from a circle to a star, so a change of
/// the amplitude interpolates between the two instead of rebuilding them.
class _WavyCircularProgressIndicatorShapes {
  static const CornerRounding _rounding = CornerRounding(radius: 0.35, smoothing: 0.4);
  static const CornerRounding _innerRounding = CornerRounding(radius: 0.5);

  // The angle of 12 o'clock, where the ring starts.
  static const double _startAngle = -math.pi / 2;

  // The fewest and the most wave cycles that the ring is drawn with.
  //
  // The cost of building the shapes grows faster than the number of cycles, so
  // the maximum keeps a wavelength close to zero from stalling a frame.
  static const int _minVertexCount = 5;
  static const int _maxVertexCount = 200;

  // The bounds of the inner radius of the star, relative to its outer radius.
  // The star degenerates at 0 and at 1.
  static const double _minInnerRadius = 0.05;
  static const double _maxInnerRadius = 0.99;

  // How much deeper than requested the star is plotted, to make up for the
  // depth that its rounded corners remove.
  static const double _roundingDepthCompensation = 2.25;

  int _vertexCount = 0;
  double _innerRadius = 0;
  int _generation = 0;
  late RoundedPolygon _circle;
  late Morph _morph;

  /// A number that changes whenever the shapes are rebuilt.
  int get generation => _generation;

  /// The number of wave cycles around the ring.
  int get vertexCount => _vertexCount;

  /// Rebuilds the shapes if the given geometry requires different ones.
  void update({required double radius, required double wavelength, required double amplitude}) {
    assert(radius > 0);
    assert(wavelength >= 0);
    assert(amplitude >= 0);

    // Clamped before rounding, as a wavelength of zero gives an infinite
    // count.
    final int vertexCount = clampDouble(
      2 * math.pi * radius / wavelength,
      _minVertexCount.toDouble(),
      _maxVertexCount.toDouble(),
    ).round();
    // The rounded corners of the star make its wave shallower than the
    // distance between its radii, so the inner radius is moved further in.
    final double innerRadius = clampDouble(
      1 - 2 * _roundingDepthCompensation * amplitude / radius,
      _minInnerRadius,
      _maxInnerRadius,
    );

    if (vertexCount == _vertexCount && innerRadius == _innerRadius) {
      return;
    }

    final circle = RoundedPolygon.circle(numVertices: vertexCount);

    final star = RoundedPolygon.star(
      numVerticesPerRadius: vertexCount,
      innerRadius: innerRadius,
      rounding: _rounding,
      innerRounding: _innerRounding,
    );
    // The rounded corners also keep the peaks of the star short of its outer
    // radius, so the star is scaled up to put the peaks on the ring.
    final double peak = star.calculateMaxBounds().width / 2;

    final morph = Morph(circle, star.transformed((double x, double y) => (x / peak, y / peak)));

    // Assigned last, so that a failure to build the shapes keeps the previous
    // ones.
    _circle = circle;
    _morph = morph;
    _vertexCount = vertexCount;
    _innerRadius = innerRadius;
    _generation += 1;
  }

  /// Two laps of the ring at the morph [progress], from a circle at 0 to the
  /// wave at its full amplitude at 1.
  Path activeIndicatorPath(double progress) {
    return _morph.toPath(progress, startAngle: _startAngle, repeatPath: true);
  }

  /// Two laps of the circle that the track is drawn along.
  Path trackPath() {
    return _circle.toPath(startAngle: _startAngle, repeatPath: true);
  }
}

/// What is painted for the track or the active indicator: a stroked path, a
/// dot, or nothing.
class _WavyCircularProgressIndicatorSegment {
  Path? path;
  Offset? dotCenter;
  double dotRadius = 0;

  void clear() {
    path = null;
    dotCenter = null;
    dotRadius = 0;
  }
}

/// Cuts the track and the active indicator out of the ring, and caches them
/// between paints.
class _WavyCircularProgressIndicatorDrawingCache {
  // The fraction of the ring within which a nearly complete segment is
  // extended, so that its round ends overlap instead of leaving a seam.
  static const double _roundEndRampDownThreshold = 0.01;

  Offset _center = Offset.zero;
  double _radius = -1;
  int _shapesGeneration = -1;
  double _amplitudeFraction = -1;
  double _trackGap = -1;
  double _strokeWidth = -1;
  bool? _roundEnds;
  double _progress = -1;
  double _waveOffset = -1;

  late PathMetric _activeIndicatorMetric;
  late PathMetric _trackMetric;

  // The length of one lap. The measured paths hold two laps, so that a segment
  // can cross the point where the ring closes.
  double _activeIndicatorLength = 0;
  double _trackLength = 0;

  final _WavyCircularProgressIndicatorSegment track = _WavyCircularProgressIndicatorSegment();
  final _WavyCircularProgressIndicatorSegment activeIndicator =
      _WavyCircularProgressIndicatorSegment();

  /// Clears the cache, so that nothing is painted until the next [update].
  void clear() {
    _radius = -1;
    track.clear();
    activeIndicator.clear();
  }

  void update({
    required _WavyCircularProgressIndicatorShapes shapes,
    required Offset center,
    required double radius,
    required double progress,
    required double amplitudeFraction,
    required double waveOffset,
    required double trackGap,
    required double strokeWidth,
    required bool roundEnds,
  }) {
    assert(progress >= 0 && progress <= 1);
    assert(amplitudeFraction >= 0 && amplitudeFraction <= 1);
    assert(waveOffset >= 0 && waveOffset <= 1);

    final bool geometryChanged =
        _center != center || _radius != radius || _shapesGeneration != shapes.generation;
    // Only the active indicator depends on the amplitude.
    final bool activeIndicatorChanged = geometryChanged || _amplitudeFraction != amplitudeFraction;
    if (activeIndicatorChanged) {
      // The shapes have a radius of one and are centered on the origin.
      final Float64List placement =
          (Matrix4.identity()
                ..translateByDouble(center.dx, center.dy, 0, 1)
                ..scaleByDouble(radius, radius, 1, 1))
              .storage;

      final PathMetric? activeIndicatorMetric = _measure(
        shapes.activeIndicatorPath(amplitudeFraction).transform(placement),
      );
      final PathMetric? trackMetric = geometryChanged
          ? _measure(shapes.trackPath().transform(placement))
          : _trackMetric;
      if (activeIndicatorMetric == null || trackMetric == null) {
        // The ring is too small to be measured.
        clear();
        return;
      }

      _activeIndicatorMetric = activeIndicatorMetric;
      _activeIndicatorLength = activeIndicatorMetric.length / 2;
      _trackMetric = trackMetric;
      _trackLength = trackMetric.length / 2;

      _center = center;
      _radius = radius;
      _shapesGeneration = shapes.generation;
      _amplitudeFraction = amplitudeFraction;
    }

    final bool endsChanged =
        _trackGap != trackGap || _strokeWidth != strokeWidth || _roundEnds != roundEnds;
    _trackGap = trackGap;
    _strokeWidth = strokeWidth;
    _roundEnds = roundEnds;

    // The track doesn't depend on the wave offset, so it is only cut again
    // when something else changes.
    final bool trackChanged = geometryChanged || endsChanged || _progress != progress;
    if (!trackChanged && !activeIndicatorChanged && _waveOffset == waveOffset) {
      return;
    }
    _progress = progress;
    _waveOffset = waveOffset;

    // The radius of the round ends of a segment, by which its path is inset at
    // both ends.
    final double endRadius = roundEnds ? strokeWidth / 2 : 0;

    // The length added to a segment that nearly closes the ring, so that its
    // round ends overlap instead of leaving a seam.
    double overshootFor(double fraction) {
      final double excess = fraction - (1 - _roundEndRampDownThreshold);
      return excess > 0 ? excess * endRadius * 2 / _roundEndRampDownThreshold : 0;
    }

    if (trackChanged) {
      track.clear();
      if (progress < 1) {
        // The gap grows from zero with the progress, so that it doesn't appear
        // abruptly.
        final double gap =
            trackGap *
            clampDouble(progress, 0, _kTrackGapRampDownThreshold) /
            _kTrackGapRampDownThreshold;
        double tail = progress * _trackLength + gap;
        double head = _trackLength - gap;
        final double overshoot = overshootFor((head - tail) / _trackLength);
        tail -= overshoot / 2;
        head += overshoot / 2;

        _cut(_trackMetric, tail, head, endRadius, 0, track);
      }
    }

    activeIndicator.clear();
    if (progress > 0) {
      // The wave moves by cutting the segment further along the path and
      // rotating it back by the same angle.
      final double tail = waveOffset * _activeIndicatorLength;
      final double head = tail + progress * _activeIndicatorLength + overshootFor(progress);

      _cut(
        _activeIndicatorMetric,
        tail,
        head,
        endRadius,
        -waveOffset * 2 * math.pi,
        activeIndicator,
      );
    }
  }

  // The metric of the contour of `path`, or null if the path is too small to
  // have one.
  PathMetric? _measure(Path path) {
    final Iterator<PathMetric> metrics = path.computeMetrics().iterator;
    return metrics.moveNext() && metrics.current.length > 0 ? metrics.current : null;
  }

  // Sets `segment` to the part of `metric` between the distances `tail` and
  // `head`, rotated by `rotation` around the center of the ring.
  void _cut(
    PathMetric metric,
    double tail,
    double head,
    double endRadius,
    double rotation,
    _WavyCircularProgressIndicatorSegment segment,
  ) {
    final double length = head - tail;
    if (length <= 0) {
      return;
    }

    if (length < endRadius * 2) {
      // The segment is shorter than its two round ends, so it is painted as a
      // dot that shrinks to nothing with it. A round stroke cap can't do that,
      // as it is always as wide as the stroke.
      final double scale = length / (endRadius * 2);
      final Tangent? tangent = metric.getTangentForOffset(tail + endRadius * scale);
      if (tangent == null) {
        return;
      }
      final Offset position = tangent.position;
      segment
        ..dotCenter = rotation == 0 ? position : _rotate(position, rotation)
        ..dotRadius = endRadius * scale;
      return;
    }

    final Path path = metric.extractPath(
      math.max(tail + endRadius, 0),
      math.min(head - endRadius, metric.length),
    );
    segment.path = rotation == 0
        ? path
        : path.transform(
            (Matrix4.identity()
                  ..translateByDouble(_center.dx, _center.dy, 0, 1)
                  ..rotateZ(rotation)
                  ..translateByDouble(-_center.dx, -_center.dy, 0, 1))
                .storage,
          );
  }

  Offset _rotate(Offset point, double rotation) {
    final Offset delta = point - _center;
    final double cos = math.cos(rotation);
    final double sin = math.sin(rotation);
    return _center + Offset(delta.dx * cos - delta.dy * sin, delta.dx * sin + delta.dy * cos);
  }
}

class _RefreshProgressIndicatorPainter extends _CircularProgressIndicatorPainter {
  _RefreshProgressIndicatorPainter({
    required super.valueColor,
    required super.value,
    required super.headValue,
    required super.tailValue,
    required super.offsetValue,
    required super.rotationValue,
    required super.strokeWidth,
    required super.strokeAlign,
    required this.arrowheadScale,
    required super.strokeCap,
  });

  final double arrowheadScale;

  void paintArrowhead(Canvas canvas, Size size) {
    // ux, uy: a unit vector whose direction parallels the base of the arrowhead.
    // (So ux, -uy points in the direction the arrowhead points.)
    final double arcEnd = arcStart + arcSweep;
    final double ux = math.cos(arcEnd);
    final double uy = math.sin(arcEnd);

    assert(size.width == size.height);
    final double radius = size.width / 2.0;
    final double arrowheadPointX = radius + ux * radius + -uy * strokeWidth * 2.0 * arrowheadScale;
    final double arrowheadPointY = radius + uy * radius + ux * strokeWidth * 2.0 * arrowheadScale;
    final double arrowheadRadius = strokeWidth * 2.0 * arrowheadScale;
    final double innerRadius = radius - arrowheadRadius;
    final double outerRadius = radius + arrowheadRadius;

    final path = Path()
      ..moveTo(radius + ux * innerRadius, radius + uy * innerRadius)
      ..lineTo(radius + ux * outerRadius, radius + uy * outerRadius)
      ..lineTo(arrowheadPointX, arrowheadPointY)
      ..close();

    final paint = Paint()
      ..color = valueColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    super.paint(canvas, size);
    if (arrowheadScale > 0.0) {
      paintArrowhead(canvas, size);
    }
  }
}

/// An indicator for the progress of refreshing the contents of a widget.
///
/// Typically used for swipe-to-refresh interactions. See [RefreshIndicator] for
/// a complete implementation of swipe-to-refresh driven by a [Scrollable]
/// widget.
///
/// The indicator arc is displayed with [valueColor], an animated value. To
/// specify a constant color use: `AlwaysStoppedAnimation<Color>(color)`.
///
/// See also:
///
///  * [RefreshIndicator], which automatically displays a [CircularProgressIndicator]
///    when the underlying vertical scrollable is overscrolled.
class RefreshProgressIndicator extends CircularProgressIndicator {
  /// Creates a refresh progress indicator.
  ///
  /// Rather than creating a refresh progress indicator directly, consider using
  /// a [RefreshIndicator] together with a [Scrollable] widget.
  ///
  /// {@macro material_ui.ProgressIndicator.ProgressIndicator}
  const RefreshProgressIndicator({
    super.key,
    super.value,
    super.backgroundColor,
    super.color,
    super.valueColor,
    super.strokeWidth = defaultStrokeWidth, // Different default than CircularProgressIndicator.
    super.strokeAlign,
    super.semanticsLabel,
    super.semanticsValue,
    super.strokeCap,
    this.elevation = 2.0,
    this.indicatorMargin = const EdgeInsets.all(4.0),
    this.indicatorPadding = const EdgeInsets.all(12.0),
  });

  /// {@macro material_ui.material.elevation}
  final double elevation;

  /// The amount of space by which to inset the whole indicator.
  /// It accommodates the [elevation] of the indicator.
  final EdgeInsetsGeometry indicatorMargin;

  /// The amount of space by which to inset the inner refresh indicator.
  final EdgeInsetsGeometry indicatorPadding;

  /// Default stroke width.
  static const double defaultStrokeWidth = 2.5;

  /// {@template material_ui.RefreshProgressIndicator.backgroundColor}
  /// Background color of that fills the circle under the refresh indicator.
  ///
  /// If [RefreshIndicator.backgroundColor] is null then the
  /// ambient [ProgressIndicatorThemeData.refreshBackgroundColor] will be used.
  /// If that is null, then the ambient theme's [ThemeData.canvasColor]
  /// will be used.
  /// {@endtemplate}
  @override
  Color? get backgroundColor => super.backgroundColor;

  @override
  State<CircularProgressIndicator> createState() => _RefreshProgressIndicatorState();
}

class _RefreshProgressIndicatorState extends _CircularProgressIndicatorState {
  static const double _indicatorSize = 41.0;

  /// Interval for arrow head to fully grow.
  static const double _strokeHeadInterval = 0.33;

  late final Animatable<double> _convertTween = CurveTween(
    curve: const Interval(0.1, _strokeHeadInterval),
  );

  late final Animatable<double> _additionalRotationTween = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      // Makes arrow to expand a little bit earlier, to match the Android look.
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -0.1, end: -0.2),
        weight: _strokeHeadInterval,
      ),
      // Additional rotation after the arrow expanded
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -0.2, end: 1.35),
        weight: 1 - _strokeHeadInterval,
      ),
    ],
  );

  // Last value received from the widget before null.
  double? _lastValue;

  /// Force casting the widget as [RefreshProgressIndicator].
  @override
  RefreshProgressIndicator get widget => super.widget as RefreshProgressIndicator;

  // Always show the indeterminate version of the circular progress indicator.
  //
  // When value is non-null the sweep of the progress indicator arrow's arc
  // varies from 0 to about 300 degrees.
  //
  // When value is null the arrow animation starting from wherever we left it.
  @override
  Widget build(BuildContext context) {
    final double? value = widget._effectiveValue;
    if (value != null) {
      _lastValue = value;
      _controller.value =
          _convertTween.transform(value) * (1333 / 2 / _kIndeterminateCircularDuration);
    }
    return _buildAnimation();
  }

  @override
  Widget _buildAnimation() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return _buildMaterialIndicator(
          context,
          // Lengthen the arc a little
          1.05 * _CircularProgressIndicatorState._strokeHeadTween.transform(_controller.value),
          _CircularProgressIndicatorState._strokeTailTween.transform(_controller.value),
          _CircularProgressIndicatorState._offsetTween.transform(_controller.value),
          _CircularProgressIndicatorState._rotationTween.transform(_controller.value),
        );
      },
    );
  }

  @override
  Widget _buildMaterialIndicator(
    BuildContext context,
    double headValue,
    double tailValue,
    double offsetValue,
    double rotationValue,
  ) {
    final double? value = widget._effectiveValue;
    final double arrowheadScale = value == null
        ? 0.0
        : const Interval(0.1, _strokeHeadInterval).transform(value);
    final double rotation;

    if (value == null && _lastValue == null) {
      rotation = 0.0;
    } else {
      rotation = math.pi * _additionalRotationTween.transform(value ?? _lastValue!);
    }

    Color valueColor = widget._getValueColor(context);
    final double opacity = valueColor.opacity;
    valueColor = valueColor.withOpacity(1.0);

    final ProgressIndicatorThemeData defaults = switch (Theme.of(context).useMaterial3) {
      true => _CircularProgressIndicatorDefaultsM3Year2023(context, indeterminate: value == null),
      false => _CircularProgressIndicatorDefaultsM2(context, indeterminate: value == null),
    };
    final ProgressIndicatorThemeData indicatorTheme = ProgressIndicatorTheme.of(context);
    final Color backgroundColor =
        widget.backgroundColor ??
        indicatorTheme.refreshBackgroundColor ??
        Theme.of(context).canvasColor;
    final double strokeWidth =
        widget.strokeWidth ?? indicatorTheme.strokeWidth ?? defaults.strokeWidth!;
    final double strokeAlign =
        widget.strokeAlign ?? indicatorTheme.strokeAlign ?? defaults.strokeAlign!;
    final StrokeCap? strokeCap = widget.strokeCap ?? indicatorTheme.strokeCap;

    return widget._buildSemanticsWrapper(
      context: context,
      child: Padding(
        padding: widget.indicatorMargin,
        child: SizedBox.fromSize(
          size: const Size.square(_indicatorSize),
          child: Material(
            type: MaterialType.circle,
            color: backgroundColor,
            elevation: widget.elevation,
            child: Padding(
              padding: widget.indicatorPadding,
              child: Opacity(
                opacity: opacity,
                child: Transform.rotate(
                  angle: rotation,
                  child: CustomPaint(
                    painter: _RefreshProgressIndicatorPainter(
                      valueColor: valueColor,
                      value: null, // Draw the indeterminate progress indicator.
                      headValue: headValue,
                      tailValue: tailValue,
                      offsetValue: offsetValue,
                      rotationValue: rotationValue,
                      strokeWidth: strokeWidth,
                      strokeAlign: strokeAlign,
                      arrowheadScale: arrowheadScale,
                      strokeCap: strokeCap,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Hand coded defaults based on Material Design 2.
class _CircularProgressIndicatorDefaultsM2 extends ProgressIndicatorThemeData {
  _CircularProgressIndicatorDefaultsM2(this.context, {required this.indeterminate});

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;
  final bool indeterminate;

  @override
  Color get color => _colors.primary;

  @override
  double? get strokeWidth => 4.0;

  @override
  double? get strokeAlign => CircularProgressIndicator.strokeAlignCenter;

  @override
  BoxConstraints get constraints => const BoxConstraints(minWidth: 36.0, minHeight: 36.0);
}

class _LinearProgressIndicatorDefaultsM2 extends ProgressIndicatorThemeData {
  _LinearProgressIndicatorDefaultsM2(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => _colors.primary;

  @override
  Color get linearTrackColor => _colors.background;

  @override
  double get linearMinHeight => 4.0;
}

class _CircularProgressIndicatorDefaultsM3Year2023 extends ProgressIndicatorThemeData {
  _CircularProgressIndicatorDefaultsM3Year2023(this.context, {required this.indeterminate});

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;
  final bool indeterminate;

  @override
  Color get color => _colors.primary;

  @override
  double get strokeWidth => 4.0;

  @override
  double? get strokeAlign => CircularProgressIndicator.strokeAlignCenter;

  @override
  BoxConstraints get constraints => const BoxConstraints(minWidth: 36.0, minHeight: 36.0);
}

class _LinearProgressIndicatorDefaultsM3Year2023 extends ProgressIndicatorThemeData {
  _LinearProgressIndicatorDefaultsM3Year2023(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => _colors.primary;

  @override
  Color get linearTrackColor => _colors.secondaryContainer;

  @override
  double get linearMinHeight => 4.0;
}
