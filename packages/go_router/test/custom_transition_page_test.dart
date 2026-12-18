// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CustomTransitionPage builds its child using transitionsBuilder', (
    WidgetTester tester,
  ) async {
    const child = HomeScreen();
    final transition = CustomTransitionPage<void>(
      transitionsBuilder: expectAsync4((_, _, _, Widget child) => child),
      child: child,
    );
    final router = GoRouter(
      routes: <GoRoute>[GoRoute(path: '/', pageBuilder: (_, _) => transition)],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router, title: 'GoRouter Example'));
    expect(find.byWidget(child), findsOneWidget);
  });

  testWidgets('NoTransitionPage does not apply any transition', (WidgetTester tester) async {
    final showHomeValueNotifier = ValueNotifier<bool>(false);
    addTearDown(showHomeValueNotifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: showHomeValueNotifier,
          builder: (_, bool showHome, _) {
            return Navigator(
              pages: <Page<void>>[
                const NoTransitionPage<void>(child: LoginScreen()),
                if (showHome) const NoTransitionPage<void>(child: HomeScreen()),
              ],
              onPopPage: (Route<dynamic> route, dynamic result) {
                return route.didPop(result);
              },
            );
          },
        ),
      ),
    );

    final Finder homeScreenFinder = find.byType(HomeScreen);

    expect(homeScreenFinder, findsNothing);

    showHomeValueNotifier.value = true;

    await tester.pump();

    expect(homeScreenFinder, findsOneWidget);

    await tester.pumpAndSettle();

    showHomeValueNotifier.value = false;

    await tester.pump();

    expect(homeScreenFinder, findsNothing);

    await tester.pumpAndSettle();
  });

  testWidgets('NoTransitionPage does not apply any reverse transition', (
    WidgetTester tester,
  ) async {
    final showHomeValueNotifier = ValueNotifier<bool>(true);
    addTearDown(showHomeValueNotifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: showHomeValueNotifier,
          builder: (_, bool showHome, _) {
            return Navigator(
              pages: <Page<void>>[
                const NoTransitionPage<void>(child: LoginScreen()),
                if (showHome) const NoTransitionPage<void>(child: HomeScreen()),
              ],
              onPopPage: (Route<dynamic> route, dynamic result) {
                return route.didPop(result);
              },
            );
          },
        ),
      ),
    );

    final Finder homeScreenFinder = find.byType(HomeScreen);

    showHomeValueNotifier.value = false;

    await tester.pump();

    expect(homeScreenFinder, findsNothing);
  });

  testWidgets('Dismiss a screen by tapping a modal barrier', (WidgetTester tester) async {
    const homeKey = ValueKey<String>('home');
    const dismissibleModalKey = ValueKey<String>('dismissibleModal');

    final router = GoRouter(
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => const HomeScreen(key: homeKey),
        ),
        GoRoute(
          path: '/dismissible-modal',
          pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
            key: state.pageKey,
            barrierDismissible: true,
            transitionsBuilder: (_, _, _, Widget child) => child,
            child: const DismissibleModal(key: dismissibleModalKey),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.byKey(homeKey), findsOneWidget);
    router.push('/dismissible-modal');
    await tester.pumpAndSettle();
    expect(find.byKey(dismissibleModalKey), findsOneWidget);
    await tester.tapAt(const Offset(50, 50));
    await tester.pumpAndSettle();
    expect(find.byKey(homeKey), findsOneWidget);
  });

  testWidgets('transitionDuration and reverseTransitionDuration is different', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');
    const transitionDuration = Duration(milliseconds: 50);
    const reverseTransitionDuration = Duration(milliseconds: 500);

    final router = GoRouter(
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => const HomeScreen(key: homeKey),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: transitionDuration,
            reverseTransitionDuration: reverseTransitionDuration,
            transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
                FadeTransition(opacity: animation, child: child),
            child: const LoginScreen(key: loginKey),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    final int pushingPumped = await tester.pumpAndSettle();
    expect(find.byKey(loginKey), findsOneWidget);

    router.pop();
    final int poppingPumped = await tester.pumpAndSettle();
    expect(find.byKey(homeKey), findsOneWidget);

    expect(pushingPumped != poppingPumped, true);
  });

  testWidgets('CustomTransitionPage supports interactive iOS back swipe', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();
      expect(find.byKey(loginKey), findsOneWidget);
      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(router.canPop(), isTrue);
      expect(route.popGestureEnabled, isTrue);
      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.25);

      expect(route.popGestureInProgress, isTrue);
      expect(route.animation!.value, greaterThan(0.0));
      expect(route.animation!.value, lessThan(1.0));

      expect(find.byKey(loginKey), findsOneWidget);

      await gesture.moveBy(Offset(_viewportSize(tester).width * 0.5, 0));
      await tester.pump();

      await gesture.up();

      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsNothing);
      expect(find.byKey(homeKey), findsOneWidget);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage restores the page when back swipe is cancelled', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.21);

      expect(route.popGestureInProgress, isTrue);
      expect(route.animation!.value, greaterThan(0.5));
      expect(route.animation!.value, lessThan(1.0));

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(route.animation!.value, 1.0);
      expect(route.popGestureInProgress, isFalse);
      expect(router.canPop(), isTrue);
      expect(find.byKey(loginKey), findsOneWidget);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage restores the page after a short back swipe', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.21);

      expect(route.popGestureInProgress, isTrue);
      expect(route.animation!.value, greaterThan(0.5));
      expect(route.animation!.value, lessThan(1.0));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(route.animation!.value, 1.0);
      expect(route.popGestureInProgress, isFalse);
      expect(router.canPop(), isTrue);
      expect(find.byKey(loginKey), findsOneWidget);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage does not enable back swipe by default', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(router.canPop(), isTrue);
      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.75);

      expect(route.animation!.value, 1.0);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);
      expect(router.canPop(), isTrue);
      expect(route.popGestureInProgress, isFalse);
      expect(route.animation!.value, 1.0);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage respects PopScope when back swipe is enabled', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const PopScope<void>(canPop: false, child: LoginScreen(key: loginKey)),
      enableCupertinoBackGesture: true,
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(router.canPop(), isTrue);
      expect(route.popGestureEnabled, isFalse);
      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.75);

      expect(route.popGestureInProgress, isFalse);
      expect(route.animation!.value, 1.0);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);
      expect(router.canPop(), isTrue);
      expect(route.animation!.value, 1.0);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage disables back swipe for fullscreen dialogs', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
      fullscreenDialog: true,
    );

    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    expect(find.byKey(homeKey), findsOneWidget);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(route.fullscreenDialog, isTrue);
      expect(router.canPop(), isTrue);
      expect(route.popGestureEnabled, isFalse);
      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.75);

      expect(route.popGestureInProgress, isFalse);
      expect(route.animation!.value, 1.0);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsOneWidget);
      expect(router.canPop(), isTrue);
      expect(route.animation!.value, 1.0);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage keeps Cupertino back swipe isolated to iOS', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
    );
    addTearDown(router.dispose);

    await _pumpApp(tester, router, platform: TargetPlatform.android);

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;
      expect(router.canPop(), isTrue);
      expect(route.isCurrent, isTrue);
      expect(find.byKey(homeKey, skipOffstage: false), findsOneWidget);
      expect(route.animation!.value, 1.0);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.25);
      try {
        expect(route.popGestureInProgress, isFalse);
        expect(route.animation!.value, 1.0);
        expect(find.byKey(loginKey), findsOneWidget);
        expect(router.canPop(), isTrue);
        expect(find.byKey(homeKey, skipOffstage: false), findsOneWidget);
      } finally {
        await gesture.up();
        await tester.pumpAndSettle();
      }

      expect(find.byKey(loginKey), findsOneWidget);
      expect(find.byKey(homeKey, skipOffstage: false), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      expect(find.byKey(loginKey), findsNothing);
      expect(find.byKey(homeKey), findsOneWidget);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('CustomTransitionPage back swipe follows RTL directionality', (
    WidgetTester tester,
  ) async {
    const homeKey = ValueKey<String>('home');
    const loginKey = ValueKey<String>('login');

    final GoRouter router = _createSwipeRouter(
      home: const HomeScreen(key: homeKey),
      page: const LoginScreen(key: loginKey),
      enableCupertinoBackGesture: true,
    );
    addTearDown(router.dispose);

    await _pumpApp(
      tester,
      router,
      builder: (BuildContext context, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
    );

    router.push('/login');
    try {
      await tester.pumpAndSettle();

      expect(Directionality.of(tester.element(find.byKey(loginKey))), TextDirection.rtl);
      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(loginKey)))!;

      expect(route.animation!.value, 1.0);
      final TestGesture leftEdgeGesture = await _startEdgeSwipe(
        tester,
        secondMovementFraction: 0.25,
      );
      try {
        expect(route.popGestureInProgress, isFalse);
        expect(route.animation!.value, 1.0);
      } finally {
        await leftEdgeGesture.up();
        await tester.pumpAndSettle();
      }

      expect(find.byKey(loginKey), findsOneWidget);

      final TestGesture rightEdgeGesture = await _startEdgeSwipe(
        tester,
        fromRightEdge: true,
        secondMovementFraction: 0.16,
      );
      try {
        expect(route.popGestureInProgress, isTrue);
        expect(route.animation!.value, greaterThan(0.0));
        expect(route.animation!.value, lessThan(1.0));

        await rightEdgeGesture.moveBy(Offset(-_viewportSize(tester).width * 0.7, 0));
        await tester.pump();
      } finally {
        await rightEdgeGesture.up();
        await tester.pumpAndSettle();
      }

      expect(find.byKey(loginKey), findsNothing);
      expect(find.byKey(homeKey), findsOneWidget);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage does not enable back swipe on its first route', (
    WidgetTester tester,
  ) async {
    const initialKey = ValueKey<String>('initial');
    final router = GoRouter(
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
            key: state.pageKey,
            enableCupertinoBackGesture: true,
            transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
                FadeTransition(opacity: animation, child: child),
            child: const HomeScreen(key: initialKey),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    try {
      await tester.pumpAndSettle();

      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(initialKey)))!;
      expect(router.canPop(), isFalse);
      expect(route.popGestureEnabled, isFalse);
      expect(route.animation!.value, 1.0);
      expect(find.byKey(initialKey), findsOneWidget);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.5);
      try {
        expect(route.popGestureInProgress, isFalse);
        expect(route.animation!.value, 1.0);
        expect(find.byKey(initialKey), findsOneWidget);
      } finally {
        await gesture.up();
        await tester.pumpAndSettle();
      }

      expect(router.canPop(), isFalse);
      expect(find.byKey(initialKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage preserves custom fade rendering when enabled', (
    WidgetTester tester,
  ) async {
    const boundaryKey = ValueKey<String>('render-boundary');
    const fadeKey = ValueKey<String>('fade-transition');
    const markerKey = ValueKey<String>('geometry-marker');
    const surfaceKey = ValueKey<String>('page-surface');
    const transitionDuration = Duration(seconds: 1);

    CustomTransitionPage<void> fadePage(GoRouterState state, {required bool enableBackGesture}) =>
        CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: transitionDuration,
          reverseTransitionDuration: transitionDuration,
          enableCupertinoBackGesture: enableBackGesture,
          transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
              FadeTransition(key: fadeKey, opacity: animation, child: child),
          child: const ColoredBox(
            key: surfaceKey,
            color: Colors.red,
            child: Center(
              child: SizedBox(
                key: markerKey,
                width: 80,
                height: 80,
                child: ColoredBox(color: Colors.yellow),
              ),
            ),
          ),
        );

    final router = GoRouter(
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => const ColoredBox(color: Colors.blue),
        ),
        GoRoute(
          path: '/plain',
          pageBuilder: (_, GoRouterState state) => fadePage(state, enableBackGesture: false),
        ),
        GoRoute(
          path: '/enabled',
          pageBuilder: (_, GoRouterState state) => fadePage(state, enableBackGesture: true),
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpApp(
      tester,
      router,
      builder: (BuildContext context, Widget? child) =>
          RepaintBoundary(key: boundaryKey, child: child),
    );

    Future<({double opacity, Rect geometry, Uint8List pixels})> sampleFrame() async {
      final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(markerKey)))!;
      final FadeTransition fade = tester.widget<FadeTransition>(find.byKey(fadeKey));
      expect(fade.opacity, same(route.animation));
      expect(fade.opacity.value, greaterThan(0.0));
      expect(fade.opacity.value, lessThan(1.0));

      return (
        opacity: fade.opacity.value,
        geometry: tester.getRect(find.byKey(markerKey)),
        pixels: await _capturePixels(tester, boundaryKey),
      );
    }

    Future<({double opacity, Rect geometry, Uint8List pixels})> samplePush(String location) async {
      router.push(location);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return sampleFrame();
    }

    Future<({double opacity, Rect geometry, Uint8List pixels})> samplePop() async {
      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return sampleFrame();
    }

    try {
      await tester.pumpAndSettle();
      final Uint8List rootPixels = await _capturePixels(tester, boundaryKey);

      final ({ui.Rect geometry, double opacity, Uint8List pixels}) plainPush = await samplePush(
        '/plain',
      );
      await tester.pumpAndSettle();
      final Uint8List plainCompletePixels = await _capturePixels(tester, boundaryKey);
      expect(plainPush.pixels, isNot(orderedEquals(plainCompletePixels)));
      final Rect surfaceGeometry = tester.getRect(find.byKey(surfaceKey));
      final ({ui.Rect geometry, double opacity, Uint8List pixels}) plainPop = await samplePop();
      await tester.pumpAndSettle();
      final Uint8List plainRootPixels = await _capturePixels(tester, boundaryKey);

      expect(plainPop.pixels, isNot(orderedEquals(plainCompletePixels)));
      expect(plainPop.pixels, isNot(orderedEquals(plainRootPixels)));
      expect(plainRootPixels, orderedEquals(rootPixels));

      final ({ui.Rect geometry, double opacity, Uint8List pixels}) enabledPush = await samplePush(
        '/enabled',
      );
      expect(enabledPush.opacity, closeTo(plainPush.opacity, 0.001));
      expect(enabledPush.geometry, plainPush.geometry);
      expect(enabledPush.pixels, orderedEquals(plainPush.pixels));
      expect(tester.getRect(find.byKey(surfaceKey)), surfaceGeometry);

      await tester.pumpAndSettle();
      final Uint8List enabledCompletePixels = await _capturePixels(tester, boundaryKey);
      expect(enabledCompletePixels, orderedEquals(plainCompletePixels));
      expect(tester.getRect(find.byKey(markerKey)), plainPush.geometry);
      expect(tester.getRect(find.byKey(surfaceKey)), surfaceGeometry);

      final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.2);
      try {
        final ModalRoute<Object?> route = ModalRoute.of(tester.element(find.byKey(markerKey)))!;
        final FadeTransition fade = tester.widget<FadeTransition>(find.byKey(fadeKey));
        expect(route.popGestureInProgress, isTrue);
        expect(fade.opacity, same(route.animation));
        expect(fade.opacity.value, greaterThan(0.0));
        expect(fade.opacity.value, lessThan(1.0));
        expect(tester.getRect(find.byKey(surfaceKey)), surfaceGeometry);
        expect(tester.getRect(find.byKey(markerKey)), plainPush.geometry);

        final Uint8List draggedPixels = await _capturePixels(tester, boundaryKey);
        expect(draggedPixels, isNot(orderedEquals(enabledCompletePixels)));
      } finally {
        await gesture.cancel();
        await tester.pumpAndSettle();
      }

      final ({ui.Rect geometry, double opacity, Uint8List pixels}) enabledPop = await samplePop();
      expect(enabledPop.opacity, closeTo(plainPop.opacity, 0.001));
      expect(enabledPop.geometry, plainPop.geometry);
      expect(enabledPop.pixels, orderedEquals(plainPop.pixels));
      await tester.pumpAndSettle();
      expect(find.byKey(markerKey), findsNothing);
      expect(await _capturePixels(tester, boundaryKey), orderedEquals(plainRootPixels));
      expect(tester.takeException(), isNull);
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage back swipe pops within a ShellRoute navigator', (
    WidgetTester tester,
  ) async {
    const shellKey = ValueKey<String>('shell');
    const previousPageKey = ValueKey<String>('shell-previous');
    const detailPageKey = ValueKey<String>('shell-detail');
    final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
    final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/shell',
      routes: <RouteBase>[
        ShellRoute(
          navigatorKey: shellNavigatorKey,
          builder: (_, _, Widget child) => KeyedSubtree(key: shellKey, child: child),
          routes: <RouteBase>[
            GoRoute(
              path: '/shell',
              builder: (_, _) => const Text('Shell previous', key: previousPageKey),
              routes: <RouteBase>[
                GoRoute(
                  path: 'details',
                  pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
                    key: state.pageKey,
                    enableCupertinoBackGesture: true,
                    transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
                        FadeTransition(opacity: animation, child: child),
                    child: const Text('Shell detail', key: detailPageKey),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    try {
      await tester.pumpAndSettle();
      await _expectNestedBackGesturePop(
        tester: tester,
        router: router,
        rootNavigatorKey: rootNavigatorKey,
        nestedNavigatorKey: shellNavigatorKey,
        shellKey: shellKey,
        previousPageKey: previousPageKey,
        detailPageKey: detailPageKey,
        detailLocation: '/shell/details',
      );
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('CustomTransitionPage back swipe pops within a StatefulShellRoute branch', (
    WidgetTester tester,
  ) async {
    const shellKey = ValueKey<String>('stateful-shell');
    const previousPageKey = ValueKey<String>('branch-previous');
    const detailPageKey = ValueKey<String>('branch-detail');
    final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
    final branchNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'branch');
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/tab',
      routes: <RouteBase>[
        StatefulShellRoute.indexedStack(
          builder: (_, _, StatefulNavigationShell navigationShell) =>
              KeyedSubtree(key: shellKey, child: navigationShell),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              navigatorKey: branchNavigatorKey,
              routes: <RouteBase>[
                GoRoute(
                  path: '/tab',
                  builder: (_, _) => const Text('Branch previous', key: previousPageKey),
                  routes: <RouteBase>[
                    GoRoute(
                      path: 'details',
                      pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
                        key: state.pageKey,
                        enableCupertinoBackGesture: true,
                        transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
                            FadeTransition(opacity: animation, child: child),
                        child: const Text('Branch detail', key: detailPageKey),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(path: '/other', builder: (_, _) => const Text('Other branch')),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pumpApp(tester, router);

    try {
      await tester.pumpAndSettle();
      await _expectNestedBackGesturePop(
        tester: tester,
        router: router,
        rootNavigatorKey: rootNavigatorKey,
        nestedNavigatorKey: branchNavigatorKey,
        shellKey: shellKey,
        previousPageKey: previousPageKey,
        detailPageKey: detailPageKey,
        detailLocation: '/tab/details',
      );
    } finally {
      await _unmountApp(tester);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

GoRouter _createSwipeRouter({
  required Widget home,
  required Widget page,
  bool enableCupertinoBackGesture = false,
  bool fullscreenDialog = false,
}) => GoRouter(
  routes: <GoRoute>[
    GoRoute(path: '/', builder: (_, _) => home),
    GoRoute(
      path: '/login',
      pageBuilder: (_, GoRouterState state) => CustomTransitionPage<void>(
        key: state.pageKey,
        enableCupertinoBackGesture: enableCupertinoBackGesture,
        fullscreenDialog: fullscreenDialog,
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
            FadeTransition(opacity: animation, child: child),
        child: page,
      ),
    ),
  ],
);

Future<void> _pumpApp(
  WidgetTester tester,
  GoRouter router, {
  TargetPlatform platform = TargetPlatform.iOS,
  Widget Function(BuildContext, Widget?)? builder,
}) async {
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(platform: platform),
      builder: builder,
    ),
  );
}

Future<void> _unmountApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

Size _viewportSize(WidgetTester tester) => tester.view.physicalSize / tester.view.devicePixelRatio;

Future<TestGesture> _startEdgeSwipe(
  WidgetTester tester, {
  bool fromRightEdge = false,
  required double secondMovementFraction,
}) async {
  final Size viewport = _viewportSize(tester);
  final movementDirection = fromRightEdge ? -1.0 : 1.0;
  final TestGesture gesture = await tester.startGesture(
    Offset(fromRightEdge ? viewport.width - 1 : 1, viewport.height / 2),
  );

  await gesture.moveBy(Offset(movementDirection * viewport.width * 0.04, 0));
  await tester.pump();
  await gesture.moveBy(Offset(movementDirection * viewport.width * secondMovementFraction, 0));
  await tester.pump();

  return gesture;
}

Future<Uint8List> _capturePixels(WidgetTester tester, Key boundaryKey) async {
  final RenderRepaintBoundary boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(boundaryKey),
  );
  return (await tester.binding.runAsync<Uint8List>(() async {
    final ui.Image image = await boundary.toImage();
    try {
      final ByteData bytes = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      return Uint8List.fromList(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
    } finally {
      image.dispose();
    }
  }))!;
}

Future<void> _expectNestedBackGesturePop({
  required WidgetTester tester,
  required GoRouter router,
  required GlobalKey<NavigatorState> rootNavigatorKey,
  required GlobalKey<NavigatorState> nestedNavigatorKey,
  required Key shellKey,
  required Key previousPageKey,
  required Key detailPageKey,
  required String detailLocation,
}) async {
  expect(find.byKey(shellKey), findsOneWidget);
  expect(find.byKey(previousPageKey), findsOneWidget);
  final Element shellElement = tester.element(find.byKey(shellKey));

  router.push(detailLocation);
  await tester.pumpAndSettle();

  final Finder detailFinder = find.byKey(detailPageKey);
  final ModalRoute<Object?> route = ModalRoute.of(tester.element(detailFinder))!;
  expect(find.byKey(shellKey), findsOneWidget);
  expect(find.byKey(detailPageKey), findsOneWidget);
  expect(router.canPop(), isTrue);
  expect(route.navigator, same(nestedNavigatorKey.currentState));
  expect(nestedNavigatorKey.currentState!.canPop(), isTrue);
  expect(rootNavigatorKey.currentState!.canPop(), isFalse);
  expect(route.animation!.value, 1.0);

  final TestGesture gesture = await _startEdgeSwipe(tester, secondMovementFraction: 0.2);
  var gestureEnded = false;
  try {
    expect(route.popGestureInProgress, isTrue);
    expect(route.animation!.value, greaterThan(0.0));
    expect(route.animation!.value, lessThan(1.0));

    await gesture.moveBy(Offset(_viewportSize(tester).width * 0.7, 0));
    await tester.pump();
    await gesture.up();
    gestureEnded = true;
    await tester.pumpAndSettle();
  } finally {
    if (!gestureEnded) {
      await gesture.cancel();
      await tester.pumpAndSettle();
    }
  }

  expect(find.byKey(shellKey), findsOneWidget);
  expect(tester.element(find.byKey(shellKey)), same(shellElement));
  expect(find.byKey(detailPageKey), findsNothing);
  expect(find.byKey(previousPageKey), findsOneWidget);
  expect(router.canPop(), isFalse);
  expect(nestedNavigatorKey.currentState!.canPop(), isFalse);
  expect(rootNavigatorKey.currentState!.canPop(), isFalse);
  expect(tester.takeException(), isNull);
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('HomeScreen')));
  }
}

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('LoginScreen')));
  }
}

class DismissibleModal extends StatelessWidget {
  const DismissibleModal({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 200, height: 200, child: Center(child: Text('Dismissible Modal')));
  }
}
