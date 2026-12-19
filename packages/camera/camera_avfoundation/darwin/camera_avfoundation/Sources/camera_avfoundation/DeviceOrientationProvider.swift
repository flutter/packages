// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import CoreMotion
import UIKit

/// A protocol which provides the current device orientation.
/// It exists to allow replacing the motion sensors in tests.
protocol DeviceOrientationProvider {
  /// Returns the physical orientation of the device, or `.unknown` when it cannot be determined
  /// (for example when the device lies flat).
  var orientation: UIDeviceOrientation { get }
}

/// A default implementation of DeviceOrientationProvider which derives the orientation from the
/// accelerometer.
///
/// Unlike `UIDevice.orientation`, this follows the device when the user has turned on the
/// rotation lock, so captures are oriented the way the device is held.
@objc public class DefaultDeviceOrientationProvider: NSObject, DeviceOrientationProvider {
  private let motionManager = CMMotionManager()

  override init() {
    super.init()
    motionManager.startAccelerometerUpdates()
  }

  deinit {
    motionManager.stopAccelerometerUpdates()
  }

  @objc public var orientation: UIDeviceOrientation {
    guard let acceleration = motionManager.accelerometerData?.acceleration else {
      return .unknown
    }
    return DefaultDeviceOrientationProvider.orientation(
      forGravityX: acceleration.x, y: acceleration.y, z: acceleration.z)
  }

  /// Maps gravity in device coordinates to the orientation the device is held in.
  static func orientation(forGravityX x: Double, y: Double, z: Double) -> UIDeviceOrientation {
    if abs(z) > max(abs(x), abs(y)) {
      return .unknown
    }
    if abs(x) > abs(y) {
      return x < 0 ? .landscapeLeft : .landscapeRight
    }
    return y < 0 ? .portrait : .portraitUpsideDown
  }
}
