// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import XCTest

@testable import camera_avfoundation

final class CameraTorchLevelTests: XCTestCase {
  private func createCamera() -> (Camera, MockCaptureDevice) {
    let mockDevice = MockCaptureDevice()

    let configuration = CameraTestUtils.createTestCameraConfiguration()
    configuration.videoCaptureDeviceFactory = { _ in mockDevice }
    let camera = CameraTestUtils.createTestCamera(configuration)

    return (camera, mockDevice)
  }

  /// Enables torch flash mode on the given camera, leaving it active.
  private func enableTorch(_ camera: Camera, mockDevice: MockCaptureDevice) {
    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = true

    let expectation = expectation(description: "setFlashMode completed")
    camera.setFlashMode(.torch) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }
    waitForExpectations(timeout: 30)
  }

  func testMaximumAvailableTorchLevel_returnsDeviceLevel_whenTorchSupported() {
    let (camera, mockDevice) = createCamera()

    mockDevice.hasTorch = true
    mockDevice.maxAvailableTorchLevel = 3.0

    XCTAssertEqual(camera.maximumAvailableTorchLevel, 3.0)
  }

  func testMaximumAvailableTorchLevel_returnsOne_whenTorchNotSupported() {
    let (camera, mockDevice) = createCamera()

    mockDevice.hasTorch = false
    mockDevice.maxAvailableTorchLevel = 3.0

    XCTAssertEqual(camera.maximumAvailableTorchLevel, 1.0)
  }

  func testCurrentTorchLevel_defaultsToOne() {
    let (camera, _) = createCamera()

    XCTAssertEqual(camera.currentTorchLevel, 1.0)
  }

  func testSetTorchLevel_appliesLevel_whenTorchIsActive() {
    let (camera, mockDevice) = createCamera()

    mockDevice.maxAvailableTorchLevel = 4.0
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.getTorchModeStub = { .on }

    var appliedLevel: Float?
    mockDevice.setTorchModeOnWithLevelStub = { level in
      appliedLevel = level
    }

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(3.0) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertEqual(appliedLevel, 3.0)
    XCTAssertEqual(camera.currentTorchLevel, 3.0)
  }

  func testSetTorchLevel_clampsToMaximumAvailableLevel() {
    let (camera, mockDevice) = createCamera()

    mockDevice.maxAvailableTorchLevel = 3.0
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.getTorchModeStub = { .on }

    var appliedLevel: Float?
    mockDevice.setTorchModeOnWithLevelStub = { level in
      appliedLevel = level
    }

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(10.0) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertEqual(appliedLevel, 3.0)
    XCTAssertEqual(camera.currentTorchLevel, 3.0)
  }

  func testSetTorchLevel_clampsToOne() {
    let (camera, mockDevice) = createCamera()

    mockDevice.maxAvailableTorchLevel = 4.0
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.getTorchModeStub = { .on }

    var appliedLevel: Float?
    mockDevice.setTorchModeOnWithLevelStub = { level in
      appliedLevel = level
    }

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(0.5) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertEqual(appliedLevel, 1.0)
    XCTAssertEqual(camera.currentTorchLevel, 1.0)
  }

  func testSetTorchLevel_defersApplication_whenTorchIsNotActive() {
    let (camera, mockDevice) = createCamera()

    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = true
    mockDevice.maxAvailableTorchLevel = 4.0

    var appliedLevel: Float?
    mockDevice.setTorchModeOnWithLevelStub = { level in
      appliedLevel = level
    }

    let setTorchLevelExpectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(2.0) { result in
      let _ = self.assertSuccess(result)
      setTorchLevelExpectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    // The level is stored but not sent to the device while torch is off.
    XCTAssertNil(appliedLevel)
    XCTAssertEqual(camera.currentTorchLevel, 2.0)

    // Enabling torch mode applies the stored level.
    let setFlashModeExpectation = expectation(description: "setFlashMode completed")
    camera.setFlashMode(.torch) { result in
      let _ = self.assertSuccess(result)
      setFlashModeExpectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertEqual(appliedLevel, 2.0)
  }

  func testSetTorchLevel_returnError_ifHasNoTorch() {
    let (camera, mockDevice) = createCamera()

    mockDevice.hasTorch = false

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(2.0) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setTorchLevelFailed")
        XCTAssertEqual(error.message, "Device does not support torch mode")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetTorchLevel_returnError_ifTorchIsNotAvailable() {
    let (camera, mockDevice) = createCamera()

    mockDevice.maxAvailableTorchLevel = 4.0
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.getTorchModeStub = { .on }
    mockDevice.isTorchAvailable = false

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(2.0) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setTorchLevelFailed")
        XCTAssertEqual(error.message, "Torch mode is currently not available")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetTorchLevel_returnError_ifApplyingLevelFails() {
    let (camera, mockDevice) = createCamera()

    mockDevice.maxAvailableTorchLevel = 4.0
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.getTorchModeStub = { .on }

    mockDevice.setTorchModeOnWithLevelStub = { _ in
      throw PigeonError(code: "error", message: "error", details: nil)
    }

    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(2.0) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setTorchLevelFailed")
        XCTAssertEqual(error.message, "Failed to set torch level")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }
}
