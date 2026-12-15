// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: always_specify_types, public_member_api_docs

part of 'extra_example.dart';

// **************************************************************************
// GoRouterGenerator
// **************************************************************************

List<RouteBase> get $appRoutes => [
  $requiredExtraRoute,
  $optionalExtraRoute,
  $splashRoute,
];

RouteBase get $requiredExtraRoute => GoRouteData.$route(
  path: '/requiredExtra',
  hasOverriddenOnExit: false,
  factory: $RequiredExtraRoute._fromState,
);

mixin $RequiredExtraRoute on GoRouteData {
  static RequiredExtraRoute _fromState(GoRouterState state) =>
      RequiredExtraRoute($extra: state.extra as Extra);

  RequiredExtraRoute get _self => this as RequiredExtraRoute;

  @override
  String get location => GoRouteData.$location('/requiredExtra');

  @override
  void go(BuildContext context) => context.go(location, extra: _self.$extra);

  @override
  Future<T?> push<T>(BuildContext context) =>
      context.push<T>(location, extra: _self.$extra);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location, extra: _self.$extra);

  @override
  void replace(BuildContext context) =>
      context.replace(location, extra: _self.$extra);
}

RouteBase get $optionalExtraRoute => GoRouteData.$route(
  path: '/optionalExtra',
  hasOverriddenOnExit: false,
  factory: $OptionalExtraRoute._fromState,
  routes: [
    GoRouteData.$route(
      path: 'child',
      hasOverriddenOnExit: false,
      factory: $ChildExtraRoute._fromState,
    ),
  ],
);

mixin $OptionalExtraRoute on GoRouteData {
  static OptionalExtraRoute _fromState(GoRouterState state) =>
      OptionalExtraRoute(
        $extra: state.extra is Extra ? state.extra as Extra : null,
      );

  OptionalExtraRoute get _self => this as OptionalExtraRoute;

  @override
  String get location => GoRouteData.$location('/optionalExtra');

  @override
  void go(BuildContext context) => context.go(location, extra: _self.$extra);

  @override
  Future<T?> push<T>(BuildContext context) =>
      context.push<T>(location, extra: _self.$extra);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location, extra: _self.$extra);

  @override
  void replace(BuildContext context) =>
      context.replace(location, extra: _self.$extra);
}

mixin $ChildExtraRoute on GoRouteData {
  static ChildExtraRoute _fromState(GoRouterState state) =>
      ChildExtraRoute($extra: state.extra as ChildExtra);

  ChildExtraRoute get _self => this as ChildExtraRoute;

  @override
  String get location => GoRouteData.$location('/optionalExtra/child');

  @override
  void go(BuildContext context) => context.go(location, extra: _self.$extra);

  @override
  Future<T?> push<T>(BuildContext context) =>
      context.push<T>(location, extra: _self.$extra);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location, extra: _self.$extra);

  @override
  void replace(BuildContext context) =>
      context.replace(location, extra: _self.$extra);
}

RouteBase get $splashRoute => GoRouteData.$route(
  path: '/splash',
  hasOverriddenOnExit: false,
  factory: $SplashRoute._fromState,
);

mixin $SplashRoute on GoRouteData {
  static SplashRoute _fromState(GoRouterState state) => const SplashRoute();

  @override
  String get location => GoRouteData.$location('/splash');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}
