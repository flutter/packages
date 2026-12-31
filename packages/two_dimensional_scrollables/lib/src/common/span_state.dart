// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'span.dart';

/// Coordinates [Ticker]-driven decoration animations and gesture-arena press
/// resolution across the [SpanState] instances owned by a two-dimensional
/// viewport.
@internal
class SpanInteractionHost {
  /// Creates a [SpanInteractionHost].
  SpanInteractionHost({
    VoidCallback? onNeedsPaint,
    TickerProvider? vsync,
    ValueListenable<TickerModeData>? tickerModeNotifier,
    bool isAttached = false,
  }) : _onNeedsPaint = onNeedsPaint,
       _vsync = vsync,
       _tickerModeNotifier = tickerModeNotifier,
       _isAttached = isAttached {
    _tickerModeNotifier?.addListener(_syncFallbackTickerMode);
  }

  final VoidCallback? _onNeedsPaint;
  final Set<SpanState<Span>> _animatingSpans = <SpanState<Span>>{};
  final _SpanBroadcastArenaTeam _arenaTeam = _SpanBroadcastArenaTeam();

  TickerProvider? _vsync;
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  Ticker? _ticker;
  bool _isAttached;
  bool _disposed = false;

  /// The [TickerProvider] used to create the animation [Ticker].
  TickerProvider? get vsync => _vsync;
  set vsync(TickerProvider? value) {
    if (value == _vsync) {
      return;
    }
    _vsync = value;
    if (_ticker != null) {
      final Ticker oldTicker = _ticker!;
      _ticker = _createTicker();
      _ticker!.absorbTicker(oldTicker);
      _syncFallbackTickerMode();
    }
  }

  /// Fallback [TickerModeData] notifier used to mute animations when [vsync] is
  /// null.
  ValueListenable<TickerModeData>? get tickerModeNotifier => _tickerModeNotifier;
  set tickerModeNotifier(ValueListenable<TickerModeData>? value) {
    if (value == _tickerModeNotifier) {
      return;
    }
    _tickerModeNotifier?.removeListener(_syncFallbackTickerMode);
    _tickerModeNotifier = value;
    _tickerModeNotifier?.addListener(_syncFallbackTickerMode);
    _syncFallbackTickerMode();
  }

  /// Whether the owning render object is currently attached to a
  /// [PipelineOwner].
  bool get isAttached => _isAttached;

  /// Marks the owning render object as attached, resuming any in-flight span
  /// animations.
  void attach() {
    if (_isAttached || _disposed) {
      return;
    }
    _isAttached = true;
    if (_animatingSpans.isNotEmpty) {
      _ensureTickerStarted();
    }
  }

  /// Marks the owning render object as detached, pausing any active [Ticker] so
  /// frames and repaints are not scheduled while detached.
  void detach() {
    if (!_isAttached) {
      return;
    }
    _isAttached = false;
    if (_ticker != null && _ticker!.isActive) {
      for (final SpanState<Span> span in _animatingSpans) {
        span._pauseForDetach();
      }
      _ticker!.stop();
    }
  }

  /// Notifies the owning viewport that an interactive state or animation frame
  /// changed.
  void notifyNeedsPaint() {
    if (_isAttached && !_disposed) {
      _onNeedsPaint?.call();
    }
  }

  void _registerAnimatingSpan(SpanState<Span> span) {
    if (_disposed) {
      return;
    }
    _animatingSpans.add(span);
    if (_isAttached) {
      _ensureTickerStarted();
    }
  }

  void _unregisterAnimatingSpan(SpanState<Span> span) {
    _animatingSpans.remove(span);
    if (_animatingSpans.isEmpty) {
      _stopTicker();
    }
  }

  Ticker _createTicker() {
    final Ticker ticker = _vsync?.createTicker(_onTick) ?? Ticker(_onTick);
    if (_vsync == null && _tickerModeNotifier != null) {
      ticker.muted = !_tickerModeNotifier!.value.enabled;
    }
    return ticker;
  }

  void _syncFallbackTickerMode() {
    if (_vsync == null && _ticker != null) {
      _ticker!.muted = !(_tickerModeNotifier?.value.enabled ?? true);
    }
  }

  void _ensureTickerStarted() {
    if (_disposed || !_isAttached) {
      return;
    }
    _ticker ??= _createTicker();
    if (!_ticker!.isActive) {
      _ticker!.start();
    }
  }

  void _stopTicker() {
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (_disposed || !_isAttached || _animatingSpans.isEmpty) {
      _stopTicker();
      return;
    }
    final activeSpans = List<SpanState<Span>>.of(_animatingSpans);
    for (final span in activeSpans) {
      if (!span._tickAnimations(elapsed)) {
        _animatingSpans.remove(span);
      }
    }
    if (_animatingSpans.isEmpty) {
      _stopTicker();
    }
    notifyNeedsPaint();
  }

  /// Disposes the underlying [Ticker] and clears any registered spans.
  void dispose() {
    _disposed = true;
    _tickerModeNotifier?.removeListener(_syncFallbackTickerMode);
    _tickerModeNotifier = null;
    _animatingSpans.clear();
    _ticker?.dispose();
    _ticker = null;
  }
}

/// The mutable runtime state and layout metrics for a [Span] in a two
/// dimensional viewport.
///
/// Manages layout offsets, [GestureRecognizer]s, mouse tracking, interactive
/// [WidgetState]s, and [SpanDecoration] transition animations for a row or
/// column.
///
/// Interactive and animation state is allocated lazily so static rows and
/// columns in large finite tables remain lightweight.
///
/// The type [T] represents the [Span] configuration managed by this instance.
@internal
class SpanState<T extends Span>
    with Diagnosticable
    implements HitTestTarget, MouseTrackerAnnotation {
  /// Creates a [SpanState].
  SpanState({SpanInteractionHost? host, this.onStateChanged}) : _externalHost = host;

  final SpanInteractionHost? _externalHost;
  SpanInteractionHost? _ownedHost;

  /// Called when the interactive state or active decoration animation of this
  /// span changes and no external [SpanInteractionHost] was supplied.
  final VoidCallback? onStateChanged;

  SpanInteractionHost get _host =>
      _externalHost ??
      (_ownedHost ??= SpanInteractionHost(onNeedsPaint: onStateChanged, isAttached: true));

  /// The leading pixel offset of this span.
  double get leadingOffset => _leadingOffset;
  double _leadingOffset = 0.0;

  /// The layout extent of this span along its axis.
  double get extent => _extent;
  double _extent = 0.0;

  /// The [Span] configuration for this state.
  T get configuration => _configuration!;
  T? _configuration;

  /// The trailing pixel offset of this span, including leading and trailing
  /// [SpanPadding].
  double get trailingOffset {
    return leadingOffset + extent + configuration.padding.leading + configuration.padding.trailing;
  }

  /// The current interactive [WidgetState]s of this span.
  Set<WidgetState> get states {
    final Set<WidgetState>? currentStates = _interaction?.states;
    if (currentStates == null || currentStates.isEmpty) {
      return const <WidgetState>{};
    }
    return Set<WidgetState>.unmodifiable(currentStates);
  }

  bool _disposed = false;
  Map<Type, GestureRecognizer>? _recognizers;
  _SpanInteractionState? _interaction;

  /// Returns the [WidgetState]s prior to the active transition for the
  /// background or foreground decoration slot.
  Set<WidgetState> previousStatesFor({required bool isForeground}) {
    final _DecorationTransition? transition = isForeground
        ? _interaction?.foreground
        : _interaction?.background;
    if (transition == null || !transition.isAnimating || transition.previousStates.isEmpty) {
      return const <WidgetState>{};
    }
    return Set<WidgetState>.unmodifiable(transition.previousStates);
  }

  /// Returns the curve-transformed state transition progress for [decoration]
  /// in the background or foreground slot.
  ///
  /// Returns 1.0 when no transition animation is active for that slot.
  double stateAnimationProgressFor(SpanDecoration decoration, {required bool isForeground}) {
    final _DecorationTransition? transition = isForeground
        ? _interaction?.foreground
        : _interaction?.background;
    if (transition == null || !transition.isAnimating) {
      return 1.0;
    }
    if (!decoration.isInteractive || decoration.animationStyle == null) {
      return 1.0;
    }
    return transition.curvedProgress;
  }

  /// Updates the layout metrics and [configuration] for this span.
  ///
  /// If [configuration] has changed and [GestureRecognizer]s have already been
  /// initialized, they will be synchronized with the new
  /// [Span.recognizerFactories].
  @mustCallSuper
  void update({required T configuration, required double leadingOffset, required double extent}) {
    _leadingOffset = leadingOffset;
    _extent = extent;
    if (configuration == _configuration) {
      return;
    }
    _configuration = configuration;
    final _SpanInteractionState? interaction = _interaction;
    if (interaction != null) {
      if (!_tracksHover) {
        interaction.states.remove(WidgetState.hovered);
      }
      if (!(configuration.backgroundDecoration?.isInteractive ?? false) ||
          configuration.backgroundDecoration?.animationStyle == null) {
        interaction.background?.reset();
      }
      if (!(configuration.foregroundDecoration?.isInteractive ?? false) ||
          configuration.foregroundDecoration?.animationStyle == null) {
        interaction.foreground?.reset();
      }
      if (!_hasDecorations) {
        interaction.states.remove(WidgetState.pressed);
        interaction.disposePressRecognizer();
      }
      if (!interaction.isAnimating) {
        _externalHost?._unregisterAnimatingSpan(this);
        _ownedHost?._unregisterAnimatingSpan(this);
      }
    }
    // Only sync recognizers if they are in use already.
    if (_recognizers != null) {
      _syncRecognizers();
    }
  }

  /// Releases any resources held by this span, including active animations and
  /// [GestureRecognizer]s.
  @mustCallSuper
  void dispose() {
    _disposed = true;
    _externalHost?._unregisterAnimatingSpan(this);
    _ownedHost?.dispose();
    _ownedHost = null;
    _interaction?.dispose();
    _interaction = null;
    _disposeRecognizers();
  }

  bool get _hasDecorations =>
      _configuration != null &&
      ((_configuration!.backgroundDecoration?.isInteractive ?? false) ||
          (_configuration!.foregroundDecoration?.isInteractive ?? false));

  bool get _tracksHover =>
      _configuration != null &&
      (_configuration!.onEnter != null || _configuration!.onExit != null || _hasDecorations);

  _SpanInteractionState _ensureInteraction() => _interaction ??= _SpanInteractionState();

  void _pauseForDetach() {
    _interaction?.background?.pause();
    _interaction?.foreground?.pause();
  }

  bool _tickAnimations(Duration elapsed) {
    final _SpanInteractionState? interaction = _interaction;
    if (interaction == null) {
      return false;
    }
    var needsMoreFrames = false;
    if (interaction.background != null && interaction.background!.isAnimating) {
      if (interaction.background!.tick(elapsed)) {
        needsMoreFrames = true;
      }
    }
    if (interaction.foreground != null && interaction.foreground!.isAnimating) {
      if (interaction.foreground!.tick(elapsed)) {
        needsMoreFrames = true;
      }
    }
    return needsMoreFrames;
  }

  void _updateState(WidgetState state, bool value) {
    if (_disposed) {
      return;
    }
    final bool currentlyContains = _interaction?.states.contains(state) ?? false;
    if (value == currentlyContains) {
      return;
    }
    final _SpanInteractionState interaction = _ensureInteraction();
    if (!_hasDecorations) {
      if (value) {
        interaction.states.add(state);
      } else {
        interaction.states.remove(state);
      }
      return;
    }

    final oldStates = Set<WidgetState>.of(interaction.states);
    if (value) {
      interaction.states.add(state);
    } else {
      interaction.states.remove(state);
    }
    final newStates = Set<WidgetState>.of(interaction.states);
    final bool isRemovingState = !value;

    final SpanDecoration? bg = _configuration?.backgroundDecoration;
    if (bg != null && bg.isInteractive && bg.animationStyle != null) {
      (interaction.background ??= _DecorationTransition()).startTransition(
        style: bg.animationStyle!,
        oldStates: oldStates,
        newStates: newStates,
        isRemovingState: isRemovingState,
      );
    } else {
      interaction.background?.reset();
    }

    final SpanDecoration? fg = _configuration?.foregroundDecoration;
    if (fg != null && fg.isInteractive && fg.animationStyle != null) {
      (interaction.foreground ??= _DecorationTransition()).startTransition(
        style: fg.animationStyle!,
        oldStates: oldStates,
        newStates: newStates,
        isRemovingState: isRemovingState,
      );
    } else {
      interaction.foreground?.reset();
    }

    final SpanInteractionHost host = _host;
    if (interaction.isAnimating) {
      host._registerAnimatingSpan(this);
    } else {
      host._unregisterAnimatingSpan(this);
    }
    host.notifyNeedsPaint();
  }

  void _syncRecognizers() {
    if (configuration.recognizerFactories.isEmpty) {
      _disposeRecognizers();
      return;
    }
    final newRecognizers = <Type, GestureRecognizer>{};
    for (final Type type in configuration.recognizerFactories.keys) {
      assert(!newRecognizers.containsKey(type));
      GestureRecognizer? recognizer = _recognizers?.remove(type);
      final bool isNew = recognizer == null;
      recognizer ??= configuration.recognizerFactories[type]!.constructor();
      assert(
        recognizer.runtimeType == type,
        'GestureRecognizerFactory of type $type created a GestureRecognizer of '
        'type ${recognizer.runtimeType}. The '
        'GestureRecognizerFactory must be specialized with the type of the '
        'class that it returns from its constructor method.',
      );
      configuration.recognizerFactories[type]!.initializer(recognizer);
      if (isNew && recognizer is TapGestureRecognizer && recognizer.team == null) {
        recognizer.team = _host._arenaTeam;
      }
      newRecognizers[type] = recognizer;
    }
    _disposeRecognizers(); // Only disposes the ones that were not reused above.
    _recognizers = newRecognizers;
  }

  void _disposeRecognizers() {
    if (_recognizers != null) {
      for (final GestureRecognizer recognizer in _recognizers!.values) {
        recognizer.dispose();
      }
      _recognizers = null;
    }
  }

  _SpanPressTapGestureRecognizer _ensurePressRecognizer() {
    final _SpanInteractionState interaction = _ensureInteraction();
    return interaction.pressRecognizer ??= _SpanPressTapGestureRecognizer()
      ..team = _host._arenaTeam
      ..onTapDown = ((_) => _updateState(WidgetState.pressed, true))
      ..onTapUp = ((_) => _updateState(WidgetState.pressed, false))
      ..onTapCancel = (() => _updateState(WidgetState.pressed, false));
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerDownEvent) {
      if (configuration.recognizerFactories.isNotEmpty) {
        if (_recognizers == null) {
          _syncRecognizers();
        }
        assert(_recognizers != null);
        for (final GestureRecognizer recognizer in _recognizers!.values) {
          recognizer.addPointer(event);
        }
      }
      if (_hasDecorations) {
        _ensurePressRecognizer().addPointer(event);
      }
    }
  }

  void _handleEnter(PointerEnterEvent event) {
    _updateState(WidgetState.hovered, true);
    configuration.onEnter?.call(event);
  }

  void _handleExit(PointerExitEvent event) {
    _updateState(WidgetState.hovered, false);
    configuration.onExit?.call(event);
  }

  @override
  MouseCursor get cursor => configuration.cursor;

  @override
  PointerEnterEventListener? get onEnter => _tracksHover ? _handleEnter : null;

  @override
  PointerExitEventListener? get onExit => _tracksHover ? _handleExit : null;

  @override
  bool get validForMouseTracker => !_disposed;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('leadingOffset', _leadingOffset));
    properties.add(DoubleProperty('extent', _extent));
    properties.add(DiagnosticsProperty<T>('configuration', _configuration));
    properties.add(IterableProperty<WidgetState>('states', states));
  }
}

class _SpanInteractionState {
  final Set<WidgetState> states = <WidgetState>{};
  _DecorationTransition? background;
  _DecorationTransition? foreground;
  _SpanPressTapGestureRecognizer? pressRecognizer;

  bool get isAnimating => (background?.isAnimating ?? false) || (foreground?.isAnimating ?? false);

  void disposePressRecognizer() {
    pressRecognizer?.dispose();
    pressRecognizer = null;
  }

  void dispose() {
    states.clear();
    background?.reset();
    foreground?.reset();
    disposePressRecognizer();
  }
}

class _DecorationTransition {
  Set<WidgetState> previousStates = const <WidgetState>{};
  double rawProgress = 1.0;
  double initialRawProgress = 0.0;
  Duration? startTime;
  Duration duration = Duration.zero;
  Curve curve = Curves.linear;

  bool get isAnimating => rawProgress < 1.0;

  double get curvedProgress => rawProgress >= 1.0 ? 1.0 : curve.transform(rawProgress);

  void startTransition({
    required AnimationStyle style,
    required Set<WidgetState> oldStates,
    required Set<WidgetState> newStates,
    required bool isRemovingState,
  }) {
    final Duration? configuredDuration = isRemovingState
        ? (style.reverseDuration ?? style.duration)
        : style.duration;
    final Duration effectiveDuration = configuredDuration ?? Duration.zero;
    if (effectiveDuration <= Duration.zero) {
      reset();
      return;
    }

    final Curve forwardCurve = style.curve ?? Curves.linear;
    if (isAnimating && setEquals(newStates, previousStates)) {
      final double reversedProgress = 1.0 - rawProgress;
      if (reversedProgress >= 1.0) {
        reset();
        return;
      }
      previousStates = oldStates;
      rawProgress = reversedProgress;
      initialRawProgress = reversedProgress;
      startTime = null;
      duration = effectiveDuration;
      if (isRemovingState) {
        curve = style.reverseCurve ?? curve.flipped;
      } else {
        curve = style.reverseCurve != null ? forwardCurve : curve.flipped;
      }
      return;
    }

    previousStates = oldStates;
    rawProgress = 0.0;
    initialRawProgress = 0.0;
    startTime = null;
    duration = effectiveDuration;
    curve = isRemovingState ? (style.reverseCurve ?? forwardCurve) : forwardCurve;
  }

  void pause() {
    if (isAnimating) {
      initialRawProgress = rawProgress;
      startTime = null;
    }
  }

  bool tick(Duration elapsed) {
    if (!isAnimating || duration <= Duration.zero) {
      reset();
      return false;
    }
    startTime ??= elapsed;
    final Duration transitionElapsed = elapsed - startTime!;
    final double nextRaw =
        (initialRawProgress + (transitionElapsed.inMicroseconds / duration.inMicroseconds)).clamp(
          0.0,
          1.0,
        );
    rawProgress = nextRaw;
    if (nextRaw < 1.0) {
      return true;
    }
    reset();
    return false;
  }

  void reset() {
    previousStates = const <WidgetState>{};
    rawProgress = 1.0;
    initialRawProgress = 0.0;
    startTime = null;
    duration = Duration.zero;
    curve = Curves.linear;
  }
}

class _SpanPressTapGestureRecognizer extends TapGestureRecognizer {}

class _BroadcastGestureArenaEntry implements GestureArenaEntry {
  _BroadcastGestureArenaEntry(this._combiner, this._member);

  final _BroadcastGestureArenaMember _combiner;
  final GestureArenaMember _member;

  @override
  void resolve(GestureDisposition disposition) {
    _combiner._resolve(_member, disposition);
  }
}

class _BroadcastGestureArenaMember extends GestureArenaMember {
  _BroadcastGestureArenaMember(this._owner, this._pointer);

  final _SpanBroadcastArenaTeam _owner;
  final int _pointer;
  final List<GestureArenaMember> _members = <GestureArenaMember>[];

  GestureArenaEntry? _entry;
  GestureArenaMember? _acceptedUserWinner;
  bool _resolved = false;

  GestureArenaEntry _add(int pointer, GestureArenaMember member) {
    assert(!_resolved);
    assert(_pointer == pointer);
    _members.add(member);
    _entry ??= GestureBinding.instance.gestureArena.add(pointer, this);
    return _BroadcastGestureArenaEntry(this, member);
  }

  void _close() {
    if (_resolved) {
      return;
    }
    _resolved = true;
    _owner._entries.remove(_pointer);
  }

  @override
  void acceptGesture(int pointer) {
    assert(_pointer == pointer);
    if (_resolved) {
      return;
    }
    _close();
    GestureArenaMember? userWinner = _acceptedUserWinner;
    if (userWinner == null) {
      for (final GestureArenaMember member in _members) {
        if (member is! _SpanPressTapGestureRecognizer) {
          userWinner = member;
          break;
        }
      }
    }
    final members = List<GestureArenaMember>.of(_members);
    for (final member in members) {
      if (member is! _SpanPressTapGestureRecognizer && member != userWinner) {
        member.rejectGesture(pointer);
      }
    }
    for (final member in members) {
      if (member is _SpanPressTapGestureRecognizer) {
        member.acceptGesture(pointer);
      }
    }
    userWinner?.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    assert(_pointer == pointer);
    if (_resolved) {
      return;
    }
    _close();
    final members = List<GestureArenaMember>.of(_members);
    for (final member in members) {
      member.rejectGesture(pointer);
    }
  }

  void _resolve(GestureArenaMember member, GestureDisposition disposition) {
    if (_resolved) {
      return;
    }
    switch (disposition) {
      case GestureDisposition.accepted:
        if (member is! _SpanPressTapGestureRecognizer) {
          _acceptedUserWinner ??= member;
        }
        _entry!.resolve(GestureDisposition.accepted);
      case GestureDisposition.rejected:
        _members.remove(member);
        member.rejectGesture(_pointer);
        if (_members.isEmpty) {
          _entry!.resolve(GestureDisposition.rejected);
          _close();
        }
    }
  }
}

class _SpanBroadcastArenaTeam extends GestureArenaTeam {
  final Map<int, _BroadcastGestureArenaMember> _entries = <int, _BroadcastGestureArenaMember>{};

  @override
  GestureArenaEntry add(int pointer, GestureArenaMember member) {
    final _BroadcastGestureArenaMember combiner = _entries.putIfAbsent(
      pointer,
      () => _BroadcastGestureArenaMember(this, pointer),
    );
    return combiner._add(pointer, member);
  }
}
