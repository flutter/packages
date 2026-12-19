// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// reduced-test-set:
//   This file is run as part of a reduced test set in CI on Mac and Windows
//   machines.
@Tags(<String>['reduced-test-set'])
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const expansionDuration = Duration(milliseconds: 250);
  const infinitesimalDuration = Duration(microseconds: 1);
  testWidgets('Toggles expansion on tap', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(title: Text('Title'), child: Text('Content')),
        ),
      ),
    );

    expect(find.text('Content'), findsNothing);

    await tester.tap(find.text('Title'));
    await tester.pump();
    // The child animating its height and a clone fading in.
    expect(find.text('Content'), findsNWidgets(2));

    await tester.tap(find.text('Title'));
    await tester.pump();
    expect(find.text('Content'), findsNothing);
  });

  testWidgets('Can be controlled by ExpansibleController', (WidgetTester tester) async {
    final controller = ExpansibleController();
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            controller: controller,
            title: const Text('Title'),
            child: const Text('Content'),
          ),
        ),
      ),
    );

    expect(controller.isExpanded, isFalse);
    expect(find.text('Content'), findsNothing);

    controller.expand();
    await tester.pump();
    expect(controller.isExpanded, isTrue);
    // The child animating its height and a clone fading in.
    expect(find.text('Content'), findsNWidgets(2));

    controller.collapse();
    await tester.pump();
    expect(controller.isExpanded, isFalse);
    expect(find.text('Content'), findsNothing);

    controller.dispose();
  });

  testWidgets('Controller can set the tile to be initially expanded', (WidgetTester tester) async {
    final controller = ExpansibleController();
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            controller: controller,
            title: const Text('Title'),
            child: const Text('Content'),
          ),
        ),
      ),
    );

    controller.expand();
    await tester.pump();

    expect(controller.isExpanded, isTrue);
    // The child animating its height and a clone fading in.
    expect(find.text('Content'), findsNWidgets(2));

    await tester.tap(find.text('Title'));
    await tester.pump();
    expect(controller.isExpanded, isFalse);
    expect(find.text('Content'), findsNothing);

    controller.dispose();
  });

  testWidgets('Fades the child when toggled by ExpansibleController', (WidgetTester tester) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            controller: controller,
            title: const Text('Title'),
            child: const Text('Content'),
          ),
        ),
      ),
    );

    // The clone of the child that fades in and out over the animating child.
    final Finder fadingChild = find.byWidgetPredicate(
      (Widget widget) => widget is FadeTransition && widget.child is Text,
    );
    double fadeOpacity() => tester.widget<FadeTransition>(fadingChild).opacity.value;

    controller.expand();
    await tester.pump();
    await tester.pump(expansionDuration ~/ 2);
    expect(fadeOpacity(), greaterThan(0.0));
    expect(fadeOpacity(), lessThan(1.0));

    await tester.pumpAndSettle();
    expect(find.text('Content'), findsOneWidget);

    controller.collapse();
    await tester.pump();
    await tester.pump(expansionDuration ~/ 2);
    expect(fadeOpacity(), greaterThan(0.0));
    expect(fadeOpacity(), lessThan(1.0));

    await tester.pumpAndSettle();
    expect(find.text('Content'), findsNothing);
  });

  testWidgets('Nested expansion tile', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            title: Text('Outer'),
            child: CupertinoExpansionTile(title: Text('Inner'), child: Text('Content')),
          ),
        ),
      ),
    );

    expect(find.text('Content'), findsNothing);

    await tester.tap(find.text('Outer'));
    await tester.pump();
    await tester.pump(expansionDuration + infinitesimalDuration);
    expect(find.text('Content'), findsNothing);

    await tester.tap(find.text('Inner'));
    await tester.pump();
    await tester.pump(expansionDuration + infinitesimalDuration);
    expect(find.text('Content'), findsOneWidget);

    await tester.tap(find.text('Inner'));
    await tester.pump();
    await tester.pump(expansionDuration + infinitesimalDuration);
    expect(find.text('Content'), findsNothing);

    await tester.tap(find.text('Outer'));
    await tester.pump();
    await tester.pump(expansionDuration + infinitesimalDuration);
    expect(find.text('Content'), findsNothing);
  });

  testWidgets('Default expansion animation and icon rotation', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: RepaintBoundary(
            child: CupertinoExpansionTile(
              title: Text('Title'),
              child: SizedBox(height: 50.0, child: ColoredBox(color: Color(0xffff0000))),
            ),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.default.collapsed.png'),
    );

    await tester.tap(find.text('Title'));
    await tester.pump();

    // Pump until halfway through the animation.
    await tester.pump(expansionDuration ~/ 2);
    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.default.forward.png'),
    );

    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.default.expanded.png'),
    );

    await tester.tap(find.text('Title'));
    await tester.pump();

    // Pump until halfway through the animation.
    await tester.pump(expansionDuration ~/ 2);
    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.default.reverse.png'),
    );
  });

  testWidgets('Expansion animation in scroll mode', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: RepaintBoundary(
            child: CupertinoExpansionTile(
              title: Text('Title'),
              transitionMode: ExpansionTileTransitionMode.scroll,
              child: SizedBox(height: 50.0, child: ColoredBox(color: Color(0xffff0000))),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Title'));
    await tester.pump();

    // Pump until halfway through the animation.
    await tester.pump(expansionDuration ~/ 2);
    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.scroll_mode.forward.png'),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('Title'));
    await tester.pump();

    // Pump until halfway through the animation.
    await tester.pump(expansionDuration ~/ 2);
    await expectLater(
      find.byType(CupertinoExpansionTile),
      matchesGoldenFile('expansion_tile.scroll_mode.reverse.png'),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('Nested CupertinoListTile Semantics', (WidgetTester tester) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(
      CupertinoApp(
        home: Column(
          children: <Widget>[
            const CupertinoExpansionTile(
              title: Text('First Expansion Tile'),
              child: SizedBox(height: 50.0),
            ),
            CupertinoExpansionTile(
              controller: controller,
              title: const Text('Second Expansion Tile'),
              child: const SizedBox(height: 50.0),
            ),
          ],
        ),
      ),
    );

    controller.expand();
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.byType(CupertinoListTile).first),
      matchesSemantics(
        hasTapAction: true,
        label: 'First Expansion Tile',
        textDirection: TextDirection.ltr,
      ),
    );

    expect(
      tester.getSemantics(find.byType(CupertinoListTile).last),
      matchesSemantics(
        hasTapAction: true,
        label: 'Second Expansion Tile',
        textDirection: TextDirection.ltr,
      ),
    );
    handle.dispose();
  });

  testWidgets('Semantics with the onTapHint is an ancestor of CupertinoListTile', (
    WidgetTester tester,
  ) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    final SemanticsHandle handle = tester.ensureSemantics();
    const localizations = DefaultCupertinoLocalizations();

    await tester.pumpWidget(
      CupertinoApp(
        home: Column(
          children: <Widget>[
            const CupertinoExpansionTile(
              title: Text('First Expansion Tile'),
              child: SizedBox(height: 100, width: 100),
            ),
            CupertinoExpansionTile(
              controller: controller,
              title: const Text('Second Expansion Tile'),
              child: const SizedBox(height: 100, width: 100),
            ),
          ],
        ),
      ),
    );

    controller.expand();
    await tester.pumpAndSettle();

    SemanticsNode semantics = tester.getSemantics(
      find
          .ancestor(of: find.byType(CupertinoListTile).first, matching: find.byType(Semantics))
          .first,
    );
    expect(semantics, isNotNull);
    // The onTapHint is passed to semantics properties's hintOverrides.
    expect(semantics.hintOverrides, isNotNull);
    // The hint should be the opposite of the current state.
    // The first CupertinoExpansionTile is collapsed, so the hint should be
    // "double tap to expand".
    expect(semantics.hintOverrides!.onTapHint, localizations.expansionTileCollapsedTapHint);

    semantics = tester.getSemantics(
      find
          .ancestor(of: find.byType(CupertinoListTile).last, matching: find.byType(Semantics))
          .first,
    );

    expect(semantics, isNotNull);
    // The onTapHint is passed to semantics properties's hintOverrides.
    expect(semantics.hintOverrides, isNotNull);
    // The hint should be the opposite of the current state.
    // The second CupertinoExpansionTile is expanded, so the hint should be
    // "double tap to collapse".
    expect(semantics.hintOverrides!.onTapHint, localizations.expansionTileExpandedTapHint);
    handle.dispose();
  });

  testWidgets(
    'Semantics hint for iOS and macOS',
    (WidgetTester tester) async {
      final controller = ExpansibleController();
      addTearDown(controller.dispose);
      final SemanticsHandle handle = tester.ensureSemantics();
      const localizations = DefaultCupertinoLocalizations();

      await tester.pumpWidget(
        CupertinoApp(
          home: Column(
            children: <Widget>[
              const CupertinoExpansionTile(
                title: Text('First Expansion Tile'),
                child: SizedBox(height: 100, width: 100),
              ),
              CupertinoExpansionTile(
                controller: controller,
                title: const Text('Second Expansion Tile'),
                child: const SizedBox(height: 100, width: 100),
              ),
            ],
          ),
        ),
      );

      controller.expand();
      await tester.pumpAndSettle();

      SemanticsNode semantics = tester.getSemantics(
        find
            .ancestor(of: find.byType(CupertinoListTile).first, matching: find.byType(Semantics))
            .first,
      );

      expect(semantics, isNotNull);
      expect(
        semantics.hint,
        '${localizations.expandedHint}\n ${localizations.expansionTileCollapsedHint}',
      );

      semantics = tester.getSemantics(
        find
            .ancestor(of: find.byType(CupertinoListTile).last, matching: find.byType(Semantics))
            .first,
      );

      expect(semantics, isNotNull);
      expect(
        semantics.hint,
        '${localizations.collapsedHint}\n ${localizations.expansionTileExpandedHint}',
      );
      handle.dispose();
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('CupertinoExpansionTile does not crash at zero area', (WidgetTester tester) async {
    tester.view.physicalSize = Size.zero;
    final controller = ExpansibleController();
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoExpansionTile(
            controller: controller,
            title: const Text('X'),
            child: const Text('Y'),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CupertinoExpansionTile)), Size.zero);
    controller.expand();
    await tester.pumpAndSettle();
  });

  testWidgets('Restores an expanded tile from PageStorage in a ListView', (
    WidgetTester tester,
  ) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: ListView.builder(
            controller: scrollController,
            itemCount: 50,
            itemBuilder: (BuildContext context, int index) => index == 0
                ? const CupertinoExpansionTile(
                    key: PageStorageKey<String>('tile'),
                    title: Text('Title'),
                    child: Text('Content'),
                  )
                : SizedBox(height: 100, child: Text('Item $index')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Title'));
    await tester.pumpAndSettle();

    scrollController.jumpTo(3000);
    await tester.pumpAndSettle();
    scrollController.jumpTo(0);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Content'), findsOneWidget);
  });

  testWidgets('Can be toggled by its controller from didUpdateWidget', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(home: CupertinoPageScaffold(child: _MirroredTile(expanded: false))),
    );
    await tester.pumpWidget(
      const CupertinoApp(home: CupertinoPageScaffold(child: _MirroredTile(expanded: true))),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsOneWidget);
  });

  testWidgets('A tile collapsed inside a collapsed tile does not draw its child', (
    WidgetTester tester,
  ) async {
    final inner = ExpansibleController()..expand();
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            title: const Text('Outer'),
            child: CupertinoExpansionTile(
              controller: inner,
              title: const Text('Inner'),
              child: const Text('Inner content'),
            ),
          ),
        ),
      ),
    );

    inner.collapse();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Inner content', skipOffstage: false).hitTestable(), findsNothing);
  });

  testWidgets('Fades when toggled by its controller after switching to scroll mode and back', (
    WidgetTester tester,
  ) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    Widget buildTile(ExpansionTileTransitionMode mode) {
      return CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoExpansionTile(
            controller: controller,
            transitionMode: mode,
            title: const Text('Title'),
            child: const Text('Content'),
          ),
        ),
      );
    }

    // Disposing the fade mode's OverlayPortal leaves its controller hidden.
    await tester.pumpWidget(buildTile(ExpansionTileTransitionMode.fade));
    await tester.pumpWidget(buildTile(ExpansionTileTransitionMode.scroll));
    await tester.pumpWidget(buildTile(ExpansionTileTransitionMode.fade));

    controller.expand();
    await tester.pump();
    await tester.pump(expansionDuration ~/ 2);

    // Midway through the fade, the child is drawn by a FadeTransition in the
    // overlay.
    expect(
      find.ancestor(of: find.text('Content'), matching: find.byType(FadeTransition)),
      findsWidgets,
    );
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsOneWidget);
  });

  testWidgets('Can be expanded by its controller while its route is covered', (
    WidgetTester tester,
  ) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        initialRoute: '/detail',
        routes: <String, WidgetBuilder>{
          '/': (BuildContext context) => CupertinoPageScaffold(
            child: CupertinoExpansionTile(
              controller: controller,
              title: const Text('Title'),
              child: const Text('Content'),
            ),
          ),
          '/detail': (BuildContext context) => const CupertinoPageScaffold(child: Text('Detail')),
        },
      ),
    );

    // The tile's route has never been laid out; it is laid out for the first
    // time while the tile is already animating.
    controller.expand();
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsOneWidget);
  });

  testWidgets('Can be collapsed by its controller after being kept alive off screen mid-fade', (
    WidgetTester tester,
  ) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: ListView(
            controller: scrollController,
            children: <Widget>[
              _KeepAlive(
                child: CupertinoExpansionTile(
                  controller: controller,
                  title: const Text('Title'),
                  child: const Text('Content'),
                ),
              ),
              for (int i = 0; i < 50; i++) const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
    controller.expand();
    await tester.pump();
    await tester.pump(expansionDuration ~/ 2);
    scrollController.jumpTo(3000);
    await tester.pumpAndSettle();

    controller.collapse();
    await tester.pump();
    await tester.pump(expansionDuration ~/ 2);

    expect(tester.takeException(), isNull);
    expect(find.text('Content', skipOffstage: false).hitTestable(), findsNothing);
    await tester.pumpAndSettle();
  });
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Mirrors [expanded] into its controller, the way a declarative parent would.
class _MirroredTile extends StatefulWidget {
  const _MirroredTile({required this.expanded});

  final bool expanded;

  @override
  State<_MirroredTile> createState() => _MirroredTileState();
}

class _MirroredTileState extends State<_MirroredTile> {
  final ExpansibleController _controller = ExpansibleController();

  @override
  void didUpdateWidget(_MirroredTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded != oldWidget.expanded) {
      widget.expanded ? _controller.expand() : _controller.collapse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoExpansionTile(
      controller: _controller,
      title: const Text('Title'),
      child: const Text('Content'),
    );
  }
}
