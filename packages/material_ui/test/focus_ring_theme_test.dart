// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

@Tags(<String>['reduced-web-test-set'])
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _noop() {}

void main() {
  const defaultScheme = ColorScheme.light(
    secondary: Color(0xFF0055CC),
    onSecondary: Color(0xFFFFFFFF),
  );

  Widget app(
    Widget child, {
    bool show = true,
    FocusRingThemeData theme = const FocusRingThemeData(),
    FocusRingThemeData? local,
    ColorScheme scheme = defaultScheme,
    TextDirection dir = TextDirection.ltr,
    NavigationMode nav = NavigationMode.traditional,
    GlobalKey<ScaffoldMessengerState>? messenger,
  }) {
    final Widget body = local != null ? FocusRingTheme(data: local, child: child) : child;
    return MaterialApp(
      scaffoldMessengerKey: messenger,
      theme: ThemeData(
        useMaterial3: true,
        showFocusRing: show,
        focusRingTheme: theme,
        colorScheme: scheme,
      ),
      home: MediaQuery(
        data: MediaQueryData(navigationMode: nav),
        child: Directionality(
          textDirection: dir,
          child: Scaffold(body: Center(child: body)),
        ),
      ),
    );
  }

  Widget box(
    Widget child, {
    double w = 100,
    double h = 40,
    ColorScheme scheme = defaultScheme,
    FocusRingThemeData theme = const FocusRingThemeData(),
    FocusRingThemeData? local,
    TextDirection dir = TextDirection.ltr,
    NavigationMode nav = NavigationMode.traditional,
  }) => app(
    SizedBox(width: w, height: h, child: child),
    scheme: scheme,
    theme: theme,
    local: local,
    dir: dir,
    nav: nav,
  );

  void useTraditional() {
    final FocusHighlightStrategy prev = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = prev);
  }

  void useAutomatic() {
    final FocusHighlightStrategy prev = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    addTearDown(() => FocusManager.instance.highlightStrategy = prev);
  }

  Future<void> focus(WidgetTester tester, FocusNode node) async {
    node.requestFocus();
    // FocusManager schedules focus notifications in a microtask; when no frame
    // is already scheduled, the first pump flushes the microtask and schedules
    // the frame, and the second pump builds and paints it.
    await tester.pump();
    await tester.pump();
  }

  Radius adjRadius(Radius r, double delta) => r == Radius.zero
      ? Radius.zero
      : Radius.elliptical(math.max(0.0, r.x + delta), math.max(0.0, r.y + delta));

  BorderRadius adjBorderRadius(BorderRadius br, double delta) => BorderRadius.only(
    topLeft: adjRadius(br.topLeft, delta),
    topRight: adjRadius(br.topRight, delta),
    bottomLeft: adjRadius(br.bottomLeft, delta),
    bottomRight: adjRadius(br.bottomRight, delta),
  );

  Object ringRect(Rect rect, {Color? inner, Color? outer}) => paints
    ..rect(
      rect: rect.inflate(-2.5),
      color: inner ?? defaultScheme.onSecondary,
      strokeWidth: 3.0,
      style: PaintingStyle.stroke,
    )
    ..rect(
      rect: rect.inflate(-1.0),
      color: outer ?? defaultScheme.secondary,
      strokeWidth: 2.0,
      style: PaintingStyle.stroke,
    );

  ({RRect inner, RRect outer, Rect base}) ringRRects(Rect rect, BorderRadius rad, double inset) {
    final Rect base = inset == 0.0 ? rect : rect.deflate(inset);
    final BorderRadius baseRad = inset == 0.0 ? rad : adjBorderRadius(rad, -inset);
    return (
      inner: adjBorderRadius(baseRad, -2.5).toRRect(base.inflate(-2.5)),
      outer: adjBorderRadius(baseRad, -1.0).toRRect(base.inflate(-1.0)),
      base: base,
    );
  }

  Object ringRRect(Rect rect, BorderRadius rad, {Color? inner, Color? outer, double inset = 0.0}) {
    final ({RRect inner, RRect outer, Rect base}) target = ringRRects(rect, rad, inset);
    return paints
      ..rrect(
        rrect: target.inner,
        color: inner ?? defaultScheme.onSecondary,
        strokeWidth: 3.0,
        style: PaintingStyle.stroke,
      )
      ..rrect(
        rrect: target.outer,
        color: outer ?? defaultScheme.secondary,
        strokeWidth: 2.0,
        style: PaintingStyle.stroke,
      );
  }

  Object ringStadium(Rect rect, {Color? inner, Color? outer}) =>
      ringRRect(rect, BorderRadius.circular(rect.shortestSide / 2.0), inner: inner, outer: outer);

  Object ringCircle(Offset center, double radius, {Color? inner, Color? outer}) => paints
    ..circle(
      x: center.dx,
      y: center.dy,
      radius: radius - 2.5,
      color: inner ?? defaultScheme.onSecondary,
      strokeWidth: 3.0,
      style: PaintingStyle.stroke,
    )
    ..circle(
      x: center.dx,
      y: center.dy,
      radius: radius - 1.0,
      color: outer ?? defaultScheme.secondary,
      strokeWidth: 2.0,
      style: PaintingStyle.stroke,
    );

  bool isRingStroke(Symbol method, List<Object?> args, double width, int colorValue) {
    if (method != #drawRect &&
        method != #drawRRect &&
        method != #drawCircle &&
        method != #drawPath) {
      return false;
    }
    if (args.isEmpty) {
      return false;
    }
    final Object? last = args.last;
    return last is Paint &&
        last.style == PaintingStyle.stroke &&
        last.strokeWidth == width &&
        last.color.toARGB32() == colorValue;
  }

  bool isAnyRingStroke(Symbol method, List<Object?> args, {Color? inner, Color? outer}) {
    final int expectedInner = (inner ?? defaultScheme.onSecondary).toARGB32();
    final int expectedOuter = (outer ?? defaultScheme.secondary).toARGB32();
    return isRingStroke(method, args, 3.0, expectedInner) ||
        isRingStroke(method, args, 2.0, expectedOuter);
  }

  Object anyRingStroke({Color? inner, Color? outer}) => paints
    ..something(
      (Symbol method, List<Object?> args) =>
          isAnyRingStroke(method, args, inner: inner, outer: outer),
    );

  Object anyRing({Color? inner, Color? outer}) {
    final int expectedInner = (inner ?? defaultScheme.onSecondary).toARGB32();
    final int expectedOuter = (outer ?? defaultScheme.secondary).toARGB32();
    return paints
      ..something(
        (Symbol method, List<Object?> args) => isRingStroke(method, args, 3.0, expectedInner),
      )
      ..something(
        (Symbol method, List<Object?> args) => isRingStroke(method, args, 2.0, expectedOuter),
      );
  }

  Object multipleRingStrokes({Color? inner, Color? outer}) {
    bool matches(Symbol method, List<Object?> args) =>
        isAnyRingStroke(method, args, inner: inner, outer: outer);
    return paints
      ..something(matches)
      ..something(matches)
      ..something(matches);
  }

  Object clearRRectRingInEnclosingControl(
    Rect rect,
    BorderRadius rad, {
    required double borderInset,
  }) {
    final ({RRect inner, RRect outer, Rect base}) target = ringRRects(rect, rad, borderInset);
    bool isExact(Symbol method, List<Object?> args, RRect expected, double width, Color c) =>
        method == #drawRRect &&
        args.length == 2 &&
        args[0] == expected &&
        isRingStroke(method, args, width, c.toARGB32());

    bool borderClear(Symbol method, List<Object?> args) {
      if (method != #drawDRRect || args.length < 3 || (args[2]! as Paint).color.a == 0.0) {
        return true;
      }
      final hole = args[1]! as RRect;
      return hole.left <= target.base.left + 1e-3 &&
          hole.top <= target.base.top + 1e-3 &&
          hole.right >= target.base.right - 1e-3 &&
          hole.bottom >= target.base.bottom - 1e-3;
    }

    return paints
      ..something((m, a) => isExact(m, a, target.inner, 3.0, defaultScheme.onSecondary))
      ..something((m, a) => isExact(m, a, target.outer, 2.0, defaultScheme.secondary))
      ..everything(borderClear);
  }

  Object pathRing({
    required Iterable<Offset> innerIncludes,
    required Iterable<Offset> innerExcludes,
    required Iterable<Offset> outerIncludes,
    required Iterable<Offset> outerExcludes,
  }) => paints
    ..path(
      color: defaultScheme.onSecondary,
      strokeWidth: 3.0,
      style: PaintingStyle.stroke,
      includes: innerIncludes,
      excludes: innerExcludes,
    )
    ..path(
      color: defaultScheme.secondary,
      strokeWidth: 2.0,
      style: PaintingStyle.stroke,
      includes: outerIncludes,
      excludes: outerExcludes,
    );

  Rect firstInkRect(WidgetTester tester, Finder parent) =>
      Offset.zero &
      tester.getSize(find.descendant(of: parent, matching: find.byType(InkWell)).first);

  Material firstMaterial(WidgetTester tester, Finder parent) =>
      tester.widget<Material>(find.descendant(of: parent, matching: find.byType(Material)).first);

  group('FocusRingThemeData & FocusRingTheme API', () {
    test('FocusRingThemeData defaults, copyWith, lerp, equality, and debugFillProperties', () {
      const empty = FocusRingThemeData();
      expect(empty.outerColor, isNull);
      expect(empty.innerColor, isNull);

      const a = FocusRingThemeData(outerColor: Color(0xFF112233), innerColor: Color(0xFF445566));
      const b = FocusRingThemeData(outerColor: Color(0xFF334455), innerColor: Color(0xFF667788));
      expect(
        a.copyWith(innerColor: const Color(0xFFAAAAAA)),
        const FocusRingThemeData(outerColor: Color(0xFF112233), innerColor: Color(0xFFAAAAAA)),
      );
      expect(
        a.copyWith(outerColor: const Color(0xFFBBBBBB)),
        const FocusRingThemeData(outerColor: Color(0xFFBBBBBB), innerColor: Color(0xFF445566)),
      );
      expect(a == a.copyWith(), isTrue);
      expect(a.hashCode, a.copyWith().hashCode);
      expect(a == b, isFalse);
      expect(a == Object(), isFalse);

      expect(FocusRingThemeData.lerp(null, null, 0.5), empty);
      expect(FocusRingThemeData.lerp(a, a, 0.5), same(a));
      expect(
        FocusRingThemeData.lerp(a, null, 0.5),
        FocusRingThemeData(
          outerColor: Color.lerp(a.outerColor, null, 0.5),
          innerColor: Color.lerp(a.innerColor, null, 0.5),
        ),
      );
      expect(
        FocusRingThemeData.lerp(null, b, 0.5),
        FocusRingThemeData(
          outerColor: Color.lerp(null, b.outerColor, 0.5),
          innerColor: Color.lerp(null, b.innerColor, 0.5),
        ),
      );
      final FocusRingThemeData mid = FocusRingThemeData.lerp(a, b, 0.5);
      expect(mid.outerColor, Color.lerp(a.outerColor, b.outerColor, 0.5));
      expect(mid.innerColor, Color.lerp(a.innerColor, b.innerColor, 0.5));

      final builder = DiagnosticPropertiesBuilder();
      a.debugFillProperties(builder);
      expect(
        builder.properties.map((DiagnosticsNode n) => n.name),
        containsAll(<String>['outerColor', 'innerColor']),
      );
    });

    testWidgets('FocusRingTheme.of, merge, wrap, updateShouldNotify, and per-field fallback', (
      WidgetTester tester,
    ) async {
      useTraditional();
      final node = FocusNode();
      addTearDown(node.dispose);

      // FocusRingTheme.of falls back to ThemeData.focusRingTheme and merges per field.
      await tester.pumpWidget(
        app(
          Column(
            children: <Widget>[
              Builder(
                builder: (BuildContext context) {
                  expect(
                    FocusRingTheme.of(context),
                    const FocusRingThemeData(
                      outerColor: Color(0xFFCC1122),
                      innerColor: Color(0xFF001122),
                    ),
                  );
                  return const SizedBox.shrink();
                },
              ),
              FocusRingTheme.merge(
                innerColor: const Color(0xFF778899),
                child: Builder(
                  builder: (BuildContext innerContext) {
                    expect(
                      FocusRingTheme.of(innerContext),
                      const FocusRingThemeData(
                        outerColor: Color(0xFFCC1122),
                        innerColor: Color(0xFF778899),
                      ),
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
          theme: const FocusRingThemeData(
            outerColor: Color(0xFFCC1122),
            innerColor: Color(0xFF001122),
          ),
        ),
      );

      // FocusRingTheme.merge inherits from nearest enclosing FocusRingTheme.
      await tester.pumpWidget(
        app(
          FocusRingTheme(
            data: const FocusRingThemeData(outerColor: Color(0xFFABCDEF)),
            child: FocusRingTheme.merge(
              innerColor: const Color(0xFF102030),
              child: Builder(
                builder: (BuildContext context) {
                  expect(
                    FocusRingTheme.of(context),
                    const FocusRingThemeData(
                      outerColor: Color(0xFFABCDEF),
                      innerColor: Color(0xFF102030),
                    ),
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      // Per-field resolution when painting: local outerColor keeps ThemeData innerColor.
      await tester.pumpWidget(
        box(
          InkWell(focusNode: node, onTap: _noop),
          theme: const FocusRingThemeData(innerColor: Color(0xFF223344)),
          local: const FocusRingThemeData(outerColor: Color(0xFF00BB00)),
        ),
      );
      await tester.pumpAndSettle();
      await focus(tester, node);
      final Rect rect = Offset.zero & tester.getSize(find.byType(InkWell));
      expect(
        find.byType(InkWell),
        ringRect(rect, inner: const Color(0xFF223344), outer: const Color(0xFF00BB00)),
      );

      // Local innerColor only keeps ColorScheme.secondary for outerColor.
      await tester.pumpWidget(
        box(
          InkWell(focusNode: node, onTap: _noop),
          local: const FocusRingThemeData(innerColor: Color(0xFFFFAA00)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(InkWell),
        ringRect(rect, inner: const Color(0xFFFFAA00), outer: defaultScheme.secondary),
      );

      const theme = FocusRingTheme(
        data: FocusRingThemeData(outerColor: Color(0xFF111111)),
        child: SizedBox(),
      );
      const other = FocusRingTheme(
        data: FocusRingThemeData(innerColor: Color(0xFF222222)),
        child: SizedBox(),
      );
      expect(theme.updateShouldNotify(other), isTrue);
      expect(theme.updateShouldNotify(theme), isFalse);
      expect(
        theme.wrap(tester.element(find.byType(InkWell)), const SizedBox()),
        isA<FocusRingTheme>().having((FocusRingTheme w) => w.data, 'data', theme.data),
      );
      final themeProps = DiagnosticPropertiesBuilder();
      theme.debugFillProperties(themeProps);
      expect(
        themeProps.properties.map((DiagnosticsNode n) => n.name),
        containsAll(<String>['outerColor', 'innerColor']),
      );
    });
  });

  group('Opt-in zero cost when showFocusRing is false', () {
    testWidgets('No CustomPaint or extra Focus widgets inserted when showFocusRing is false', (
      WidgetTester tester,
    ) async {
      useTraditional();
      final node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ElevatedButton(focusNode: node, onPressed: _noop, child: const Text('Btn')),
              const FloatingActionButton(onPressed: _noop, child: Icon(Icons.add)),
              const InputChip(label: Text('Chip'), onPressed: _noop, onDeleted: _noop),
              const ListTile(onTap: _noop, title: Text('Tile')),
              NavigationBar(
                destinations: const <Widget>[
                  NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
                  NavigationDestination(icon: Icon(Icons.star), label: 'Star'),
                ],
              ),
              const SizedBox(
                height: 150,
                child: NavigationDrawer(
                  children: <Widget>[
                    NavigationDrawerDestination(icon: Icon(Icons.inbox), label: Text('Inbox')),
                  ],
                ),
              ),
            ],
          ),
          show: false,
        ),
      );
      await focus(tester, node);

      expect(
        find.descendant(
          of: find.byWidgetPredicate((Widget w) => w is InkResponse),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(ElevatedButton), matching: find.byType(CustomPaint)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(CustomPaint)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.byType(CustomPaint)),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(RawChip), matching: find.byType(CustomPaint)),
        findsOneWidget,
      );
      final Focus inkFocus = tester.widget<Focus>(
        find.descendant(of: find.byType(ListTile), matching: find.byType(Focus)).first,
      );
      expect(inkFocus.focusNode, isNull);
    });
  });

  group('Ring geometry across shape families', () {
    testWidgets(
      'Rectangles, rounded rectangles, stadium, circles, bevel, custom path, and tiny widgets',
      (WidgetTester tester) async {
        useTraditional();
        final node = FocusNode();
        addTearDown(node.dispose);

        Future<void> pumpBox({
          double w = 100,
          double h = 40,
          ShapeBorder? border,
          BorderRadius? borderRadius,
          bool circleShape = false,
          double? r,
          TextDirection dir = TextDirection.ltr,
        }) async {
          await tester.pumpWidget(
            box(
              circleShape
                  ? InkResponse(focusNode: node, radius: r, onTap: _noop)
                  : InkWell(
                      focusNode: node,
                      customBorder: border,
                      borderRadius: borderRadius,
                      onTap: _noop,
                    ),
              w: w,
              h: h,
              dir: dir,
            ),
          );
          await focus(tester, node);
        }

        const base = Rect.fromLTWH(0, 0, 100, 40);

        // Plain rectangle.
        await pumpBox();
        expect(find.byType(InkWell), ringRect(base));

        // Rounded rectangle with mixed square & rounded corners (square corners stay square).
        const asymmetric = BorderRadius.only(topLeft: Radius.circular(10.0));
        await pumpBox(border: const RoundedRectangleBorder(borderRadius: asymmetric));
        expect(find.byType(InkWell), ringRRect(base, asymmetric));

        // Directional rounded corners resolve according to TextDirection.
        await pumpBox(
          border: const RoundedRectangleBorder(
            borderRadius: BorderRadiusDirectional.only(topStart: Radius.circular(10.0)),
          ),
          dir: TextDirection.rtl,
        );
        expect(
          find.byType(InkWell),
          ringRRect(base, const BorderRadius.only(topRight: Radius.circular(10.0))),
        );

        // Rounded rectangle with small radius clamps inner corner cleanly to zero.
        await pumpBox(borderRadius: BorderRadius.circular(2.0));
        expect(find.byType(InkWell), ringRRect(base, BorderRadius.circular(2.0)));

        // RoundedRectangleBorder() with zero radius keeps square corners.
        await pumpBox(border: const RoundedRectangleBorder());
        expect(find.byType(InkWell), ringRRect(base, BorderRadius.zero));

        // StadiumBorder.
        await pumpBox(border: const StadiumBorder());
        expect(find.byType(InkWell), ringStadium(base));

        // CircleBorder.
        await pumpBox(w: 60, border: const CircleBorder());
        expect(find.byType(InkWell), ringCircle(const Offset(30, 20), 20.0));

        // Elliptical CircleBorder falls through to ShapeBorder path.
        await pumpBox(w: 60, border: const CircleBorder(eccentricity: 0.5));
        expect(
          find.byType(InkWell),
          pathRing(
            innerIncludes: const <Offset>[Offset(30.0, 2.6)],
            innerExcludes: const <Offset>[Offset(30.0, 2.4), Offset(3.0, 3.0)],
            outerIncludes: const <Offset>[Offset(30.0, 1.1)],
            outerExcludes: const <Offset>[Offset(30.0, 0.9), Offset(3.0, 3.0)],
          ),
        );

        // BoxShape.circle with explicit radius and default splash radius.
        await pumpBox(w: 48, h: 48, circleShape: true, r: 16.0);
        expect(find.byType(InkResponse), ringCircle(const Offset(24, 24), 16.0));

        await pumpBox(w: 48, h: 48, circleShape: true);
        expect(
          find.byType(InkResponse),
          ringCircle(const Offset(24, 24), Material.defaultSplashRadius),
        );

        // BeveledRectangleBorder concentric bevel cuts (includes & excludes catch plain centerDelta).
        const double innerCut = 10.0 - 2.5 * (2.0 - math.sqrt2);
        const double outerCut = 10.0 - 1.0 * (2.0 - math.sqrt2);
        await pumpBox(border: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10.0)));
        expect(
          find.byType(InkWell),
          pathRing(
            innerIncludes: <Offset>[
              Offset(base.inflate(-2.5).left, base.inflate(-2.5).top + innerCut),
              const Offset(50.0, 2.6),
              const Offset(2.5 + innerCut / 2 + 0.1, 2.5 + innerCut / 2 + 0.1),
            ],
            innerExcludes: const <Offset>[Offset(50.0, 2.4), Offset(6.5, 6.5)],
            outerIncludes: <Offset>[
              Offset(base.inflate(-1.0).left, base.inflate(-1.0).top + outerCut),
              const Offset(50.0, 1.1),
              const Offset(1.0 + outerCut / 2 + 0.1, 1.0 + outerCut / 2 + 0.1),
            ],
            outerExcludes: const <Offset>[Offset(50.0, 0.9), Offset(5.6, 5.6)],
          ),
        );

        // Other ShapeBorder (ContinuousRectangleBorder) through its own path.
        await pumpBox(border: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(12.0)));
        expect(
          find.byType(InkWell),
          pathRing(
            innerIncludes: const <Offset>[Offset(50.0, 2.6)],
            innerExcludes: const <Offset>[Offset(50.0, 2.4), Offset(2.6, 2.6)],
            outerIncludes: const <Offset>[Offset(50.0, 1.1)],
            outerExcludes: const <Offset>[Offset(50.0, 0.9), Offset(1.2, 1.2)],
          ),
        );

        // Collapse guard: shapes too small to hold the 4dp ring paint nothing and never throw.
        for (final (double w, double h, ShapeBorder? border) in <(double, double, ShapeBorder?)>[
          (2, 2, null),
          (8, 8, null),
          (8, 8, const StadiumBorder()),
          (8, 8, const CircleBorder()),
          (8, 8, BeveledRectangleBorder(borderRadius: BorderRadius.circular(4.0))),
        ]) {
          await pumpBox(w: w, h: h, border: border);
          expect(find.byType(InkWell), isNot(anyRingStroke()));
        }

        await pumpBox(w: 10, h: 10, circleShape: true, r: 4.0);
        expect(find.byType(InkResponse), isNot(anyRingStroke()));
      },
    );
  });

  group('Visibility rules, highlight strategy, primary focus, and lifecycle', () {
    testWidgets('FocusHighlightStrategy.automatic shows ring on Tab and hides on pointer tap', (
      WidgetTester tester,
    ) async {
      useAutomatic();
      final nodeA = FocusNode();
      final nodeB = FocusNode();
      addTearDown(() {
        nodeA.dispose();
        nodeB.dispose();
      });

      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ElevatedButton(focusNode: nodeA, onPressed: _noop, child: const Text('A')),
              ElevatedButton(focusNode: nodeB, onPressed: _noop, child: const Text('B')),
            ],
          ),
        ),
      );

      await focus(tester, nodeA);
      await tester.tap(find.text('A'));
      await tester.pump();
      expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
      expect(find.byType(ElevatedButton).first, isNot(anyRingStroke()));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
      expect(nodeB.hasPrimaryFocus, isTrue);
      final Finder secondInk = find
          .descendant(of: find.byType(ElevatedButton).last, matching: find.byType(InkWell))
          .first;
      expect(secondInk, ringStadium(Offset.zero & tester.getSize(secondInk)));

      await tester.tap(find.text('A'));
      await tester.pump();
      expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
      expect(find.byType(ElevatedButton).last, isNot(anyRingStroke()));
    });

    testWidgets('Nested controls draw one ring at a time on primary focus and ignore hover/press', (
      WidgetTester tester,
    ) async {
      useTraditional();
      final outerNode = FocusNode();
      final innerNode = FocusNode();
      addTearDown(() {
        outerNode.dispose();
        innerNode.dispose();
      });

      await tester.pumpWidget(
        app(
          Material(
            child: ListTile(
              focusNode: outerNode,
              onTap: _noop,
              title: const Text('Item'),
              trailing: IconButton(
                focusNode: innerNode,
                onPressed: _noop,
                icon: const Icon(Icons.delete),
              ),
            ),
          ),
        ),
      );

      await focus(tester, innerNode);
      expect(outerNode.hasFocus && !outerNode.hasPrimaryFocus, isTrue);
      final Finder iconInk = find
          .descendant(of: find.byType(IconButton), matching: find.byType(InkWell))
          .first;
      expect(iconInk, ringStadium(Offset.zero & tester.getSize(iconInk)));
      expect(find.byType(ListTile), anyRing());
      expect(find.byType(ListTile), isNot(multipleRingStrokes()));

      await focus(tester, outerNode);
      expect(find.byType(IconButton), isNot(anyRingStroke()));
      expect(find.byType(ListTile), ringRect(Offset.zero & tester.getSize(find.byType(ListTile))));
      expect(find.byType(ListTile), isNot(multipleRingStrokes()));

      // Hovering and pressing a focused button does not mark the painter dirty.
      await tester.pumpWidget(
        app(ElevatedButton(focusNode: outerNode, onPressed: _noop, child: const Text('Hover'))),
      );
      await focus(tester, outerNode);
      final Finder hoverInkPaint = find.descendant(
        of: find.descendant(of: find.byType(ElevatedButton), matching: find.byType(InkWell)),
        matching: find.byType(CustomPaint),
      );
      final CustomPainter before = tester.widget<CustomPaint>(hoverInkPaint).foregroundPainter!;

      final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Hover')));
      await tester.pump();
      final CustomPainter afterHover = tester.widget<CustomPaint>(hoverInkPaint).foregroundPainter!;
      expect(afterHover.shouldRepaint(before), isFalse);

      await mouse.down(tester.getCenter(find.text('Hover')));
      await tester.pump();
      final CustomPainter afterPress = tester.widget<CustomPaint>(hoverInkPaint).foregroundPainter!;
      expect(afterPress.shouldRepaint(before), isFalse);
      await mouse.up();
    });

    testWidgets(
      'Disable hides in traditional, keeps in directional, autofocus and node swap work',
      (WidgetTester tester) async {
        useTraditional();
        final nodeA = FocusNode();
        final nodeB = FocusNode();
        addTearDown(() {
          nodeA.dispose();
          nodeB.dispose();
        });

        await tester.pumpWidget(box(const InkWell(autofocus: true, onTap: _noop)));
        await tester.pump();
        expect(find.byType(InkWell), ringRect(const Rect.fromLTWH(0, 0, 100, 40)));

        await tester.pumpWidget(box(InkWell(focusNode: nodeA, onTap: _noop)));
        await focus(tester, nodeA);
        expect(find.byType(InkWell), ringRect(const Rect.fromLTWH(0, 0, 100, 40)));

        await tester.pumpWidget(box(InkWell(focusNode: nodeA)));
        expect(find.byType(InkWell), isNot(anyRingStroke()));

        await tester.pumpWidget(box(InkWell(focusNode: nodeA), nav: NavigationMode.directional));
        await focus(tester, nodeA);
        expect(find.byType(InkWell), ringRect(const Rect.fromLTWH(0, 0, 100, 40)));

        await tester.pumpWidget(box(InkWell(focusNode: nodeA, onTap: _noop)));
        await focus(tester, nodeA);
        await tester.pumpWidget(box(InkWell(focusNode: nodeB, onTap: _noop)));
        expect(nodeB.hasPrimaryFocus, isFalse);
        expect(find.byType(InkWell), isNot(anyRingStroke()));
      },
    );

    testWidgets(
      'Dynamic showFocusRing toggle, focus state layer preserved, and no contrast overrides',
      (WidgetTester tester) async {
        useTraditional();
        Widget syncApp(bool show, Widget child, {GlobalKey<ScaffoldMessengerState>? messenger}) =>
            app(
              Theme(
                data: ThemeData(showFocusRing: show, colorScheme: defaultScheme),
                child: child,
              ),
              messenger: messenger,
            );

        // Focus state and WidgetState.focused survive dynamic showFocusRing toggles.
        final ctrl = WidgetStatesController();
        addTearDown(ctrl.dispose);
        await tester.pumpWidget(
          syncApp(
            false,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Material(
                  child: ListTile(onTap: _noop, title: Text('Tile')),
                ),
                OutlinedButton(
                  statesController: ctrl,
                  style: const ButtonStyle(
                    overlayColor: WidgetStatePropertyAll<Color>(Color(0x3300FF00)),
                  ),
                  onPressed: _noop,
                  child: const Text('Btn'),
                ),
              ],
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final FocusNode tileNode = FocusManager.instance.primaryFocus!;
        await tester.pumpWidget(
          syncApp(
            true,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Material(
                  child: ListTile(onTap: _noop, title: Text('Tile')),
                ),
                OutlinedButton(
                  statesController: ctrl,
                  style: const ButtonStyle(
                    overlayColor: WidgetStatePropertyAll<Color>(Color(0x3300FF00)),
                  ),
                  onPressed: _noop,
                  child: const Text('Btn'),
                ),
              ],
            ),
          ),
        );
        expect(FocusManager.instance.primaryFocus, same(tileNode));
        expect(
          find.byType(ListTile),
          ringRect(Offset.zero & tester.getSize(find.byType(ListTile))),
        );

        // Tab to OutlinedButton: both focus state layer and ring are painted.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(ctrl.value, contains(WidgetState.focused));
        expect(
          find.descendant(of: find.byType(OutlinedButton), matching: find.byType(Material)),
          paints..rect(color: const Color(0x3300FF00)),
        );
        final Finder outlinedInk = find
            .descendant(of: find.byType(OutlinedButton), matching: find.byType(InkWell))
            .first;
        expect(outlinedInk, ringStadium(Offset.zero & tester.getSize(outlinedInk)));

        // Toggling showFocusRing back to false removes the ring while keeping focus state.
        await tester.pumpWidget(
          syncApp(
            false,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Material(
                  child: ListTile(onTap: _noop, title: Text('Tile')),
                ),
                OutlinedButton(
                  statesController: ctrl,
                  style: const ButtonStyle(
                    overlayColor: WidgetStatePropertyAll<Color>(Color(0x3300FF00)),
                  ),
                  onPressed: _noop,
                  child: const Text('Btn'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(ctrl.value, contains(WidgetState.focused));
        expect(outlinedInk, isNot(anyRingStroke()));

        // SnackBar and AppBar descendants use the same default ColorScheme colors.
        const lowContrast = ColorScheme.light(
          primary: Color(0xFF1E88E5),
          secondary: Color(0xFF1E88E5),
          onSecondary: Color(0xFF112233),
          inverseSurface: Color(0xFF1E88E5),
          onInverseSurface: Colors.white,
        );
        final messenger = GlobalKey<ScaffoldMessengerState>();
        final actionNode = FocusNode();
        addTearDown(actionNode.dispose);
        await tester.pumpWidget(
          app(
            Scaffold(
              appBar: AppBar(
                backgroundColor: lowContrast.primary,
                foregroundColor: Colors.white,
                actions: <Widget>[
                  IconButton(
                    focusNode: actionNode,
                    onPressed: _noop,
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
            ),
            scheme: lowContrast,
            messenger: messenger,
          ),
        );
        await tester.pumpAndSettle();
        await focus(tester, actionNode);
        expect(
          find.byType(IconButton),
          anyRing(inner: lowContrast.onSecondary, outer: lowContrast.secondary),
        );

        messenger.currentState!.showSnackBar(
          const SnackBar(
            duration: Duration(minutes: 5),
            content: Text('Saved'),
            action: SnackBarAction(label: 'Undo', onPressed: _noop),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          find.byType(SnackBarAction),
          anyRing(inner: lowContrast.onSecondary, outer: lowContrast.secondary),
        );
      },
    );
  });

  group('Controls in scope', () {
    testWidgets('ButtonStyleButton variants, clipBehavior, and builders', (
      WidgetTester tester,
    ) async {
      useAutomatic();

      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ElevatedButton(
                clipBehavior: Clip.antiAlias,
                style: ButtonStyle(
                  backgroundBuilder: (_, _, Widget? child) =>
                      ColoredBox(color: Colors.amber, child: child),
                  foregroundBuilder: (_, _, Widget? child) => Opacity(opacity: 0.9, child: child),
                ),
                onPressed: _noop,
                child: const Text('Elevated'),
              ),
              const FilledButton(onPressed: _noop, child: Text('Filled')),
              const OutlinedButton(onPressed: _noop, child: Text('Outlined')),
              const TextButton(onPressed: _noop, child: Text('Text')),
              const IconButton(onPressed: _noop, icon: Icon(Icons.star)),
            ],
          ),
        ),
      );

      for (final finder in <Finder>[
        find.byType(ElevatedButton),
        find.byType(FilledButton),
        find.byType(OutlinedButton),
        find.byType(TextButton),
        find.byType(IconButton),
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final Finder ink = find.descendant(of: finder, matching: find.byType(InkWell)).first;
        expect(ink, ringStadium(Offset.zero & tester.getSize(ink)));
      }
    });

    testWidgets('FloatingActionButton follows rounded rectangle shape with and without clipping', (
      WidgetTester tester,
    ) async {
      useAutomatic();

      await tester.pumpWidget(
        app(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FloatingActionButton(onPressed: _noop, child: Icon(Icons.add)),
              FloatingActionButton.small(
                clipBehavior: Clip.antiAlias,
                onPressed: _noop,
                child: Icon(Icons.edit),
              ),
            ],
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder firstFabInk = find
          .descendant(of: find.byType(FloatingActionButton).first, matching: find.byType(InkWell))
          .first;
      expect(
        firstFabInk,
        ringRRect(Offset.zero & tester.getSize(firstFabInk), BorderRadius.circular(16.0)),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder secondFabInk = find
          .descendant(of: find.byType(FloatingActionButton).last, matching: find.byType(InkWell))
          .first;
      expect(
        secondFabInk,
        ringRRect(Offset.zero & tester.getSize(secondFabInk), BorderRadius.circular(12.0)),
      );
    });

    testWidgets(
      'Chips follow chip shape and InputChip delete icon paints 26dp circle inside chip',
      (WidgetTester tester) async {
        useAutomatic();

        await tester.pumpWidget(
          app(
            Wrap(
              children: <Widget>[
                const ActionChip(label: Text('Action'), onPressed: _noop),
                ChoiceChip(label: const Text('Choice'), selected: true, onSelected: (_) {}),
                FilterChip(
                  clipBehavior: Clip.antiAlias,
                  label: const Text('Filter'),
                  onSelected: (_) {},
                ),
                const InputChip(label: Text('Tag'), onPressed: _noop, onDeleted: _noop),
              ],
            ),
          ),
        );

        for (final (Finder finder, double borderInset) in <(Finder, double)>[
          (find.byType(ActionChip), 1.0),
          (find.byType(ChoiceChip), 0.0),
          (find.byType(FilterChip), 1.0),
          (find.byType(InputChip), 1.0),
        ]) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final Finder chipInk = find.descendant(of: finder, matching: find.byType(InkWell)).first;
          expect(
            chipInk,
            ringRRect(
              Offset.zero & tester.getSize(chipInk),
              BorderRadius.circular(8.0),
              inset: borderInset,
            ),
          );
          expect(
            finder,
            clearRRectRingInEnclosingControl(
              Offset.zero & tester.getSize(chipInk),
              BorderRadius.circular(8.0),
              borderInset: borderInset,
            ),
          );
        }

        // Next Tab moves primary focus onto the InputChip delete icon.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        final Finder chipBodyInk = find
            .descendant(of: find.byType(InputChip), matching: find.byType(InkWell))
            .first;
        final Finder deleteInk = find
            .descendant(of: find.byType(InputChip), matching: find.byType(InkWell))
            .last;

        final Size deleteSize = tester.getSize(deleteInk);
        expect(deleteSize, const Size.square(18.0));
        // Inflated by 4dp to 26dp circle: inner stroke radius 10.5 (9..12), outer 12.0 (11..13).
        expect(deleteInk, ringCircle(Offset(deleteSize.width / 2, deleteSize.height / 2), 13.0));
        expect(find.byType(InputChip), anyRing());
        expect(find.byType(InputChip), isNot(multipleRingStrokes()));
        expect(
          chipBodyInk,
          isNot(
            paints..something(
              (Symbol method, List<Object?> args) =>
                  method == #drawRRect && isAnyRingStroke(method, args),
            ),
          ),
        );

        final Rect chipRect = tester.getRect(
          find.descendant(of: find.byType(InputChip), matching: find.byType(Material)),
        );
        final outerRingBounds = Rect.fromCircle(center: tester.getCenter(deleteInk), radius: 13.0);
        expect(chipRect.contains(outerRingBounds.topLeft), isTrue);
        expect(chipRect.contains(outerRingBounds.bottomRight), isTrue);
      },
    );

    testWidgets(
      'Focus ring clears foreground borders on ActionChip, 2dp controls, and transparent RawMaterialButton',
      (WidgetTester tester) async {
        useAutomatic();

        await tester.pumpWidget(
          app(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const ActionChip(label: Text('Action'), onPressed: _noop),
                const FloatingActionButton(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16.0)),
                    side: BorderSide(width: 2.0),
                  ),
                  onPressed: _noop,
                  child: Icon(Icons.add),
                ),
                const RawMaterialButton(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8.0)),
                    side: BorderSide(width: 2.0),
                  ),
                  onPressed: _noop,
                  child: SizedBox(
                    width: 40.0,
                    height: 24.0,
                    child: InkWell(onTap: _noop, child: SizedBox.expand()),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(width: 2.0),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _noop,
                  child: const Text('Outlined'),
                ),
              ],
            ),
          ),
        );

        expect(firstMaterial(tester, find.byType(ActionChip)).borderOnForeground, isTrue);
        expect(firstMaterial(tester, find.byType(FloatingActionButton)).borderOnForeground, isTrue);
        expect(firstMaterial(tester, find.byType(OutlinedButton)).borderOnForeground, isFalse);
        expect(
          firstMaterial(tester, find.byType(RawMaterialButton).last).type,
          MaterialType.transparency,
        );

        for (final (Finder finder, double radius, double borderInset) in <(Finder, double, double)>[
          (find.byType(ActionChip), 8.0, 1.0),
          (find.byType(FloatingActionButton), 16.0, 2.0),
          (find.byType(RawMaterialButton).last, 8.0, 2.0),
        ]) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(
            finder,
            clearRRectRingInEnclosingControl(
              firstInkRect(tester, finder),
              BorderRadius.circular(radius),
              borderInset: borderInset,
            ),
          );
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final Finder nestedInk = find
            .descendant(of: find.byType(RawMaterialButton).last, matching: find.byType(InkWell))
            .last;
        expect(nestedInk, ringRect(Offset.zero & tester.getSize(nestedInk)));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final Rect outlinedRect = firstInkRect(tester, find.byType(OutlinedButton));
        expect(
          find.byType(OutlinedButton),
          clearRRectRingInEnclosingControl(
            outlinedRect,
            BorderRadius.circular(outlinedRect.shortestSide / 2.0),
            borderInset: 0.0,
          ),
        );
      },
    );

    testWidgets('Border transitions keep FocusNode and primary focus while updating ring inset', (
      WidgetTester tester,
    ) async {
      useAutomatic();
      var selected = false;

      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  FilterChip(
                    label: const Text('Filter'),
                    selected: selected,
                    onSelected: (bool value) => setState(() => selected = value),
                  ),
                  ActionChip(
                    side: WidgetStateBorderSide.resolveWith(
                      (Set<WidgetState> states) => states.contains(WidgetState.focused)
                          ? const BorderSide(width: 2.0)
                          : BorderSide.none,
                    ),
                    onPressed: _noop,
                    label: const Text('FocusChip'),
                  ),
                  RawMaterialButton(
                    shape: WidgetStateOutlinedBorder.resolveWith(
                      (Set<WidgetState> states) => RoundedRectangleBorder(
                        borderRadius: const BorderRadius.all(Radius.circular(8.0)),
                        side: states.contains(WidgetState.focused)
                            ? const BorderSide(width: 2.0)
                            : BorderSide.none,
                      ),
                    ),
                    onPressed: _noop,
                    child: const Text('FocusBtn'),
                  ),
                ],
              );
            },
          ),
        ),
      );

      final FocusNode filterNode = Focus.of(
        tester.element(find.descendant(of: find.byType(FilterChip), matching: find.byType(Ink))),
      );
      final FocusNode actionNode = Focus.of(
        tester.element(find.descendant(of: find.byType(ActionChip), matching: find.byType(Ink))),
      );
      final FocusNode buttonNode = Focus.of(tester.element(find.text('FocusBtn')));

      void expectFocusedRing(Finder finder, FocusNode node, double borderInset) {
        expect(FocusManager.instance.primaryFocus, same(node));
        expect(node.hasPrimaryFocus, isTrue);
        expect(
          finder,
          clearRRectRingInEnclosingControl(
            firstInkRect(tester, finder),
            BorderRadius.circular(8.0),
            borderInset: borderInset,
          ),
        );
      }

      // Unselected FilterChip starts with 1dp border, Space toggles to 0dp, Space back to 1dp.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expectFocusedRing(find.byType(FilterChip), filterNode, 1.0);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expectFocusedRing(find.byType(FilterChip), filterNode, 0.0);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expectFocusedRing(find.byType(FilterChip), filterNode, 1.0);

      // Focus-dependent borders on ActionChip and RawMaterialButton keep their FocusNode.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expectFocusedRing(find.byType(ActionChip), actionNode, 2.0);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expectFocusedRing(find.byType(RawMaterialButton).last, buttonNode, 2.0);
    });

    testWidgets('ListTile, TabBar, MenuItemButton, and SubmenuButton', (WidgetTester tester) async {
      useAutomatic();

      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Material(
                child: ListTile(onTap: _noop, title: Text('Tile')),
              ),
              Material(
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                  onTap: _noop,
                  title: const Text('RoundedTile'),
                ),
              ),
              const DefaultTabController(
                length: 2,
                child: TabBar(
                  tabs: <Widget>[
                    Tab(text: 'One'),
                    Tab(text: 'Two'),
                  ],
                ),
              ),
              DefaultTabController(
                length: 1,
                child: TabBar(
                  splashBorderRadius: BorderRadius.circular(8.0),
                  tabs: const <Widget>[Tab(text: 'RoundedTab')],
                ),
              ),
              const MenuBar(
                children: <Widget>[
                  SubmenuButton(
                    menuChildren: <Widget>[MenuItemButton(onPressed: _noop, child: Text('Item'))],
                    child: Text('File'),
                  ),
                  SubmenuButton(
                    menuChildren: <Widget>[MenuItemButton(onPressed: _noop, child: Text('Cut'))],
                    child: Text('Edit'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        find.byType(ListTile).first,
        ringRect(Offset.zero & tester.getSize(find.byType(ListTile).first)),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        find.byType(ListTile).last,
        ringRRect(
          Offset.zero & tester.getSize(find.byType(ListTile).last),
          BorderRadius.circular(12.0),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder tabInk = find
          .descendant(of: find.byType(TabBar).first, matching: find.byType(InkWell))
          .first;
      expect(tabInk, ringRect(Offset.zero & tester.getSize(tabInk)));

      // Second Tab skips to the second TabBar with custom splashBorderRadius.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder roundedTabInk = find
          .descendant(of: find.byType(TabBar).last, matching: find.byType(InkWell))
          .first;
      expect(
        roundedTabInk,
        ringRRect(Offset.zero & tester.getSize(roundedTabInk), BorderRadius.circular(8.0)),
      );

      // Open MenuBar and navigate with arrow keys for MenuItemButton and SubmenuButton.
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final Finder menuItemMaterial = find
          .descendant(of: find.byType(MenuItemButton), matching: find.byType(Material))
          .first;
      expect(
        find.byType(MenuItemButton),
        ringRRect(Offset.zero & tester.getSize(menuItemMaterial), BorderRadius.zero),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final Finder submenuMaterial = find
          .descendant(of: find.byType(SubmenuButton).last, matching: find.byType(Material))
          .first;
      expect(
        find.byType(SubmenuButton).last,
        ringRRect(Offset.zero & tester.getSize(submenuMaterial), BorderRadius.zero),
      );
    });

    testWidgets('NavigationDrawer follows destination indicatorShape', (WidgetTester tester) async {
      useAutomatic();

      await tester.pumpWidget(
        app(
          const NavigationDrawer(
            children: <Widget>[
              NavigationDrawerDestination(icon: Icon(Icons.inbox), label: Text('Inbox')),
              NavigationDrawerDestination(icon: Icon(Icons.send), label: Text('Sent')),
            ],
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder drawerInk = find.byType(InkWell).first;
      expect(drawerInk, ringStadium(Offset.zero & tester.getSize(drawerInk)));
    });

    testWidgets('NavigationBar and NavigationRail frame full destination as a rectangle', (
      WidgetTester tester,
    ) async {
      useAutomatic();

      await tester.pumpWidget(
        app(
          NavigationBar(
            destinations: const <Widget>[
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final Finder navTile = find
          .descendant(
            of: find.byType(NavigationBar),
            matching: find.byWidgetPredicate((Widget w) => w is InkResponse),
          )
          .first;
      final Rect navRect = Offset.zero & tester.getSize(navTile);
      expect(navRect.width > 64.0 && navRect.height > 32.0, isTrue);
      expect(navTile, ringRect(navRect));

      for (final labelType in <NavigationRailLabelType>[
        NavigationRailLabelType.none,
        NavigationRailLabelType.all,
      ]) {
        await tester.pumpWidget(
          app(
            Row(
              children: <Widget>[
                NavigationRail(
                  selectedIndex: 0,
                  labelType: labelType,
                  destinations: const <NavigationRailDestination>[
                    NavigationRailDestination(icon: Icon(Icons.home), label: Text('Home')),
                    NavigationRailDestination(icon: Icon(Icons.star), label: Text('Star')),
                  ],
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final Finder railTile = find
            .descendant(
              of: find.byType(NavigationRail),
              matching: find.byWidgetPredicate((Widget w) => w is InkResponse),
            )
            .first;
        final Rect railRect = Offset.zero & tester.getSize(railTile);
        expect(railRect.width > 56.0 && railRect.height > 32.0, isTrue);
        expect(railTile, ringRect(railRect));
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
      }
    });
  });
}
