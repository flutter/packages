// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import 'configuration.dart';
import 'logging.dart';
import 'match.dart';
import 'misc/active_branch_scope.dart';
import 'misc/error_screen.dart';
import 'misc/errors.dart';
import 'pages/cupertino.dart';
import 'pages/custom_transition_page.dart';
import 'pages/material.dart';
import 'route.dart';
import 'route_data.dart';
import 'state.dart';

/// Signature of a go router builder function with navigator.
typedef GoRouterBuilderWithNav = Widget Function(BuildContext context, Widget child);

typedef _PageBuilderForAppType =
    Page<void> Function({
      required LocalKey key,
      required String? name,
      required Object? arguments,
      required String restorationId,
      required Widget child,
    });

typedef _ErrorBuilderForAppType = Widget Function(BuildContext context, GoRouterState state);

/// Signature for a function that takes in a `route` to be popped with
/// the `result` and returns a boolean decision on whether the pop
/// is successful.
///
/// The `match` is the corresponding [RouteMatch] the `route`
/// associates with.
///
/// Used by of [RouteBuilder.onPopPageWithRouteMatch].
typedef PopPageWithRouteMatchCallback =
    bool Function(Route<dynamic> route, dynamic result, RouteMatchBase match);

/// The clip behavior of the [Navigator] identified by [navigatorKey].
///
/// A [ShellRoute] builds a single Navigator and carries the clip behavior
/// itself, while a [StatefulShellRoute] builds one per branch, so the branch
/// owning [navigatorKey] carries it. [ShellRouteBase] cannot be subclassed
/// outside of this library, so those are the only two cases.
Clip _clipBehaviorFor(ShellRouteBase route, GlobalKey<NavigatorState> navigatorKey) {
  switch (route) {
    case ShellRoute():
      return route.clipBehavior;
    case StatefulShellRoute():
      for (final StatefulShellBranch branch in route.branches) {
        if (branch.navigatorKey == navigatorKey) {
          return branch.clipBehavior;
        }
      }
      return Clip.hardEdge;
    default:
      return Clip.hardEdge;
  }
}

/// Builds the top-level Navigator for GoRouter.
class RouteBuilder {
  /// [RouteBuilder] constructor.
  RouteBuilder({
    required this.configuration,
    required this.builderWithNav,
    required this.errorPageBuilder,
    required this.errorBuilder,
    required this.restorationScopeId,
    required this.observers,
    required this.onPopPageWithRouteMatch,
    this.requestFocus = true,
  });

  /// Builder function for a go router with Navigator.
  final GoRouterBuilderWithNav builderWithNav;

  /// Error page builder for the go router delegate.
  final GoRouterPageBuilder? errorPageBuilder;

  /// Error widget builder for the go router delegate.
  final GoRouterWidgetBuilder? errorBuilder;

  /// The route configuration for the app.
  final RouteConfiguration configuration;

  /// Restoration ID to save and restore the state of the navigator, including
  /// its history.
  final String? restorationScopeId;

  /// Whether or not the navigator created by this builder and it's new topmost route should request focus
  /// when the new route is pushed onto the navigator.
  ///
  /// Defaults to true.
  final bool requestFocus;

  /// NavigatorObserver used to receive notifications when navigating in between routes.
  /// changes.
  final List<NavigatorObserver> observers;

  /// A callback called when a `route` produced by `match` is about to be popped
  /// with the `result`.
  ///
  /// If this method returns true, this builder pops the `route` and `match`.
  ///
  /// If this method returns false, this builder aborts the pop.
  final PopPageWithRouteMatchCallback onPopPageWithRouteMatch;

  /// Builds the top-level Navigator for the given [RouteMatchList].
  Widget build(
    BuildContext context,
    RouteMatchList matchList,
    bool routerNeglect, // TODO(tolo): This parameter is not used and should be
    // removed in the next major version.
  ) {
    if (matchList.isEmpty && !matchList.isError) {
      // The build method can be called before async redirect finishes. Build a
      // empty box until then.
      return const SizedBox.shrink();
    }
    assert(matchList.isError || !matchList.last.route.redirectOnly);
    return builderWithNav(
      context,
      _CustomNavigator(
        // The state needs to persist across rebuild.
        key: GlobalObjectKey(configuration.navigatorKey.hashCode),
        navigatorKey: configuration.navigatorKey,
        observers: observers,
        navigatorRestorationId: restorationScopeId,
        onPopPageWithRouteMatch: onPopPageWithRouteMatch,
        matchList: matchList,
        matches: matchList.matches,
        inheritedMetadata: const <String, dynamic>{},
        configuration: configuration,
        errorBuilder: errorBuilder,
        errorPageBuilder: errorPageBuilder,
        requestFocus: requestFocus,
      ),
    );
  }
}

/// A global key for the [_CustomNavigator] of a shell route.
///
/// It is global because a [_CustomNavigator] owns the [GoRouterStateRegistry]
/// that routes animating out of its [Navigator] still read from, and the
/// [Navigator] keeps those routes when it moves in the tree.
///
/// It compares by [navigatorKey] rather than by identity because scoped
/// navigator keys are recreated with equal values when matches are rebuilt.
class _ShellNavigatorWrapperKey extends GlobalKey<_CustomNavigatorState> {
  const _ShellNavigatorWrapperKey(this.navigatorKey) : super.constructor();

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  bool operator ==(Object other) {
    return other is _ShellNavigatorWrapperKey && other.navigatorKey == navigatorKey;
  }

  @override
  int get hashCode => Object.hash(_ShellNavigatorWrapperKey, navigatorKey);
}

class _CustomNavigator extends StatefulWidget {
  const _CustomNavigator({
    super.key,
    required this.navigatorKey,
    required this.observers,
    required this.navigatorRestorationId,
    required this.onPopPageWithRouteMatch,
    required this.matchList,
    required this.matches,
    required this.inheritedMetadata,
    required this.configuration,
    required this.errorBuilder,
    required this.errorPageBuilder,
    required this.requestFocus,
    this.isShellNavigator = false,
    this.clipBehavior = Clip.hardEdge,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final List<NavigatorObserver> observers;

  /// Whether this navigator builds the nested Navigator for a
  /// [ShellRoute]/[StatefulShellRoute] branch, as opposed to the root
  /// [GoRouter] navigator.
  ///
  /// Shell navigators are wrapped in `Semantics(container: true)` so that
  /// each route's [ModalBarrier] (which blocks the semantics of
  /// previously-painted siblings up to the nearest semantics boundary)
  /// cannot reach past the shell's Navigator and drop shell chrome that
  /// paints before it (e.g. a side rail or app bar in a `Row`/`Column`
  /// shell). The root navigator has no earlier-painted siblings by
  /// construction, so it does not need the same containment.
  final bool isShellNavigator;

  /// The actual [RouteMatchBase]s to be built.
  ///
  /// This can be different from matches in [matchList] if this widget is used
  /// to build navigator in shell route. In this case, these matches come from
  /// the [ShellRouteMatch.matches].
  final List<RouteMatchBase> matches;
  final Map<String, dynamic> inheritedMetadata;
  final RouteMatchList matchList;
  final RouteConfiguration configuration;
  final PopPageWithRouteMatchCallback onPopPageWithRouteMatch;
  final String? navigatorRestorationId;
  final GoRouterWidgetBuilder? errorBuilder;
  final GoRouterPageBuilder? errorPageBuilder;
  final bool requestFocus;

  /// The clip behavior of the [Navigator] built by this widget.
  ///
  /// {@macro go_router.ShellRoute.clipBehavior}
  final Clip clipBehavior;

  @override
  State<StatefulWidget> createState() => _CustomNavigatorState();
}

class _CustomNavigatorState extends State<_CustomNavigator> {
  HeroController? _controller;
  late Map<Page<Object?>, RouteMatchBase> _pageToRouteMatchBase;
  final GoRouterStateRegistry _registry = GoRouterStateRegistry();
  List<Page<Object?>>? _pages;

  @override
  void didUpdateWidget(_CustomNavigator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.matchList != oldWidget.matchList ||
        widget.inheritedMetadata != oldWidget.inheritedMetadata) {
      _pages = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Create a HeroController based on the app type.
    if (_controller == null) {
      if (isMaterialApp(context)) {
        _controller = createMaterialHeroController();
      } else if (isCupertinoApp(context)) {
        _controller = createCupertinoHeroController();
      } else {
        _controller = HeroController();
      }
    }
    // This method can also be called if any of the page builders depend on
    // the context. In this case, make sure _pages are rebuilt.
    _pages = null;
  }

  @override
  void dispose() {
    _controller?.dispose();
    _registry.dispose();
    super.dispose();
  }

  void _updatePages(BuildContext context) {
    assert(_pages == null);
    final pages = <Page<Object?>>[];
    final pageToRouteMatchBase = <Page<Object?>, RouteMatchBase>{};
    final registry = <Page<Object?>, GoRouterState>{};
    if (widget.matchList.isError) {
      pages.add(_buildErrorPage(context, widget.matchList));
    } else {
      Map<String, dynamic> currentInheritedMetadata = widget.inheritedMetadata;
      for (final RouteMatchBase match in widget.matches) {
        final Map<String, dynamic> metadata = match is ImperativeRouteMatch
            ? match.matches.topRouteMetadata
            : RouteMatchList.mergeMetadata(currentInheritedMetadata, match.route.metadata);
        final GoRouterState state = match.buildState(
          widget.configuration,
          widget.matchList,
          metadata: metadata,
        );
        final Page<Object?>? page = _buildPage(context, match, state);
        currentInheritedMetadata = metadata;
        if (page == null) {
          continue;
        }
        pages.add(page);
        pageToRouteMatchBase[page] = match;
        registry[page] = state;
      }
    }
    _pages = pages;
    _registry.updateRegistry(registry);
    _pageToRouteMatchBase = pageToRouteMatchBase;
  }

  Page<Object?>? _buildPage(BuildContext context, RouteMatchBase match, GoRouterState state) {
    if (match is RouteMatch) {
      if (match is ImperativeRouteMatch && match.matches.isError) {
        return _buildErrorPage(context, match.matches);
      }
      return _buildPageForGoRoute(context, match, state);
    }
    if (match is ShellRouteMatch) {
      return _buildPageForShellRoute(context, match, state);
    }
    throw GoError('unknown match type ${match.runtimeType}');
  }

  /// Builds a [Page] for a [RouteMatch]
  Page<Object?>? _buildPageForGoRoute(BuildContext context, RouteMatch match, GoRouterState state) {
    final GoRouterPageBuilder? pageBuilder = match.route.pageBuilder;
    if (pageBuilder != null) {
      final Page<Object?> page = pageBuilder(context, state);
      if (page is! NoOpPage) {
        return page;
      }
    }

    final GoRouterWidgetBuilder? builder = match.route.builder;

    if (builder == null) {
      return null;
    }
    return _buildPlatformAdapterPage(
      context,
      state,
      Builder(
        builder: (BuildContext context) {
          return builder(context, state);
        },
      ),
    );
  }

  /// Builds a [Page] for a [ShellRouteMatch]
  Page<Object?> _buildPageForShellRoute(
    BuildContext context,
    ShellRouteMatch match,
    GoRouterState state,
  ) {
    final GlobalKey<NavigatorState> navigatorKey = match.navigatorKey;
    final shellRouteContext = ShellRouteContext(
      route: match.route,
      routerState: state,
      navigatorKey: navigatorKey,
      match: match,
      routeMatchList: widget.matchList,
      navigatorBuilder:
          (
            GlobalKey<NavigatorState> navigatorKey,
            ShellRouteMatch match,
            RouteMatchList matchList,
            List<NavigatorObserver>? observers,
            String? restorationScopeId,
          ) {
            final Widget navigator = _CustomNavigator(
              // The state needs to persist across rebuild, including when the
              // builder of a parent shell moves this navigator in the tree.
              key: _ShellNavigatorWrapperKey(navigatorKey),
              navigatorRestorationId: restorationScopeId,
              navigatorKey: navigatorKey,
              matches: match.matches,
              matchList: matchList,
              inheritedMetadata: state.metadata,
              configuration: widget.configuration,
              observers: observers ?? const <NavigatorObserver>[],
              onPopPageWithRouteMatch: widget.onPopPageWithRouteMatch,
              // This is used to recursively build pages under this shell route.
              errorBuilder: widget.errorBuilder,
              errorPageBuilder: widget.errorPageBuilder,
              requestFocus: widget.requestFocus,
              isShellNavigator: true,
              clipBehavior: _clipBehaviorFor(match.route, navigatorKey),
            );
            // The Builder gives the PopScope a context below the
            // ActiveBranchScope of the branch this Navigator belongs to, so
            // that canPop is kept up to date when the active branch changes.
            return Builder(
              builder: (BuildContext context) {
                return PopScope(
                  // Prevent ShellRoute from being popped, for example
                  // by an iOS back gesture, when the route has active
                  // sub-routes.
                  //
                  // Inactive StatefulShellRoute branches stay mounted, and
                  // their PopScope is registered on the same enclosing route
                  // as the one of the active branch. Since a single doNotPop
                  // vote suppresses the pop for all of them, only the active
                  // branch may hold back a pop.
                  // TODO(LukasMirbt): Remove when minimum flutter version includes
                  // https://github.com/flutter/flutter/pull/152330.
                  canPop: match.matches.length == 1 || !ActiveBranchScope.isActiveBranchOf(context),
                  child: navigator,
                );
              },
            );
          },
    );
    final Page<Object?>? page = match.route.buildPage(context, state, shellRouteContext);
    if (page != null && page is! NoOpPage) {
      return page;
    }

    // Return the result of the route's builder() or pageBuilder()
    return _buildPlatformAdapterPage(
      context,
      state,
      Builder(
        builder: (BuildContext context) {
          return match.route.buildWidget(context, state, shellRouteContext)!;
        },
      ),
    );
  }

  _PageBuilderForAppType? _pageBuilderForAppType;

  _ErrorBuilderForAppType? _errorBuilderForAppType;

  void _cacheAppType(BuildContext context) {
    // cache app type-specific page and error builders
    if (_pageBuilderForAppType == null) {
      assert(_errorBuilderForAppType == null);

      // can be null during testing
      final Element? elem = context is Element ? context : null;

      if (elem != null && isMaterialApp(elem)) {
        log('Using MaterialApp configuration');
        _pageBuilderForAppType = pageBuilderForMaterialApp;
        _errorBuilderForAppType = (BuildContext c, GoRouterState s) => MaterialErrorScreen(s.error);
      } else if (elem != null && isCupertinoApp(elem)) {
        log('Using CupertinoApp configuration');
        _pageBuilderForAppType = pageBuilderForCupertinoApp;
        _errorBuilderForAppType = (BuildContext c, GoRouterState s) =>
            CupertinoErrorScreen(s.error);
      } else {
        log('Using WidgetsApp configuration');
        _pageBuilderForAppType =
            ({
              required LocalKey key,
              required String? name,
              required Object? arguments,
              required String restorationId,
              required Widget child,
            }) => NoTransitionPage<void>(
              name: name,
              arguments: arguments,
              key: key,
              restorationId: restorationId,
              child: child,
            );
        _errorBuilderForAppType = (BuildContext c, GoRouterState s) => ErrorScreen(s.error);
      }
    }

    assert(_pageBuilderForAppType != null);
    assert(_errorBuilderForAppType != null);
  }

  /// builds the page based on app type, i.e. MaterialApp vs. CupertinoApp
  Page<Object?> _buildPlatformAdapterPage(BuildContext context, GoRouterState state, Widget child) {
    // build the page based on app type
    _cacheAppType(context);
    return _pageBuilderForAppType!(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{...state.pathParameters, ...state.uri.queryParameters},
      restorationId: state.pageKey.value,
      child: child,
    );
  }

  GoRouterState _buildErrorState(RouteMatchList matchList) {
    assert(matchList.isError);
    return GoRouterState(
      widget.configuration,
      uri: matchList.uri,
      matchedLocation: matchList.uri.path,
      fullPath: matchList.fullPath,
      pathParameters: matchList.pathParameters,
      error: matchList.error,
      pageKey: ValueKey<String>('${matchList.uri}(error)'),
      topRoute: matchList.lastOrNull?.route,
      metadata: matchList.topRouteMetadata,
    );
  }

  /// Builds a an error page.
  Page<void> _buildErrorPage(BuildContext context, RouteMatchList matchList) {
    final GoRouterState state = _buildErrorState(matchList);
    assert(state.error != null);

    // If the error page builder is provided, use that, otherwise, if the error
    // builder is provided, wrap that in an app-specific page (for example,
    // MaterialPage). Finally, if nothing is provided, use a default error page
    // wrapped in the app-specific page.
    _cacheAppType(context);
    final GoRouterWidgetBuilder? errorBuilder = widget.errorBuilder;
    return widget.errorPageBuilder != null
        ? widget.errorPageBuilder!(context, state)
        : _buildPlatformAdapterPage(
            context,
            state,
            errorBuilder != null
                ? errorBuilder(context, state)
                : _errorBuilderForAppType!(context, state),
          );
  }

  bool _handlePopPage(Route<Object?> route, Object? result) {
    final page = route.settings as Page<Object?>;
    final RouteMatchBase match = _pageToRouteMatchBase[page]!;
    return widget.onPopPageWithRouteMatch(route, result, match);
  }

  @override
  Widget build(BuildContext context) {
    if (_pages == null) {
      _updatePages(context);
    }
    assert(_pages != null);
    final navigator = Navigator(
      key: widget.navigatorKey,
      requestFocus: widget.requestFocus,
      restorationScopeId: widget.navigatorRestorationId,
      pages: _pages!,
      observers: widget.observers,
      onPopPage: _handlePopPage,
      clipBehavior: widget.clipBehavior,
    );
    return GoRouterStateRegistryScope(
      registry: _registry,
      child: HeroControllerScope(
        controller: _controller!,
        // A Navigator does not establish a semantics boundary, so a route's
        // ModalBarrier (wrapped in BlockSemantics) can otherwise drop the
        // semantics of shell chrome painted before this navigator (e.g. a
        // side rail in a Row-based ShellRoute shell). See
        // https://github.com/flutter/flutter/issues/135656.
        child: widget.isShellNavigator
            ? Semantics(container: true, explicitChildNodes: true, child: navigator)
            : navigator,
      ),
    );
  }
}
