// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'package:flutter/widgets.dart';
///
/// @docImport 'app.dart';
/// @docImport 'floating_action_button.dart';
/// @docImport 'icon_button.dart';
/// @docImport 'popup_menu.dart';
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'text_theme.dart';
import 'theme.dart';
import 'tooltip_theme.dart';
import 'tooltip_visibility.dart';

/// A Material Design tooltip.
///
/// Tooltips provide text labels which help explain the function of a button or
/// other user interface action. Wrap the button in a [Tooltip] widget and provide
/// a message which will be shown when the widget is long pressed.
///
/// Many widgets, such as [IconButton], [FloatingActionButton], and
/// [PopupMenuButton] have a `tooltip` property that, when non-null, causes the
/// widget to include a [Tooltip] in its build.
///
/// Tooltips improve the accessibility of visual widgets by proving a textual
/// representation of the widget, which, for example, can be vocalized by a
/// screen reader.
///
/// Learn more about [Tooltip] on the [Flutter YouTube channel](https://www.youtube.com/watch?v=EeEfD5fI-5Q).
///
/// <callout-box>
///
/// This example show a basic [Tooltip] which has a [Text] as child.
/// [message] contains your label to be shown by the tooltip when
/// the child that Tooltip wraps is hovered over on web or desktop. On mobile,
/// the tooltip is shown when the widget is long pressed.
///
/// This tooltip will default to showing above the [Text] instead of below
/// because its ambient [TooltipThemeData.preferBelow] is false.
/// (See the use of [MaterialApp.theme].)
/// Setting that piece of theme data is recommended to avoid having a finger or
/// cursor hide the tooltip. For other ways to set that piece of theme data see:
///
/// * [Theme.data], [ThemeData.tooltipTheme]
/// * [TooltipTheme.data]
///
/// or it can be set directly on each tooltip with [Tooltip.preferBelow].
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/tooltip/tooltip.0.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This example covers most of the attributes available in Tooltip.
/// `decoration` has been used to give a gradient and borderRadius to Tooltip.
/// `constraints` has been used to set the minimum width of the Tooltip.
/// `preferBelow` is true; the tooltip will prefer showing below [Tooltip]'s child widget.
/// However, it may show the tooltip above if there's not enough space
/// below the widget.
/// `textStyle` has been used to set the font size of the 'message'.
/// `showDuration` accepts a Duration to continue showing the message after the long
/// press has been released or the mouse pointer exits the child widget.
/// `waitDuration` accepts a Duration for which a mouse pointer has to hover over the child
/// widget before the tooltip is shown.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/tooltip/tooltip.1.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This example shows a rich [Tooltip] that specifies the [richMessage]
/// parameter instead of the [message] parameter (only one of these may be
/// non-null. Any [InlineSpan] can be specified for the [richMessage] attribute,
/// including [WidgetSpan].
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/tooltip/tooltip.2.dart#body}
///
/// </callout-box>
///
/// <callout-box>
///
/// This example shows how [Tooltip] can be shown manually with [TooltipTriggerMode.manual]
/// by calling the [TooltipState.ensureTooltipVisible] function.
///
// TODO(framework): Replace the following block with a @dartpad directive
// when it's supported. https://github.com/dart-lang/dartdoc/issues/4123
/// {@macro material_ui.dartpad_guide}
///
/// {@example /example/lib/tooltip/tooltip.3.dart#body}
///
/// </callout-box>
///
/// See also:
///
///  * <https://material.io/design/components/tooltips.html>
///  * [TooltipTheme] or [ThemeData.tooltipTheme]
///  * [TooltipVisibility]
class Tooltip extends StatefulWidget {
  /// Creates a tooltip.
  ///
  /// By default, tooltips should adhere to the
  /// [Material specification](https://material.io/design/components/tooltips.html#spec).
  /// If the optional constructor parameters are not defined, the values
  /// provided by [TooltipTheme.of] will be used if a [TooltipTheme] is present
  /// or specified in [ThemeData].
  ///
  /// All parameters that are defined in the constructor will
  /// override the default values _and_ the values in [TooltipTheme.of].
  ///
  /// Only one of [message] and [richMessage] may be non-null.
  const Tooltip({
    super.key,
    this.message,
    this.richMessage,
    @Deprecated(
      'Use Tooltip.constraints instead. '
      'This feature was deprecated after v3.30.0-0.1.pre.',
    )
    this.height,
    this.constraints,
    this.padding,
    this.margin,
    this.verticalOffset,
    this.preferBelow,
    this.excludeFromSemantics,
    this.decoration,
    this.textStyle,
    this.textAlign,
    this.waitDuration,
    this.showDuration,
    this.exitDuration,
    this.enableTapToDismiss = true,
    this.triggerMode,
    this.enableFeedback,
    this.onTriggered,
    this.mouseCursor,
    this.ignorePointer,
    this.showOnFocus,
    this.positionDelegate,
    this.child,
  }) : assert(
         (message == null) != (richMessage == null),
         'Either `message` or `richMessage` must be specified',
       ),
       assert(
         height == null || constraints == null,
         'Only one of `height` and `constraints` may be specified.',
       );

  /// The text to display in the tooltip.
  ///
  /// Only one of [message] and [richMessage] may be non-null.
  final String? message;

  /// The rich text to display in the tooltip.
  ///
  /// Only one of [message] and [richMessage] may be non-null.
  final InlineSpan? richMessage;

  /// The minimum height of the [Tooltip]'s message.
  @Deprecated(
    'Use Tooltip.constraints instead. '
    'This feature was deprecated after v3.30.0-0.1.pre.',
  )
  final double? height;

  /// Constrains the size of the [Tooltip]'s message.
  ///
  /// If null, then the [TooltipThemeData.constraints] of the ambient [ThemeData.tooltipTheme]
  /// will be used. If that is also null, then a default value will be picked based on the current
  /// platform. For desktop platforms, the default value is `BoxConstraints(minHeight: 24.0)`,
  /// while for mobile platforms the default value is `BoxConstraints(minHeight: 32.0)`.
  final BoxConstraints? constraints;

  /// The amount of space by which to inset the [Tooltip]'s message.
  ///
  /// On mobile, defaults to 16.0 logical pixels horizontally and 4.0 vertically.
  /// On desktop, defaults to 8.0 logical pixels horizontally and 4.0 vertically.
  final EdgeInsetsGeometry? padding;

  /// The empty space that surrounds the tooltip.
  ///
  /// Defines the tooltip's outer [Container.margin]. By default, a
  /// long tooltip will span the width of its window. If long enough,
  /// a tooltip might also span the window's height. This property allows
  /// one to define how much space the tooltip must be inset from the edges
  /// of their display window.
  ///
  /// If this property is null, then [TooltipThemeData.margin] is used.
  /// If [TooltipThemeData.margin] is also null, the default margin is
  /// 0.0 logical pixels on all sides.
  ///
  /// See also:
  ///
  ///  * [constraints], which allow setting an explicit size for the tooltip.
  final EdgeInsetsGeometry? margin;

  /// The vertical gap between the widget and the displayed tooltip.
  ///
  /// When [preferBelow] is set to true and tooltips have sufficient space to
  /// display themselves, this property defines how much vertical space
  /// tooltips will position themselves under their corresponding widgets.
  /// Otherwise, tooltips will position themselves above their corresponding
  /// widgets with the given offset.
  final double? verticalOffset;

  /// Whether the tooltip defaults to being displayed below the widget.
  ///
  /// If there is insufficient space to display the tooltip in
  /// the preferred direction, the tooltip will be displayed in the opposite
  /// direction.
  ///
  /// If this property is null, then [TooltipThemeData.preferBelow] is used.
  /// If that is also null, the default value is true.
  ///
  /// Applying [TooltipThemeData.preferBelow]: `false` for the entire app
  /// is recommended to avoid having a finger or cursor hide a tooltip.
  final bool? preferBelow;

  /// Whether the tooltip's [message] or [richMessage] should be excluded from
  /// the semantics tree.
  ///
  /// Defaults to false. A tooltip will add a [Semantics] label that is set to
  /// [Tooltip.message] if non-null, or the plain text value of
  /// [Tooltip.richMessage] otherwise. Set this property to true if the app is
  /// going to provide its own custom semantics label.
  final bool? excludeFromSemantics;

  /// The widget below this widget in the tree.
  ///
  /// {@macro flutter.widgets.ProxyWidget.child}
  final Widget? child;

  /// Specifies the tooltip's shape and background color.
  ///
  /// The tooltip shape defaults to a rounded rectangle with a border radius of
  /// 4.0. Tooltips will also default to an opacity of 90% and with the color
  /// [Colors.grey]\[700\] if [ThemeData.brightness] is [Brightness.light], and
  /// [Colors.white] if it is [Brightness.dark].
  final Decoration? decoration;

  /// The style to use for the message of the tooltip.
  ///
  /// If null, the message's [TextStyle] will be determined based on
  /// [ThemeData]. If [ThemeData.brightness] is set to [Brightness.dark],
  /// [TextTheme.bodyMedium] of [ThemeData.textTheme] will be used with
  /// [Colors.white]. Otherwise, if [ThemeData.brightness] is set to
  /// [Brightness.light], [TextTheme.bodyMedium] of [ThemeData.textTheme] will be
  /// used with [Colors.black].
  final TextStyle? textStyle;

  /// How the message of the tooltip is aligned horizontally.
  ///
  /// If this property is null, then [TooltipThemeData.textAlign] is used.
  /// If [TooltipThemeData.textAlign] is also null, the default value is
  /// [TextAlign.start].
  final TextAlign? textAlign;

  /// {@macro flutter.widgets.RawTooltip.hoverDelay}
  final Duration? waitDuration;

  /// {@macro flutter.widgets.RawTooltip.touchDelay}
  ///
  /// See also:
  ///
  ///  * [exitDuration], which allows configuring the time until a pointer
  /// disappears when hovering.
  final Duration? showDuration;

  /// {@macro flutter.widgets.RawTooltip.dismissDelay}
  ///
  /// See also:
  ///
  ///  * [showDuration], which allows configuring the length of time that a
  /// tooltip will be visible after touch events are released.
  final Duration? exitDuration;

  /// {@macro flutter.widgets.RawTooltip.enableTapToDismiss}
  final bool enableTapToDismiss;

  /// {@macro flutter.widgets.RawTooltip.triggerMode}
  ///
  /// If this property is null, then [TooltipThemeData.triggerMode] is used.
  /// If [TooltipThemeData.triggerMode] is also null, the default mode is
  /// [TooltipTriggerMode.longPress].
  final TooltipTriggerMode? triggerMode;

  /// {@macro flutter.widgets.RawTooltip.enableFeedback}
  final bool? enableFeedback;

  /// {@macro flutter.widgets.RawTooltip.onTriggered}
  final TooltipTriggeredCallback? onTriggered;

  /// The cursor for a mouse pointer when it enters or is hovering over the
  /// widget.
  ///
  /// If this property is null, [MouseCursor.defer] will be used.
  final MouseCursor? mouseCursor;

  /// Whether this tooltip should be invisible to hit testing.
  ///
  /// If this property is null, then [TooltipThemeData.ignorePointer] is used.
  /// If that is also null, pointer events are ignored unless the tooltip has a
  /// [richMessage] instead of a [message]. A [message] tooltip that ignores
  /// pointer events this way still stays visible while a mouse pointer moves
  /// from [child] onto the tooltip and rests over it, as required by WCAG 2.2
  /// Success Criterion 1.4.13 (Content on Hover or Focus), while clicks,
  /// hovers, and scrolls still reach the widgets beneath the tooltip.
  ///
  /// If true, the tooltip is invisible to hit testing and is dismissed once the
  /// mouse pointer leaves [child], even if the pointer moves onto the tooltip.
  ///
  /// If false, the tooltip absorbs pointer events, so it stays visible while
  /// hovered but blocks interactions with the widgets beneath it.
  ///
  /// See also:
  ///
  /// * [IgnorePointer], for more information about how pointer events are
  /// handled or ignored.
  final bool? ignorePointer;

  /// Whether the tooltip is shown when [child] receives keyboard focus.
  ///
  /// When true, the tooltip appears when focus moves into [child] while
  /// [FocusManager.highlightMode] is [FocusHighlightMode.traditional], and
  /// hides when focus leaves. Focus from touch does not show it. Pressing
  /// Escape dismisses it without moving focus.
  ///
  /// If null, [TooltipThemeData.showOnFocus] is used. If that is also null,
  /// the default is false.
  final bool? showOnFocus;

  /// {@macro flutter.widgets.RawTooltip.positionDelegate}
  final TooltipPositionDelegate? positionDelegate;

  /// {@macro flutter.widgets.RawTooltip.dismissAllToolTips}
  static bool dismissAllToolTips() {
    return RawTooltip.dismissAllToolTips();
  }

  @override
  State<Tooltip> createState() => TooltipState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      StringProperty(
        'message',
        message,
        showName: message == null,
        defaultValue: message == null ? null : kNoDefaultValue,
      ),
    );
    properties.add(
      StringProperty(
        'richMessage',
        richMessage?.toPlainText(),
        showName: richMessage == null,
        defaultValue: richMessage == null ? null : kNoDefaultValue,
      ),
    );
    properties.add(DoubleProperty('height', height, defaultValue: null));
    properties.add(
      DiagnosticsProperty<BoxConstraints>('constraints', constraints, defaultValue: null),
    );
    properties.add(DiagnosticsProperty<EdgeInsetsGeometry>('padding', padding, defaultValue: null));
    properties.add(DiagnosticsProperty<EdgeInsetsGeometry>('margin', margin, defaultValue: null));
    properties.add(DoubleProperty('vertical offset', verticalOffset, defaultValue: null));
    properties.add(
      FlagProperty(
        'position',
        value: preferBelow,
        ifTrue: 'below',
        ifFalse: 'above',
        showName: true,
      ),
    );
    properties.add(
      FlagProperty('semantics', value: excludeFromSemantics, ifTrue: 'excluded', showName: true),
    );
    properties.add(
      DiagnosticsProperty<Duration>('wait duration', waitDuration, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Duration>('show duration', showDuration, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Duration>('exit duration', exitDuration, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<TooltipTriggerMode>('triggerMode', triggerMode, defaultValue: null),
    );
    properties.add(
      FlagProperty('enableFeedback', value: enableFeedback, ifTrue: 'true', showName: true),
    );
    properties.add(DiagnosticsProperty<TextAlign>('textAlign', textAlign, defaultValue: null));
    properties.add(DiagnosticsProperty<bool>('showOnFocus', showOnFocus, defaultValue: null));
    properties.add(
      DiagnosticsProperty<TooltipPositionDelegate>(
        'positionDelegate',
        positionDelegate,
        defaultValue: null,
      ),
    );
  }
}

/// Contains the state for a [Tooltip].
///
/// This class can be used to programmatically show the Tooltip, see the
/// [ensureTooltipVisible] method.
class TooltipState extends State<Tooltip> with SingleTickerProviderStateMixin {
  static const double _defaultVerticalOffset = 24.0;
  static const bool _defaultPreferBelow = true;
  static const EdgeInsetsGeometry _defaultMargin = EdgeInsets.zero;
  static const Duration _defaultShowDuration = Duration(milliseconds: 1500);
  static const Duration _defaultExitDuration = Duration(milliseconds: 100);
  static const Duration _defaultWaitDuration = Duration.zero;
  static const bool _defaultExcludeFromSemantics = false;
  static const TooltipTriggerMode _defaultTriggerMode = TooltipTriggerMode.longPress;
  static const bool _defaultEnableFeedback = true;
  static const TextAlign _defaultTextAlign = TextAlign.start;
  static const bool _defaultShowOnFocus = false;

  final GlobalKey<RawTooltipState> _tooltipKey = GlobalKey<RawTooltipState>();
  final GlobalKey _tooltipBoxKey = GlobalKey();

  // Whether the child subtree currently has focus.
  bool _hasFocus = false;

  // Whether the tooltip was shown because the child gained keyboard focus.
  bool _shownForFocus = false;

  // A plain-message tooltip is invisible to hit testing by default so that it
  // never blocks the widgets beneath it. RawTooltip only learns about hovers
  // through hit testing, so on its own it dismisses such a tooltip as soon as
  // the mouse leaves the child, even when the mouse moves onto the tooltip.
  // To satisfy WCAG 2.2 SC 1.4.13 (Hoverable), the hovering mouse is observed
  // through a global pointer route, and the tooltip is kept open while the
  // mouse is over the child, the tooltip, or the gap between them.
  bool _keepOpenOnHover = false;
  bool _hoverRouteAdded = false;
  int? _hoveringDevice;
  Offset? _lastHoverPosition;
  // Whether the hover tracking cancelled RawTooltip's dismissal, which makes
  // this state responsible for dismissing the tooltip.
  bool _keptOpenByHover = false;
  Timer? _hoverExitTimer;
  Animation<double>? _overlayAnimation;

  // From InheritedWidgets
  late bool _visible;
  late TooltipThemeData _tooltipTheme;

  /// The plain text message for this tooltip.
  ///
  /// This value will either come from [Tooltip.message] or
  /// [Tooltip.richMessage].
  String get _tooltipMessage => widget.message ?? widget.richMessage!.toPlainText();

  /// {@macro flutter.widgets.RawTooltipState.ensureTooltipVisible}
  bool ensureTooltipVisible() {
    return _tooltipKey.currentState?.ensureTooltipVisible() ?? false;
  }

  void _handleFocusChange(bool hasFocus) {
    _hasFocus = hasFocus;
    if (!hasFocus) {
      if (_shownForFocus) {
        _shownForFocus = false;
        Tooltip.dismissAllToolTips();
      }
      return;
    }
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    // Show after the frame so that, when focus moves between two tooltips,
    // the dismiss from the one losing focus runs first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _hasFocus) {
        _shownForFocus = ensureTooltipVisible();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _isTooltipShowing => _overlayAnimation?.status.isForwardOrCompleted ?? false;

  void _handleChildMouseEnter(PointerEnterEvent event) {
    if (!_keepOpenOnHover) {
      return;
    }
    _hoverExitTimer?.cancel();
    _hoverExitTimer = null;
    _keptOpenByHover = false;
    _hoveringDevice = event.device;
    _lastHoverPosition = event.position;
    if (!_hoverRouteAdded) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_handleHoverPointerEvent);
      _hoverRouteAdded = true;
    }
  }

  void _stopHoverTracking() {
    _hoverExitTimer?.cancel();
    _hoverExitTimer = null;
    _keptOpenByHover = false;
    _hoveringDevice = null;
    _lastHoverPosition = null;
    if (_hoverRouteAdded) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleHoverPointerEvent);
      _hoverRouteAdded = false;
    }
  }

  void _handleHoverPointerEvent(PointerEvent event) {
    switch (event) {
      // Scrolling can move the child and the tooltip under a pointer that does
      // not move, so check again once the new layout is available. Trackpad
      // scrolls are reported by a different device than the hovering mouse on
      // some platforms, so these events are not filtered by device.
      case PointerScrollEvent() || PointerPanZoomUpdateEvent() || PointerPanZoomEndEvent():
        WidgetsBinding.instance.addPostFrameCallback((Duration _) {
          if (mounted && _hoverRouteAdded) {
            _updateHoverKeepAlive();
          }
        });
        WidgetsBinding.instance.scheduleFrame();
      case PointerHoverEvent() || PointerMoveEvent() when event.device == _hoveringDevice:
        _lastHoverPosition = event.position;
        _updateHoverKeepAlive();
      case PointerRemovedEvent() when event.device == _hoveringDevice:
        _lastHoverPosition = null;
        _updateHoverKeepAlive();
      case _:
        break;
    }
  }

  void _updateHoverKeepAlive() {
    if (!mounted || !_keepOpenOnHover) {
      _stopHoverTracking();
      return;
    }
    final Offset? position = _lastHoverPosition;
    switch (position == null ? _TooltipHoverRegion.outside : _hoverRegionAt(position)) {
      case _TooltipHoverRegion.child:
        // RawTooltip tracks the pointer while it is over the child.
        _hoverExitTimer?.cancel();
        _hoverExitTimer = null;
        _keptOpenByHover = false;
      case _TooltipHoverRegion.tooltip:
        _hoverExitTimer?.cancel();
        _hoverExitTimer = null;
        if (_isTooltipShowing) {
          // Cancels the dismissal that RawTooltip scheduled when the pointer
          // left the child.
          _tooltipKey.currentState?.ensureTooltipVisible();
          _keptOpenByHover = true;
        } else {
          // The tooltip was dismissed by other means, such as the Escape key,
          // a tap, or another tooltip being shown. Don't bring it back.
          _keptOpenByHover = false;
        }
      case _TooltipHoverRegion.outside:
        if (!_keptOpenByHover) {
          _stopHoverTracking();
          return;
        }
        _hoverExitTimer ??= Timer(
          widget.exitDuration ?? _tooltipTheme.exitDuration ?? _defaultExitDuration,
          _handleHoverExitTimeout,
        );
    }
  }

  void _handleHoverExitTimeout() {
    _hoverExitTimer = null;
    final bool keptOpenByHover = _keptOpenByHover;
    _stopHoverTracking();
    // If another tooltip was shown by hovering in the meantime, it already
    // dismissed this one, so this does not hide the newly shown tooltip.
    if (mounted && keptOpenByHover && _isTooltipShowing) {
      Tooltip.dismissAllToolTips();
    }
  }

  _TooltipHoverRegion _hoverRegionAt(Offset globalPosition) {
    final Rect? childRect = _globalRectOf(context.findRenderObject());
    if (childRect == null) {
      return _TooltipHoverRegion.outside;
    }
    if (childRect.contains(globalPosition)) {
      return _TooltipHoverRegion.child;
    }
    final Rect? tooltipRect = _globalRectOf(_tooltipBoxKey.currentContext?.findRenderObject());
    if (tooltipRect == null) {
      return _TooltipHoverRegion.outside;
    }
    if (tooltipRect.contains(globalPosition) ||
        _verticalGapBetween(childRect, tooltipRect).contains(globalPosition)) {
      return _TooltipHoverRegion.tooltip;
    }
    return _TooltipHoverRegion.outside;
  }

  static Rect? _globalRectOf(RenderObject? renderObject) {
    if (renderObject is! RenderBox || !renderObject.attached || !renderObject.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      renderObject.getTransformTo(null),
      Offset.zero & renderObject.size,
    );
  }

  // The area between the child and a tooltip shown above or below it, limited
  // to the horizontal range they share, so that the tooltip doesn't disappear
  // while the pointer crosses the gap.
  static Rect _verticalGapBetween(Rect child, Rect tooltip) {
    final double left = math.max(child.left, tooltip.left);
    final double right = math.min(child.right, tooltip.right);
    if (left >= right) {
      return Rect.zero;
    }
    if (tooltip.top >= child.bottom) {
      return Rect.fromLTRB(left, child.bottom, right, tooltip.top);
    }
    if (tooltip.bottom <= child.top) {
      return Rect.fromLTRB(left, tooltip.bottom, right, child.top);
    }
    return Rect.zero;
  }

  @protected
  @override
  void dispose() {
    _stopHoverTracking();
    super.dispose();
  }

  @protected
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TooltipVisibility.of(context);
    _tooltipTheme = TooltipTheme.of(context);
  }

  // https://material.io/components/tooltips#specs
  double _getDefaultTooltipHeight() {
    return switch (Theme.of(context).platform) {
      TargetPlatform.macOS || TargetPlatform.linux || TargetPlatform.windows => 24.0,
      TargetPlatform.android || TargetPlatform.fuchsia || TargetPlatform.iOS => 32.0,
    };
  }

  EdgeInsets _getDefaultPadding() {
    return switch (Theme.of(context).platform) {
      TargetPlatform.macOS ||
      TargetPlatform.linux ||
      TargetPlatform.windows => const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.iOS => const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
    };
  }

  static double _getDefaultFontSize(TargetPlatform platform) {
    return switch (platform) {
      TargetPlatform.macOS || TargetPlatform.linux || TargetPlatform.windows => 12.0,
      TargetPlatform.android || TargetPlatform.fuchsia || TargetPlatform.iOS => 14.0,
    };
  }

  Offset _getDefaultPositionDelegate(TooltipPositionContext context) {
    final double effectiveVerticalOffset =
        widget.verticalOffset ?? _tooltipTheme.verticalOffset ?? _defaultVerticalOffset;
    final bool effectivePreferBelow =
        widget.preferBelow ?? _tooltipTheme.preferBelow ?? _defaultPreferBelow;
    final resolvedContext = TooltipPositionContext(
      target: context.target,
      targetSize: context.targetSize,
      tooltipSize: context.tooltipSize,
      overlaySize: context.overlaySize,
      verticalOffset: effectiveVerticalOffset,
      preferBelow: effectivePreferBelow,
    );
    return widget.positionDelegate?.call(resolvedContext) ??
        positionDependentBox(
          size: context.overlaySize,
          childSize: context.tooltipSize,
          target: context.target,
          verticalOffset: effectiveVerticalOffset,
          preferBelow: effectivePreferBelow,
        );
  }

  @override
  Widget build(BuildContext context) {
    // If no message is provided, there is no need to create a tooltip overlay
    // to show an empty container. In this case, just return the wrapped child
    // as is, or SizedBox.shrink if a child is not provided.
    if (_tooltipMessage.isEmpty) {
      _keepOpenOnHover = false;
      return widget.child ?? const SizedBox.shrink();
    }
    final (TextStyle defaultTextStyle, BoxDecoration defaultDecoration) = switch (Theme.of(
      context,
    )) {
      ThemeData(
        brightness: Brightness.dark,
        :final TextTheme textTheme,
        :final TargetPlatform platform,
      ) =>
        (
          textTheme.bodyMedium!.copyWith(
            color: Colors.black,
            fontSize: _getDefaultFontSize(platform),
          ),
          BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
        ),
      ThemeData(
        brightness: Brightness.light,
        :final TextTheme textTheme,
        :final TargetPlatform platform,
      ) =>
        (
          textTheme.bodyMedium!.copyWith(
            color: Colors.white,
            fontSize: _getDefaultFontSize(platform),
          ),
          BoxDecoration(
            color: Colors.grey[700]!.withOpacity(0.9),
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
        ),
    };
    final defaultConstraints = BoxConstraints(
      minHeight: widget.height ?? _tooltipTheme.height ?? _getDefaultTooltipHeight(),
    );

    final Widget tooltipBox = _TooltipBox(
      key: _tooltipBoxKey,
      constraints: widget.constraints ?? _tooltipTheme.constraints ?? defaultConstraints,
      textStyle: widget.textStyle ?? _tooltipTheme.textStyle ?? defaultTextStyle,
      textAlign: widget.textAlign ?? _tooltipTheme.textAlign ?? _defaultTextAlign,
      decoration: widget.decoration ?? _tooltipTheme.decoration ?? defaultDecoration,
      padding: widget.padding ?? _tooltipTheme.padding ?? _getDefaultPadding(),
      margin: widget.margin ?? _tooltipTheme.margin ?? _defaultMargin,
      richMessage: widget.richMessage ?? TextSpan(text: widget.message),
    );

    final bool? ignorePointer = widget.ignorePointer ?? _tooltipTheme.ignorePointer;
    _keepOpenOnHover = _visible && ignorePointer == null && widget.message != null;

    Widget effectiveChild = MouseRegion(
      cursor: widget.mouseCursor ?? MouseCursor.defer,
      onEnter: _handleChildMouseEnter,
      child: widget.child ?? const SizedBox.shrink(),
    );

    final bool excludeFromSemantics =
        widget.excludeFromSemantics ??
        _tooltipTheme.excludeFromSemantics ??
        _defaultExcludeFromSemantics;

    if (_visible) {
      final bool showOnFocus =
          widget.showOnFocus ?? _tooltipTheme.showOnFocus ?? _defaultShowOnFocus;
      if (showOnFocus) {
        effectiveChild = Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onFocusChange: _handleFocusChange,
          child: effectiveChild,
        );
      }
      effectiveChild = RawTooltip(
        key: _tooltipKey,
        semanticsTooltip: excludeFromSemantics ? null : _tooltipMessage,
        tooltipBuilder: (BuildContext context, Animation<double> animation) {
          _overlayAnimation = animation;
          return FadeTransition(opacity: animation, child: tooltipBox);
        },
        touchDelay: widget.showDuration ?? _tooltipTheme.showDuration ?? _defaultShowDuration,
        triggerMode: widget.triggerMode ?? _tooltipTheme.triggerMode ?? _defaultTriggerMode,
        enableFeedback:
            widget.enableFeedback ?? _tooltipTheme.enableFeedback ?? _defaultEnableFeedback,
        hoverDelay: widget.waitDuration ?? _tooltipTheme.waitDuration ?? _defaultWaitDuration,
        enableTapToDismiss: widget.enableTapToDismiss,
        onTriggered: widget.onTriggered,
        dismissDelay: widget.exitDuration ?? _tooltipTheme.exitDuration ?? _defaultExitDuration,
        positionDelegate: _getDefaultPositionDelegate,
        ignorePointer: ignorePointer ?? widget.message != null,
        child: effectiveChild,
      );
    }

    return effectiveChild;
  }
}

enum _TooltipHoverRegion { child, tooltip, outside }

class _TooltipBox extends StatelessWidget {
  const _TooltipBox({
    super.key,
    required this.constraints,
    required this.textStyle,
    required this.textAlign,
    required this.decoration,
    required this.padding,
    required this.margin,
    required this.richMessage,
  });

  final BoxConstraints constraints;
  final TextStyle textStyle;
  final TextAlign textAlign;
  final Decoration? decoration;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final InlineSpan richMessage;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: constraints,
      child: DefaultTextStyle(
        style: textStyle,
        textAlign: textAlign,
        child: Container(
          decoration: decoration,
          padding: padding,
          margin: margin,
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: Text.rich(richMessage, style: textStyle, textAlign: textAlign),
          ),
        ),
      ),
    );
  }
}
