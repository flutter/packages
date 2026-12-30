// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Foundation

/// Minimal wrapper to avoid strict concurrency warnings.
private struct UncheckedDeallocBox<T: AnyObject>: @unchecked Sendable {
  let value: T
}

/// A property wrapper that ensures that the wrapped object is deallocated on the main thread.
// TODO(stuartmorgan): Remove this once the plugin can use 'isolated deinit' instead (iOS 18.4+,
// Swift 6.2+).
@propertyWrapper
final class MapsSDKObjectOwner<Value: AnyObject> {
  private var mapsObject: Value?

  // Non-optional wrapper, so it can only be nil during deinit.
  // TODO(stuartmorgan): Make this @MainActor when adding annotations to the rest
  // of the plugin.
  var wrappedValue: Value {
    get { mapsObject! }
    set { mapsObject = newValue }
  }

  init(wrappedValue: Value) {
    self.mapsObject = wrappedValue
  }

  deinit {
    guard let object = mapsObject else { return }
    // Ensure that this reference is removed before the async dispatch that owns
    // the other reference, so that the async block's reference is the last one
    // to be released.
    mapsObject = nil

    if !Thread.isMainThread {
      let box = UncheckedDeallocBox(value: object)
      DispatchQueue.main.async {
        _ = box
      }
    }
  }
}
