// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import XCTest

@testable import camera_avfoundation

final class CameraSetFlashModeTests: XCTestCase {
  private let lockError = NSError(
    domain: "test", code: 123, userInfo: [NSLocalizedDescriptionKey: "Mock lock error"])
  private func createCamera() -> (Camera, MockCaptureDevice, MockCapturePhotoOutput) {
    let mockDevice = MockCaptureDevice()
    let mockCapturePhotoOutput = MockCapturePhotoOutput()

    let configuration = CameraTestUtils.createTestCameraConfiguration()
    configuration.videoCaptureDeviceFactory = { _ in mockDevice }
    let camera = CameraTestUtils.createTestCamera(configuration)
    camera.capturePhotoOutput = mockCapturePhotoOutput

    return (camera, mockDevice, mockCapturePhotoOutput)
  }

  func testSetFlashModeWithTorchMode_setsTrochModeOn() {
    let (camera, mockDevice, _) = createCamera()

    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = true

    var setTorchModeCalled = false
    mockDevice.setTorchModeStub = { torchMode in
      XCTAssertEqual(torchMode, .on)
      setTorchModeCalled = true
    }

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.torch) {
      result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertTrue(setTorchModeCalled)
  }

  func testSetFlashModeWithTorchMode_returnError_ifHasNoTorch() {
    let (camera, mockDevice, _) = createCamera()

    mockDevice.hasTorch = false

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.torch) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setFlashModeFailed")
        XCTAssertEqual(error.message, "Device does not support torch mode")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetFlashModeWithTorchMode_returnError_ifTorchIsNotAvailable() {
    let (camera, mockDevice, _) = createCamera()

    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = false

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.torch) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setFlashModeFailed")
        XCTAssertEqual(error.message, "Torch mode is currently not available")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetFlashModeWithNonTorchMode_setsTrochModeOff_ifTorchModeIsEnabled() {
    let (camera, mockDevice, mockCapturePhotoOutput) = createCamera()

    mockCapturePhotoOutput.supportedFlashModes = [.auto]

    mockDevice.hasFlash = true
    // Torch mode is enabled
    mockDevice.getTorchModeStub = { .on }

    var setTorchModeCalled = false
    mockDevice.setTorchModeStub = { torchMode in
      XCTAssertEqual(torchMode, .off)
      setTorchModeCalled = true
    }

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.auto) {
      result in
      switch result {
      case .success:
        break
      case .failure:
        XCTFail("Unexpected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)

    XCTAssertTrue(setTorchModeCalled)
  }

  func testSetFlashModeWithNonTorchMode_returnError_ifHasNoFlash() {
    let (camera, mockDevice, _) = createCamera()

    mockDevice.hasFlash = false

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.auto) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setFlashModeFailed")
        XCTAssertEqual(error.message, "Device does not have flash capabilities")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetFlashModeWithNonTorchMode_returnError_ifModeIsNotSupported() {
    let (camera, mockDevice, mockCapturePhotoOutput) = createCamera()

    // No flash modes are supported
    mockCapturePhotoOutput.supportedFlashModes = []

    mockDevice.hasFlash = true

    let expectation = expectation(description: "Call completed")

    camera.setFlashMode(.auto) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "setFlashModeFailed")
        XCTAssertEqual(error.message, "Device does not support this specific flash mode")
      default:
        XCTFail("Expected failure")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetFlashModeWithTorchMode_returnsError_ifLockForConfigurationFails() {
    let (camera, mockDevice, _) = createCamera()
    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = true
    mockDevice.lockForConfigurationStub = { throw self.lockError }
    mockDevice.setTorchModeStub = { _ in
      XCTFail("Torch mode must not be set without a configuration lock")
    }

    let expectation = expectation(description: "Call completed")
    camera.setFlashMode(.torch) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "Error 123")
      default:
        XCTFail("Expected PigeonError")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }

  func testSetFlashModeWithNonTorchMode_returnsError_ifLockForConfigurationFails() {
    let (camera, mockDevice, mockCapturePhotoOutput) = createCamera()
    mockCapturePhotoOutput.supportedFlashModes = [.auto]
    mockDevice.hasFlash = true
    mockDevice.getTorchModeStub = { .on }
    mockDevice.lockForConfigurationStub = { throw self.lockError }
    mockDevice.setTorchModeStub = { _ in
      XCTFail("Torch mode must not be set without a configuration lock")
    }

    let expectation = expectation(description: "Call completed")
    camera.setFlashMode(.auto) { result in
      switch result {
      case .failure(let error as PigeonError):
        XCTAssertEqual(error.code, "Error 123")
      default:
        XCTFail("Expected PigeonError")
      }
      expectation.fulfill()
    }

    waitForExpectations(timeout: 30)
  }
}
