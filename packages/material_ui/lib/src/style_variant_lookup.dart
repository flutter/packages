// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';
import 'theme_data.dart';

/// Returns the [StyleVariant] that applies at [context] for the component
/// theme widget of type [T].
///
/// The closest enclosing [T] whose variant, as returned by
/// [inheritedComponentVariant], is non-null determines the variant, so a [T]
/// that doesn't specify a variant inherits it from its ancestors. If none of
/// the enclosing [T]s specify a variant, the variant returned by
/// [themeDataComponentVariant] for the closest [Theme] is used. If that is also
/// null, [StyleVariant.material3] is returned.
///
/// The [context] depends on every [T] that is visited, so that a change to any
/// of them rebuilds the dependent.
///
/// This is used to implement the `variantOf` methods of component themes, such
/// as `IconButtonTheme.variantOf`.
@internal
StyleVariant resolveStyleVariant<T extends InheritedWidget>(
  BuildContext context, {
  required StyleVariant? Function(T theme) inheritedComponentVariant,
  required StyleVariant? Function(ThemeData theme) themeDataComponentVariant,
}) {
  InheritedElement? element = context.getElementForInheritedWidgetOfExactType<T>();
  while (element != null) {
    context.dependOnInheritedElement(element);
    final StyleVariant? variant = inheritedComponentVariant(element.widget as T);
    if (variant != null) {
      return variant;
    }
    // Calling getElementForInheritedWidgetOfExactType on the element itself
    // would return the same element, so continue the search from its parent.
    Element? parent;
    element.visitAncestorElements((Element ancestor) {
      parent = ancestor;
      return false;
    });
    element = parent?.getElementForInheritedWidgetOfExactType<T>();
  }
  return themeDataComponentVariant(Theme.of(context)) ?? StyleVariant.material3;
}
