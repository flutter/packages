// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Foundation
import Testing

@testable import google_maps_flutter_ios_sdk10

/// Thread-safe box for sharing state across threads in tests.
private final class LockedBox<Value>: @unchecked Sendable {
  private let lock = NSLock()
  private var _value: Value

  var value: Value {
    get {
        return lock.withLock { _value }
    }
    set {
        lock.withLock { _value = newValue }
    }
  }

  init(_ value: Value) {
    self._value = value
  }
}

private final class DeinitTrackingObject {
  private let onDeinit: @Sendable (Bool) -> Void

  init(onDeinit: @escaping @Sendable (Bool) -> Void) {
    self.onDeinit = onDeinit
  }

  deinit {
    onDeinit(Thread.isMainThread)
  }
}

private final class PropertyWrapperOwner {
  @MapsSDKObjectOwner var ownedObject: DeinitTrackingObject
  private let onDeinit: (@Sendable (Bool) -> Void)?

  init(
    ownedObject: DeinitTrackingObject,
    onDeinit: (@Sendable (Bool) -> Void)? = nil
  ) {
    self.ownedObject = ownedObject
    self.onDeinit = onDeinit
  }

  deinit {
    onDeinit?(Thread.isMainThread)
  }
}

@MainActor struct MapsSDKObjectOwnerTests {

  @Test func ownedObjectReleasedOnMainThreadWhenOwnerReleasedOnBackgroundThread() async {
    let (ownerReleasedOnMainThread, ownedObjectReleasedOnMainThread) =
      await withCheckedContinuation { continuation in
        DispatchQueue.global().async {
          let ownerDeinitThreadState = LockedBox<Bool?>(nil)
          let owner = PropertyWrapperOwner(
            ownedObject: DeinitTrackingObject { isMainThread in
              continuation.resume(returning: (ownerDeinitThreadState.value, isMainThread))
            },
            onDeinit: { isMainThread in
              ownerDeinitThreadState.value = isMainThread
            }
          )
          withExtendedLifetime(owner) {}
        }
      }

    #expect(ownerReleasedOnMainThread == false)
    #expect(ownedObjectReleasedOnMainThread == true)
  }

  @Test func ownedObjectReleasedSynchronouslyWhenOwnerReleasedOnMainThread() {
    let deallocatedOnMainThread = LockedBox<Bool?>(nil)
    do {
      let owner = PropertyWrapperOwner(
        ownedObject: DeinitTrackingObject { isMainThread in
          deallocatedOnMainThread.value = isMainThread
        }
      )
      withExtendedLifetime(owner) {}
    }

    #expect(deallocatedOnMainThread.value == true)
  }
}
