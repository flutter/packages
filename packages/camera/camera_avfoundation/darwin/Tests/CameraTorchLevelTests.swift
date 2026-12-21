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

  /// Turns on torch flash mode on the given camera and leaves it on.
  private func enableTorch(_ camera: Camera, mockDevice: MockCaptureDevice) {
    mockDevice.hasTorch = true
    mockDevice.isTorchAvailable = true

    let expectation = expectation(description: "setFlashMode completed")
    camera.setFlashMode(.torch) { result in
      let _ = self.assertSuccess(result)
      expectation.fulfill()
    }
    waitForExpectations(timeout: 30)
    mockDevice.getTorchModeStub = { .on }
  }

  private func setTorchLevel(_ camera: Camera, _ level: CGFloat) -> Result<Void, any Error> {
    var result: Result<Void, any Error>?
    let expectation = expectation(description: "setTorchLevel completed")
    camera.setTorchLevel(level) { setResult in
      result = setResult
      expectation.fulfill()
    }
    waitForExpectations(timeout: 30)
    return result!
  }

  private func assertTorchLevelFailure(
    _ result: Result<Void, any Error>, message: String, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    switch result {
    case .failure(let error as PigeonError):
      XCTAssertEqual(error.code, "setTorchLevelFailed", file: file, line: line)
      XCTAssertEqual(error.message, message, file: file, line: line)
    default:
      XCTFail("Expected a setTorchLevelFailed error", file: file, line: line)
    }
  }

  func testIsTorchLevelSupported_matchesHasTorch() {
    let (camera, mockDevice) = createCamera()

    mockDevice.hasTorch = true
    XCTAssertTrue(camera.isTorchLevelSupported)

    mockDevice.hasTorch = false
    XCTAssertFalse(camera.isTorchLevelSupported)
  }

  func testCurrentTorchLevel_defaultsToOne() {
    let (camera, _) = createCamera()

    XCTAssertEqual(camera.currentTorchLevel, 1.0)
  }

  func testSetFlashModeTorch_turnsTorchOn_withoutALevel_byDefault() {
    let (camera, mockDevice) = createCamera()
    var setTorchModeOnLevelCalled = false
    mockDevice.setTorchModeOnLevelStub = { _ in setTorchModeOnLevelCalled = true }
    var torchModeSet: AVCaptureDevice.TorchMode?
    mockDevice.setTorchModeStub = { mode in torchModeSet = mode }

    enableTorch(camera, mockDevice: mockDevice)

    XCTAssertFalse(setTorchModeOnLevelCalled)
    XCTAssertEqual(torchModeSet, .on)
  }

  func testSetFlashModeTorch_fallsBackToTorchModeOn_whenTheLevelIsUnavailable() {
    let (camera, mockDevice) = createCamera()
    mockDevice.hasTorch = true
    let _ = assertSuccess(setTorchLevel(camera, 0.5))
    mockDevice.setTorchModeOnLevelStub = { _ in
      throw NSError(domain: AVFoundationErrorDomain, code: AVError.torchLevelUnavailable.rawValue)
    }
    var torchModeSet: AVCaptureDevice.TorchMode?
    mockDevice.setTorchModeStub = { mode in torchModeSet = mode }

    enableTorch(camera, mockDevice: mockDevice)

    XCTAssertEqual(torchModeSet, .on)
  }

  func testSetTorchLevel_appliesTheLevel_whenTorchIsActive() {
    let (camera, mockDevice) = createCamera()
    enableTorch(camera, mockDevice: mockDevice)
    var appliedLevel: Float?
    mockDevice.setTorchModeOnLevelStub = { level in appliedLevel = level }

    let _ = assertSuccess(setTorchLevel(camera, 0.25))

    XCTAssertEqual(appliedLevel, 0.25)
    XCTAssertEqual(camera.currentTorchLevel, 0.25)
  }

  func testSetTorchLevel_isUsedTheNextTimeTorchModeIsTurnedOn() {
    let (camera, mockDevice) = createCamera()
    mockDevice.hasTorch = true
    var appliedLevel: Float?
    mockDevice.setTorchModeOnLevelStub = { level in appliedLevel = level }

    let _ = assertSuccess(setTorchLevel(camera, 0.5))
    XCTAssertNil(appliedLevel)

    enableTorch(camera, mockDevice: mockDevice)

    XCTAssertEqual(appliedLevel, 0.5)
  }

  func testSetTorchLevel_returnsError_forALevelOutOfRange() {
    let (camera, mockDevice) = createCamera()
    enableTorch(camera, mockDevice: mockDevice)
    var setTorchModeOnLevelCalled = false
    mockDevice.setTorchModeOnLevelStub = { _ in setTorchModeOnLevelCalled = true }

    for level: CGFloat in [0.0, -0.5, 1.5] {
      assertTorchLevelFailure(
        setTorchLevel(camera, level),
        message: "Torch level must be greater than 0.0 and at most 1.0")
    }

    XCTAssertFalse(setTorchModeOnLevelCalled)
    XCTAssertEqual(camera.currentTorchLevel, 1.0)
  }

  func testSetTorchLevel_returnsError_ifTheDeviceHasNoTorch() {
    let (camera, mockDevice) = createCamera()
    mockDevice.hasTorch = false

    assertTorchLevelFailure(
      setTorchLevel(camera, 0.5), message: "Device does not support torch mode")
  }

  func testSetTorchLevel_returnsError_ifTorchIsNotAvailable() {
    let (camera, mockDevice) = createCamera()
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.isTorchAvailable = false

    assertTorchLevelFailure(
      setTorchLevel(camera, 0.5), message: "Torch mode is currently not available")
  }

  func testSetTorchLevel_returnsError_ifApplyingTheLevelFails() {
    let (camera, mockDevice) = createCamera()
    enableTorch(camera, mockDevice: mockDevice)
    mockDevice.setTorchModeOnLevelStub = { _ in
      throw NSError(
        domain: AVFoundationErrorDomain, code: AVError.torchLevelUnavailable.rawValue,
        userInfo: [NSLocalizedDescriptionKey: "Torch level unavailable"])
    }

    let result = setTorchLevel(camera, 0.5)

    switch result {
    case .failure(let error as PigeonError):
      XCTAssertEqual(error.message, "Torch level unavailable")
    default:
      XCTFail("Expected failure")
    }
  }
}
