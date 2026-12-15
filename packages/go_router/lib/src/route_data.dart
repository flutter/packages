// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';
import 'package:meta/meta_meta.dart';

import 'configuration.dart';
import 'route.dart';
import 'state.dart';

/// Baseclass for supporting
/// [Type-safe routing](https://pub.dev/documentation/go_router/latest/topics/Type-safe%20routes-topic.html).
abstract class RouteData {
  /// Allows subclasses to have `const` constructors.
  const RouteData();
}

/// A base class for [GoRouteData] and [RelativeGoRouteData] that provides
/// common functionality for type-safe routing.
abstract class _GoRouteDataBase extends RouteData {
  const _GoRouteDataBase();

  /// Creates the [Widget] for `this` route.
  ///
  /// Subclasses must override one of [build], [buildPage], or
  /// [redirect].
  ///
  /// Corresponds to [GoRoute.builder].
  Widget build(BuildContext context, GoRouterState state) =>
      throw UnimplementedError('One of `build` or `buildPage` must be implemented.');

  /// A page builder for this route.
  ///
  /// Subclasses can override this function to provide a custom [Page].
  ///
  /// Subclasses must override one of [build], [buildPage] or
  /// [redirect].
  ///
  /// Corresponds to [GoRoute.pageBuilder].
  ///
  /// By default, returns a [Page] instance that is ignored, causing a default
  /// [Page] implementation to be used with the results of [build].
  Page<void> buildPage(BuildContext context, GoRouterState state) => const NoOpPage();

  /// An optional redirect function for this route.
  ///
  /// Subclasses must override one of [build], [buildPage], or
  /// [redirect].
  ///
  /// Corresponds to [GoRoute.redirect].
  FutureOr<String?> redirect(BuildContext context, GoRouterState state) => null;

  /// Called when this route is removed from GoRouter's route history.
  ///
  /// Corresponds to [GoRoute.onExit].
  FutureOr<bool> onExit(BuildContext context, GoRouterState state) => true;

  /// The error thrown when a user-facing method is not implemented by the
  /// generated code.
  static UnimplementedError get shouldBeGeneratedError => UnimplementedError(
    'Should be generated using [Type-safe routing](https://pub.dev/documentation/go_router/latest/topics/Type-safe%20routes-topic.html).',
  );

  /// Used to cache [_GoRouteDataBase] that corresponds to a given [GoRouterState]
  /// to minimize the number of times it has to be deserialized.
  static final Expando<_GoRouteDataBase> stateObjectExpando = Expando<_GoRouteDataBase>(
    'GoRouteState to _GoRouteDataBase expando',
  );
}

/// Helper to build a location string from a path and query parameters.
String _buildLocation(String path, {Map<String, dynamic>? queryParams}) => Uri.parse(path)
    .replace(
      queryParameters:
          // Avoid `?` in generated location if `queryParams` is empty
          queryParams?.isNotEmpty ?? false ? queryParams : null,
    )
    .toString();

/// Holds the parameters for constructing a [GoRoute].
class _GoRouteParameters {
  const _GoRouteParameters({
    required this.builder,
    required this.pageBuilder,
    required this.redirect,
    this.onExit,
  });

  final GoRouterWidgetBuilder builder;
  final GoRouterPageBuilder pageBuilder;
  final GoRouterRedirect redirect;
  final ExitCallback? onExit;
}

/// Helper to create [GoRoute] parameters from a factory function and an Expando.
///
/// When [hasOverriddenOnExit] is null, treat it the same as true for backward compatibility.
_GoRouteParameters _createGoRouteParameters<T extends _GoRouteDataBase>({
  required T Function(GoRouterState) factory,
  required Expando<_GoRouteDataBase> expando,
  bool? hasOverriddenOnExit,
}) {
  T factoryImpl(GoRouterState state) {
    final Object? extra = state.extra;

    // If the "extra" value is of type `T` then we know it's the source
    // instance, so it doesn't need to be recreated.
    if (extra is T) {
      return extra;
    }

    return (expando[state] ??= factory(state)) as T;
  }

  return _GoRouteParameters(
    builder: (BuildContext context, GoRouterState state) =>
        factoryImpl(state).build(context, state),
    pageBuilder: (BuildContext context, GoRouterState state) =>
        factoryImpl(state).buildPage(context, state),
    redirect: (BuildContext context, GoRouterState state) =>
        factoryImpl(state).redirect(context, state),
    onExit: hasOverriddenOnExit == null || hasOverriddenOnExit
        ? (BuildContext context, GoRouterState state) => factoryImpl(state).onExit(context, state)
        : null,
  );
}

/// A class to represent a [GoRoute] in
/// [Type-safe routing](https://pub.dev/documentation/go_router/latest/topics/Type-safe%20routes-topic.html).
///
/// Subclasses must override one of [build], [buildPage], or
/// [redirect].
/// {@category Type-safe routes}
abstract class GoRouteData extends _GoRouteDataBase {
  /// Allows subclasses to have `const` constructors.
  ///
  /// [GoRouteData] is abstract and cannot be instantiated directly.
  const GoRouteData();

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static String $location(String path, {Map<String, dynamic>? queryParams}) =>
      _buildLocation(path, queryParams: queryParams);

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static GoRoute $route<T extends GoRouteData>({
    required String path,
    String? name,
    bool caseSensitive = true,
    required T Function(GoRouterState) factory,
    GlobalKey<NavigatorState>? parentNavigatorKey,
    List<RouteBase> routes = const <RouteBase>[],
    bool? hasOverriddenOnExit,
    Map<String, dynamic>? metadata,
  }) {
    final _GoRouteParameters params = _createGoRouteParameters<T>(
      factory: factory,
      expando: _GoRouteDataBase.stateObjectExpando,
      hasOverriddenOnExit: hasOverriddenOnExit,
    );

    return GoRoute(
      path: path,
      name: name,
      caseSensitive: caseSensitive,
      builder: params.builder,
      pageBuilder: params.pageBuilder,
      redirect: params.redirect,
      routes: routes,
      parentNavigatorKey: parentNavigatorKey,
      onExit: params.onExit,
      metadata: metadata,
    );
  }

  /// The location of this route, e.g. /family/f2/person/p1
  String get location => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Navigate to the route.
  void go(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Push the route onto the page stack.
  Future<T?> push<T>(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Replaces the top-most page of the page stack with the route.
  void pushReplacement(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Replaces the top-most page of the page stack with the route but treats
  /// it as the same page.
  ///
  /// The page key will be reused. This will preserve the state and not run any
  /// page animation.
  ///
  void replace(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;
}

/// A class to represent a relative [GoRoute] in
/// [Type-safe routing](https://pub.dev/documentation/go_router/latest/topics/Type-safe%20routes-topic.html).
///
/// Subclasses must override one of [build], [buildPage], or
/// [redirect].
/// {@category Type-safe routes}
abstract class RelativeGoRouteData extends _GoRouteDataBase {
  /// Allows subclasses to have `const` constructors.
  ///
  /// [RelativeGoRouteData] is abstract and cannot be instantiated directly.
  const RelativeGoRouteData();

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static String $location(String path, {Map<String, dynamic>? queryParams}) =>
      _buildLocation(path, queryParams: queryParams);

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static GoRoute $route<T extends RelativeGoRouteData>({
    required String path,
    bool caseSensitive = true,
    required T Function(GoRouterState) factory,
    GlobalKey<NavigatorState>? parentNavigatorKey,
    List<RouteBase> routes = const <RouteBase>[],
    bool? hasOverriddenOnExit,
    Map<String, dynamic>? metadata,
  }) {
    final _GoRouteParameters params = _createGoRouteParameters<T>(
      factory: factory,
      expando: _GoRouteDataBase.stateObjectExpando,
      hasOverriddenOnExit: hasOverriddenOnExit,
    );

    return GoRoute(
      path: path,
      caseSensitive: caseSensitive,
      builder: params.builder,
      pageBuilder: params.pageBuilder,
      redirect: params.redirect,
      routes: routes,
      parentNavigatorKey: parentNavigatorKey,
      onExit: params.onExit,
      metadata: metadata,
    );
  }

  /// The sub-location of this route, e.g. person/p1
  String get subLocation => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// The relative location of this route, e.g. ./person/p1
  String get relativeLocation => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Navigate to the route.
  void goRelative(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Push the route onto the page stack.
  Future<T?> pushRelative<T>(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Replaces the top-most page of the page stack with the route.
  void pushReplacementRelative(BuildContext context) =>
      throw _GoRouteDataBase.shouldBeGeneratedError;

  /// Replaces the top-most page of the page stack with the route but treats
  /// it as the same page.
  ///
  /// The page key will be reused. This will preserve the state and not run any
  /// page animation.
  ///
  void replaceRelative(BuildContext context) => throw _GoRouteDataBase.shouldBeGeneratedError;
}

/// A class to represent a [ShellRoute] in
/// [Type-safe routing](https://pub.dev/documentation/go_router/latest/topics/Type-safe%20routes-topic.html).
abstract class ShellRouteData extends RouteData {
  /// Allows subclasses to have `const` constructors.
  ///
  /// [ShellRouteData] is abstract and cannot be instantiated directly.
  const ShellRouteData();

  /// [pageBuilder] is used to build the page
  Page<void> pageBuilder(BuildContext context, GoRouterState state, Widget navigator) =>
      const NoOpPage();

  /// [builder] is used to build the widget
  Widget builder(BuildContext context, GoRouterState state, Widget navigator) =>
      throw UnimplementedError('One of `builder` or `pageBuilder` must be implemented.');

  /// An optional redirect function for this route.
  ///
  /// Subclasses must override one of [build], [buildPage], or
  /// [redirect].
  ///
  /// Corresponds to [GoRoute.redirect].
  FutureOr<String?> redirect(BuildContext context, GoRouterState state) => null;

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static ShellRoute $route<T extends ShellRouteData>({
    required T Function(GoRouterState) factory,
    GlobalKey<NavigatorState>? navigatorKey,
    GlobalKey<NavigatorState>? parentNavigatorKey,
    List<RouteBase> routes = const <RouteBase>[],
    bool notifyRootObserver = true,
    List<NavigatorObserver>? observers,
    String? restorationScopeId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    T factoryImpl(GoRouterState state) {
      return (_stateObjectExpando[state] ??= factory(state)) as T;
    }

    FutureOr<String?> redirect(BuildContext context, GoRouterState state) =>
        factoryImpl(state).redirect(context, state);

    Widget builder(BuildContext context, GoRouterState state, Widget navigator) =>
        factoryImpl(state).builder(context, state, navigator);

    Page<void> pageBuilder(BuildContext context, GoRouterState state, Widget navigator) =>
        factoryImpl(state).pageBuilder(context, state, navigator);

    return ShellRoute(
      builder: builder,
      pageBuilder: pageBuilder,
      parentNavigatorKey: parentNavigatorKey,
      routes: routes,
      navigatorKey: navigatorKey,
      notifyRootObserver: notifyRootObserver,
      observers: observers,
      restorationScopeId: restorationScopeId,
      redirect: redirect,
      clipBehavior: clipBehavior,
    );
  }

  /// Used to cache [ShellRouteData] that corresponds to a given [GoRouterState]
  /// to minimize the number of times it has to be deserialized.
  static final Expando<ShellRouteData> _stateObjectExpando = Expando<ShellRouteData>(
    'GoRouteState to ShellRouteData expando',
  );
}

/// Base class for supporting
/// [StatefulShellRoute](https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html)
abstract class StatefulShellRouteData extends RouteData {
  /// Default const constructor
  const StatefulShellRouteData();

  /// An optional redirect function for this route.
  ///
  /// Subclasses must override one of [build], [buildPage], or
  /// [redirect].
  ///
  /// Corresponds to [GoRoute.redirect].
  FutureOr<String?> redirect(BuildContext context, GoRouterState state) => null;

  /// [pageBuilder] is used to build the page
  Page<void> pageBuilder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) => const NoOpPage();

  /// [builder] is used to build the widget
  Widget builder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) => throw UnimplementedError('One of `builder` or `pageBuilder` must be implemented.');

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static StatefulShellRoute $route<T extends StatefulShellRouteData>({
    required T Function(GoRouterState) factory,
    required List<StatefulShellBranch> branches,
    GlobalKey<NavigatorState>? parentNavigatorKey,
    ShellNavigationContainerBuilder? navigatorContainerBuilder,
    String? restorationScopeId,
    bool notifyRootObserver = true,
  }) {
    T factoryImpl(GoRouterState state) {
      return (_stateObjectExpando[state] ??= factory(state)) as T;
    }

    Widget builder(
      BuildContext context,
      GoRouterState state,
      StatefulNavigationShell navigationShell,
    ) => factoryImpl(state).builder(context, state, navigationShell);

    Page<void> pageBuilder(
      BuildContext context,
      GoRouterState state,
      StatefulNavigationShell navigationShell,
    ) => factoryImpl(state).pageBuilder(context, state, navigationShell);

    FutureOr<String?> redirect(BuildContext context, GoRouterState state) =>
        factoryImpl(state).redirect(context, state);

    if (navigatorContainerBuilder != null) {
      return StatefulShellRoute(
        branches: branches,
        builder: builder,
        pageBuilder: pageBuilder,
        navigatorContainerBuilder: navigatorContainerBuilder,
        notifyRootObserver: notifyRootObserver,
        parentNavigatorKey: parentNavigatorKey,
        restorationScopeId: restorationScopeId,
        redirect: redirect,
      );
    }
    return StatefulShellRoute.indexedStack(
      branches: branches,
      builder: builder,
      pageBuilder: pageBuilder,
      notifyRootObserver: notifyRootObserver,
      parentNavigatorKey: parentNavigatorKey,
      restorationScopeId: restorationScopeId,
      redirect: redirect,
    );
  }

  /// Used to cache [StatefulShellRouteData] that corresponds to a given [GoRouterState]
  /// to minimize the number of times it has to be deserialized.
  static final Expando<StatefulShellRouteData> _stateObjectExpando =
      Expando<StatefulShellRouteData>('GoRouteState to StatefulShellRouteData expando');
}

/// Base class for supporting
/// [StatefulShellRoute](https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html)
abstract class StatefulShellBranchData {
  /// Default const constructor
  const StatefulShellBranchData();

  /// A helper function used by generated code.
  ///
  /// Should not be used directly.
  static StatefulShellBranch $branch<T extends StatefulShellBranchData>({
    GlobalKey<NavigatorState>? navigatorKey,
    List<RouteBase> routes = const <RouteBase>[],
    List<NavigatorObserver>? observers,
    String? initialLocation,
    String? restorationScopeId,
    bool preload = false,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    return StatefulShellBranch(
      routes: routes,
      navigatorKey: navigatorKey,
      observers: observers,
      initialLocation: initialLocation,
      restorationScopeId: restorationScopeId,
      preload: preload,
      clipBehavior: clipBehavior,
    );
  }
}

/// Constant application-defined metadata for a typed route.
///
/// When applied to a [GoRouteData] or [RelativeGoRouteData] subclass, this
/// annotation populates [GoRoute.metadata]. Metadata is the same for every match
/// of the route, regardless of path parameters, query parameters, or extra data.
/// The builder reads the annotation without creating a route data instance,
/// so required constructor parameters are supported.
///
/// [GoRouterState.metadata] contains the merged metadata for a match. Parent
/// keys are inherited, and child values replace parent values with the same key.
///
/// ```dart
/// @TypedGoRoute<PrivateRoute>(path: '/private')
/// @RouteMetadata(<String, Object?>{
///   'requiresAuth': true,
///   'analyticsName': 'private',
/// })
/// class PrivateRoute extends GoRouteData with $PrivateRoute {
///   // ...
/// }
/// ```
///
/// The map can be supplied through an imported constant. Supported values are
/// null, booleans, strings, integers, doubles, and nested lists, sets, and maps
/// of those values. Collection type arguments are preserved and must be types
/// from `dart:core`, `dynamic`, `void`, or `Never`. Custom constant objects and
/// enums are not supported. Unsupported values cause a generation error.
///
/// Only one annotation may be applied to a route class. Shell route and
/// stateful shell branch classes are not supported.
///
/// {@category Type-safe routes}
@Target(<TargetKind>{TargetKind.classType})
@immutable
class RouteMetadata {
  /// Creates metadata for a typed route.
  const RouteMetadata(this.values);

  /// The metadata associated with this route.
  ///
  /// Keys are application-defined strings. An empty map adds no metadata;
  /// omitting the annotation preserves the route's default behavior.
  final Map<String, Object?> values;
}

/// A superclass for each typed route descendant
class TypedRoute<T extends RouteData> {
  /// Default const constructor
  const TypedRoute();
}

/// A superclass for each typed go route descendant
@Target(<TargetKind>{TargetKind.library, TargetKind.classType})
class TypedGoRoute<T extends GoRouteData> extends TypedRoute<T> {
  /// Default const constructor
  const TypedGoRoute({
    required this.path,
    this.name,
    this.routes = const <TypedRoute<RouteData>>[],
    this.caseSensitive = true,
  });

  /// The path that corresponds to this route.
  ///
  /// See [GoRoute.path].
  ///
  ///
  final String path;

  /// The name that corresponds to this route.
  /// Used by Analytics services such as Firebase Analytics
  /// to log the screen views in their system.
  ///
  /// See [GoRoute.name].
  ///
  final String? name;

  /// Child route definitions.
  ///
  /// See [RouteBase.routes].
  final List<TypedRoute<RouteData>> routes;

  /// Determines whether the route matching is case sensitive.
  ///
  /// When `true`, the path must match the specified case. For example,
  /// a route with `path: '/family/:fid'` will not match `/FaMiLy/f2`.
  ///
  /// When `false`, the path matching is case insensitive.  The route
  /// with `path: '/family/:fid'` will match `/FaMiLy/f2`.
  ///
  /// Defaults to `true`.
  final bool caseSensitive;
}

/// A superclass for each typed relative go route descendant
@Target(<TargetKind>{TargetKind.library, TargetKind.classType})
class TypedRelativeGoRoute<T extends RelativeGoRouteData> extends TypedRoute<T> {
  /// Default const constructor
  const TypedRelativeGoRoute({
    required this.path,
    this.routes = const <TypedRoute<RouteData>>[],
    this.caseSensitive = true,
  });

  /// The relative path that corresponds to this route.
  ///
  /// See [GoRoute.path].
  ///
  ///
  final String path;

  /// Child route definitions.
  ///
  /// See [RouteBase.routes].
  final List<TypedRoute<RouteData>> routes;

  /// Determines whether the route matching is case sensitive.
  ///
  /// When `true`, the path must match the specified case. For example,
  /// a route with `path: '/family/:fid'` will not match `/FaMiLy/f2`.
  ///
  /// When `false`, the path matching is case insensitive.  The route
  /// with `path: '/family/:fid'` will match `/FaMiLy/f2`.
  ///
  /// Defaults to `true`.
  final bool caseSensitive;
}

/// A superclass for each typed shell route descendant
@Target(<TargetKind>{TargetKind.library, TargetKind.classType})
class TypedShellRoute<T extends ShellRouteData> extends TypedRoute<T> {
  /// Default const constructor
  const TypedShellRoute({
    this.notifyRootObserver = true,
    this.routes = const <TypedRoute<RouteData>>[],
  });

  /// Whether navigation changes within this shell route will notify the
  /// GoRouter's observers.
  ///
  /// See [ShellRouteBase.notifyRootObserver].
  final bool notifyRootObserver;

  /// Child route definitions.
  ///
  /// See [RouteBase.routes].
  final List<TypedRoute<RouteData>> routes;
}

/// A superclass for each typed shell route descendant
@Target(<TargetKind>{TargetKind.library, TargetKind.classType})
class TypedStatefulShellRoute<T extends StatefulShellRouteData> extends TypedRoute<T> {
  /// Default const constructor
  const TypedStatefulShellRoute({
    this.notifyRootObserver = true,
    this.branches = const <TypedStatefulShellBranch<StatefulShellBranchData>>[],
  });

  /// Whether navigation changes within this shell route will notify the
  /// GoRouter's observers.
  ///
  /// See [ShellRouteBase.notifyRootObserver].
  final bool notifyRootObserver;

  /// Child route definitions.
  ///
  /// See [RouteBase.routes].
  final List<TypedStatefulShellBranch<StatefulShellBranchData>> branches;
}

/// A superclass for each typed shell route descendant
@Target(<TargetKind>{TargetKind.library, TargetKind.classType})
class TypedStatefulShellBranch<T extends StatefulShellBranchData> {
  /// Default const constructor
  const TypedStatefulShellBranch({this.routes = const <TypedRoute<RouteData>>[]});

  /// Child route definitions.
  ///
  /// See [RouteBase.routes].
  final List<TypedRoute<RouteData>> routes;
}

/// Internal class used to signal that the default page behavior should be used.
@internal
class NoOpPage extends Page<void> {
  /// Creates an instance of NoOpPage;
  const NoOpPage();

  @override
  Route<void> createRoute(BuildContext context) => throw UnsupportedError('Should never be called');
}

/// Signature of custom query parameter encoding.
///
/// The function takes a parameter value of type `T` and returns a string
/// representation suitable for use in a URI. The returned string is escaped to
/// be URL-safe.
///
/// For example, a parameter value of `'field with space'` will generate a query
/// parameter value of `'field+with+space'`.
typedef QueryParameterEncoder<T> = String Function(T value);

/// Signature for custom query parameter decoding functions.
///
/// Converts an encoded string from the URI into a parameter value of type `T`.
///
/// The [value] parameter contains the encoded string from the URI. if the
/// parameter is absent from the URI.
typedef QueryParameterDecoder<T> = T Function(String value);

/// Annotation to override the URI name for a route parameter.
@optionalTypeArgs
@Target({TargetKind.parameter})
class TypedQueryParameter<T> {
  /// Annotation to override the URI name for a route parameter.
  const TypedQueryParameter({this.name, this.encoder, this.decoder, this.compare})
    : assert(
        (encoder == null) == (decoder == null),
        'encoder and decoder must both be provided together',
      ),
      assert(
        compare == null || encoder != null,
        'compare function requires an encoder to be provided',
      );

  /// The name of the parameter in the URI.
  ///
  /// If `null`, the kebab-case version of the parameter name will be used.
  ///
  /// For example:
  /// ```dart
  /// class MyRoute extends GoRouteData with $MyRoute {
  ///   const MyRoute({
  ///     @TypedQueryParameter(name: 'custom_name') this.myParameter,
  ///   });
  ///  final String myParameter;
  /// }
  /// ```
  ///
  /// This will result in a route that matches
  /// `/my-route?custom_name=some_value` instead of the default
  /// `/my-route?my-parameter=some_value`.
  ///
  /// It is escaped to be URL-safe. For example `'field with space'` will
  /// generate a query parameter named `'field+with+space'`.
  final String? name;

  /// A function that converts a parameter value to a string for use in the URI.
  ///
  /// See [QueryParameterEncoder] for details.
  final QueryParameterEncoder<T>? encoder;

  /// A function that converts a string from the URI to a parameter value.
  ///
  /// See [QueryParameterDecoder] for details.
  final QueryParameterDecoder<T>? decoder;

  /// A function that determines if two parameter values differ.
  ///
  /// Returns `true` when the values differ and `false` when they match.
  ///
  /// Used to decide whether to include a parameter in the URI when a default
  /// value exists. If the parameter equals its default value, it is omitted
  /// from the URI; otherwise, it is included.
  ///
  /// This should be provided if the parameter has a default value and is is not
  /// a primitive type.
  final bool Function(T, T)? compare;
}
