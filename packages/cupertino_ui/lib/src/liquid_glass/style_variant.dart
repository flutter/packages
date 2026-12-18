// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Defines the Cupertino design style variant used by Cupertino components.
///
/// Applications must declare a [StyleVariant] at their root by wrapping the
/// widget tree in a [StyleVariantScope].
enum StyleVariant {
  /// The Cupertino style variant corresponding to iOS 27.
  cupertino27,
}

/// Establishes a subtree in which [StyleVariantScope.of] resolves to the given
/// [StyleVariant].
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
        'To fix this, wrap your widget tree in a StyleVariantScope (for example, '
        'StyleVariantScope(variant: StyleVariant.cupertino27, child: ...)).',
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
    properties.add(EnumProperty<StyleVariant>('variant', variant));
  }
}

/// An internal [InheritedTheme] channel used by component themes to propagate a
/// component-specific [StyleVariant] independently of their style properties.
///
/// Component themes should extend [StatelessWidget], insert a
/// `ComponentStyleVariantScope<MyComponentTheme>` only when their `variant` is
/// non-null, and resolve the active variant via
/// `ComponentStyleVariantScope.of<MyComponentTheme>(context)`.
///
/// Because each type argument [T] produces a distinct `runtimeType`, each
/// component family maintains its own lookup and [InheritedTheme.captureAll]
/// slot without colliding with style-only themes or other components.
@internal
class ComponentStyleVariantScope<T extends Widget> extends InheritedTheme {
  /// Creates a [ComponentStyleVariantScope] for component theme [T].
  const ComponentStyleVariantScope({super.key, required this.variant, required super.child});

  /// The [StyleVariant] override for component theme [T] in this subtree.
  final StyleVariant variant;

  /// Returns the closest [StyleVariant] for component theme [T], falling back
  /// to [StyleVariantScope.of] when no component-specific override is present.
  static StyleVariant of<T extends Widget>(BuildContext context) {
    return maybeOf<T>(context) ?? StyleVariantScope.of(context);
  }

  /// Returns the closest [StyleVariant] for component theme [T], or null if no
  /// enclosing [ComponentStyleVariantScope] for [T] exists.
  static StyleVariant? maybeOf<T extends Widget>(BuildContext context) {
    final ComponentStyleVariantScope<T>? scope = context
        .dependOnInheritedWidgetOfExactType<ComponentStyleVariantScope<T>>();
    return scope?.variant;
  }

  @override
  Widget wrap(BuildContext context, Widget child) {
    return ComponentStyleVariantScope<T>(variant: variant, child: child);
  }

  @override
  bool updateShouldNotify(ComponentStyleVariantScope<T> oldWidget) => variant != oldWidget.variant;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<StyleVariant>('variant', variant));
  }
}
