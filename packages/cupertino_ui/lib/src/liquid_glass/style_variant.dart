// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Defines the Cupertino design style variant used by Cupertino components.
///
/// Applications must declare a [StyleVariant] at their root by wrapping the
/// widget tree in a [StyleVariantScope] above `CupertinoApp`, `MaterialApp`,
/// or `WidgetsApp` (or inside its `builder`).
///
/// This type is implemented as a `final class` rather than an `enum` so that
/// adding new annual iOS style variants in minor releases does not break
/// exhaustive `switch` statements in downstream code.
// TODO(dkwingsmt): Export from cupertino_ui.dart and remove @internal once the
// Liquid Glass API is ready for public release.
@internal
@immutable
final class StyleVariant {
  const StyleVariant._(this._name);

  final String _name;

  /// The Cupertino style variant corresponding to iOS 27.
  ///
  /// Liquid Glass support is under active development; visual details may
  /// change before the public release.
  static const StyleVariant cupertino27 = StyleVariant._('cupertino27');

  @override
  String toString() => 'StyleVariant.$_name';
}

/// Establishes a subtree in which [StyleVariantScope.of] resolves to the given
/// [StyleVariant].
///
/// Place [StyleVariantScope] above `CupertinoApp`, `MaterialApp`, or
/// `WidgetsApp` (or inside its `builder`) so that all routes, dialogs, and
/// popups can resolve the ambient variant.
///
/// Cupertino components that support style variants require an enclosing
/// [StyleVariantScope]. Querying the active variant with [StyleVariantScope.of]
/// registers a dependency so the widget rebuilds whenever [variant] changes.
///
/// If no [StyleVariantScope] encloses the context, [StyleVariantScope.of]
/// throws a [FlutterError]. Use [StyleVariantScope.maybeOf] to return null
/// instead.
///
/// See also:
///
///  * [StyleVariant], the available Cupertino design style variants.
// TODO(dkwingsmt): Export from cupertino_ui.dart and remove @internal once the
// Liquid Glass API is ready for public release.
@internal
class StyleVariantScope extends InheritedTheme {
  /// Creates a [StyleVariantScope] that provides [variant] to its descendants.
  const StyleVariantScope({super.key, required this.variant, required super.child});

  /// The Cupertino design style variant for this subtree.
  final StyleVariant variant;

  /// Returns the [StyleVariant] from the closest [StyleVariantScope] ancestor
  /// that encloses the given [context].
  ///
  /// Throws a [FlutterError] if no [StyleVariantScope] encloses [context].
  ///
  /// Calling this method registers a dependency on the enclosing
  /// [StyleVariantScope] so the calling widget rebuilds if [variant] changes.
  ///
  /// See also:
  ///
  ///  * [maybeOf], which returns null instead of throwing when no
  ///    [StyleVariantScope] is found.
  static StyleVariant of(BuildContext context) {
    final StyleVariant? variant = maybeOf(context);
    if (variant != null) {
      return variant;
    }
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary('No StyleVariantScope widget found.'),
      ErrorDescription(
        '${context.widget.runtimeType} widgets require a StyleVariantScope widget ancestor.',
      ),
      context.describeWidget(
        'The specific widget that could not find a StyleVariantScope ancestor was',
      ),
      context.describeOwnershipChain('The ownership chain for the affected widget is'),
      ErrorHint(
        'No StyleVariantScope ancestor could be found starting from the context '
        'that was passed to StyleVariantScope.of(). This can happen because '
        'your app did not declare a StyleVariant at the root.\n'
        'To fix this, wrap your app in a StyleVariantScope above CupertinoApp, '
        'MaterialApp, or WidgetsApp (for example, '
        'StyleVariantScope(variant: ${StyleVariant.cupertino27}, child: ...)).',
      ),
    ]);
  }

  /// Returns the [StyleVariant] from the closest [StyleVariantScope] ancestor
  /// that encloses the given [context], or null if none exists.
  ///
  /// Calling this method registers a dependency on the enclosing
  /// [StyleVariantScope] so the calling widget rebuilds if [variant] changes.
  ///
  /// See also:
  ///
  ///  * [of], which throws a [FlutterError] if no [StyleVariantScope] is found.
  static StyleVariant? maybeOf(BuildContext context) {
    final StyleVariantScope? scope = context
        .dependOnInheritedWidgetOfExactType<StyleVariantScope>();
    return scope?.variant;
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return StyleVariantScope(variant: variant, child: child);
  }

  @override
  bool updateShouldNotify(StyleVariantScope oldWidget) => variant != oldWidget.variant;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<StyleVariant>('variant', variant));
  }
}
