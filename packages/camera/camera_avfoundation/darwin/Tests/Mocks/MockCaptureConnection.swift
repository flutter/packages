// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation

@testable import camera_avfoundation

/// A mock implementation of `CaptureConnection` that allows injecting a custom implementation.
final class MockCaptureConnection: NSObject, CaptureConnection {
  var setVideoOrientationStub: ((AVCaptureVideoOrientation) -> Void)?
  var setVideoRotationAngleStub: ((CGFloat) -> Void)?

  var connection: AVCaptureConnection {
    preconditionFailure("Attempted to access unimplemented property: connection")
  }
  var isVideoMirrored = false
  var videoOrientation: AVCaptureVideoOrientation {
    get { AVCaptureVideoOrientation.portrait }
    set {
      setVideoOrientationStub?(newValue)
    }
  }
  /// Starts at 0, like a new back camera connection, and keeps the last value set.
  var videoRotationAngle: CGFloat = 0 {
    didSet {
      setVideoRotationAngleStub?(videoRotationAngle)
    }
  }
  var inputPorts: [AVCaptureInput.Port] = []
  var isVideoMirroringSupported = false
  var isVideoOrientationSupported = false
  var isVideoRotationAngleSupported = false
  var preferredVideoStabilizationMode = AVCaptureVideoStabilizationMode.off

  func isVideoRotationAngleSupported(_ videoRotationAngle: CGFloat) -> Bool {
    return isVideoRotationAngleSupported
  }
}
