// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// An invisible view that reports when the view it was added to leaves its window.
///
/// `PHPickerViewController` doesn't call `presentationControllerDidDismiss(_:)`, or any
/// other delegate method, when it is swiped away while it is still animating in. Its view
/// still leaves the window, so observing that catches every way the picker can close.
/// See https://github.com/flutter/flutter/issues/134715.
final class PickerDismissalObserverView: UIView {
  /// Called once, the first time the view leaves a window it was in.
  ///
  /// Set to nil to stop observing.
  var onRemovedFromWindow: (() -> Void)?

  private var hasBeenInWindow = false

  init() {
    super.init(frame: .zero)
    isHidden = true
    isUserInteractionEnabled = false
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil {
      hasBeenInWindow = true
      return
    }
    guard hasBeenInWindow else {
      return
    }
    let onRemovedFromWindow = self.onRemovedFromWindow
    self.onRemovedFromWindow = nil
    onRemovedFromWindow?()
  }
}
