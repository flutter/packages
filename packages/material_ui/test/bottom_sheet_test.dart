// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async' show unawaited;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'semantics_tester.dart';

void main() {
  // Pumps and ensures that the BottomSheet animates non-linearly.
  Future<void> checkNonLinearAnimation(WidgetTester tester) async {
    final Offset firstPosition = tester.getCenter(find.text('BottomSheet'));
    await tester.pump(const Duration(milliseconds: 30));
    final Offset secondPosition = tester.getCenter(find.text('BottomSheet'));
    await tester.pump(const Duration(milliseconds: 30));
    final Offset thirdPosition = tester.getCenter(find.text('BottomSheet'));

    final double dyDelta1 = secondPosition.dy - firstPosition.dy;
    final double dyDelta2 = thirdPosition.dy - secondPosition.dy;

    // If the animation were linear, these two values would be the same.
    expect(dyDelta1, isNot(moreOrLessEquals(dyDelta2, epsilon: 0.1)));
  }

  testWidgets('Throw if enable drag without an animation controller', (WidgetTester tester) async {
    // Regression test for https://github.com/flutter/flutter/issues/89168
    await tester.pumpWidget(
      MaterialApp(
        home: BottomSheet(
          onClosing: () {},
          builder: (_) =>
              Container(height: 200, color: Colors.red, child: const Text('BottomSheet')),
        ),
      ),
    );

    final FlutterExceptionHandler? handler = FlutterError.onError;
    FlutterErrorDetails? error;
    FlutterError.onError = (FlutterErrorDetails details) {
      error = details;
    };

    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));

    expect(error, isNotNull);
    FlutterError.onError = handler;
  });

  testWidgets('Disposing app while bottom sheet is disappearing does not crash', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    // Bring up bottom sheet.
    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Start closing animation of Bottom sheet.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();

    // Dispose app by replacing it with a container. This shouldn't crash.
    await tester.pumpWidget(Container());
  });

  testWidgets('Swiping down a BottomSheet should dismiss it by default', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var showBottomSheetThenCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    await tester.pump();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsNothing);

    unawaited(
      scaffoldKey.currentState!
          .showBottomSheet((BuildContext context) {
            return const SizedBox(height: 200.0, child: Text('BottomSheet'));
          })
          .closed
          .whenComplete(() {
            showBottomSheetThenCalled = true;
          }),
    );

    await tester.pumpAndSettle();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Swiping down a BottomSheet should not dismiss it when enableDrag is false', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var showBottomSheetThenCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    await tester.pump();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsNothing);

    unawaited(
      scaffoldKey.currentState!
          .showBottomSheet((BuildContext context) {
            return const SizedBox(height: 200.0, child: Text('BottomSheet'));
          }, enableDrag: false)
          .closed
          .whenComplete(() {
            showBottomSheetThenCalled = true;
          }),
    );

    await tester.pumpAndSettle();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);

    // Swipe the bottom sheet, attempting to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet should not dismiss.
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);
  });

  testWidgets('Swiping down a BottomSheet should dismiss it when enableDrag is true', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var showBottomSheetThenCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    await tester.pump();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsNothing);

    unawaited(
      scaffoldKey.currentState!
          .showBottomSheet((BuildContext context) {
            return const SizedBox(height: 200.0, child: Text('BottomSheet'));
          }, enableDrag: true)
          .closed
          .whenComplete(() {
            showBottomSheetThenCalled = true;
          }),
    );

    await tester.pumpAndSettle();
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Tapping on a BottomSheet should not trigger a rebuild when enableDrag is true', (
    WidgetTester tester,
  ) async {
    // Regression test for https://github.com/flutter/flutter/issues/126833.
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var buildCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    await tester.pump();
    expect(buildCount, 0);
    expect(find.text('BottomSheet'), findsNothing);

    scaffoldKey.currentState!.showBottomSheet((BuildContext context) {
      buildCount++;
      return const SizedBox(height: 200.0, child: Text('BottomSheet'));
    }, enableDrag: true);

    await tester.pumpAndSettle();
    expect(buildCount, 1);
    expect(find.text('BottomSheet'), findsOneWidget);

    // Tap on bottom sheet should not trigger a rebuild.
    await tester.tap(find.text('BottomSheet'));
    await tester.pumpAndSettle();
    expect(buildCount, 1);
    expect(find.text('BottomSheet'), findsOneWidget);
  });

  testWidgets('Modal BottomSheet builder should only be called once', (WidgetTester tester) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    var numBuilderCalls = 0;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        isDismissible: false,
        builder: (BuildContext context) {
          numBuilderCalls++;
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pumpAndSettle();
    expect(numBuilderCalls, 1);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(numBuilderCalls, 1);
  });

  testWidgets('Tapping on a modal BottomSheet should not dismiss it', (WidgetTester tester) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Tap on the bottom sheet itself, it should not be dismissed
    await tester.tap(find.text('BottomSheet'));
    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);
  });

  testWidgets('Tapping outside a modal BottomSheet should dismiss it by default', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Tap above the bottom sheet to dismiss it.
    await tester.tapAt(const Offset(20.0, 20.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Tapping outside a modal BottomSheet should dismiss it when isDismissible=true', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Tap above the bottom sheet to dismiss it.
    await tester.tapAt(const Offset(20.0, 20.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Verify that the BottomSheet animates non-linearly', (WidgetTester tester) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ),
    );
    await tester.pump();

    await checkNonLinearAnimation(tester);
    await tester.pumpAndSettle();

    // Tap above the bottom sheet to dismiss it.
    await tester.tapAt(const Offset(20.0, 20.0));
    await tester.pump();
    await checkNonLinearAnimation(tester);
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(find.text('BottomSheet'), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/121098
  testWidgets('Verify that accessibleNavigation has no impact on the BottomSheet animation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(data: const MediaQueryData(accessibleNavigation: true), child: child!);
        },
        home: const Center(child: Text('Test')),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    final BuildContext homeContext = tester.element(find.text('Test'));
    unawaited(
      showModalBottomSheet<void>(
        context: homeContext,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ),
    );
    await tester.pump();

    await checkNonLinearAnimation(tester);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Tapping outside a modal BottomSheet should not dismiss it when isDismissible=false',
    (WidgetTester tester) async {
      late BuildContext savedContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              savedContext = context;
              return Container();
            },
          ),
        ),
      );

      await tester.pump();
      expect(find.text('BottomSheet'), findsNothing);

      var showBottomSheetThenCalled = false;
      unawaited(
        showModalBottomSheet<void>(
          context: savedContext,
          builder: (BuildContext context) => const Text('BottomSheet'),
          isDismissible: false,
        ).then<void>((void value) {
          showBottomSheetThenCalled = true;
        }),
      );

      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);
      expect(showBottomSheetThenCalled, isFalse);

      // Tap above the bottom sheet, attempting to dismiss it.
      await tester.tapAt(const Offset(20.0, 20.0));
      await tester.pumpAndSettle(); // Bottom sheet should not dismiss.
      expect(showBottomSheetThenCalled, isFalse);
      expect(find.text('BottomSheet'), findsOneWidget);
    },
  );

  testWidgets('Swiping down a modal BottomSheet should dismiss it by default', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        isDismissible: false,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Swiping down a modal BottomSheet should not dismiss it when enableDrag is false', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        isDismissible: false,
        enableDrag: false,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Swipe the bottom sheet, attempting to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet should not dismiss.
    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);
  });

  testWidgets('Swiping down a modal BottomSheet should dismiss it when enableDrag is true', (
    WidgetTester tester,
  ) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.text('BottomSheet'), findsNothing);

    var showBottomSheetThenCalled = false;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        isDismissible: false,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ).then<void>((void value) {
        showBottomSheetThenCalled = true;
      }),
    );

    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(showBottomSheetThenCalled, isFalse);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Modal BottomSheet builder should only be called once', (WidgetTester tester) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    var numBuilderCalls = 0;
    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        isDismissible: false,
        builder: (BuildContext context) {
          numBuilderCalls++;
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pumpAndSettle();
    expect(numBuilderCalls, 1);

    // Swipe the bottom sheet to dismiss it.
    await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
    await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
    expect(numBuilderCalls, 1);
  });

  testWidgets('Verify that a downwards fling dismisses a persistent BottomSheet', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var showBottomSheetThenCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsNothing);

    unawaited(
      scaffoldKey.currentState!
          .showBottomSheet((BuildContext context) {
            return Container(margin: const EdgeInsets.all(40.0), child: const Text('BottomSheet'));
          })
          .closed
          .whenComplete(() {
            showBottomSheetThenCalled = true;
          }),
    );

    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsNothing);

    await tester.pump(); // bottom sheet show animation starts

    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(showBottomSheetThenCalled, isFalse);
    expect(find.text('BottomSheet'), findsOneWidget);

    // The fling below must be such that the velocity estimation examines an
    // offset greater than the kTouchSlop. Too slow or too short a distance, and
    // it won't trigger. Also, it must not be so much that it drags the bottom
    // sheet off the screen, or we won't see it after we pump!
    await tester.fling(find.text('BottomSheet'), const Offset(0.0, 50.0), 2000.0);
    await tester.pump(); // drain the microtask queue (Future completion callback)

    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(); // bottom sheet dismiss animation starts

    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(showBottomSheetThenCalled, isTrue);
    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Verify that dragging past the bottom dismisses a persistent BottomSheet', (
    WidgetTester tester,
  ) async {
    // This is a regression test for https://github.com/flutter/flutter/issues/5528
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    scaffoldKey.currentState!.showBottomSheet((BuildContext context) {
      return Container(margin: const EdgeInsets.all(40.0), child: const Text('BottomSheet'));
    });

    await tester.pump(); // bottom sheet show animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.fling(find.text('BottomSheet'), const Offset(0.0, 400.0), 1000.0);
    await tester.pump(); // drain the microtask queue (Future completion callback)
    await tester.pump(); // bottom sheet dismiss animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Standard BottomSheet closes when its extent is nearly its minimum', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    late BuildContext notificationContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    scaffoldKey.currentState!.showBottomSheet((BuildContext context) {
      return Builder(
        builder: (BuildContext context) {
          notificationContext = context;
          return const Text('BottomSheet');
        },
      );
    });
    await tester.pumpAndSettle();

    DraggableScrollableNotification(
      extent: 0.20000000001,
      minExtent: 0.2,
      maxExtent: 1.0,
      initialExtent: 0.5,
      context: notificationContext,
    ).dispatch(notificationContext);
    await tester.pumpAndSettle();

    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('modal BottomSheet has no top MediaQuery', (WidgetTester tester) async {
    late BuildContext outerContext;
    late BuildContext innerContext;

    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en', 'US'),
        delegates: const <LocalizationsDelegate<dynamic>>[
          DefaultWidgetsLocalizations.delegate,
          DefaultMaterialLocalizations.delegate,
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.all(50.0), size: Size(400.0, 600.0)),
            child: Navigator(
              onGenerateRoute: (_) {
                return PageRouteBuilder<void>(
                  pageBuilder:
                      (
                        BuildContext context,
                        Animation<double> animation,
                        Animation<double> secondaryAnimation,
                      ) {
                        outerContext = context;
                        return Container();
                      },
                );
              },
            ),
          ),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: outerContext,
        builder: (BuildContext context) {
          innerContext = context;
          return Container();
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(MediaQuery.of(outerContext).padding, const EdgeInsets.all(50.0));
    expect(
      MediaQuery.of(innerContext).padding,
      const EdgeInsets.only(left: 50.0, right: 50.0, bottom: 50.0),
    );
  });

  testWidgets('modal BottomSheet can insert a SafeArea', (WidgetTester tester) async {
    late BuildContext outerContext;
    late BuildContext innerContext;

    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en', 'US'),
        delegates: const <LocalizationsDelegate<dynamic>>[
          DefaultWidgetsLocalizations.delegate,
          DefaultMaterialLocalizations.delegate,
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.all(50.0), size: Size(400.0, 600.0)),
            child: Navigator(
              onGenerateRoute: (_) {
                return PageRouteBuilder<void>(
                  pageBuilder:
                      (
                        BuildContext context,
                        Animation<double> animation,
                        Animation<double> secondaryAnimation,
                      ) {
                        outerContext = context;
                        return Container();
                      },
                );
              },
            ),
          ),
        ),
      ),
    );

    // Without a SafeArea (useSafeArea is false by default)
    unawaited(
      showModalBottomSheet<void>(
        context: outerContext,
        builder: (BuildContext context) {
          innerContext = context;
          return Container();
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Top padding is consumed and there is no SafeArea
    expect(MediaQuery.of(innerContext).padding.top, 0);
    expect(find.byType(SafeArea), findsNothing);

    // With a SafeArea
    unawaited(
      showModalBottomSheet<void>(
        context: outerContext,
        useSafeArea: true,
        builder: (BuildContext context) {
          innerContext = context;
          return Container();
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // A SafeArea is inserted, with left / top / right true but bottom false.
    final Finder safeAreaWidgetFinder = find.byType(SafeArea);
    expect(safeAreaWidgetFinder, findsOneWidget);
    final safeAreaWidget = safeAreaWidgetFinder.evaluate().single.widget as SafeArea;
    expect(safeAreaWidget.left, true);
    expect(safeAreaWidget.top, true);
    expect(safeAreaWidget.right, true);
    expect(safeAreaWidget.bottom, false);

    // Because that SafeArea is inserted, no left / top / right padding remains
    // for `builder` to consume. Bottom padding does remain.
    expect(MediaQuery.of(innerContext).padding, const EdgeInsets.fromLTRB(0, 0, 0, 50.0));
  });

  testWidgets(
    'showModalBottomSheet(useSafeArea: true) does not apply safe area from opposite sub-screen',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/195218
      late BuildContext outerContext;

      // Simulate a foldable device: size 800x600, with a vertical hinge from x=390 to 410.
      // The device has a safe area on the left edge (padding.left = 40.0), but none on the right edge.
      const hinge = Rect.fromLTWH(390.0, 0.0, 20.0, 600.0);
      const displayFeature = DisplayFeature(
        bounds: hinge,
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800.0, 600.0),
              padding: EdgeInsets.only(left: 40.0, top: 20.0),
              displayFeatures: <DisplayFeature>[displayFeature],
            ),
            child: Navigator(
              onGenerateRoute: (_) {
                return PageRouteBuilder<void>(
                  pageBuilder: (BuildContext context, _, _) {
                    outerContext = context;
                    return const SizedBox();
                  },
                );
              },
            ),
          ),
        ),
      );

      // Display on the RIGHT sub-screen (anchorPoint on right half: x > 410).
      unawaited(
        showModalBottomSheet<void>(
          context: outerContext,
          useSafeArea: true,
          anchorPoint: const Offset(600.0, 300.0),
          builder: (BuildContext context) {
            return const SizedBox(height: 200.0);
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // The modal bottom sheet on the right sub-screen should span from x=410 to 800.
      // Its left position must be at x=410, NOT shifted by the left sub-screen's 40px safe area.
      final Finder sheetFinder = find.byType(BottomSheet);
      expect(sheetFinder, findsOneWidget);
      final Rect sheetRect = tester.getRect(sheetFinder);
      expect(sheetRect.left, 410.0);
      expect(sheetRect.right, 800.0);
      expect(sheetRect.width, 390.0);
    },
  );

  testWidgets(
    'showModalBottomSheet(useSafeArea: true, isScrollControlled: true) in tabletop posture does not apply top safe area to lower sub-screen',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/195218
      late BuildContext outerContext;

      // Simulate a device in tabletop posture: size 800x600, with a horizontal hinge from y=290 to 310.
      // The device has a safe area on the top edge (padding.top = 40.0), but none on the bottom edge.
      const hinge = Rect.fromLTWH(0.0, 290.0, 800.0, 20.0);
      const displayFeature = DisplayFeature(
        bounds: hinge,
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureHalfOpened,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800.0, 600.0),
              padding: EdgeInsets.only(top: 40.0),
              displayFeatures: <DisplayFeature>[displayFeature],
            ),
            child: Navigator(
              onGenerateRoute: (_) {
                return PageRouteBuilder<void>(
                  pageBuilder: (BuildContext context, _, _) {
                    outerContext = context;
                    return const SizedBox();
                  },
                );
              },
            ),
          ),
        ),
      );

      // Display on the LOWER sub-screen (anchorPoint on bottom half: y > 310).
      unawaited(
        showModalBottomSheet<void>(
          context: outerContext,
          useSafeArea: true,
          isScrollControlled: true,
          anchorPoint: const Offset(400.0, 450.0),
          builder: (BuildContext context) {
            // A tall widget that fills all available height up to the hinge.
            return const SizedBox(height: 500.0);
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // The modal bottom sheet on the lower sub-screen should span from y=310 to 600.
      // Its top position must be at y=310 (the bottom edge of the hinge), NOT pushed
      // down by the upper sub-screen's 40px top safe area (which would be y=350).
      final Finder sheetFinder = find.byType(BottomSheet);
      expect(sheetFinder, findsOneWidget);
      final Rect sheetRect = tester.getRect(sheetFinder);
      expect(sheetRect.top, 310.0);
      expect(sheetRect.bottom, 600.0);
      expect(sheetRect.height, 290.0);
    },
  );

  testWidgets(
    'showModalBottomSheet(useSafeArea: true) still applies safe area on sub-screen that touches the inset',
    (WidgetTester tester) async {
      late BuildContext outerContext;

      // Simulate a foldable device: size 800x600, with a vertical hinge from x=390 to 410.
      // The device has a safe area on the left edge (padding.left = 40.0).
      const hinge = Rect.fromLTWH(390.0, 0.0, 20.0, 600.0);
      const displayFeature = DisplayFeature(
        bounds: hinge,
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800.0, 600.0),
              padding: EdgeInsets.only(left: 40.0, top: 20.0),
              displayFeatures: <DisplayFeature>[displayFeature],
            ),
            child: Navigator(
              onGenerateRoute: (_) {
                return PageRouteBuilder<void>(
                  pageBuilder: (BuildContext context, _, _) {
                    outerContext = context;
                    return const SizedBox();
                  },
                );
              },
            ),
          ),
        ),
      );

      // Display on the LEFT sub-screen (anchorPoint on left half: x < 390).
      unawaited(
        showModalBottomSheet<void>(
          context: outerContext,
          useSafeArea: true,
          anchorPoint: const Offset(100.0, 300.0),
          builder: (BuildContext context) {
            return const SizedBox(height: 200.0);
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // The modal bottom sheet on the left sub-screen should span from x=40 to 390,
      // correctly applying the 40px safe area where it belongs.
      final Finder sheetFinder = find.byType(BottomSheet);
      expect(sheetFinder, findsOneWidget);
      final Rect sheetRect = tester.getRect(sheetFinder);
      expect(sheetRect.left, 40.0);
      expect(sheetRect.right, 390.0);
      expect(sheetRect.width, 350.0);
    },
  );

  testWidgets('modal BottomSheet has semantics', (WidgetTester tester) async {
    final semantics = SemanticsTester(tester);
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump(); // bottom sheet show animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(
      semantics,
      hasSemantics(
        TestSemantics.root(
          children: <TestSemantics>[
            TestSemantics.rootChild(
              children: <TestSemantics>[
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      children: <TestSemantics>[
                        TestSemantics(
                          label: 'Dialog',
                          textDirection: TextDirection.ltr,
                          flags: <SemanticsFlag>[
                            SemanticsFlag.scopesRoute,
                            SemanticsFlag.namesRoute,
                          ],
                          children: <TestSemantics>[
                            TestSemantics(label: 'BottomSheet', textDirection: TextDirection.ltr),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      actions: <SemanticsAction>[SemanticsAction.tap, SemanticsAction.dismiss],
                      label: 'Scrim',
                      hintOverrides: const SemanticsHintOverrides(onTapHint: 'Close Bottom Sheet'),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        ignoreTransform: true,
        ignoreRect: true,
        ignoreId: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('Verify that visual properties are passed through', (WidgetTester tester) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    const Color color = Colors.pink;
    const elevation = 9.0;
    const ShapeBorder shape = BeveledRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    const Clip clipBehavior = Clip.antiAlias;
    const Color barrierColor = Colors.red;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        backgroundColor: color,
        barrierColor: barrierColor,
        elevation: elevation,
        shape: shape,
        clipBehavior: clipBehavior,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final BottomSheet bottomSheet = tester.widget(find.byType(BottomSheet));
    expect(bottomSheet.backgroundColor, color);
    expect(bottomSheet.elevation, elevation);
    expect(bottomSheet.shape, shape);
    expect(bottomSheet.clipBehavior, clipBehavior);

    final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
    expect(modalBarrier.color, barrierColor);
  });

  testWidgets('Modal bottom sheet barrier color uses ColorScheme.scrim', (
    WidgetTester tester,
  ) async {
    const Color scrim = Colors.red;
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, scrim: scrim),
        ),
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) {
          return const SizedBox(height: 200, child: Text('BottomSheet'));
        },
      ),
    );
    await tester.pumpAndSettle();

    final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
    expect(modalBarrier.color, scrim.withAlpha(0x52));
  });

  testWidgets('BottomSheetTheme.modalBarrierColor takes precedence over ColorScheme.scrim', (
    WidgetTester tester,
  ) async {
    const Color scrim = Colors.red;
    const Color themeBarrierColor = Colors.blue;
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, scrim: scrim),
          bottomSheetTheme: const BottomSheetThemeData(modalBarrierColor: themeBarrierColor),
        ),
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) {
          return const SizedBox(height: 200, child: Text('BottomSheet'));
        },
      ),
    );
    await tester.pumpAndSettle();

    final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
    expect(modalBarrier.color, themeBarrierColor);
  });

  testWidgets('Explicit barrierColor takes precedence over ColorScheme.scrim for bottom sheets', (
    WidgetTester tester,
  ) async {
    const Color scrim = Colors.red;
    const Color explicitBarrierColor = Colors.green;
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, scrim: scrim),
          bottomSheetTheme: const BottomSheetThemeData(modalBarrierColor: Colors.blue),
        ),
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        barrierColor: explicitBarrierColor,
        builder: (BuildContext context) {
          return const SizedBox(height: 200, child: Text('BottomSheet'));
        },
      ),
    );
    await tester.pumpAndSettle();

    final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
    expect(modalBarrier.color, explicitBarrierColor);
  });

  testWidgets('Bottom sheet Material 3 ColorScheme.scrim uses 32% opacity', (
    WidgetTester tester,
  ) async {
    final Color scrim = Colors.red.withValues(alpha: 0.2);
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, scrim: scrim),
        ),
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) {
          return const SizedBox(height: 200, child: Text('BottomSheet'));
        },
      ),
    );
    await tester.pumpAndSettle();

    final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
    expect(modalBarrier.color, scrim.withAlpha(0x52));
  });

  testWidgets('Material3 - BottomSheet uses fallback values', (WidgetTester tester) async {
    const Color surfaceColor = Colors.pink;
    const Color surfaceTintColor = Colors.blue;
    const ShapeBorder defaultShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: const ColorScheme.light(
            surface: surfaceColor,
            surfaceTint: surfaceTintColor,
          ),
        ),
        home: Scaffold(
          body: BottomSheet(
            onClosing: () {},
            builder: (BuildContext context) {
              return Container();
            },
          ),
        ),
      ),
    );

    final Finder finder = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Material),
    );
    final Material material = tester.widget<Material>(finder);

    expect(material.color, surfaceColor);
    // Surface tint is no longer used by default.
    expect(material.surfaceTintColor, Colors.transparent);
    expect(material.elevation, 1.0);
    expect(material.shape, defaultShape);
    expect(tester.getSize(finder).width, 640);
  });

  testWidgets('Material3 - BottomSheet has transparent shadow', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BottomSheet(
            onClosing: () {},
            builder: (BuildContext context) {
              return Container();
            },
          ),
        ),
      ),
    );

    final Material material = tester.widget<Material>(
      find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material)),
    );
    expect(material.shadowColor, Colors.transparent);
  });

  testWidgets('Modal BottomSheet closes when its extent is nearly its minimum', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    late BuildContext notificationContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    showModalBottomSheet<void>(
      context: scaffoldKey.currentContext!,
      builder: (BuildContext context) {
        return Builder(
          builder: (BuildContext context) {
            notificationContext = context;
            return const Text('BottomSheet');
          },
        );
      },
    );
    await tester.pumpAndSettle();

    DraggableScrollableNotification(
      extent: 0.20000000001,
      minExtent: 0.2,
      maxExtent: 1.0,
      initialExtent: 0.5,
      context: notificationContext,
    ).dispatch(notificationContext);
    await tester.pumpAndSettle();

    expect(find.text('BottomSheet'), findsNothing);
  });

  testWidgets('Material2 - Modal BottomSheet with ScrollController has semantics', (
    WidgetTester tester,
  ) async {
    final semantics = SemanticsTester(tester);
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: false),
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        builder: (BuildContext context) {
          return DraggableScrollableSheet(
            expand: false,
            builder: (_, ScrollController controller) {
              return SingleChildScrollView(
                controller: controller,
                child: const Text('BottomSheet'),
              );
            },
          );
        },
      ),
    );

    await tester.pump(); // bottom sheet show animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(
      semantics,
      hasSemantics(
        TestSemantics.root(
          children: <TestSemantics>[
            TestSemantics.rootChild(
              children: <TestSemantics>[
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      children: <TestSemantics>[
                        TestSemantics(
                          label: 'Dialog',
                          textDirection: TextDirection.ltr,
                          flags: <SemanticsFlag>[
                            SemanticsFlag.scopesRoute,
                            SemanticsFlag.namesRoute,
                          ],
                          children: <TestSemantics>[
                            TestSemantics(
                              flags: <SemanticsFlag>[SemanticsFlag.hasImplicitScrolling],
                              children: <TestSemantics>[
                                TestSemantics(
                                  label: 'BottomSheet',
                                  textDirection: TextDirection.ltr,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      actions: <SemanticsAction>[SemanticsAction.tap, SemanticsAction.dismiss],
                      label: 'Scrim',
                      hintOverrides: const SemanticsHintOverrides(onTapHint: 'Close Bottom Sheet'),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        ignoreTransform: true,
        ignoreRect: true,
        ignoreId: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('Material3 - Modal BottomSheet with ScrollController has semantics', (
    WidgetTester tester,
  ) async {
    final semantics = SemanticsTester(tester);
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        builder: (BuildContext context) {
          return DraggableScrollableSheet(
            expand: false,
            builder: (_, ScrollController controller) {
              return SingleChildScrollView(
                controller: controller,
                child: const Text('BottomSheet'),
              );
            },
          );
        },
      ),
    );

    await tester.pump(); // bottom sheet show animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(
      semantics,
      hasSemantics(
        TestSemantics.root(
          children: <TestSemantics>[
            TestSemantics.rootChild(
              children: <TestSemantics>[
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      children: <TestSemantics>[
                        TestSemantics(
                          label: 'Dialog',
                          textDirection: TextDirection.ltr,
                          flags: <SemanticsFlag>[
                            SemanticsFlag.scopesRoute,
                            SemanticsFlag.namesRoute,
                          ],
                          children: <TestSemantics>[
                            TestSemantics(
                              flags: <SemanticsFlag>[SemanticsFlag.hasImplicitScrolling],
                              children: <TestSemantics>[
                                TestSemantics(
                                  label: 'BottomSheet',
                                  textDirection: TextDirection.ltr,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      actions: <SemanticsAction>[SemanticsAction.tap, SemanticsAction.dismiss],
                      label: 'Scrim',
                      hintOverrides: const SemanticsHintOverrides(onTapHint: 'Close Bottom Sheet'),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        ignoreTransform: true,
        ignoreRect: true,
        ignoreId: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('Material3 - Modal BottomSheet with drag handle has semantics', (
    WidgetTester tester,
  ) async {
    final semantics = SemanticsTester(tester);
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        showDragHandle: true,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump(); // bottom sheet show animation starts
    await tester.pump(const Duration(seconds: 1)); // animation done

    expect(
      semantics,
      hasSemantics(
        TestSemantics.root(
          children: <TestSemantics>[
            TestSemantics.rootChild(
              children: <TestSemantics>[
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      children: <TestSemantics>[
                        TestSemantics(
                          label: 'Dialog',
                          textDirection: TextDirection.ltr,
                          flags: <SemanticsFlag>[
                            SemanticsFlag.scopesRoute,
                            SemanticsFlag.namesRoute,
                          ],
                          children: <TestSemantics>[
                            TestSemantics(
                              flags: <SemanticsFlag>[SemanticsFlag.isButton],
                              actions: <SemanticsAction>[SemanticsAction.tap],
                              label: 'Dismiss',
                              textDirection: TextDirection.ltr,
                            ),
                            TestSemantics(label: 'BottomSheet', textDirection: TextDirection.ltr),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                TestSemantics(
                  children: <TestSemantics>[
                    TestSemantics(
                      actions: <SemanticsAction>[SemanticsAction.tap, SemanticsAction.dismiss],
                      label: 'Scrim',
                      hintOverrides: const SemanticsHintOverrides(onTapHint: 'Close Bottom Sheet'),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        ignoreTransform: true,
        ignoreRect: true,
        ignoreId: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('Drag handle color can take WidgetStateProperty', (WidgetTester tester) async {
    const Color defaultColor = Colors.blue;
    const Color hoveringColor = Colors.green;

    Future<void> checkDragHandleAndColors() async {
      await tester.pump(); // bottom sheet show animation starts
      await tester.pump(const Duration(seconds: 1)); // animation done

      final Finder dragHandle = find.bySemanticsLabel('Dismiss');
      expect(tester.getSize(dragHandle), const Size(48, 48));
      final Offset center = tester.getCenter(dragHandle);
      final Offset edge = tester.getTopLeft(dragHandle) - const Offset(1, 1);

      // Shows default drag handle color
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
      );
      await gesture.addPointer(location: edge);
      await tester.pump();
      var boxDecoration =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: dragHandle,
                      matching: find.byWidgetPredicate(
                        (Widget widget) => widget is Container && widget.decoration != null,
                      ),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(boxDecoration.color, defaultColor);

      // Shows hovering drag handle color
      await gesture.moveTo(center);
      await tester.pump();
      boxDecoration =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: dragHandle,
                      matching: find.byWidgetPredicate(
                        (Widget widget) => widget is Container && widget.decoration != null,
                      ),
                    ),
                  )
                  .decoration!
              as BoxDecoration;

      expect(boxDecoration.color, hoveringColor);
      await gesture.removePointer();
    }

    Widget buildScaffold(GlobalKey scaffoldKey) {
      return MaterialApp(
        theme: ThemeData(
          bottomSheetTheme: BottomSheetThemeData(
            dragHandleColor: WidgetStateColor.resolveWith((Set<WidgetState> states) {
              if (states.contains(WidgetState.hovered)) {
                return hoveringColor;
              }
              return defaultColor;
            }),
          ),
        ),
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      );
    }

    var scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(buildScaffold(scaffoldKey));

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        showDragHandle: true,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await checkDragHandleAndColors();

    await tester.pumpWidget(Container()); // Reset
    scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(buildScaffold(scaffoldKey));

    scaffoldKey.currentState!.showBottomSheet((_) {
      return Builder(
        builder: (BuildContext context) {
          return const SizedBox(height: 200.0, child: Text('Bottom Sheet'));
        },
      );
    }, showDragHandle: true);

    await checkDragHandleAndColors();
  });

  testWidgets('Drag handle interactive area size at minimum possible size', (
    WidgetTester tester,
  ) async {
    Widget buildScaffold(GlobalKey scaffoldKey, {Size? dragHandleSize}) {
      return MaterialApp(
        theme: ThemeData(bottomSheetTheme: BottomSheetThemeData(dragHandleSize: dragHandleSize)),
        home: Scaffold(key: scaffoldKey),
      );
    }

    const smallerDragHandleSize = Size(20, 20);

    final scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(buildScaffold(scaffoldKey, dragHandleSize: smallerDragHandleSize));

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        showDragHandle: true,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump(); // Bottom sheet show animation starts.
    await tester.pump(const Duration(seconds: 1)); // Animation done.

    final Finder dragHandle = find.bySemanticsLabel('Dismiss');
    expect(
      tester.getSize(dragHandle),
      const Size(kMinInteractiveDimension, kMinInteractiveDimension),
    );
  });

  testWidgets('Drag handle interactive area size at given dragHandleSize', (
    WidgetTester tester,
  ) async {
    Widget buildScaffold(GlobalKey scaffoldKey, {Size? dragHandleSize}) {
      return MaterialApp(
        theme: ThemeData(bottomSheetTheme: BottomSheetThemeData(dragHandleSize: dragHandleSize)),
        home: Scaffold(key: scaffoldKey),
      );
    }

    const extendedDragHandleSize = Size(100, 50);

    final scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(buildScaffold(scaffoldKey, dragHandleSize: extendedDragHandleSize));

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        showDragHandle: true,
        builder: (BuildContext context) {
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump(); // Bottom sheet show animation starts.
    await tester.pump(const Duration(seconds: 1)); // Animation done.

    final Finder dragHandle = find.bySemanticsLabel('Dismiss');
    expect(tester.getSize(dragHandle), extendedDragHandleSize);
  });

  testWidgets('showModalBottomSheet does not use root Navigator by default', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Navigator(
            onGenerateRoute: (RouteSettings settings) => MaterialPageRoute<void>(
              builder: (_) {
                return const _TestPage();
              },
            ),
          ),
          bottomNavigationBar: BottomNavigationBar(
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(icon: Icon(Icons.ac_unit), label: 'Item 1'),
              BottomNavigationBarItem(icon: Icon(Icons.style), label: 'Item 2'),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show bottom sheet'));
    await tester.pumpAndSettle();

    // Bottom sheet is displayed in correct position within the inner navigator
    // and above the BottomNavigationBar.
    final double tabBarHeight = tester.getSize(find.byType(BottomNavigationBar)).height;
    expect(tester.getBottomLeft(find.byType(BottomSheet)).dy, 600 - tabBarHeight);
  });

  testWidgets('showModalBottomSheet uses root Navigator when specified', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Navigator(
            onGenerateRoute: (RouteSettings settings) => MaterialPageRoute<void>(
              builder: (_) {
                return const _TestPage(useRootNavigator: true);
              },
            ),
          ),
          bottomNavigationBar: BottomNavigationBar(
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(icon: Icon(Icons.ac_unit), label: 'Item 1'),
              BottomNavigationBarItem(icon: Icon(Icons.style), label: 'Item 2'),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show bottom sheet'));
    await tester.pumpAndSettle();

    // Bottom sheet is displayed in correct position above all content including
    // the BottomNavigationBar.
    expect(tester.getBottomLeft(find.byType(BottomSheet)).dy, 600.0);
  });

  testWidgets('Verify that route settings can be set in the showModalBottomSheet', (
    WidgetTester tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    const routeSettings = RouteSettings(name: 'route_name', arguments: 'route_argument');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    late RouteSettings retrievedRouteSettings;

    unawaited(
      showModalBottomSheet<void>(
        context: scaffoldKey.currentContext!,
        routeSettings: routeSettings,
        builder: (BuildContext context) {
          retrievedRouteSettings = ModalRoute.settingsOf(context)!;
          return const Text('BottomSheet');
        },
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(retrievedRouteSettings, routeSettings);
  });

  testWidgets('Verify showModalBottomSheet use AnimationController if provided.', (
    WidgetTester tester,
  ) async {
    const tapTarget = Key('tap-target');
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(seconds: 2),
      reverseDuration: const Duration(seconds: 2),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                key: tapTarget,
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    // The default duration and reverseDuration is 1 second
                    transitionAnimationController: controller,
                    builder: (BuildContext context) {
                      return const Text('BottomSheet');
                    },
                  );
                },
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(height: 100.0, width: 100.0),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('BottomSheet'), findsNothing);

    await tester.tap(find.byKey(tapTarget)); // Opening animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('BottomSheet'), findsOneWidget);

    // Tapping above the bottom sheet to dismiss it.
    await tester.tapAt(const Offset(20.0, 20.0)); // Closing animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    // The bottom sheet should still be present at the very end of the animation.
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    // The bottom sheet should not be showing any longer.
    expect(find.text('BottomSheet'), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/87592
  testWidgets('the framework do not dispose the transitionAnimationController provided by user.', (
    WidgetTester tester,
  ) async {
    const tapTarget = Key('tap-target');
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(seconds: 2),
      reverseDuration: const Duration(seconds: 2),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                key: tapTarget,
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    // The default duration and reverseDuration is 1 second
                    transitionAnimationController: controller,
                    builder: (BuildContext context) {
                      return const Text('BottomSheet');
                    },
                  );
                },
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(height: 100.0, width: 100.0),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('BottomSheet'), findsNothing);

    await tester.tap(find.byKey(tapTarget)); // Opening animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('BottomSheet'), findsOneWidget);

    // Tapping above the bottom sheet to dismiss it.
    await tester.tapAt(const Offset(20.0, 20.0)); // Closing animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    // The bottom sheet should still be present at the very end of the animation.
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    // The bottom sheet should not be showing any longer.
    expect(find.text('BottomSheet'), findsNothing);

    controller.dispose();
    // Double disposal will throw.
    expect(tester.takeException(), isNull);
  });

  testWidgets('Verify persistence BottomSheet use AnimationController if provided.', (
    WidgetTester tester,
  ) async {
    const tapTarget = Key('tap-target');
    const tapTargetToClose = Key('tap-target-to-close');
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(seconds: 2),
      reverseDuration: const Duration(seconds: 2),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                key: tapTarget,
                onTap: () {
                  showBottomSheet(
                    context: context,
                    // The default duration and reverseDuration is 1 second
                    transitionAnimationController: controller,
                    builder: (BuildContext context) {
                      return ElevatedButton(
                        key: tapTargetToClose,
                        onPressed: () => Navigator.pop(context),
                        child: const Text('BottomSheet'),
                      );
                    },
                  );
                },
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(height: 100.0, width: 100.0),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('BottomSheet'), findsNothing);

    await tester.tap(find.byKey(tapTarget)); // Opening animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('BottomSheet'), findsOneWidget);

    // Tapping button on the bottom sheet to dismiss it.
    await tester.tap(find.byKey(tapTargetToClose)); // Closing animation will start after tapping
    await tester.pump();

    expect(find.text('BottomSheet'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    // The bottom sheet should still be present at the very end of the animation.
    expect(find.text('BottomSheet'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    // The bottom sheet should not be showing any longer.
    expect(find.text('BottomSheet'), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/87708
  testWidgets('Each of the internal animation controllers should be disposed by the framework.', (
    WidgetTester tester,
  ) async {
    final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    scaffoldKey.currentState!.showBottomSheet((_) {
      return Builder(
        builder: (BuildContext context) {
          return Container(height: 200.0);
        },
      );
    });

    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);

    // The first sheet's animation is still running.

    // Trigger the second sheet will remove the first sheet from tree.
    scaffoldKey.currentState!.showBottomSheet((_) {
      return Builder(
        builder: (BuildContext context) {
          return Container(height: 200.0);
        },
      );
    });
    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);

    // Remove the Scaffold from the tree.
    await tester.pumpWidget(const SizedBox.shrink());

    // If the internal animation controller do not dispose will throw
    // FlutterError:<ScaffoldState#1981a(tickers: tracking 1 ticker) was disposed with an active
    // Ticker.
    expect(tester.takeException(), isNull);
  });

  // Regression test for https://github.com/flutter/flutter/issues/193944
  testWidgets('Modal bottom sheet disposes the CurvedAnimations it creates while dragging', (
    WidgetTester tester,
  ) async {
    final created = <CurvedAnimation>[];
    final disposed = <CurvedAnimation>{};
    void listener(ObjectEvent event) {
      final Object object = event.object;
      if (object is CurvedAnimation) {
        if (event is ObjectCreated) {
          created.add(object);
        } else if (event is ObjectDisposed) {
          disposed.add(object);
        }
      }
    }

    FlutterMemoryAllocations.instance.addListener(listener);
    addTearDown(() => FlutterMemoryAllocations.instance.removeListener(listener));

    late BuildContext savedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return const Center(child: Text('body'));
          },
        ),
      ),
    );

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => const SizedBox(height: 300, child: Text('BottomSheet')),
      ),
    );
    await tester.pumpAndSettle();

    // Each non-closing drag rebinds the sheet animation to a new CurvedAnimation
    // in handleDragEnd; these must not accumulate without being disposed.
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.text('BottomSheet'), const Offset(0.0, 40.0));
      await tester.pumpAndSettle();
    }

    // Dismiss the sheet and tear down the tree so all state is disposed.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    // Every CurvedAnimation created by the sheet must have been disposed; before
    // the fix the drag-end animations leaked their listeners on the route
    // animation.
    expect(created, isNotEmpty);
    expect(
      created.where((CurvedAnimation animation) => !disposed.contains(animation)),
      isEmpty,
      reason: 'A CurvedAnimation created by the modal bottom sheet was not disposed.',
    );
  });

  // Regression test for https://github.com/flutter/flutter/issues/99627
  testWidgets('The old route entry should be removed when a new sheet popup', (
    WidgetTester tester,
  ) async {
    final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey();
    PersistentBottomSheetController? sheetController;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          key: scaffoldKey,
          body: const Center(child: Text('body')),
        ),
      ),
    );

    final ModalRoute<dynamic> route = ModalRoute.of(scaffoldKey.currentContext!)!;
    expect(route.canPop, false);

    scaffoldKey.currentState!.showBottomSheet((_) {
      return Builder(
        builder: (BuildContext context) {
          return Container(height: 200.0);
        },
      );
    });

    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(route.canPop, true);

    // Trigger the second sheet will remove the first sheet from tree.
    sheetController = scaffoldKey.currentState!.showBottomSheet((_) {
      return Builder(
        builder: (BuildContext context) {
          return Container(height: 200.0);
        },
      );
    });
    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(route.canPop, true);

    sheetController.close();

    expect(route.canPop, false);
  });

  // Regression test for https://github.com/flutter/flutter/issues/87708
  testWidgets(
    'The framework does not dispose of the transitionAnimationController provided by user.',
    (WidgetTester tester) async {
      const tapTarget = Key('tap-target');
      const tapTargetToClose = Key('tap-target-to-close');
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 2),
        reverseDuration: const Duration(seconds: 2),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return GestureDetector(
                  key: tapTarget,
                  onTap: () {
                    showBottomSheet(
                      context: context,
                      transitionAnimationController: controller,
                      builder: (BuildContext context) {
                        return ElevatedButton(
                          key: tapTargetToClose,
                          onPressed: () => Navigator.pop(context),
                          child: const Text('BottomSheet'),
                        );
                      },
                    );
                  },
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox(height: 100.0, width: 100.0),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('BottomSheet'), findsNothing);

      await tester.tap(find.byKey(tapTarget)); // Open the sheet.
      await tester.pumpAndSettle(); // Finish the animation.
      expect(find.text('BottomSheet'), findsOneWidget);

      // Tapping button on the bottom sheet to dismiss it.
      await tester.tap(find.byKey(tapTargetToClose)); // Closing the sheet.
      await tester.pumpAndSettle(); // Finish the animation.
      expect(find.text('BottomSheet'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();

      // Double dispose will throw.
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'The framework removes all animation listeners from foreign controllers when disposing.',
    (WidgetTester tester) async {
      final scaffoldKey = GlobalKey<ScaffoldState>();
      final controller = _StatusTestAnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 2),
        reverseDuration: const Duration(seconds: 2),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            key: scaffoldKey,
            body: const Center(child: Text('body')),
          ),
        ),
      );

      await tester.pump();
      expect(controller.isListening, isFalse);

      scaffoldKey.currentState!.showBottomSheet((BuildContext context) {
        return const SizedBox(height: 200.0, child: Text('BottomSheet'));
      }, transitionAnimationController: controller);

      await tester.pumpAndSettle();
      expect(controller.isListening, isTrue);
      expect(find.text('BottomSheet'), findsOneWidget);

      // Swipe the bottom sheet to dismiss it.
      await tester.drag(find.text('BottomSheet'), const Offset(0.0, 150.0));
      await tester.pumpAndSettle(); // Bottom sheet dismiss animation.
      expect(controller.isListening, isFalse);
      expect(find.text('BottomSheet'), findsNothing);
    },
  );

  testWidgets(
    'Calling PersistentBottomSheetController.close does not crash when it is not the current bottom sheet',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/93717
      PersistentBottomSheetController? sheetController1;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return SafeArea(
                  child: Column(
                    children: <Widget>[
                      ElevatedButton(
                        child: const Text('show 1'),
                        onPressed: () {
                          sheetController1 = Scaffold.of(
                            context,
                          ).showBottomSheet((BuildContext context) => const Text('BottomSheet 1'));
                        },
                      ),
                      ElevatedButton(
                        child: const Text('show 2'),
                        onPressed: () {
                          Scaffold.of(
                            context,
                          ).showBottomSheet((BuildContext context) => const Text('BottomSheet 2'));
                        },
                      ),
                      ElevatedButton(
                        child: const Text('close 1'),
                        onPressed: () {
                          sheetController1!.close();
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('show 1'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet 1'), findsOneWidget);

      await tester.tap(find.text('show 2'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet 2'), findsOneWidget);

      // This will throw an assertion if regressed
      await tester.tap(find.text('close 1'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet 2'), findsOneWidget);
    },
  );

  testWidgets('ModalBottomSheetRoute shows BottomSheet correctly', (WidgetTester tester) async {
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.byType(BottomSheet), findsNothing);

    // Bring up bottom sheet.
    final NavigatorState navigator = Navigator.of(savedContext);
    unawaited(
      navigator.push(
        ModalBottomSheetRoute<void>(
          isScrollControlled: false,
          builder: (BuildContext context) => Container(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  group('modal BottomSheet narrower than the screen', () {
    // Shows a sheet whose content is inside a SafeArea, and returns the rects of
    // the sheet and of that content.
    Future<(Rect, Rect)> pumpSheet(
      WidgetTester tester, {
      required Size size,
      required EdgeInsets padding,
      BoxConstraints? constraints,
      List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      late BuildContext savedContext;
      const Key contentKey = ValueKey<String>('content');

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: padding,
              viewPadding: padding,
              displayFeatures: displayFeatures,
            ),
            child: child!,
          ),
          home: Builder(
            builder: (BuildContext context) {
              savedContext = context;
              return const SizedBox();
            },
          ),
        ),
      );
      unawaited(
        showModalBottomSheet<void>(
          context: savedContext,
          constraints: constraints,
          anchorPoint: Offset.zero,
          builder: (BuildContext context) => const SafeArea(
            child: SizedBox(key: contentKey, width: double.infinity, height: 100.0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      return (
        tester.getRect(
          find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material)).first,
        ),
        tester.getRect(find.byKey(contentKey)),
      );
    }

    // Regression test for https://github.com/flutter/flutter/issues/175379.
    for (final (String side, EdgeInsets padding) in <(String, EdgeInsets)>[
      ('left', const EdgeInsets.only(left: 45.0, bottom: 24.0)),
      ('right', const EdgeInsets.only(right: 45.0, bottom: 24.0)),
    ]) {
      testWidgets('does not pad its content for a cutout on the $side that it already avoids', (
        WidgetTester tester,
      ) async {
        final (Rect sheet, Rect content) = await pumpSheet(
          tester,
          size: const Size(900.0, 400.0),
          padding: padding,
        );
        expect((sheet.left, sheet.right), (130.0, 770.0));
        expect((content.left, content.right), (130.0, 770.0));
        // The bottom padding still applies, because the sheet touches the bottom.
        expect(content.bottom, 376.0);
      });
    }

    testWidgets('only pads its content for the part of a cutout that it overlaps', (
      WidgetTester tester,
    ) async {
      final (Rect sheet, Rect content) = await pumpSheet(
        tester,
        size: const Size(680.0, 400.0),
        padding: const EdgeInsets.only(left: 45.0),
      );
      expect((sheet.left, sheet.right), (20.0, 660.0));
      expect((content.left, content.right), (45.0, 660.0));
    });

    testWidgets('keeps all of the padding when it is as wide as the screen', (
      WidgetTester tester,
    ) async {
      final (Rect sheet, Rect content) = await pumpSheet(
        tester,
        size: const Size(900.0, 400.0),
        padding: const EdgeInsets.only(left: 45.0),
        constraints: const BoxConstraints(),
      );
      expect((sheet.left, sheet.right), (0.0, 900.0));
      expect((content.left, content.right), (45.0, 900.0));
    });

    testWidgets('measures the space beside it within its own sub-screen', (
      WidgetTester tester,
    ) async {
      final (Rect sheet, Rect content) = await pumpSheet(
        tester,
        size: const Size(1380.0, 400.0),
        padding: const EdgeInsets.only(left: 45.0),
        displayFeatures: const <DisplayFeature>[
          DisplayFeature(
            bounds: Rect.fromLTRB(680.0, 0.0, 700.0, 400.0),
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.unknown,
          ),
        ],
      );
      expect((sheet.left, sheet.right), (20.0, 660.0));
      expect((content.left, content.right), (45.0, 660.0));
    });
  });

  group('Modal BottomSheet avoids overlapping display features', () {
    testWidgets('positioning using anchorPoint', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            return MediaQuery(
              // Display has a vertical hinge down the middle
              data: const MediaQueryData(
                size: Size(800, 600),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTRB(390, 0, 410, 600),
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.unknown,
                  ),
                ],
              ),
              child: child!,
            );
          },
          home: const Center(child: Text('Test')),
        ),
      );

      final BuildContext context = tester.element(find.text('Test'));
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          builder: (BuildContext context) {
            return const Placeholder();
          },
          anchorPoint: const Offset(1000, 0),
        ),
      );
      await tester.pumpAndSettle();

      // Should take the right side of the screen
      expect(tester.getTopLeft(find.byType(Placeholder)).dx, 410);
      expect(tester.getBottomRight(find.byType(Placeholder)).dx, 800);
    });

    testWidgets('positioning using Directionality', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            return MediaQuery(
              // Display has a vertical hinge down the middle
              data: const MediaQueryData(
                size: Size(800, 600),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTRB(390, 0, 410, 600),
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.unknown,
                  ),
                ],
              ),
              child: Directionality(textDirection: TextDirection.rtl, child: child!),
            );
          },
          home: const Center(child: Text('Test')),
        ),
      );

      final BuildContext context = tester.element(find.text('Test'));
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          builder: (BuildContext context) {
            return const Placeholder();
          },
        ),
      );
      await tester.pumpAndSettle();

      // This is RTL, so it should place the dialog on the right screen
      expect(tester.getTopLeft(find.byType(Placeholder)).dx, 410);
      expect(tester.getBottomRight(find.byType(Placeholder)).dx, 800);
    });

    testWidgets('default positioning', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            return MediaQuery(
              // Display has a vertical hinge down the middle
              data: const MediaQueryData(
                size: Size(800, 600),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTRB(390, 0, 410, 600),
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.unknown,
                  ),
                ],
              ),
              child: child!,
            );
          },
          home: const Center(child: Text('Test')),
        ),
      );

      final BuildContext context = tester.element(find.text('Test'));
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          builder: (BuildContext context) {
            return const Placeholder();
          },
        ),
      );
      await tester.pumpAndSettle();

      // By default it should place the dialog on the left screen
      expect(tester.getTopLeft(find.byType(Placeholder)).dx, 0.0);
      expect(tester.getBottomRight(find.byType(Placeholder)).dx, 390.0);
    });
  });

  group('constraints', () {
    testWidgets('Material3 - Default constraints are max width 640', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(1000, 1000)),
            child: Scaffold(
              body: Center(child: Text('body')),
              bottomSheet: Placeholder(fallbackWidth: 800),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(Placeholder)).width, 640);
    });

    testWidgets('Material2 - No constraints by default for bottomSheet property', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          // This test is specific to Material2 because Material3 sets constraints by default for BottomSheet.
          theme: ThemeData(useMaterial3: false),
          home: const Scaffold(
            body: Center(child: Text('body')),
            bottomSheet: Text('BottomSheet'),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsOneWidget);
      expect(tester.getRect(find.text('BottomSheet')), const Rect.fromLTRB(0, 586, 154, 600));
    });

    testWidgets('No constraints by default for showBottomSheet', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          // This test is specific to Material2 because Material3 sets constraints by default for BottomSheet.
          theme: ThemeData(useMaterial3: false),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      Scaffold.of(context)
                          .showBottomSheet((BuildContext context) => const Text('BottomSheet'));
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);
      expect(tester.getRect(find.text('BottomSheet')), const Rect.fromLTRB(0, 586, 154, 600));
    });

    testWidgets('No constraints by default for showModalBottomSheet', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          // This test is specific to Material2 because Material3 sets constraints by default for BottomSheet.
          theme: ThemeData(useMaterial3: false),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        builder: (BuildContext context) => const Text('BottomSheet'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);
      expect(tester.getRect(find.text('BottomSheet')), const Rect.fromLTRB(0, 586, 800, 600));
    });

    testWidgets('Material3 - Theme constraints used for bottomSheet property', (
      WidgetTester tester,
    ) async {
      const sheetMaxWidth = 80.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(
              constraints: BoxConstraints(maxWidth: sheetMaxWidth),
            ),
          ),
          home: Scaffold(
            body: const Center(child: Text('body')),
            bottomSheet: const Text('BottomSheet'),
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsOneWidget);

      // Should be centered and only 80dp wide.
      final Rect bottomSheetRect = tester.getRect(find.text('BottomSheet'));
      expect(bottomSheetRect.left, 800 / 2 - sheetMaxWidth / 2);
      expect(bottomSheetRect.width, sheetMaxWidth);

      // Ensure the FAB is overlapping the top of the sheet.
      expect(find.byIcon(Icons.add), findsOneWidget);
      final Rect iconRect = tester.getRect(find.byIcon(Icons.add));
      expect(iconRect.top, bottomSheetRect.top - iconRect.height / 2);
    });

    testWidgets('Material2 - Theme constraints used for bottomSheet property', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: false,
            bottomSheetTheme: const BottomSheetThemeData(constraints: BoxConstraints(maxWidth: 80)),
          ),
          home: Scaffold(
            body: const Center(child: Text('body')),
            bottomSheet: const Text('BottomSheet'),
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsOneWidget);
      // Should be centered and only 80dp wide
      expect(tester.getRect(find.text('BottomSheet')), const Rect.fromLTRB(360, 558, 440, 600));
      // Ensure the FAB is overlapping the top of the sheet
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(tester.getRect(find.byIcon(Icons.add)), const Rect.fromLTRB(744, 544, 768, 568));
    });

    testWidgets('Theme constraints used for showBottomSheet', (WidgetTester tester) async {
      const sheetMaxWidth = 80.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(
              constraints: BoxConstraints(maxWidth: sheetMaxWidth),
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      Scaffold.of(context)
                          .showBottomSheet((BuildContext context) => const Text('BottomSheet'));
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);

      // Should be centered and only 80dp wide.
      final Rect bottomSheetRect = tester.getRect(find.text('BottomSheet'));
      expect(bottomSheetRect.left, 800 / 2 - sheetMaxWidth / 2);
      expect(bottomSheetRect.width, sheetMaxWidth);
    });

    testWidgets('Theme constraints used for showModalBottomSheet', (WidgetTester tester) async {
      const sheetMaxWidth = 80.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(
              constraints: BoxConstraints(maxWidth: sheetMaxWidth),
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        builder: (BuildContext context) => const Text('BottomSheet'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);

      // Should be centered and only 80dp wide.
      final Rect bottomSheetRect = tester.getRect(find.text('BottomSheet'));
      expect(bottomSheetRect.left, 800 / 2 - sheetMaxWidth / 2);
      expect(bottomSheetRect.width, sheetMaxWidth);
    });

    testWidgets('constraints param overrides theme for showBottomSheet', (
      WidgetTester tester,
    ) async {
      const sheetMaxWidth = 100.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(constraints: BoxConstraints(maxWidth: 80)),
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      Scaffold.of(context).showBottomSheet(
                        (BuildContext context) => const Text('BottomSheet'),
                        constraints: const BoxConstraints(maxWidth: sheetMaxWidth),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);

      // Should be centered and only 80dp wide.
      final Rect bottomSheetRect = tester.getRect(find.text('BottomSheet'));
      expect(bottomSheetRect.left, 800 / 2 - sheetMaxWidth / 2);
      expect(bottomSheetRect.width, sheetMaxWidth);
    });

    testWidgets('constraints param overrides theme for showModalBottomSheet', (
      WidgetTester tester,
    ) async {
      const sheetMaxWidth = 100.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(constraints: BoxConstraints(maxWidth: 80)),
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return Center(
                  child: ElevatedButton(
                    child: const Text('Press me'),
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        builder: (BuildContext context) => const Text('BottomSheet'),
                        constraints: const BoxConstraints(maxWidth: sheetMaxWidth),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('BottomSheet'), findsNothing);
      await tester.tap(find.text('Press me'));
      await tester.pumpAndSettle();
      expect(find.text('BottomSheet'), findsOneWidget);

      // Should be centered and only 80dp wide.
      final Rect bottomSheetRect = tester.getRect(find.text('BottomSheet'));
      expect(bottomSheetRect.left, 800 / 2 - sheetMaxWidth / 2);
      expect(bottomSheetRect.width, sheetMaxWidth);
    });

    group('scrollControlDisabledMaxHeightRatio', () {
      Future<void> test(
        WidgetTester tester,
        bool isScrollControlled,
        double scrollControlDisabledMaxHeightRatio,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return Center(
                    child: ElevatedButton(
                      child: const Text('Press me'),
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: isScrollControlled,
                          scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
                          builder: (BuildContext context) =>
                              const SizedBox.expand(child: Text('BottomSheet')),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.text('Press me'));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.text('BottomSheet')),
          Rect.fromLTRB(
            80,
            600 * (isScrollControlled ? 0 : (1 - scrollControlDisabledMaxHeightRatio)),
            720,
            600,
          ),
        );
      }

      testWidgets('works at 9 / 16', (WidgetTester tester) {
        return test(tester, false, 9.0 / 16.0);
      });
      testWidgets('works at 8 / 16', (WidgetTester tester) {
        return test(tester, false, 8.0 / 16.0);
      });
      testWidgets('works at isScrollControlled', (WidgetTester tester) {
        return test(tester, true, 8.0 / 16.0);
      });
    });
  });

  group('showModalBottomSheet modalBarrierDismissLabel', () {
    testWidgets('Verify that modalBarrierDismissLabel is used if provided', (
      WidgetTester tester,
    ) async {
      final scaffoldKey = GlobalKey<ScaffoldState>();
      const customLabel = 'custom label';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            key: scaffoldKey,
            body: const Center(child: Text('body')),
          ),
        ),
      );

      unawaited(
        showModalBottomSheet<void>(
          barrierLabel: 'custom label',
          context: scaffoldKey.currentContext!,
          builder: (BuildContext context) {
            return const Text('BottomSheet');
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
      expect(modalBarrier.semanticsLabel, customLabel);
    });

    testWidgets(
      'Verify that modalBarrierDismissLabel from context is used if barrierLabel is not provided',
      (WidgetTester tester) async {
        final scaffoldKey = GlobalKey<ScaffoldState>();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              key: scaffoldKey,
              body: const Center(child: Text('body')),
            ),
          ),
        );

        unawaited(
          showModalBottomSheet<void>(
            context: scaffoldKey.currentContext!,
            builder: (BuildContext context) {
              return const Text('BottomSheet');
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        final ModalBarrier modalBarrier = tester.widget(find.byType(ModalBarrier).last);
        expect(
          modalBarrier.semanticsLabel,
          MaterialLocalizations.of(scaffoldKey.currentContext!).scrimLabel,
        );
      },
    );
  });

  testWidgets('Bottom sheet animation can be customized', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    Widget buildWidget({AnimationStyle? sheetAnimationStyle}) {
      return MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showBottomSheet(
                    context: context,
                    sheetAnimationStyle: sheetAnimationStyle,
                    builder: (BuildContext context) {
                      return SizedBox.expand(
                        child: ColoredBox(
                          key: sheetKey,
                          color: Theme.of(context).colorScheme.primary,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text('Close'),
                          ),
                        ),
                      );
                    },
                  );
                },
                child: const Text('X'),
              );
            },
          ),
        ),
      );
    }

    // Test custom animation style.
    await tester.pumpWidget(
      buildWidget(
        sheetAnimationStyle: const AnimationStyle(
          duration: Duration(milliseconds: 800),
          reverseDuration: Duration(milliseconds: 400),
        ),
      ),
    );
    await tester.tap(find.text('X'));
    await tester.pump();
    // Advance the animation by 1/2 of the custom forward duration.
    await tester.pump(const Duration(milliseconds: 400));

    // The bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(134.6, 0.1));

    // Advance the animation by 1/2 of the custom forward duration.
    await tester.pump(const Duration(milliseconds: 400));

    // The bottom sheet is fully visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(0.0));

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();
    // Advance the animation by 1/2 of the custom reverse duration.
    await tester.pump(const Duration(milliseconds: 200));

    // The bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(134.6, 0.1));

    // Advance the animation by 1/2 of the custom reverse duration.
    await tester.pump(const Duration(milliseconds: 200));

    // The bottom sheet is dismissed.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(600.0));

    // Test no animation style.
    await tester.pumpWidget(buildWidget(sheetAnimationStyle: AnimationStyle.noAnimation));
    await tester.pumpAndSettle();
    await tester.tap(find.text('X'));
    await tester.pump();

    // The bottom sheet is fully visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(0.0));

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();

    // The bottom sheet is dismissed.
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets('Modal bottom sheet default animation', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    // Test default modal bottom sheet animation.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    builder: (BuildContext context) {
                      return SizedBox.expand(
                        child: ColoredBox(
                          key: sheetKey,
                          color: Theme.of(context).colorScheme.primary,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text('Close'),
                          ),
                        ),
                      );
                    },
                  );
                },
                child: const Text('X'),
              );
            },
          ),
        ),
      ),
    );

    // Tap the 'X' to show the bottom sheet.
    await tester.tap(find.text('X'));
    await tester.pump();
    // Advance the animation by 1/2 of the default forward duration.
    await tester.pump(const Duration(milliseconds: 125));

    // The modal bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(316.7, 0.1));

    // Advance the animation by 1/2 of the default forward duration.
    await tester.pump(const Duration(milliseconds: 125));

    // The modal bottom sheet is fully visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(262.5));

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();
    // Advance the animation by 1/2 of the default reverse duration.
    await tester.pump(const Duration(milliseconds: 100));

    // The modal bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(316.7, 0.1));

    // Advance the animation by 1/2 of the default reverse duration.
    await tester.pump(const Duration(milliseconds: 100));

    // The modal bottom sheet is dismissed.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(600.0));
  });

  testWidgets('Modal bottom sheet animation can be customized', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    Widget buildWidget({AnimationStyle? sheetAnimationStyle}) {
      return MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    sheetAnimationStyle: sheetAnimationStyle,
                    builder: (BuildContext context) {
                      return SizedBox.expand(
                        child: ColoredBox(
                          key: sheetKey,
                          color: Theme.of(context).colorScheme.primary,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text('Close'),
                          ),
                        ),
                      );
                    },
                  );
                },
                child: const Text('X'),
              );
            },
          ),
        ),
      );
    }

    // Test custom animation style.
    await tester.pumpWidget(
      buildWidget(
        sheetAnimationStyle: const AnimationStyle(
          duration: Duration(milliseconds: 800),
          reverseDuration: Duration(milliseconds: 400),
        ),
      ),
    );
    await tester.tap(find.text('X'));
    await tester.pump();
    // Advance the animation by 1/2 of the custom forward duration.
    await tester.pump(const Duration(milliseconds: 400));

    // The bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(316.7, 0.1));

    // Advance the animation by 1/2 of the custom forward duration.
    await tester.pump(const Duration(milliseconds: 400));

    // The bottom sheet is fully visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(262.5));

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();
    // Advance the animation by 1/2 of the custom reverse duration.
    await tester.pump(const Duration(milliseconds: 200));

    // The bottom sheet is partially visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(316.7, 0.1));

    // Advance the animation by 1/2 of the custom reverse duration.
    await tester.pump(const Duration(milliseconds: 200));

    // The bottom sheet is dismissed.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(600.0));

    // Test no animation style.
    await tester.pumpWidget(buildWidget(sheetAnimationStyle: AnimationStyle.noAnimation));
    await tester.pumpAndSettle();
    await tester.tap(find.text('X'));
    await tester.pump();

    // The bottom sheet is fully visible.
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, equals(262.5));

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();

    // The bottom sheet is dismissed.
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets(
    'Setting ModalBottomSheetRoute.requestFocus to false does not request focus on the bottom sheet',
    (WidgetTester tester) async {
      late BuildContext savedContext;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: Builder(
              builder: (BuildContext context) {
                savedContext = context;
                return TextField(focusNode: focusNode);
              },
            ),
          ),
        ),
      );
      await tester.pump();

      FocusNode? getTextFieldFocusNode() {
        return tester
            .widget<Focus>(
              find.descendant(of: find.byType(TextField), matching: find.byType(Focus)),
            )
            .focusNode;
      }

      // Initially, there is no bottom sheet and the text field has no focus.
      expect(find.byType(BottomSheet), findsNothing);
      expect(getTextFieldFocusNode()?.hasFocus, false);

      // Request focus on the text field.
      focusNode.requestFocus();
      await tester.pump();
      expect(getTextFieldFocusNode()?.hasFocus, true);

      // Bring up bottom sheet.
      final NavigatorState navigator = Navigator.of(savedContext);
      unawaited(
        navigator.push(
          ModalBottomSheetRoute<void>(
            isScrollControlled: false,
            builder: (BuildContext context) => Container(),
          ),
        ),
      );
      await tester.pump();

      // The bottom sheet is showing and the text field has lost focus.
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(getTextFieldFocusNode()?.hasFocus, false);

      // Dismiss the bottom sheet.
      navigator.pop();
      await tester.pump();

      // The bottom sheet is dismissed and the focus is shifted back to the text field.
      expect(find.byType(BottomSheet), findsNothing);
      expect(getTextFieldFocusNode()?.hasFocus, true);

      // Bring up bottom sheet again with requestFocus to false.
      unawaited(
        navigator.push(
          ModalBottomSheetRoute<void>(
            requestFocus: false,
            isScrollControlled: false,
            builder: (BuildContext context) => Container(),
          ),
        ),
      );
      await tester.pump();

      // The bottom sheet is showing and the text field still has focus.
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(getTextFieldFocusNode()?.hasFocus, true);
    },
  );

  testWidgets('requestFocus works correctly in showModalBottomSheet.', (WidgetTester tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: Scaffold(body: TextField(focusNode: focusNode)),
      ),
    );
    focusNode.requestFocus();
    await tester.pump();
    expect(focusNode.hasFocus, true);

    unawaited(
      showModalBottomSheet<void>(
        context: navigatorKey.currentContext!,
        requestFocus: true,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ),
    );
    await tester.pumpAndSettle();
    expect(FocusScope.of(tester.element(find.text('BottomSheet'))).hasFocus, true);
    expect(focusNode.hasFocus, false);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(focusNode.hasFocus, true);

    unawaited(
      showModalBottomSheet<void>(
        context: navigatorKey.currentContext!,
        requestFocus: false,
        builder: (BuildContext context) => const Text('BottomSheet'),
      ),
    );
    await tester.pumpAndSettle();
    expect(FocusScope.of(tester.element(find.text('BottomSheet'))).hasFocus, false);
    expect(focusNode.hasFocus, true);
  });

  testWidgets('BottomSheet does not crash at zero area', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.shrink(
              child: BottomSheet(
                onClosing: () {},
                builder: (BuildContext context) => const Text('X'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(BottomSheet)), Size.zero);
  });

  // Regression test for https://github.com/flutter/flutter/issues/177004
  testWidgets('ModalBottomSheet semantics for mismatched platforms', (WidgetTester tester) async {
    const localizations = DefaultMaterialLocalizations();

    Future<void> pumpModalBottomSheetWithTheme(TargetPlatform themePlatform) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: themePlatform),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                return OutlinedButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      builder: (BuildContext context) {
                        return const Text('BottomSheet');
                      },
                    );
                  },
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final Finder popupFinder = find.bySemanticsLabel(localizations.dialogLabel);

      switch (defaultTargetPlatform) {
        case TargetPlatform.iOS:
        case TargetPlatform.macOS:
          expect(popupFinder, findsNothing); // Apple platforms don't show label.
        case _:
          expect(popupFinder, findsOneWidget); // Non-Apple platforms show label.
      }
    }

    // Test with theme.platform = Android on different real platforms.
    await pumpModalBottomSheetWithTheme(TargetPlatform.android);

    // Dismiss the first bottom sheet.
    Navigator.of(tester.element(find.text('BottomSheet'))).pop();
    await tester.pumpAndSettle();

    // Test with theme.platform = iOS on different real platforms.
    await pumpModalBottomSheetWithTheme(TargetPlatform.iOS);
  }, variant: TargetPlatformVariant.all());

  testWidgets('Modal bottom sheet has hitTestBehavior.opaque to prevent dismissal on empty areas', (
    WidgetTester tester,
  ) async {
    final semantics = SemanticsTester(tester);
    late BuildContext savedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            savedContext = context;
            return Container();
          },
        ),
      ),
    );

    await tester.pump();

    unawaited(
      showModalBottomSheet<void>(
        context: savedContext,
        builder: (BuildContext context) => Container(
          height: 200,
          color: Colors.blue,
          child: const Center(child: Text('Modal Bottom Sheet')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Modal Bottom Sheet'), findsOneWidget);

    // Verify the route-level Semantics has opaque hitTestBehavior
    // This prevents clicks inside the bottom sheet from passing through to the barrier
    final List<Semantics> allSemantics = tester
        .widgetList<Semantics>(
          find.ancestor(of: find.text('Modal Bottom Sheet'), matching: find.byType(Semantics)),
        )
        .toList();

    final Semantics routeSemantics = allSemantics.firstWhere(
      (Semantics s) => s.properties.hitTestBehavior == SemanticsHitTestBehavior.opaque,
    );

    expect(routeSemantics.properties.hitTestBehavior, SemanticsHitTestBehavior.opaque);

    final Semantics widgetSemantics = allSemantics.firstWhere(
      (Semantics s) => s.properties.scopesRoute ?? false,
    );

    expect(widgetSemantics.properties.scopesRoute, true);

    semantics.dispose();
  });

  testWidgets('ModalBottomSheet uses AnimationStyle curve', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    sheetAnimationStyle: const AnimationStyle(curve: Curves.linear),
                    builder: (BuildContext context) {
                      return SizedBox.expand(
                        key: sheetKey,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          child: const Text('Close'),
                        ),
                      );
                    },
                  );
                },
                child: const Text('X'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('X'));
    await tester.pump();

    // Advance the animation by 50ms.
    await tester.pump(const Duration(milliseconds: 50));
    final double openExtent1 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // Advance the animation by an additional 50ms.
    await tester.pump(const Duration(milliseconds: 50));
    final double openExtent2 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // Advance the animation by an additional 50ms.
    await tester.pump(const Duration(milliseconds: 50));
    final double openExtent3 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // For the linear curve, the distance covered in each time interval should
    // be the same.
    expect(openExtent1 - openExtent2, closeTo(openExtent2 - openExtent3, 0.1));
    await tester.pumpAndSettle();

    // Dismiss the bottom sheet.
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('ModalBottomSheet uses AnimationStyle reverseCurve', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    sheetAnimationStyle: const AnimationStyle(reverseCurve: Curves.linear),
                    builder: (BuildContext context) {
                      return SizedBox.expand(
                        key: sheetKey,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      );
                    },
                  );
                },
                child: const Text('X'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('X'));
    await tester.pumpAndSettle();

    // Start the dismissal.
    await tester.tap(find.text('Close'));
    await tester.pump();

    // Advance the animation by 50ms during the close transition.
    await tester.pump(const Duration(milliseconds: 50));
    final double closeExtent1 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // Advance the animation by an additional 50ms.
    await tester.pump(const Duration(milliseconds: 50));
    final double closeExtent2 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // Advance the animation by an additional 50ms.
    await tester.pump(const Duration(milliseconds: 50));
    final double closeExtent3 = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // For the linear curve, the distance covered in each time interval should
    // be the same.
    expect(closeExtent2 - closeExtent1, closeTo(closeExtent3 - closeExtent2, 0.1));

    await tester.pumpAndSettle();
  });

  testWidgets('ModalBottomSheet with AnimationStyle.noAnimation opens and closes immediately', (
    WidgetTester tester,
  ) async {
    final Key sheetKey = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return GestureDetector(
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    sheetAnimationStyle: AnimationStyle.noAnimation,
                    builder: (BuildContext context) {
                      return SizedBox(
                        key: sheetKey,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      );
                    },
                  );
                },
                child: const Text('Open'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();

    expect(find.byKey(sheetKey), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pump();

    expect(find.byKey(sheetKey), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/183299.
  testWidgets('ModalBottomSheet does not jump when drag gesture ends', (WidgetTester tester) async {
    final Key sheetKey = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (context) => SizedBox.expand(key: sheetKey, child: const SizedBox()),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final Finder dragHandle = find.bySemanticsLabel('Dismiss');

    final TestGesture gesture = await tester.startGesture(tester.getCenter(dragHandle));

    await gesture.moveBy(const Offset(0, 50));
    await tester.pump();

    await gesture.moveBy(const Offset(0, 50));
    await tester.pump();

    await gesture.moveBy(const Offset(0, 100));
    await tester.pump();

    final double yBeforeUp = tester.getTopLeft(find.byKey(sheetKey)).dy;

    await gesture.up();
    await tester.pump();

    final double yAfterUp = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // The bottom sheet should not jump when the drag gesture ends.
    // Its position immediately after releasing the gesture should remain
    // approximately the same as the last dragged position, ensuring the
    // animation continues from the current visual offset.
    expect(yAfterUp, closeTo(yBeforeUp, 0.1));
  });

  // Regression tests for https://github.com/flutter/flutter/issues/152120.
  testWidgets(
    'ModalBottomSheet drag down respects PopScope(canPop: false) and rebounds without reverse status',
    (WidgetTester tester) async {
      final Key sheetKey = UniqueKey();
      final popInvocations = <bool>[];
      final statuses = <AnimationStatus>[];
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(milliseconds: 250),
        reverseDuration: const Duration(milliseconds: 200),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  transitionAnimationController: controller,
                  builder: (BuildContext context) => PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (bool didPop, Object? result) {
                      popInvocations.add(didPop);
                    },
                    child: SizedBox(
                      key: sheetKey,
                      height: 300,
                      child: const Center(child: Text('BottomSheet')),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;
      controller.addStatusListener(statuses.add);

      // Drag past the 50% close threshold, without dragging fully offscreen.
      // Use multiple move steps because VerticalDragGestureRecognizer uses
      // onlyAcceptDragOnThreshold.
      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.byKey(sheetKey)));
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 180));
      await tester.pump();

      final double yBeforeUp = tester.getTopLeft(find.byKey(sheetKey)).dy;
      expect(yBeforeUp, greaterThan(openTopY + 150.0));

      await gesture.up();
      await tester.pump();

      // Should not jump on release.
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(yBeforeUp, 0.1));

      await tester.pumpAndSettle();

      expect(find.byKey(sheetKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));
      expect(popInvocations, <bool>[false]);
      expect(statuses, isNot(contains(AnimationStatus.reverse)));
    },
  );

  testWidgets('ModalBottomSheet dragged completely past bottom rebounds when PopScope blocks pop', (
    WidgetTester tester,
  ) async {
    final Key sheetKey = UniqueKey();
    final popInvocations = <bool>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (BuildContext context) => PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (bool didPop, Object? result) {
                    popInvocations.add(didPop);
                  },
                  child: SizedBox(
                    key: sheetKey,
                    height: 300,
                    child: const Center(child: Text('BottomSheet')),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;

    // Drag further than the sheet height so animationController.value hits 0.0.
    await tester.drag(find.byKey(sheetKey), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.byKey(sheetKey), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));
    expect(popInvocations, <bool>[false]);
  });

  testWidgets('ModalBottomSheet downward fling respects PopScope(canPop: false) and rebounds', (
    WidgetTester tester,
  ) async {
    final Key sheetKey = UniqueKey();
    final popInvocations = <bool>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (BuildContext context) => PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (bool didPop, Object? result) {
                    popInvocations.add(didPop);
                  },
                  child: SizedBox(
                    key: sheetKey,
                    height: 300,
                    child: const Center(child: Text('BottomSheet')),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;

    await tester.fling(find.byKey(sheetKey), const Offset(0, 50), 2000.0);
    await tester.pumpAndSettle();

    expect(find.byKey(sheetKey), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));
    expect(popInvocations, <bool>[false]);
  });

  testWidgets(
    'ModalBottomSheet with PopScope confirmation dialog rebounds behind dialog and closes when confirmed',
    (WidgetTester tester) async {
      final Key sheetKey = UniqueKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (BuildContext sheetContext) => PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (bool didPop, Object? result) async {
                      if (didPop) {
                        return;
                      }
                      final bool? shouldDiscard = await showDialog<bool>(
                        context: sheetContext,
                        builder: (BuildContext dialogContext) => AlertDialog(
                          title: const Text('Discard changes?'),
                          actions: <Widget>[
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext, true),
                              child: const Text('Discard'),
                            ),
                          ],
                        ),
                      );
                      if ((shouldDiscard ?? false) && sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                    },
                    child: SizedBox(
                      key: sheetKey,
                      height: 300,
                      child: const Center(child: Text('BottomSheet')),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;

      // Drag down to trigger confirmation dialog, then cancel.
      await tester.drag(find.byKey(sheetKey), const Offset(0, 250));
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsOneWidget);
      // Sheet should have rebounded back to open behind the dialog.
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byKey(sheetKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));

      // Drag down again, then confirm discard.
      await tester.drag(find.byKey(sheetKey), const Offset(0, 250));
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byKey(sheetKey), findsNothing);
    },
  );

  testWidgets(
    'ModalBottomSheet closes when PopScope synchronously pops in onPopInvokedWithResult',
    (WidgetTester tester) async {
      final popInvocations = <bool>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (BuildContext sheetContext) => PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (bool didPop, Object? result) {
                      popInvocations.add(didPop);
                      if (!didPop) {
                        Navigator.pop(sheetContext);
                      }
                    },
                    child: const SizedBox(height: 300, child: Center(child: Text('BottomSheet'))),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.drag(find.text('BottomSheet'), const Offset(0, 250));
      await tester.pumpAndSettle();

      expect(find.text('BottomSheet'), findsNothing);
      expect(popInvocations, <bool>[false, true]);
    },
  );

  testWidgets('ModalBottomSheet drag down succeeds after PopScope.canPop toggles to true', (
    WidgetTester tester,
  ) async {
    final popInvocations = <bool>[];
    var canPop = false;
    late StateSetter setSheetState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (BuildContext context) => StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    setSheetState = setState;
                    return PopScope(
                      canPop: canPop,
                      onPopInvokedWithResult: (bool didPop, Object? result) {
                        popInvocations.add(didPop);
                      },
                      child: const SizedBox(height: 300, child: Center(child: Text('BottomSheet'))),
                    );
                  },
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('BottomSheet'), const Offset(0, 250));
    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsOneWidget);
    expect(popInvocations, <bool>[false]);

    setSheetState(() {
      canPop = true;
    });
    await tester.pump();

    await tester.drag(find.text('BottomSheet'), const Offset(0, 250));
    await tester.pumpAndSettle();
    expect(find.text('BottomSheet'), findsNothing);
    expect(popInvocations, <bool>[false, true]);
  });

  testWidgets(
    'ModalBottomSheet drag handle drag and semantics tap respect PopScope(canPop: false)',
    (WidgetTester tester) async {
      final Key sheetKey = UniqueKey();
      final popInvocations = <bool>[];
      final semantics = SemanticsTester(tester);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  enableDrag: false,
                  showDragHandle: true,
                  builder: (BuildContext context) => PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (bool didPop, Object? result) {
                      popInvocations.add(didPop);
                    },
                    child: SizedBox(
                      key: sheetKey,
                      height: 300,
                      child: const Center(child: Text('BottomSheet')),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;

      // Drag via drag handle.
      final Finder dragHandle = find.bySemanticsLabel('Dismiss');
      await tester.drag(dragHandle, const Offset(0, 250));
      await tester.pumpAndSettle();

      expect(find.byKey(sheetKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));
      expect(popInvocations, <bool>[false]);

      // Trigger semantics tap on the drag handle.
      final SemanticsNode dragHandleNode = tester.getSemantics(dragHandle);
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        dragHandleNode.id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(sheetKey), findsOneWidget);
      expect(popInvocations, <bool>[false, false]);
      semantics.dispose();
    },
  );

  testWidgets('ModalBottomSheet DraggableScrollableNotification respects PopScope(canPop: false)', (
    WidgetTester tester,
  ) async {
    final popInvocations = <bool>[];
    late BuildContext notificationContext;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (BuildContext context) => PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (bool didPop, Object? result) {
                    popInvocations.add(didPop);
                  },
                  child: Builder(
                    builder: (BuildContext innerContext) {
                      notificationContext = innerContext;
                      return const SizedBox(height: 300, child: Text('BottomSheet'));
                    },
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    DraggableScrollableNotification(
      extent: 0.2,
      minExtent: 0.2,
      maxExtent: 1.0,
      initialExtent: 0.5,
      context: notificationContext,
    ).dispatch(notificationContext);
    await tester.pumpAndSettle();

    expect(find.text('BottomSheet'), findsOneWidget);
    expect(popInvocations, <bool>[false]);
  });

  testWidgets(
    'ModalBottomSheet with AnimationStyle.noAnimation snaps back on PopScope veto and closes when allowed',
    (WidgetTester tester) async {
      final Key sheetKey = UniqueKey();
      final popInvocations = <bool>[];
      var canPop = false;
      late StateSetter setSheetState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  sheetAnimationStyle: AnimationStyle.noAnimation,
                  builder: (BuildContext context) => StatefulBuilder(
                    builder: (BuildContext context, StateSetter setState) {
                      setSheetState = setState;
                      return PopScope(
                        canPop: canPop,
                        onPopInvokedWithResult: (bool didPop, Object? result) {
                          popInvocations.add(didPop);
                        },
                        child: SizedBox(
                          key: sheetKey,
                          height: 300,
                          child: const Center(child: Text('BottomSheet')),
                        ),
                      );
                    },
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      final double openTopY = tester.getTopLeft(find.byKey(sheetKey)).dy;

      await tester.drag(find.byKey(sheetKey), const Offset(0, 250));
      await tester.pump();

      expect(find.byKey(sheetKey), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(sheetKey)).dy, closeTo(openTopY, 0.1));
      expect(popInvocations, <bool>[false]);

      setSheetState(() {
        canPop = true;
      });
      await tester.pump();

      await tester.drag(find.byKey(sheetKey), const Offset(0, 250));
      await tester.pump();

      expect(find.byKey(sheetKey), findsNothing);
      expect(popInvocations, <bool>[false, true]);
    },
  );

  testWidgets('ModalBottomSheet repeated blocked drags dispose drag-end CurvedAnimations', (
    WidgetTester tester,
  ) async {
    final created = <CurvedAnimation>[];
    final disposed = <CurvedAnimation>{};
    void listener(ObjectEvent event) {
      final Object object = event.object;
      if (object is CurvedAnimation) {
        if (event is ObjectCreated) {
          created.add(object);
        } else if (event is ObjectDisposed) {
          disposed.add(object);
        }
      }
    }

    FlutterMemoryAllocations.instance.addListener(listener);
    addTearDown(() => FlutterMemoryAllocations.instance.removeListener(listener));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (BuildContext context) => const PopScope(
                  canPop: false,
                  child: SizedBox(
                    height: 300,
                    child: Align(alignment: Alignment.topCenter, child: Text('BottomSheet')),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Repeatedly drag past threshold (vetoed by PopScope) and catch mid-rebound.
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.text('BottomSheet'), const Offset(0, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    expect(created, isNotEmpty);
    expect(created.where((CurvedAnimation animation) => !disposed.contains(animation)), isEmpty);
  });

  testWidgets(
    'ModalBottomSheet rebound after PopScope veto uses AnimationStyle curve, not reverseCurve',
    (WidgetTester tester) async {
      final Key sheetKey = UniqueKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  sheetAnimationStyle: const AnimationStyle(
                    duration: Duration(milliseconds: 200),
                    reverseDuration: Duration(milliseconds: 200),
                    curve: Curves.linear,
                    reverseCurve: Curves.easeInExpo,
                  ),
                  builder: (BuildContext context) => PopScope(
                    canPop: false,
                    child: SizedBox(
                      key: sheetKey,
                      height: 300,
                      child: const Center(child: Text('BottomSheet')),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.byKey(sheetKey)));
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 180));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      final double y0 = tester.getTopLeft(find.byKey(sheetKey)).dy;
      await tester.pump(const Duration(milliseconds: 40));
      final double y1 = tester.getTopLeft(find.byKey(sheetKey)).dy;
      await tester.pump(const Duration(milliseconds: 40));
      final double y2 = tester.getTopLeft(find.byKey(sheetKey)).dy;

      // With curve: Curves.linear, equal time intervals during rebound cover
      // equal vertical distances (whereas easeInExpo would be strongly non-linear).
      expect(y0 - y1, greaterThan(10.0));
      expect(y0 - y1, closeTo(y1 - y2, 0.5));

      await tester.pumpAndSettle();
    },
  );
}

class _TestPage extends StatelessWidget {
  const _TestPage({this.useRootNavigator});

  final bool? useRootNavigator;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        child: const Text('Show bottom sheet'),
        onPressed: () {
          if (useRootNavigator != null) {
            showModalBottomSheet<void>(
              useRootNavigator: useRootNavigator!,
              context: context,
              builder: (_) => const Text('Modal bottom sheet'),
            );
          } else {
            showModalBottomSheet<void>(
              context: context,
              builder: (_) => const Text('Modal bottom sheet'),
            );
          }
        },
      ),
    );
  }
}

class _StatusTestAnimationController extends AnimationController with AnimationLazyListenerMixin {
  _StatusTestAnimationController({super.duration, super.reverseDuration, required super.vsync});

  @override
  void didStartListening() {}

  @override
  void didStopListening() {}
}
