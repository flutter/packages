// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import XCTest

@testable import camera_avfoundation

final class CameraSetFocusModeTests: XCTestCase {
  private let lockError = NSError(
    domain: "test", code: 123, userInfo: [NSLocalizedDescriptionKey: "Mock lock error"])
  private func createCamera() -> (Camera, MockCaptureDevice, MockDeviceOrientationProvider) {
    let mockDevice = MockCaptureDevice()
    let mockDeviceOrientationProvider = MockDeviceOrientationProvider()

    let configuration = CameraTestUtils.createTestCameraConfiguration()
    configuration.videoCaptureDeviceFactory = { _ in mockDevice }
    configuration.deviceOrientationProvider = mockDeviceOrientationProvider
    let camera = CameraTestUtils.createTestCamera(configuration)

    return (camera, mockDevice, mockDeviceOrientationProvider)
  }

  func testAutoFocusWithContinuousModeSupported_ShouldSetContinuousAutoFocus() throws {
    let (camera, mockDevice, _) = createCamera()
    // AVCaptureFocusModeContinuousAutoFocus and AVCaptureFocusModeAutoFocus are supported.
    mockDevice.isFocusModeSupportedStub = { mode in
      mode == .continuousAutoFocus || mode == .autoFocus
    }

    var setFocusModeContinuousAutoFocusCalled = false

    mockDevice.setFocusModeStub = { mode in
      // Don't expect setFocusMode:AVCaptureFocusModeAutoFocus.
      if mode == .autoFocus {
        XCTFail("Unexpected call to setFocusMode")
      } else if mode == .continuousAutoFocus {
        setFocusModeContinuousAutoFocusCalled = true
      }
    }

    try camera.setFocusMode(.auto)

    XCTAssertTrue(setFocusModeContinuousAutoFocusCalled)
  }

  func testAutoFocusWithContinuousModeNotSupported_ShouldSetAutoFocus() throws {
    let (camera, mockDevice, _) = createCamera()
    // AVCaptureFocusModeContinuousAutoFocus is not supported.
    // AVCaptureFocusModeAutoFocus is supported.
    mockDevice.isFocusModeSupportedStub = { mode in
      mode == .autoFocus
    }

    var setFocusModeAutoFocusCalled = false

    // Don't expect setFocusMode:AVCaptureFocusModeContinuousAutoFocus.
    mockDevice.setFocusModeStub = { mode in
      if mode == .continuousAutoFocus {
        XCTFail("Unexpected call to setFocusMode")
      } else if mode == .autoFocus {
        setFocusModeAutoFocusCalled = true
      }
    }

    try camera.setFocusMode(.auto)

    XCTAssertTrue(setFocusModeAutoFocusCalled)
  }

  func testAutoFocusWithNoModeSupported_ShouldSetNothing() throws {
    let (camera, mockDevice, _) = createCamera()
    // No modes are supported.
    mockDevice.isFocusModeSupportedStub = { _ in
      false
    }

    // Don't expect any setFocus.
    mockDevice.setFocusModeStub = {
      _ in XCTFail("Unexpected call to setFocusMode")
    }

    try camera.setFocusMode(.auto)
  }

  func testLockedFocusWithModeSupported_ShouldSetModeAutoFocus() throws {
    let (camera, mockDevice, _) = createCamera()
    // AVCaptureFocusModeContinuousAutoFocus and AVCaptureFocusModeAutoFocus are supported.
    mockDevice.isFocusModeSupportedStub = { mode in
      mode == .continuousAutoFocus || mode == .autoFocus
    }

    var setFocusModeAutoFocusCalled = false

    // AVCaptureFocusModeAutoFocus automatically adjusts the focus one time, and then locks focus
    mockDevice.setFocusModeStub = { mode in
      if mode == .continuousAutoFocus {
        XCTFail("Unexpected call to setFocusMode")
      } else if mode == .autoFocus {
        setFocusModeAutoFocusCalled = true
      }
    }

    try camera.setFocusMode(.locked)

    XCTAssertTrue(setFocusModeAutoFocusCalled)
  }

  func testLockedFocusWithModeNotSupported_ShouldSetNothing() throws {
    let (camera, mockDevice, _) = createCamera()
    mockDevice.isFocusModeSupportedStub = { mode in
      mode == .continuousAutoFocus
    }

    // Don't expect any setFocus.
    mockDevice.setFocusModeStub = { _ in
      XCTFail("Unexpected call to setFocusMode")
    }

    try camera.setFocusMode(.locked)
  }

  func testSetFocusPointWithResult_SetsFocusPointOfInterest() {
    let (camera, mockDevice, mockDeviceOrientationProvider) = createCamera()
    // UI is currently in landscape left orientation.
    mockDeviceOrientationProvider.orientationStub = { .landscapeLeft }
    // Focus point of interest is supported.
    mockDevice.isFocusPointOfInterestSupported = true

    var setFocusPointOfInterestCalled = false
    mockDevice.setFocusPointOfInterestStub = { point in
      if point == CGPoint(x: 1.0, y: 1.0) {
        setFocusPointOfInterestCalled = true
      }
    }

    camera.setFocusPoint(PlatformPoint(x: 1, y: 1)) {
      result in
      let _ = self.assertSuccess(result)
    }

    XCTAssertTrue(setFocusPointOfInterestCalled)
  }

  func testSetFocusPoint_WhenNotSupported_ReturnsError() {
    let (camera, mockDevice, mockDeviceOrientationProvider) = createCamera()
    // UI is currently in landscape left orientation.
    mockDeviceOrientationProvider.orientationStub = { .landscapeLeft }
    // Focus point of interest is not supported.
    mockDevice.isFocusPointOfInterestSupported = false

    let expectation = self.expectation(description: "Completion with error")

    camera.setFocusPoint(PlatformPoint(x: 1, y: 1)) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setFocusPointFailed")
        XCTAssertEqual(error.message, "Device does not have focus point capabilities")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30, handler: nil)
  }

  func testSetFocusMode_throws_ifLockForConfigurationFails() {
    let (camera, mockDevice, _) = createCamera()
    mockDevice.isFocusModeSupportedStub = { _ in true }
    mockDevice.lockForConfigurationStub = { throw self.lockError }
    mockDevice.setFocusModeStub = { _ in
      XCTFail("Focus mode must not be set without a configuration lock")
    }

    XCTAssertThrowsError(try camera.setFocusMode(.auto)) { error in
      XCTAssertEqual((error as NSError).code, 123)
    }
  }

  func testSetFocusPoint_returnsError_ifLockForConfigurationFails() {
    let (camera, mockDevice, _) = createCamera()
    mockDevice.isFocusPointOfInterestSupported = true
    mockDevice.lockForConfigurationStub = { throw self.lockError }
    mockDevice.setFocusPointOfInterestStub = { _ in
      XCTFail("Focus point must not be set without a configuration lock")
    }

    let expectation = expectation(description: "Completion called")
    camera.setFocusPoint(PlatformPoint(x: 1, y: 1)) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "Error 123")
        XCTAssertEqual(error.message, "Mock lock error")
      default:
        XCTFail("Expected PigeonError")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30, handler: nil)
  }

  func testSetFocusMode_keepsPreviousMode_ifLockForConfigurationFails() {
    let (camera, mockDevice, _) = createCamera()
    mockDevice.isFocusPointOfInterestSupported = true
    mockDevice.isFocusModeSupportedStub = { _ in true }

    mockDevice.lockForConfigurationStub = { throw self.lockError }
    XCTAssertThrowsError(try camera.setFocusMode(.locked))

    // Setting the focus point re-applies the stored focus mode, which must still
    // be the default auto mode rather than the mode that failed to apply.
    mockDevice.lockForConfigurationStub = nil
    var appliedMode: AVCaptureDevice.FocusMode?
    mockDevice.setFocusModeStub = { mode in appliedMode = mode }

    let expectation = expectation(description: "Completion called")
    camera.setFocusPoint(nil) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }
    waitForExpectations(timeout: 30, handler: nil)

    XCTAssertEqual(appliedMode, .continuousAutoFocus)
  }
}
