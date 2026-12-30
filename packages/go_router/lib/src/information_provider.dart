// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'match.dart';
import 'path_utils.dart';

/// The type of the navigation.
///
/// This enum is used by [RouteInformationState] to denote the navigation
/// operations.
enum NavigatingType {
  /// Push new location on top of the [RouteInformationState.baseRouteMatchList].
  push,

  /// Push new location and remove top-most [RouteMatch] of the
  /// [RouteInformationState.baseRouteMatchList].
  pushReplacement,

  /// Push new location and replace top-most [RouteMatch] of the
  /// [RouteInformationState.baseRouteMatchList].
  replace,

  /// Replace the entire [RouteMatchList] with the new location.
  go,

  /// Restore the current match list with
  /// [RouteInformationState.baseRouteMatchList].
  restore,
}

/// The data class to be stored in [RouteInformation.state] to be used by
/// [GoRouteInformationParser].
///
/// This state class is used internally in go_router and will not be sent to
/// the engine.
class RouteInformationState<T> {
  /// Creates an InternalRouteInformationState.
  @visibleForTesting
  RouteInformationState({this.extra, this.completer, this.baseRouteMatchList, required this.type})
    : assert((type == NavigatingType.go || type == NavigatingType.restore) == (completer == null)),
      assert((type != NavigatingType.go) == (baseRouteMatchList != null));

  /// The extra object used when navigating with [GoRouter].
  final Object? extra;

  /// The completer that needs to be completed when the newly added route is
  /// popped off the screen.
  ///
  /// This is only null if [type] is [NavigatingType.go] or
  /// [NavigatingType.restore].
  final Completer<T?>? completer;

  /// The base route match list to push on top to.
  ///
  /// This is only null if [type] is [NavigatingType.go].
  final RouteMatchList? baseRouteMatchList;

  /// The type of navigation.
  final NavigatingType type;

  /// Factory constructor for 'go' navigation type.
  static RouteInformationState<void> go({Object? extra}) =>
      RouteInformationState<void>(extra: extra, type: NavigatingType.go);

  /// Factory constructor for 'restore' navigation type.
  static RouteInformationState<void> restore({required RouteMatchList base, Object? extra}) =>
      RouteInformationState<void>(
        extra: extra ?? base.extra,
        baseRouteMatchList: base,
        type: NavigatingType.restore,
      );
}

/// The [RouteInformationProvider] created by go_router.
class GoRouteInformationProvider extends RouteInformationProvider
    with WidgetsBindingObserver, ChangeNotifier {
  /// Creates a [GoRouteInformationProvider].
  GoRouteInformationProvider({
    required String initialLocation,
    required Object? initialExtra,
    this._refreshListenable,
    this._routerNeglect = false,
  }) : _value = RouteInformation(
         uri: Uri.parse(initialLocation),
         state: RouteInformationState<void>(extra: initialExtra, type: NavigatingType.go),
       ),
       _valueInEngine = _kEmptyRouteInformation {
    _refreshListenable?.addListener(notifyListeners);
  }

  final Listenable? _refreshListenable;

  final bool _routerNeglect;

  /// Overrides the [UrlStrategy] used to move through the browser history.
  @visibleForTesting
  UrlStrategy? debugUrlStrategy;

  /// Null on platforms without a browser history.
  UrlStrategy? get _urlStrategy => debugUrlStrategy ?? urlStrategy;

  /// The number of entries to remember, similar to what browsers keep.
  static const int _maxHistoryEntries = 50;

  /// The browser history entries known to have been created by this provider.
  ///
  /// The browser doesn't expose its entries, so this only covers a contiguous
  /// part of the history around the current entry.
  final List<RouteInformation> _historyEntries = <RouteInformation>[];
  int _historyIndex = -1;

  /// The number of routes popped since the last report to the engine, and the
  /// matches they left behind.
  int _unreportedPops = 0;
  RouteMatchList? _poppedMatchList;

  /// The route information of the entry that the browser was asked to go back to,
  /// or null if it isn't moving.
  RouteInformation? _goingBackTo;

  /// Reports received while [_goingBackTo] is set. Changing the browser history
  /// before it arrives would modify the wrong entry.
  final List<VoidCallback> _delayedReports = <VoidCallback>[];

  static WidgetsBinding get _binding => WidgetsBinding.instance;
  static final RouteInformation _kEmptyRouteInformation = RouteInformation(uri: Uri.parse(''));

  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    // GoRouteInformationParser should always report encoded route match list
    // in the state.
    assert(routeInformation.state != null);
    final int popCount = _unreportedPops;
    _unreportedPops = 0;
    final bool replace;
    switch (type) {
      case RouteInformationReportingType.none:
        if (!_valueHasChanged(
          newLocationUri: routeInformation.uri,
          newState: routeInformation.state,
        )) {
          return;
        }
        replace = _valueInEngine == _kEmptyRouteInformation;
      case RouteInformationReportingType.neglect:
        replace = true;
      case RouteInformationReportingType.navigate:
        replace = false;
    }
    void report() => _reportToEngine(
      routeInformation,
      replace: _routerNeglect || replace,
      backCount: type == RouteInformationReportingType.none ? popCount : 0,
    );
    if (_goingBackTo != null) {
      _delayedReports.add(report);
    } else {
      report();
    }
    _value = _valueInEngine = routeInformation;
  }

  void _reportToEngine(
    RouteInformation routeInformation, {
    required bool replace,
    int backCount = 0,
  }) {
    if (!replace && backCount > 0 && _goBack(routeInformation, backCount)) {
      return;
    }
    SystemNavigator.selectMultiEntryHistory();
    SystemNavigator.routeInformationUpdated(
      uri: routeInformation.uri,
      state: routeInformation.state,
      replace: replace,
    );
    if (replace && _historyEntries.isNotEmpty) {
      _historyEntries[_historyIndex] = routeInformation;
    } else {
      _addHistoryEntry(routeInformation);
    }
  }

  void _addHistoryEntry(RouteInformation routeInformation) {
    if (_urlStrategy == null) {
      return;
    }
    _historyEntries
      ..removeRange(_historyIndex + 1, _historyEntries.length)
      ..add(routeInformation);
    if (_historyEntries.length > _maxHistoryEntries) {
      _historyEntries.removeAt(0);
    }
    _historyIndex = _historyEntries.length - 1;
  }

  /// Moves the browser `count` entries back if that entry shows the same pages
  /// as `routeInformation`.
  ///
  /// Returns false if the browser history can't be used, in which case nothing
  /// has changed.
  bool _goBack(RouteInformation routeInformation, int count) {
    final UrlStrategy? strategy = _urlStrategy;
    final int targetIndex = _historyIndex - count;
    if (strategy == null ||
        targetIndex < 0 ||
        !RouteMatchListCodec.isSameStack(
          _historyEntries[targetIndex].state,
          routeInformation.state,
        )) {
      return false;
    }
    // The web engine stores the reported state under the `state` key. If it
    // isn't there, the browser is not at the entry this provider expects.
    final Object? browserState = strategy.getState();
    if (browserState is! Map ||
        !const DeepCollectionEquality().equals(
          browserState['state'],
          _historyEntries[_historyIndex].state,
        )) {
      return false;
    }
    _goingBackTo = routeInformation;
    _historyIndex = targetIndex;
    strategy.go(-count);
    return true;
  }

  /// Called when the browser arrives at the entry requested by [_goBack].
  ///
  /// The router already shows the matching pages, so it is not notified.
  void _didGoBack(RouteInformation arrivedAt, RouteInformation expected) {
    _goingBackTo = null;
    if (!const DeepCollectionEquality().equals(arrivedAt.state, expected.state)) {
      _reportToEngine(expected, replace: true);
    }
    final reports = List<VoidCallback>.of(_delayedReports);
    _delayedReports.clear();
    for (final report in reports) {
      if (_goingBackTo != null) {
        _delayedReports.add(report);
      } else {
        report();
      }
    }
  }

  /// Records that a route was popped, leaving `matchList` as the current matches.
  @internal
  void handleRoutePopped(RouteMatchList matchList) {
    _unreportedPops += 1;
    _poppedMatchList = matchList;
  }

  @override
  RouteInformation get value => _value;
  RouteInformation _value;

  @override
  void notifyListeners() {
    super.notifyListeners();
  }

  void _setValue(String location, RouteInformationState<Object?> state) {
    // GoRouter.pop restores the matches left by the pop. Anything else is a new
    // navigation.
    if (state.type != NavigatingType.restore ||
        !identical(state.baseRouteMatchList, _poppedMatchList)) {
      _unreportedPops = 0;
    }

    Uri uri = Uri.parse(location);

    // Check for relative location
    if (location.startsWith('./')) {
      uri = concatenateUris(_value.uri, uri);
    }

    final bool shouldNotify = _valueHasChanged(newLocationUri: uri, newState: state);
    _value = RouteInformation(uri: uri, state: state);
    if (shouldNotify) {
      notifyListeners();
    }
  }

  /// Pushes the `location` as a new route on top of `base`.
  Future<T?> push<T>(String location, {required RouteMatchList base, Object? extra}) {
    final completer = Completer<T?>();
    _setValue(
      location,
      RouteInformationState<T>(
        extra: extra,
        baseRouteMatchList: base,
        completer: completer,
        type: NavigatingType.push,
      ),
    );
    return completer.future;
  }

  /// Replace the current route matches with the `location`.
  void go(String location, {Object? extra}) {
    _setValue(location, RouteInformationState<void>(extra: extra, type: NavigatingType.go));
  }

  /// Restores the current route matches with the `matchList`.
  void restore(String location, {required RouteMatchList matchList}) {
    _setValue(
      matchList.uri.toString(),
      RouteInformationState<void>(
        extra: matchList.extra,
        baseRouteMatchList: matchList,
        type: NavigatingType.restore,
      ),
    );
  }

  /// Removes the top-most route match from `base` and pushes the `location` as a
  /// new route on top.
  Future<T?> pushReplacement<T>(String location, {required RouteMatchList base, Object? extra}) {
    final completer = Completer<T?>();
    _setValue(
      location,
      RouteInformationState<T>(
        extra: extra,
        baseRouteMatchList: base,
        completer: completer,
        type: NavigatingType.pushReplacement,
      ),
    );
    return completer.future;
  }

  /// Replaces the top-most route match from `base` with the `location`.
  Future<T?> replace<T>(String location, {required RouteMatchList base, Object? extra}) {
    final completer = Completer<T?>();
    _setValue(
      location,
      RouteInformationState<T>(
        extra: extra,
        baseRouteMatchList: base,
        completer: completer,
        type: NavigatingType.replace,
      ),
    );
    return completer.future;
  }

  RouteInformation _valueInEngine;

  void _platformReportsNewRouteInformation(RouteInformation routeInformation) {
    _unreportedPops = 0;
    _updateHistoryIndex(routeInformation);
    if (_value == routeInformation) {
      return;
    }
    if (routeInformation.state != null) {
      _value = _valueInEngine = routeInformation;
    } else {
      _value = RouteInformation(uri: routeInformation.uri, state: RouteInformationState.go());
      _valueInEngine = _kEmptyRouteInformation;
    }
    notifyListeners();
  }

  void _updateHistoryIndex(RouteInformation routeInformation) {
    if (routeInformation.state == null) {
      // The user entered a new URL, which adds an entry.
      _addHistoryEntry(routeInformation);
      return;
    }
    const equality = DeepCollectionEquality();
    final candidates = <int>[
      for (final (int index, RouteInformation entry) in _historyEntries.indexed)
        if (equality.equals(entry.state, routeInformation.state)) index,
    ];
    if (candidates.length == 1) {
      _historyIndex = candidates.single;
      return;
    }
    // The position in the browser history is unknown.
    _historyEntries.clear();
    _historyIndex = -1;
    _addHistoryEntry(routeInformation);
  }

  bool _valueHasChanged({required Uri newLocationUri, required Object? newState}) {
    const deepCollectionEquality = DeepCollectionEquality();
    return !deepCollectionEquality.equals(_value.uri.path, newLocationUri.path) ||
        !deepCollectionEquality.equals(
          _value.uri.queryParameters,
          newLocationUri.queryParameters,
        ) ||
        !deepCollectionEquality.equals(_value.uri.fragment, newLocationUri.fragment) ||
        !deepCollectionEquality.equals(_value.state, newState);
  }

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) {
      _binding.addObserver(this);
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _binding.removeObserver(this);
      // Browser history changes are not observed from here on.
      _historyEntries.clear();
      _historyIndex = -1;
      _goingBackTo = null;
      _delayedReports.clear();
    }
  }

  @override
  void dispose() {
    if (hasListeners) {
      _binding.removeObserver(this);
    }
    _refreshListenable?.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    assert(hasListeners);
    if (_goingBackTo case final RouteInformation expected) {
      _didGoBack(routeInformation, expected);
      return SynchronousFuture<bool>(true);
    }
    _platformReportsNewRouteInformation(routeInformation);
    return SynchronousFuture<bool>(true);
  }
}
