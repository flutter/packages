// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

const TreeRow row = TreeRow(extent: FixedTreeRowExtent(100));

TreeRow getTappableRow(TreeViewNode<String> node, VoidCallback callback) {
  return TreeRow(
    extent: const FixedTreeRowExtent(100),
    recognizerFactories: <Type, GestureRecognizerFactory>{
      TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(),
        (TapGestureRecognizer t) => t.onTap = () => callback(),
      ),
    },
  );
}

TreeRow getMouseTrackingRow({
  PointerEnterEventListener? onEnter,
  PointerExitEventListener? onExit,
}) {
  return TreeRow(
    extent: const FixedTreeRowExtent(100),
    onEnter: onEnter,
    onExit: onExit,
    cursor: SystemMouseCursors.cell,
  );
}

List<TreeViewNode<String>> _setUpNodes() {
  return <TreeViewNode<String>>[
    TreeViewNode<String>('First'),
    TreeViewNode<String>(
      'Second',
      children: <TreeViewNode<String>>[
        TreeViewNode<String>(
          'alpha',
          children: <TreeViewNode<String>>[
            TreeViewNode<String>('uno'),
            TreeViewNode<String>('dos'),
            TreeViewNode<String>('tres'),
          ],
        ),
        TreeViewNode<String>('beta'),
        TreeViewNode<String>('kappa'),
      ],
    ),
    TreeViewNode<String>(
      'Third',
      expanded: true,
      children: <TreeViewNode<String>>[
        TreeViewNode<String>('gamma'),
        TreeViewNode<String>('delta'),
        TreeViewNode<String>('epsilon'),
      ],
    ),
    TreeViewNode<String>('Fourth'),
  ];
}

List<TreeViewNode<String>> treeNodes = _setUpNodes();

void main() {
  group('RenderTreeViewport', () {
    setUp(() {
      treeNodes = _setUpNodes();
    });

    test('asserts proper axis directions', () {
      RenderTreeViewport? treeViewport;
      expect(
        () {
          treeViewport = RenderTreeViewport(
            verticalOffset: TestOffset(),
            verticalAxisDirection: AxisDirection.up,
            horizontalOffset: TestOffset(),
            horizontalAxisDirection: AxisDirection.right,
            delegate: TreeRowBuilderDelegate(
              rowCount: 0,
              nodeBuilder: (_, _) => const SizedBox(),
              rowBuilder: (_) => const TreeRow(extent: FixedTreeRowExtent(40.0)),
            ),
            activeAnimations: const <UniqueKey, TreeViewNodesAnimation>{},
            rowDepths: const <int, int>{},
            indentation: 0.0,
            childManager: _NullBuildContext(),
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('verticalAxisDirection == AxisDirection.down'),
          ),
        ),
      );
      expect(
        () {
          treeViewport = RenderTreeViewport(
            verticalOffset: TestOffset(),
            verticalAxisDirection: AxisDirection.down,
            horizontalOffset: TestOffset(),
            horizontalAxisDirection: AxisDirection.left,
            delegate: TreeRowBuilderDelegate(
              rowCount: 0,
              nodeBuilder: (_, _) => const SizedBox(),
              rowBuilder: (_) => const TreeRow(extent: FixedTreeRowExtent(40.0)),
            ),
            activeAnimations: const <UniqueKey, TreeViewNodesAnimation>{},
            rowDepths: const <int, int>{},
            indentation: 0.0,
            childManager: _NullBuildContext(),
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('horizontalAxisDirection == AxisDirection.right'),
          ),
        ),
      );
      expect(treeViewport, isNull);
    });

    testWidgets('TreeRow gesture hit testing', (WidgetTester tester) async {
      var tapCounter = 0;
      final log = <String>[];
      final treeView = TreeView<String>(
        tree: treeNodes,
        treeRowBuilder: (TreeViewNode<String> node) {
          if (node.depth! == 0) {
            return getTappableRow(node, () {
              log.add(node.content);
              tapCounter++;
            });
          }
          return row;
        },
      );

      await tester.pumpWidget(MaterialApp(home: treeView));
      await tester.pumpAndSettle();

      // Root level rows are set up for taps.
      expect(tapCounter, 0);
      await tester.tap(find.text('First'));
      await tester.tap(find.text('Second'));
      await tester.tap(find.text('Third'));
      // Should not be logged.
      await tester.tap(find.text('gamma'));
      expect(tapCounter, 3);
      expect(log, <String>['First', 'Second', 'Third']);
    });

    testWidgets('TreeRow gesture hit testing spans the viewport when scrolled', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: 80,
              child: TreeView<int>(
                tree: <TreeViewNode<int>>[TreeViewNode<int>(0), TreeViewNode<int>(1)],
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                indentation: TreeViewIndentationType.none,
                treeNodeBuilder: (_, TreeViewNode<int> node, _) {
                  return SizedBox(width: node.content == 0 ? 100 : 250, height: 40);
                },
                treeRowBuilder: (TreeViewNode<int> node) {
                  return TreeRow(
                    extent: const FixedTreeRowExtent(40),
                    recognizerFactories: node.content == 0
                        ? <Type, GestureRecognizerFactory>{
                            TapGestureRecognizer:
                                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                                  TapGestureRecognizer.new,
                                  (TapGestureRecognizer recognizer) {
                                    recognizer.onTap = () => tapped = true;
                                  },
                                ),
                          }
                        : <Type, GestureRecognizerFactory>{},
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      horizontalController.jumpTo(50);
      await tester.pump();
      await tester.tapAt(const Offset(175, 20));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('row children remain hittable after horizontal scrolling', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      final tappedSegments = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: 40,
              child: TreeView<int>(
                tree: <TreeViewNode<int>>[TreeViewNode<int>(0)],
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                indentation: TreeViewIndentationType.none,
                treeNodeBuilder: (_, _, _) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => tappedSegments.add('leading'),
                        child: const SizedBox(width: 200, height: 40),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => tappedSegments.add('trailing'),
                        child: const SizedBox(width: 50, height: 40),
                      ),
                    ],
                  );
                },
                treeRowBuilder: (_) => const TreeRow(extent: FixedTreeRowExtent(40)),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      horizontalController.jumpTo(50);
      await tester.pump();
      await tester.tapAt(const Offset(175, 20));
      await tester.pump();

      expect(tappedSegments, <String>['trailing']);
    });

    testWidgets('mouse handling', (WidgetTester tester) async {
      var enterCounter = 0;
      var exitCounter = 0;
      final treeView = TreeView<String>(
        tree: treeNodes,
        treeRowBuilder: (TreeViewNode<String> node) {
          if (node.depth! == 0) {
            return getMouseTrackingRow(
              onEnter: (_) => enterCounter++,
              onExit: (_) => exitCounter++,
            );
          }
          return row;
        },
      );

      await tester.pumpWidget(MaterialApp(home: treeView));
      await tester.pumpAndSettle();
      // Root row will respond to mouse, child will not
      final Offset rootRow = tester.getCenter(find.text('Second'));
      final Offset childRow = tester.getCenter(find.text('gamma'));
      final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: childRow);
      expect(enterCounter, 0);
      expect(exitCounter, 0);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
      await gesture.moveTo(rootRow);
      await tester.pumpAndSettle();
      expect(enterCounter, 1);
      expect(exitCounter, 0);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.cell,
      );
      await gesture.moveTo(childRow);
      await tester.pumpAndSettle();
      expect(enterCounter, 1);
      expect(exitCounter, 1);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
    });

    testWidgets('Scrolls when there is enough content', (WidgetTester tester) async {
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      final treeController = TreeViewController();
      addTearDown(verticalController.dispose);
      addTearDown(horizontalController.dispose);
      final treeView = TreeView<String>(
        controller: treeController,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
        tree: treeNodes,
        // Exaggerated to exceed viewport bounds.
        indentation: TreeViewIndentationType.custom(500),
        treeRowBuilder: (_) => row,
      );
      await tester.pumpWidget(MaterialApp(home: treeView));
      await tester.pump();
      expect(verticalController.position.pixels, 0.0);
      // Room to scroll
      expect(verticalController.position.maxScrollExtent, 100.0);
      expect(horizontalController.position.pixels, 0.0);
      // Room to scroll
      expect(horizontalController.position.maxScrollExtent, 90.0);

      verticalController.jumpTo(10.0);
      horizontalController.jumpTo(10.0);
      await tester.pump();
      expect(verticalController.position.pixels, 10.0);
      expect(verticalController.position.maxScrollExtent, 100.0);
      expect(horizontalController.position.pixels, 10.0);
      expect(horizontalController.position.maxScrollExtent, 90.0);

      // Collapse a node. The horizontal extent should change to zero,
      // and the position should correct.
      treeController.toggleNode(treeController.getNodeFor('Third')!);
      await tester.pumpAndSettle();
      expect(horizontalController.position.pixels, 0.0);
      expect(horizontalController.position.maxScrollExtent, 0.0);
    });

    group('Layout', () {
      setUp(() {
        treeNodes = _setUpNodes();
      });

      testWidgets('Basic', (WidgetTester tester) async {
        // Default layout, custom indentation values, row extents.
        var treeView = TreeView<String>(tree: treeNodes);
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(find.text('First'), findsOneWidget);
        expect(tester.getRect(find.text('First')), const Rect.fromLTRB(46.0, 8.0, 286.0, 32.0));
        expect(find.text('Second'), findsOneWidget);
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        expect(find.text('Third'), findsOneWidget);
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(find.text('gamma'), findsOneWidget);
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 128.0, 296.0, 152.0));
        expect(find.text('delta'), findsOneWidget);
        expect(tester.getRect(find.text('delta')), const Rect.fromLTRB(56.0, 168.0, 296.0, 192.0));
        expect(find.text('epsilon'), findsOneWidget);
        expect(
          tester.getRect(find.text('epsilon')),
          const Rect.fromLTRB(56.0, 208.0, 392.0, 232.0),
        );
        expect(find.text('Fourth'), findsOneWidget);
        expect(tester.getRect(find.text('Fourth')), const Rect.fromLTRB(46.0, 248.0, 334.0, 272.0));

        treeView = TreeView<String>(tree: treeNodes, indentation: TreeViewIndentationType.none);
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(find.text('First'), findsOneWidget);
        expect(tester.getRect(find.text('First')), const Rect.fromLTRB(46.0, 8.0, 286.0, 32.0));
        expect(find.text('Second'), findsOneWidget);
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        expect(find.text('Third'), findsOneWidget);
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(find.text('gamma'), findsOneWidget);
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(46.0, 128.0, 286.0, 152.0));
        expect(find.text('delta'), findsOneWidget);
        expect(tester.getRect(find.text('delta')), const Rect.fromLTRB(46.0, 168.0, 286.0, 192.0));
        expect(find.text('epsilon'), findsOneWidget);
        expect(
          tester.getRect(find.text('epsilon')),
          const Rect.fromLTRB(46.0, 208.0, 382.0, 232.0),
        );
        expect(find.text('Fourth'), findsOneWidget);
        expect(tester.getRect(find.text('Fourth')), const Rect.fromLTRB(46.0, 248.0, 334.0, 272.0));

        treeView = TreeView<String>(
          tree: treeNodes,
          indentation: TreeViewIndentationType.custom(50.0),
        );
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(find.text('First'), findsOneWidget);
        expect(tester.getRect(find.text('First')), const Rect.fromLTRB(46.0, 8.0, 286.0, 32.0));
        expect(find.text('Second'), findsOneWidget);
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        expect(find.text('Third'), findsOneWidget);
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(find.text('gamma'), findsOneWidget);
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(96.0, 128.0, 336.0, 152.0));
        expect(find.text('delta'), findsOneWidget);
        expect(tester.getRect(find.text('delta')), const Rect.fromLTRB(96.0, 168.0, 336.0, 192.0));
        expect(find.text('epsilon'), findsOneWidget);
        expect(
          tester.getRect(find.text('epsilon')),
          const Rect.fromLTRB(96.0, 208.0, 432.0, 232.0),
        );
        expect(find.text('Fourth'), findsOneWidget);
        expect(tester.getRect(find.text('Fourth')), const Rect.fromLTRB(46.0, 248.0, 334.0, 272.0));

        treeView = TreeView<String>(
          tree: treeNodes,
          treeRowBuilder: (TreeViewNode<String> node) {
            if (node.depth! == 1) {
              // extent == 100
              return row;
            }
            return TreeView.defaultTreeRowBuilder(node);
          },
        );
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(find.text('First'), findsOneWidget);
        expect(tester.getRect(find.text('First')), const Rect.fromLTRB(46.0, 8.0, 286.0, 32.0));
        expect(find.text('Second'), findsOneWidget);
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        expect(find.text('Third'), findsOneWidget);
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(find.text('gamma'), findsOneWidget);
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 146.0, 296.0, 194.0));
        expect(find.text('delta'), findsOneWidget);
        expect(tester.getRect(find.text('delta')), const Rect.fromLTRB(56.0, 246.0, 296.0, 294.0));
        expect(find.text('epsilon'), findsOneWidget);
        expect(
          tester.getRect(find.text('epsilon')),
          const Rect.fromLTRB(56.0, 346.0, 392.0, 394.0),
        );
        expect(find.text('Fourth'), findsOneWidget);
        expect(tester.getRect(find.text('Fourth')), const Rect.fromLTRB(46.0, 428.0, 334.0, 452.0));
      });

      testWidgets('Animating node segment', (WidgetTester tester) async {
        var treeView = TreeView<String>(tree: treeNodes);
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(find.text('alpha'), findsNothing);
        await tester.tap(find.byType(Icon).first);
        await tester.pump();
        // It has now been inserted into the tree, along with the other children
        // of the node.
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')), const Rect.fromLTRB(56.0, -32.0, 296.0, -8.0));
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')), const Rect.fromLTRB(56.0, 8.0, 248.0, 32.0));
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')), const Rect.fromLTRB(56.0, 48.0, 296.0, 72.0));
        // Progress the animation.
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.getRect(find.text('alpha')).top.floor(), 8.0);
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')).top.floor(), 48.0);
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')).top.floor(), 88.0);
        // Complete the animation
        await tester.pumpAndSettle();
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')), const Rect.fromLTRB(56.0, 88.0, 296.0, 112.0));
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')), const Rect.fromLTRB(56.0, 128.0, 248.0, 152.0));
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')), const Rect.fromLTRB(56.0, 168.0, 296.0, 192.0));

        // Customize the animation
        treeView = TreeView<String>(
          tree: treeNodes,
          // ignore: prefer_const_constructors
          toggleAnimationStyle: AnimationStyle(
            duration: const Duration(milliseconds: 500),
            curve: Curves.bounceIn,
          ),
        );
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        // Still visible from earlier.
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')), const Rect.fromLTRB(56.0, 88.0, 296.0, 112.0));
        // Collapse the node now
        await tester.tap(find.byType(Icon).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')).top.floor(), -22);
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')).top.floor(), 18);
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')).top.floor(), 58);
        // Progress the animation.
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')).top.floor(), -25);
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')).top.floor(), 15);
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')).top.floor(), 55.0);
        // Complete the animation
        await tester.pumpAndSettle();
        expect(find.text('alpha'), findsNothing);

        // Disable the animation
        treeView = TreeView<String>(
          tree: treeNodes,
          toggleAnimationStyle: AnimationStyle.noAnimation,
        );
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        // Not in the tree.
        expect(find.text('alpha'), findsNothing);
        // Collapse the node now
        await tester.tap(find.byType(Icon).first);
        await tester.pump();
        // No animating
        expect(find.text('alpha'), findsOneWidget);
        expect(tester.getRect(find.text('alpha')), const Rect.fromLTRB(56.0, 88.0, 296.0, 112.0));
        expect(find.text('beta'), findsOneWidget);
        expect(tester.getRect(find.text('beta')), const Rect.fromLTRB(56.0, 128.0, 248.0, 152.0));
        expect(find.text('kappa'), findsOneWidget);
        expect(tester.getRect(find.text('kappa')), const Rect.fromLTRB(56.0, 168.0, 296.0, 192.0));
      });

      testWidgets('Multiple animating node segments', (WidgetTester tester) async {
        final controller = TreeViewController();
        await tester.pumpWidget(
          MaterialApp(
            home: TreeView<String>(tree: treeNodes, controller: controller),
          ),
        );
        await tester.pump();
        expect(find.text('Second'), findsOneWidget);
        expect(find.text('alpha'), findsNothing); // Second is collapsed
        expect(find.text('Third'), findsOneWidget);
        expect(find.text('gamma'), findsOneWidget); // Third is expanded

        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 128.0, 296.0, 152.0));

        // Trigger two animations to run together.
        // Collapse Third
        await tester.tap(find.byType(Icon).last);
        // Expand Second
        await tester.tap(find.byType(Icon).first);
        await tester.pump(const Duration(milliseconds: 15));
        // Third is collapsing
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 88.0, 286.0, 112.0));
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 128.0, 296.0, 152.0));
        // Second is expanding
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        // alpha has been added and is animating into view.
        expect(tester.getRect(find.text('alpha')).top.floor(), -32.0);
        await tester.pump(const Duration(milliseconds: 15));
        // Third is still collapsing. Third is sliding down
        // as Seconds's children slide in, gamma is still exiting.
        expect(tester.getRect(find.text('Third')).top.floor(), 100.0);
        // gamma appears to not have moved, this is because it is
        // intersecting both animations, the positive offset of
        // Second animation == the negative offset of Third
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 128.0, 296.0, 152.0));
        // Second is still expanding
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        // alpha is still animating into view.
        expect(tester.getRect(find.text('alpha')).top.floor(), -20.0);
        // Progress the animation further
        await tester.pump(const Duration(milliseconds: 15));
        // Third is still collapsing. Third is sliding down
        // as Seconds's children slide in, gamma is still exiting.
        expect(tester.getRect(find.text('Third')).top.floor(), 112.0);
        // gamma appears to not have moved, this is because it is
        // intersecting both animations, the positive offset of
        // Second animation == the negative offset of Third
        expect(tester.getRect(find.text('gamma')), const Rect.fromLTRB(56.0, 128.0, 296.0, 152.0));
        // Second is still expanding
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        // alpha is still animating into view.
        expect(tester.getRect(find.text('alpha')).top.floor(), -8.0);
        // Complete the animations
        await tester.pumpAndSettle();
        expect(tester.getRect(find.text('Third')), const Rect.fromLTRB(46.0, 208.0, 286.0, 232.0));
        // gamma has left the building
        expect(find.text('gamma'), findsNothing);
        expect(tester.getRect(find.text('Second')), const Rect.fromLTRB(46.0, 48.0, 334.0, 72.0));
        // alpha is in place.
        expect(tester.getRect(find.text('alpha')), const Rect.fromLTRB(56.0, 88.0, 296.0, 112.0));
      });
    });

    group('Painting', () {
      setUp(() {
        treeNodes = _setUpNodes();
      });

      testWidgets('only paints visible rows', (WidgetTester tester) async {
        final verticalController = ScrollController();
        addTearDown(verticalController.dispose);
        final treeView = TreeView<String>(
          // Pin scrollCacheExtent so assertions do not depend on the framework default.
          scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
          treeRowBuilder: (_) => const TreeRow(extent: FixedTreeRowExtent(400)),
          tree: treeNodes,
          verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        );

        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        // The total height accounts for all visible nodes (7 nodes * 400 = 2800).
        // With a default viewport height of 600, the max scroll extent is 2200 (2800 - 600).
        expect(verticalController.position.maxScrollExtent, 2200.0);

        bool rowNeedsPaint(String row) {
          return find.text(row).evaluate().first.renderObject!.debugNeedsPaint;
        }

        expect(rowNeedsPaint('First'), isFalse);
        expect(rowNeedsPaint('Second'), isFalse);
        expect(rowNeedsPaint('Third'), isTrue); // In cacheExtent
        expect(find.text('gamma'), findsNothing); // outside of cacheExtent
      });

      testWidgets('resolves viewport-relative scrollCacheExtent into pixels', (
        WidgetTester tester,
      ) async {
        final nodes = List<TreeViewNode<String>>.generate(
          15,
          (int index) => TreeViewNode<String>('Row $index'),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: TreeView<String>(
              treeRowBuilder: (_) => const TreeRow(extent: FixedTreeRowExtent(100)),
              tree: nodes,
            ),
          ),
        );

        final RenderTreeViewport viewport = tester.renderObject<RenderTreeViewport>(
          find.byType(TreeViewport),
        );
        // Viewport is 800x600. A 0.5 viewport cache extent resolves to 300px
        // vertically, so rows 0..8 (900px total) are built and row 9 is not.
        viewport.scrollCacheExtent = const ScrollCacheExtent.viewport(0.5);
        await tester.pump();

        expect(find.text('Row 8'), findsOneWidget);
        expect(find.text('Row 9'), findsNothing);
      });

      testWidgets('paints decorations correctly', (WidgetTester tester) async {
        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);
        const rootForegroundDecoration = TreeRowDecoration(color: Colors.red);
        const rootBackgroundDecoration = TreeRowDecoration(color: Colors.blue);
        const foregroundDecoration = TreeRowDecoration(color: Colors.orange);
        const backgroundDecoration = TreeRowDecoration(color: Colors.green);
        final treeView = TreeView<String>(
          verticalDetails: ScrollableDetails.vertical(controller: verticalController),
          horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
          tree: treeNodes,
          treeRowBuilder: (TreeViewNode<String> node) {
            return row.copyWith(
              backgroundDecoration: node.depth! == 0
                  ? rootBackgroundDecoration
                  : backgroundDecoration,
              foregroundDecoration: node.depth! == 0
                  ? rootForegroundDecoration
                  : foregroundDecoration,
            );
          },
        );
        await tester.pumpWidget(MaterialApp(home: treeView));
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 100.0);

        expect(
          find.byType(TreeViewport),
          paints
            ..rect(
              rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 100.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 100.0, 800.0, 200.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 200.0, 800.0, 300.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 300.0, 800.0, 400.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 400.0, 800.0, 500.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 500.0, 800.0, 600.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 600.0, 800.0, 700.0),
              color: const Color(0xff2196f3),
            )
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..rect(
              rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 100.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 100.0, 800.0, 200.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 200.0, 800.0, 300.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 300.0, 800.0, 400.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 400.0, 800.0, 500.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 500.0, 800.0, 600.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 600.0, 800.0, 700.0),
              color: const Color(0xFFF44336),
            ),
        );
        // Change the scroll offset
        verticalController.jumpTo(10.0);
        await tester.pump();
        expect(
          find.byType(TreeViewport),
          paints
            ..rect(
              rect: const Rect.fromLTRB(0.0, -10.0, 800.0, 90.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 90.0, 800.0, 190.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 190.0, 800.0, 290.0),
              color: const Color(0xff2196f3),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 290.0, 800.0, 390.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 390.0, 800.0, 490.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 490.0, 800.0, 590.0),
              color: const Color(0xff4caf50),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 590.0, 800.0, 690.0),
              color: const Color(0xff2196f3),
            )
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..paragraph()
            ..rect(
              rect: const Rect.fromLTRB(0.0, -10.0, 800.0, 90.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 90.0, 800.0, 190.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 190.0, 800.0, 290.0),
              color: const Color(0xFFF44336),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 290.0, 800.0, 390.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 390.0, 800.0, 490.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 490.0, 800.0, 590.0),
              color: const Color(0xFFFF9800),
            )
            ..rect(
              rect: const Rect.fromLTRB(0.0, 590.0, 800.0, 690.0),
              color: const Color(0xFFF44336),
            ),
        );
      });
    });

    group('Scroll bounds', () {
      // Regression tests for https://github.com/flutter/flutter/issues/164981
      testWidgets('shrinking to 0 rows updates scroll bounds and does not crash', (
        WidgetTester tester,
      ) async {
        // Setup a TreeView with 10 rows to ensure the content exceeds the viewport height.
        var rows = 10;
        late StateSetter setState;
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 400,
                width: 400,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setter) {
                    setState = setter;
                    return TreeView<String>(
                      verticalDetails: ScrollableDetails.vertical(controller: controller),
                      tree: List<TreeViewNode<String>>.generate(
                        rows,
                        (int index) => TreeViewNode<String>('Row $index'),
                      ),
                      treeRowBuilder: (TreeViewNode<String> node) =>
                          const TreeRow(extent: FixedTreeRowExtent(64.0)),
                      treeNodeBuilder: (
                        BuildContext context,
                        TreeViewNode<String> node,
                        AnimationStyle toggleAnimationStyle,
                      ) => Text(node.content),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        final double oldMax = controller.position.maxScrollExtent;
        expect(oldMax, greaterThan(0));

        // Jump to the maximum scroll extent to test position correction.
        controller.jumpTo(oldMax);
        await tester.pump();
        expect(controller.offset, oldMax);

        // Shrink to 0 rows.
        setState(() {
          rows = 0;
        });
        // This should not crash and should update scroll bounds.
        await tester.pump();

        // Verify that the scroll bounds are updated to 0.0 and the offset is corrected to 0.0.
        expect(controller.position.maxScrollExtent, 0.0);
        expect(controller.offset, 0.0);
      });

      testWidgets('collapsing last node updates scroll bounds and does not crash', (
        WidgetTester tester,
      ) async {
        final treeController = TreeViewController();
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        // Setup a TreeView with one expanded root node and one child node.
        final treeNodes = <TreeViewNode<String>>[
          TreeViewNode<String>(
            'Root',
            expanded: true,
            children: <TreeViewNode<String>>[TreeViewNode<String>('Child')],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 100,
                width: 400,
                child: TreeView<String>(
                  controller: treeController,
                  verticalDetails: ScrollableDetails.vertical(controller: scrollController),
                  tree: treeNodes,
                  treeRowBuilder: (TreeViewNode<String> node) =>
                      const TreeRow(extent: FixedTreeRowExtent(60.0)),
                  treeNodeBuilder: (
                    BuildContext context,
                    TreeViewNode<String> node,
                    AnimationStyle toggleAnimationStyle,
                  ) => Text(node.content),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        // Root (60) + Child (60) = 120. Viewport is 100. Max scroll extent is 20.
        expect(scrollController.position.maxScrollExtent, 20.0);

        // Jump to the maximum scroll extent.
        scrollController.jumpTo(20.0);
        await tester.pump();

        // Collapse the Root node. Now only Root (60) is visible, fitting within the viewport (100).
        treeController.toggleNode(treeNodes[0]);
        await tester.pumpAndSettle();

        // Verify that the scroll bounds are updated to 0.0 and the offset is corrected to 0.0.
        expect(scrollController.position.maxScrollExtent, 0.0);
        expect(scrollController.offset, 0.0);
      });
    });

    testWidgets(
      'TreeRowDecoration updates on hover and press and respects child expand arrow and TickerMode',
      (WidgetTester tester) async {
        final rowColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
          if (states.contains(WidgetState.pressed)) {
            return const Color(0xFF00FF00);
          }
          if (states.contains(WidgetState.hovered)) {
            return const Color(0xFF0000FF);
          }
          return const Color(0xFFFF0000);
        });

        var tickerEnabled = true;
        late StateSetter setOuterState;
        final nodes = <TreeViewNode<String>>[
          TreeViewNode<String>(
            'Root',
            children: <TreeViewNode<String>>[TreeViewNode<String>('Child')],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                setOuterState = setState;
                return TickerMode(
                  enabled: tickerEnabled,
                  child: TreeView<String>(
                    tree: nodes,
                    toggleAnimationStyle: AnimationStyle.noAnimation,
                    treeRowBuilder: (TreeViewNode<String> node) => TreeRow(
                      extent: const FixedTreeRowExtent(80.0),
                      backgroundDecoration: node.content == 'Root'
                          ? TreeRowDecoration(
                              color: rowColor,
                              animationStyle: const AnimationStyle(
                                duration: Duration(milliseconds: 200),
                                curve: Curves.linear,
                              ),
                            )
                          : null,
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: const Color(0xFFFF0000),
          ),
        );

        // Tapping the expand arrow toggles the node without pressing the row decoration.
        final TestGesture iconTouch = await tester.startGesture(
          tester.getCenter(find.byType(Icon)),
        );
        await tester.pump();
        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: const Color(0xFFFF0000),
          ),
        );
        await iconTouch.up();
        await tester.pump();
        expect(find.text('Child'), findsOneWidget);

        // Hover over Root row and verify animated transition.
        final TestGesture mouseGesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouseGesture.addPointer(location: const Offset(200.0, 40.0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: Color.lerp(const Color(0xFFFF0000), const Color(0xFF0000FF), 0.5),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: const Color(0xFF0000FF),
          ),
        );

        // Press down on Root row (outside the expand arrow) with TickerMode disabled:
        // transition does not tick while disabled.
        setOuterState(() {
          tickerEnabled = false;
        });
        await tester.pump();
        await mouseGesture.down(const Offset(200.0, 40.0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: const Color(0xFF0000FF),
          ),
        );
        expect(tester.binding.hasScheduledFrame, isFalse);

        // Re-enable TickerMode: press transition completes to green.
        setOuterState(() {
          tickerEnabled = true;
        });
        await tester.pumpAndSettle();
        expect(
          find.byType(TreeViewport),
          paints..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 800.0, 80.0),
            color: const Color(0xFF00FF00),
          ),
        );

        await mouseGesture.up();
        await tester.pumpAndSettle();
        await mouseGesture.removePointer();
      },
    );
  });
}

class TestOffset extends ViewportOffset {
  TestOffset();

  @override
  bool get allowImplicitScrolling => throw UnimplementedError();

  @override
  Future<void> animateTo(double to, {required Duration duration, required Curve curve}) {
    throw UnimplementedError();
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    throw UnimplementedError();
  }

  @override
  bool applyViewportDimension(double viewportDimension) {
    throw UnimplementedError();
  }

  @override
  void correctBy(double correction) {}

  @override
  bool get hasPixels => throw UnimplementedError();

  @override
  void jumpTo(double pixels) {}

  @override
  double get pixels => throw UnimplementedError();

  @override
  ScrollDirection get userScrollDirection => throw UnimplementedError();
}

class _NullBuildContext implements BuildContext, TwoDimensionalChildManager {
  @override
  Object? noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
