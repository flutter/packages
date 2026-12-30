// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// @docImport 'tooltip.dart';
library;

import 'package:flutter/widgets.dart';

import 'ink_well.dart';

// The presses that were just interrupted by a competing gesture, by the context
// of their ink response's state. An entry is removed no later than the microtask
// that follows the interruption.
final Map<BuildContext, VoidCallback> _pendingPresses = <BuildContext, VoidCallback>{};

/// Registers the press of the ink response state at [inkContext] as pending.
///
/// A press becomes pending when its tap loses the gesture arena while the
/// pointer is stationary. The `keepPress` callback is called if the winning
/// gesture turns out to belong to that ink response, see [keepPendingInkPress].
void addPendingInkPress(BuildContext inkContext, VoidCallback keepPress) {
  _pendingPresses[inkContext] = keepPress;
}

/// Unregisters the press added by [addPendingInkPress] for [inkContext].
void removePendingInkPress(BuildContext inkContext) {
  _pendingPresses.remove(inkContext);
}

/// Keeps the pending press of the ink response that the widget at
/// [ownerContext] belongs to, if any.
///
/// This is called by widgets that are part of a button but recognize their own
/// gestures, such as [Tooltip], when such a gesture wins the gesture arena. A
/// widget belongs to an ink response if one is an ancestor of the other, with
/// no other ink response in between.
void keepPendingInkPress(BuildContext ownerContext) {
  for (final MapEntry<BuildContext, VoidCallback>(key: inkContext, value: keepPress)
      in _pendingPresses.entries.toList()) {
    if (_isOwnerAbove(ownerContext, inkContext) || _isOwnerBelow(ownerContext, inkContext)) {
      keepPress();
    }
  }
}

bool _isOwnerAbove(BuildContext ownerContext, BuildContext inkContext) {
  var found = false;
  // The state's own InkResponse is always its nearest InkResponse ancestor.
  var foundOwnInkResponse = false;
  inkContext.visitAncestorElements((Element element) {
    if (element == ownerContext) {
      found = true;
      return false;
    }
    if (element.widget is InkResponse) {
      if (foundOwnInkResponse) {
        return false;
      }
      foundOwnInkResponse = true;
    }
    return true;
  });
  return found;
}

bool _isOwnerBelow(BuildContext ownerContext, BuildContext inkContext) {
  var found = false;
  ownerContext.visitAncestorElements((Element element) {
    found = element == inkContext;
    return !found && element.widget is! InkResponse;
  });
  return found;
}
