// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:two_dimensional_scrollables/src/common/span_state.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

void main() {
  group('SpanExtent', () {
    test('FixedSpanExtent', () {
      var extent = const FixedSpanExtent(150);
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        150,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        150,
      );
      // asserts value is valid
      expect(
        () {
          extent = FixedSpanExtent(-100);
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pixels >= 0.0'),
          ),
        ),
      );
    });

    test('FractionalSpanExtent', () {
      var extent = const FractionalSpanExtent(0.5);
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        0.0,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        500,
      );
      // asserts value is valid
      expect(
        () {
          extent = FractionalSpanExtent(-20);
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('fraction >= 0.0'),
          ),
        ),
      );
    });

    test('RemainingSpanExtent', () {
      const extent = RemainingSpanExtent();
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        0.0,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        900,
      );
    });

    test('CombiningSpanExtent', () {
      final extent = CombiningSpanExtent(const FixedSpanExtent(100), const RemainingSpanExtent(), (
        double a,
        double b,
      ) {
        return a + b;
      });
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        100,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        1000,
      );
    });

    test('MaxSpanExtent', () {
      const extent = MaxSpanExtent(FixedSpanExtent(100), RemainingSpanExtent());
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        100,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        900,
      );
    });

    test('MinSpanExtent', () {
      const extent = MinSpanExtent(FixedSpanExtent(100), RemainingSpanExtent());
      expect(
        extent.calculateExtent(const SpanExtentDelegate(precedingExtent: 0, viewportExtent: 0)),
        0,
      );
      expect(
        extent.calculateExtent(
          const SpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        100,
      );
    });
  });

  test('SpanDecoration', () {
    var decoration = const SpanDecoration(color: Color(0xffff0000));
    final canvas = TestCanvas();
    const rect = Rect.fromLTWH(0, 0, 10, 10);
    final details = SpanDecorationPaintDetails(
      canvas: canvas,
      rect: rect,
      axisDirection: AxisDirection.down,
    );
    final radius = BorderRadius.circular(10.0);
    decoration.paint(details);
    expect(canvas.rect, rect);
    expect(canvas.paint.color, const Color(0xffff0000));
    expect(canvas.paint.isAntiAlias, isFalse);
    final border = TestSpanBorder(leading: const BorderSide());
    decoration = SpanDecoration(border: border, borderRadius: radius);
    decoration.paint(details);
    expect(border.details, details);
    expect(border.radius, radius);
  });

  test('SpanDecoration resolves WidgetStateColor and state transition progress', () {
    final color = WidgetStateColor.resolveWith((Set<WidgetState> states) {
      if (states.contains(WidgetState.pressed)) {
        return const Color(0xFF00FF00);
      }
      if (states.contains(WidgetState.hovered)) {
        return const Color(0xFF0000FF);
      }
      return const Color(0xFF800000);
    });
    final decoration = SpanDecoration(color: color);
    final canvas = TestCanvas();
    const rect = Rect.fromLTWH(0, 0, 100, 50);

    // Default state.
    decoration.paint(
      SpanDecorationPaintDetails(canvas: canvas, rect: rect, axisDirection: AxisDirection.right),
    );
    expect(canvas.paint.color, const Color(0xFF800000));

    // Hovered state.
    decoration.paint(
      SpanDecorationPaintDetails(
        canvas: canvas,
        rect: rect,
        axisDirection: AxisDirection.right,
        states: const <WidgetState>{WidgetState.hovered},
      ),
    );
    expect(canvas.paint.color, const Color(0xFF0000FF));

    // Pressed state.
    decoration.paint(
      SpanDecorationPaintDetails(
        canvas: canvas,
        rect: rect,
        axisDirection: AxisDirection.right,
        states: const <WidgetState>{WidgetState.hovered, WidgetState.pressed},
      ),
    );
    expect(canvas.paint.color, const Color(0xFF00FF00));

    // Interpolated state transition.
    decoration.paint(
      SpanDecorationPaintDetails(
        canvas: canvas,
        rect: rect,
        axisDirection: AxisDirection.right,
        states: const <WidgetState>{WidgetState.hovered},
        stateAnimationProgress: 0.5,
      ),
    );
    expect(
      canvas.paint.color,
      isSameColorAs(Color.lerp(const Color(0xFF800000), const Color(0xFF0000FF), 0.5)!),
    );

    // Overshooting curve progress (> 1.0) is extrapolated rather than clipped to targetColor.
    final overshootColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
      return states.contains(WidgetState.hovered)
          ? const Color(0xFF808080)
          : const Color(0xFF404040);
    });
    SpanDecoration(color: overshootColor).paint(
      SpanDecorationPaintDetails(
        canvas: canvas,
        rect: rect,
        axisDirection: AxisDirection.right,
        states: const <WidgetState>{WidgetState.hovered},
        stateAnimationProgress: 1.25,
      ),
    );
    expect(
      canvas.paint.color,
      isSameColorAs(Color.lerp(const Color(0xFF404040), const Color(0xFF808080), 1.25)!),
    );
  });

  test('SpanDecoration transparent lerp and isInteractive edge cases', () {
    const staticDecoration = SpanDecoration(
      color: Color(0xFFFF0000),
      border: SpanBorder(leading: BorderSide()),
    );
    expect(staticDecoration.isInteractive, isFalse);
    expect(staticDecoration.border!.isInteractive, isFalse);

    const staticTreeDecoration = TreeRowDecoration(
      color: Color(0xFFFF0000),
      border: TreeRowBorder(top: BorderSide(), left: BorderSide()),
    );
    expect(staticTreeDecoration.isInteractive, isFalse);
    expect(staticTreeDecoration.border!.isInteractive, isFalse);

    const customDecoration = _CustomInteractiveDecoration();
    expect(customDecoration.isInteractive, isTrue);

    const customBorderDecoration = SpanDecoration(border: _CustomInteractiveBorder());
    expect(customBorderDecoration.isInteractive, isTrue);

    final interactiveColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
      if (states.contains(WidgetState.hovered)) {
        return const Color(0xFFCE93D8);
      }
      return const Color(0x00000000);
    });
    final interactiveDecoration = SpanDecoration(color: interactiveColor);
    expect(interactiveDecoration.isInteractive, isTrue);

    final interactiveTreeDecoration = TreeRowDecoration(
      border: TreeRowBorder(left: BorderSide(color: interactiveColor)),
    );
    expect(interactiveTreeDecoration.isInteractive, isTrue);

    final canvas = TestCanvas();
    const rect = Rect.fromLTWH(0, 0, 100, 50);

    // Fully transparent default color skips drawRect.
    interactiveDecoration.paint(
      SpanDecorationPaintDetails(canvas: canvas, rect: rect, axisDirection: AxisDirection.right),
    );
    expect(canvas.drawRectCount, 0);

    // Interpolating from transparent (0x00000000) to 0xFFCE93D8 preserves RGB.
    interactiveDecoration.paint(
      SpanDecorationPaintDetails(
        canvas: canvas,
        rect: rect,
        axisDirection: AxisDirection.right,
        states: const <WidgetState>{WidgetState.hovered},
        stateAnimationProgress: 0.5,
      ),
    );
    expect(canvas.drawRectCount, 1);
    expect(canvas.paint.color, isSameColorAs(const Color(0xFFCE93D8).withValues(alpha: 0.5)));

    // Interpolating WidgetStateBorderSide from null (BorderSide.none) to a colored
    // border preserves the target RGB rather than lerping from black (0xFF000000).
    final statefulBorderSide = WidgetStateBorderSide.resolveWith((Set<WidgetState> states) {
      if (states.contains(WidgetState.hovered)) {
        return const BorderSide(color: Color(0xFF2196F3), width: 4.0);
      }
      return null;
    });
    final border = TestResolveSpanBorder(leading: statefulBorderSide);
    final BorderSide lerpedSide = border.resolveLeading(const <WidgetState>{
      WidgetState.hovered,
    }, stateAnimationProgress: 0.5);
    expect(lerpedSide.width, 2.0);
    expect(lerpedSide.color, isSameColorAs(const Color(0xFF2196F3).withValues(alpha: 0.5)));

    final BorderSide reverseLerpedSide = border.resolveLeading(
      const <WidgetState>{},
      previousStates: const <WidgetState>{WidgetState.hovered},
      stateAnimationProgress: 0.5,
    );
    expect(reverseLerpedSide.width, 2.0);
    expect(reverseLerpedSide.color, isSameColorAs(const Color(0xFF2196F3).withValues(alpha: 0.5)));

    // Overshooting (> 1.0) extrapolates width, while undershooting (< 0.0 from 0 width) returns BorderSide.none.
    final BorderSide overshotSide = border.resolveLeading(const <WidgetState>{
      WidgetState.hovered,
    }, stateAnimationProgress: 1.25);
    expect(overshotSide.width, 5.0);

    final BorderSide undershotSide = border.resolveLeading(const <WidgetState>{
      WidgetState.hovered,
    }, stateAnimationProgress: -0.25);
    expect(undershotSide, BorderSide.none);
  });

  test('SpanState debugFillProperties works before update is called', () {
    final spanState = SpanState<TableSpan>();
    expect(spanState.toString(), contains('leadingOffset: 0.0'));
    expect(spanState.toString(), contains('extent: 0.0'));
    spanState.dispose();
  });

  testWidgets('SpanState isolates background and foreground animationStyle settings', (
    WidgetTester tester,
  ) async {
    final statefulColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
      return states.contains(WidgetState.hovered)
          ? const Color(0xFF0000FF)
          : const Color(0xFFFF0000);
    });

    // Background has null animationStyle (instantaneous); foreground has 200ms easeIn.
    final bgInstant = TableSpanDecoration(color: statefulColor);
    final fgAnimated = TableSpanDecoration(
      color: statefulColor,
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        curve: Curves.easeIn,
      ),
    );
    final host = SpanInteractionHost(isAttached: true);
    addTearDown(host.dispose);
    final spanState = SpanState<TableSpan>(host: host)
      ..update(
        configuration: TableSpan(
          extent: const FixedTableSpanExtent(50),
          backgroundDecoration: bgInstant,
          foregroundDecoration: fgAnimated,
        ),
        leadingOffset: 0,
        extent: 50,
      );
    addTearDown(spanState.dispose);

    spanState.onEnter!(const PointerEnterEvent());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Background remains instantaneous (1.0), while foreground is halfway along easeIn.
    expect(spanState.stateAnimationProgressFor(bgInstant, isForeground: false), 1.0);
    expect(spanState.previousStatesFor(isForeground: false), isEmpty);
    expect(
      spanState.stateAnimationProgressFor(fgAnimated, isForeground: true),
      closeTo(Curves.easeIn.transform(0.5), 1e-6),
    );
    await tester.pumpAndSettle();

    // Background has 100ms with null curve (defaults to linear, does not borrow foreground's curve);
    // foreground has 300ms with Curves.easeOut.
    final bgShortDefaultCurve = TableSpanDecoration(
      color: statefulColor,
      animationStyle: const AnimationStyle(duration: Duration(milliseconds: 100)),
    );
    final fgLongCustomCurve = TableSpanDecoration(
      color: statefulColor,
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
    spanState.update(
      configuration: TableSpan(
        extent: const FixedTableSpanExtent(50),
        backgroundDecoration: bgShortDefaultCurve,
        foregroundDecoration: fgLongCustomCurve,
      ),
      leadingOffset: 0,
      extent: 50,
    );

    spanState.onExit!(const PointerExitEvent());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // At 50ms: background is at 0.5 linear (not stretched to 300ms, not borrowing easeOut).
    expect(
      spanState.stateAnimationProgressFor(bgShortDefaultCurve, isForeground: false),
      closeTo(0.5, 1e-6),
    );
    expect(
      spanState.stateAnimationProgressFor(fgLongCustomCurve, isForeground: true),
      closeTo(Curves.easeOut.transform(50 / 300), 1e-6),
    );

    // At 150ms: background has already finished (1.0), foreground is at 0.5 along easeOut.
    await tester.pump(const Duration(milliseconds: 100));
    expect(spanState.stateAnimationProgressFor(bgShortDefaultCurve, isForeground: false), 1.0);
    expect(
      spanState.stateAnimationProgressFor(fgLongCustomCurve, isForeground: true),
      closeTo(Curves.easeOut.transform(0.5), 1e-6),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('SpanState handles overshooting/Interval curves and detach/attach lifecycle', (
    WidgetTester tester,
  ) async {
    final statefulColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
      return states.contains(WidgetState.hovered)
          ? const Color(0xFF0000FF)
          : const Color(0xFFFF0000);
    });
    final overshootDecoration = TableSpanDecoration(
      color: statefulColor,
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
      ),
    );
    final intervalDecoration = TableSpanDecoration(
      color: statefulColor,
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        curve: Interval(0.5, 1.0),
      ),
    );

    var paintNotifications = 0;
    final host = SpanInteractionHost(onNeedsPaint: () => paintNotifications++, isAttached: true);
    addTearDown(host.dispose);
    final spanState = SpanState<TableSpan>(host: host)
      ..update(
        configuration: TableSpan(
          extent: const FixedTableSpanExtent(50),
          backgroundDecoration: overshootDecoration,
          foregroundDecoration: intervalDecoration,
        ),
        leadingOffset: 0,
        extent: 50,
      );
    addTearDown(spanState.dispose);

    spanState.onEnter!(const PointerEnterEvent());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120)); // rawProgress = 0.6.

    // easeOutBack exceeds 1.0 at rawProgress = 0.6, but animation must keep running until raw 1.0.
    expect(
      spanState.stateAnimationProgressFor(overshootDecoration, isForeground: false),
      greaterThan(1.0),
    );

    // Detach mid-animation: no ticks or paint notifications occur while detached.
    host.detach();
    final notificationsAtDetach = paintNotifications;
    await tester.pump(const Duration(milliseconds: 200));
    expect(paintNotifications, notificationsAtDetach);

    // Re-attach: animation resumes and finishes cleanly at 1.0.
    host.attach();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(spanState.stateAnimationProgressFor(overshootDecoration, isForeground: false), 1.0);
    expect(spanState.stateAnimationProgressFor(intervalDecoration, isForeground: true), 1.0);

    // Reversing while Interval(0.5, 1.0) transformed progress is still 0.0 (at raw = 0.25) does not freeze.
    spanState.onExit!(const PointerExitEvent());
    await tester.pump();
    await tester.pump(
      const Duration(milliseconds: 50),
    ); // rawProgress = 0.25, Interval value = 0.0.
    expect(spanState.stateAnimationProgressFor(intervalDecoration, isForeground: true), 0.0);

    spanState.onEnter!(const PointerEnterEvent()); // Mid-flight reversal back to hovered.
    await tester.pumpAndSettle();
    expect(spanState.stateAnimationProgressFor(intervalDecoration, isForeground: true), 1.0);
  });
}

class _CustomInteractiveDecoration extends SpanDecoration {
  const _CustomInteractiveDecoration();

  @override
  bool get isInteractive => true;
}

class _CustomInteractiveBorder extends SpanBorder {
  const _CustomInteractiveBorder();

  @override
  bool get isInteractive => true;
}

class TestCanvas implements Canvas {
  final List<Invocation> noSuchMethodInvocations = <Invocation>[];
  late Rect rect;
  late Paint paint;
  int drawRectCount = 0;

  @override
  void drawRect(Rect rect, Paint paint) {
    this.rect = rect;
    this.paint = paint;
    drawRectCount++;
  }

  @override
  void noSuchMethod(Invocation invocation) {
    noSuchMethodInvocations.add(invocation);
  }
}

class TestSpanBorder extends SpanBorder {
  TestSpanBorder({super.leading});
  TableSpanDecorationPaintDetails? details;
  BorderRadius? radius;
  @override
  void paint(TableSpanDecorationPaintDetails details, BorderRadius? radius) {
    this.details = details;
    this.radius = radius;
  }
}

class TestResolveSpanBorder extends SpanBorder {
  const TestResolveSpanBorder({super.leading});

  BorderSide resolveLeading(
    Set<WidgetState> states, {
    Set<WidgetState> previousStates = const <WidgetState>{},
    double stateAnimationProgress = 1.0,
  }) {
    return resolveBorderSide(
      leading,
      states,
      previousStates: previousStates,
      stateAnimationProgress: stateAnimationProgress,
    );
  }
}
