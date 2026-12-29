// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import Testing
import UIKit

@testable import camera_avfoundation

struct CameraSetDeviceOrientationTests {
  private func createCamera(
    position: AVCaptureDevice.Position = .back,
    initialVideoRotationAngle: CGFloat = 0
  ) -> (Camera, [MockCaptureConnection]) {
    let configuration = CameraTestUtils.createTestCameraConfiguration()
    (configuration.videoCaptureDeviceFactory("") as? MockCaptureDevice)?.position = position
    let camera = CameraTestUtils.createTestCamera(configuration)

    let mockCapturePhotoOutput = MockCapturePhotoOutput()
    let mockPhotoCaptureConnection = MockCaptureConnection()
    mockPhotoCaptureConnection.isVideoOrientationSupported = true
    mockPhotoCaptureConnection.isVideoRotationAngleSupported = true

    mockCapturePhotoOutput.connectionWithMediaTypeStub = { _ in mockPhotoCaptureConnection }
    camera.capturePhotoOutput = mockCapturePhotoOutput

    let mockCaptureVideoDataOutput = MockCaptureVideoDataOutput()
    let mockVideoCaptureConnection = MockCaptureConnection()
    mockVideoCaptureConnection.isVideoOrientationSupported = true
    mockVideoCaptureConnection.isVideoRotationAngleSupported = true
    mockVideoCaptureConnection.videoRotationAngle = initialVideoRotationAngle

    mockCaptureVideoDataOutput.connectionWithMediaTypeStub = { _ in mockVideoCaptureConnection }
    camera.captureVideoOutput = mockCaptureVideoDataOutput

    return (camera, [mockPhotoCaptureConnection, mockVideoCaptureConnection])
  }

  private func stubOrientationUpdates(
    on connection: MockCaptureConnection,
    _ handler: @escaping (AVCaptureVideoOrientation) -> Void
  ) {
    connection.setVideoOrientationStub = handler
    connection.setVideoRotationAngleStub = { angle in
      switch angle {
      case 0:
        handler(.landscapeRight)
      case 90:
        handler(.portrait)
      case 180:
        handler(.landscapeLeft)
      case 270:
        handler(.portraitUpsideDown)
      default:
        Issue.record("Unexpected video rotation angle: \(angle)")
      }
    }
  }

  @Test func setDeviceOrientation_setsOrientationsOfCaptureConnections() {
    let (camera, mockConnections) = createCamera()
    var setVideoOrientations: [AVCaptureVideoOrientation] = []
    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { setVideoOrientations.append($0) }
    }

    camera.deviceOrientation = .landscapeLeft

    // Device orientation is flipped compared to video orientation. When UIDeviceOrientation
    // is landscape left the video orientation should be landscape right.
    #expect(setVideoOrientations == [.landscapeRight, .landscapeRight])
  }

  @Test
  func setDeviceOrientation_setsLockedOrientationsOfCaptureConnection_ifCaptureOrientationIsLocked()
  {
    let (camera, mockConnections) = createCamera()
    camera.lockCaptureOrientation(PlatformDeviceOrientation.portraitDown)

    var setVideoOrientations: [AVCaptureVideoOrientation] = []
    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { setVideoOrientations.append($0) }
    }

    camera.deviceOrientation = .landscapeLeft

    #expect(setVideoOrientations == [.portraitUpsideDown, .portraitUpsideDown])
  }

  @Test func setDeviceOrientation_doesNotSetOrientations_ifRecordingIsInProgress() {
    let (camera, mockConnections) = createCamera()
    camera.startVideoRecording(completion: { _ in }, messengerForStreaming: nil)

    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { _ in Issue.record() }
    }

    camera.deviceOrientation = .landscapeLeft
  }

  @Test func setDeviceOrientation_doesNotSetOrientations_forDuplicateUpdates() {
    let (camera, mockConnections) = createCamera()
    var setVideoOrientationCallCount = 0
    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { _ in setVideoOrientationCallCount += 1 }
    }

    camera.deviceOrientation = .landscapeRight
    camera.deviceOrientation = .landscapeRight

    #expect(setVideoOrientationCallCount == mockConnections.count)
  }

  @Test func setDeviceOrientation_doesNotSetOrientations_ifNotSupportedByConnection() {
    let (camera, mockConnections) = createCamera()
    for connection in mockConnections {
      connection.isVideoOrientationSupported = false
      connection.isVideoRotationAngleSupported = false
      stubOrientationUpdates(on: connection) { _ in Issue.record() }
    }

    camera.deviceOrientation = .landscapeLeft
  }

  @Test(arguments: [
    (UIDeviceOrientation.portrait, AVCaptureVideoOrientation.portrait),
    (.portraitUpsideDown, .portraitUpsideDown),
    (.landscapeLeft, .landscapeRight),
    (.landscapeRight, .landscapeLeft),
    // Orientations without a video equivalent fall back to portrait.
    (.faceUp, .portrait),
  ])
  func setDeviceOrientation_mapsDeviceOrientationToVideoOrientation(
    deviceOrientation: UIDeviceOrientation, expectedVideoOrientation: AVCaptureVideoOrientation
  ) {
    let (camera, mockConnections) = createCamera()
    // Orientation updates are skipped for unchanged values, so start from a non-matching one.
    camera.deviceOrientation = .unknown
    var setVideoOrientations: [AVCaptureVideoOrientation] = []
    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { setVideoOrientations.append($0) }
    }

    camera.deviceOrientation = deviceOrientation

    #expect(setVideoOrientations == [expectedVideoOrientation, expectedVideoOrientation])
  }

  @Test func unlockCaptureOrientation_restoresDeviceOrientation() {
    let (camera, mockConnections) = createCamera()
    camera.lockCaptureOrientation(PlatformDeviceOrientation.portraitDown)
    camera.deviceOrientation = .landscapeLeft

    var setVideoOrientations: [AVCaptureVideoOrientation] = []
    for connection in mockConnections {
      stubOrientationUpdates(on: connection) { setVideoOrientations.append($0) }
    }

    camera.unlockCaptureOrientation()

    #expect(setVideoOrientations == [.landscapeRight, .landscapeRight])
  }
  @Test(
    arguments: [
      // Back cameras, and front cameras on most iPhones: portrait takes 90 degrees.
      (false, 90, UIDeviceOrientation.portrait, 90),
      (false, 90, .landscapeLeft, 0),
      (false, 90, .portraitUpsideDown, 270),
      (false, 90, .landscapeRight, 180),
      // Front cameras turn the other way, so the landscape angles swap.
      (true, 90, .portrait, 90),
      (true, 90, .landscapeLeft, 180),
      (true, 90, .portraitUpsideDown, 270),
      (true, 90, .landscapeRight, 0),
      // The iPhone 17 Pro front camera's sensor takes 0 degrees for portrait.
      (true, 0, .portrait, 0),
      (true, 0, .landscapeLeft, 90),
      (true, 0, .portraitUpsideDown, 180),
      (true, 0, .landscapeRight, 270),
      // Orientations without a video equivalent fall back to portrait.
      (true, 0, .faceUp, 0),
      (false, 90, .unknown, 90),
    ] as [(Bool, CGFloat, UIDeviceOrientation, CGFloat)])
  func videoRotationAngle_dependsOnTheCamera(
    isFrontFacing: Bool, portraitAngle: CGFloat, deviceOrientation: UIDeviceOrientation,
    expectedAngle: CGFloat
  ) {
    #expect(
      DefaultCamera.videoRotationAngle(
        forDeviceOrientation: deviceOrientation, portraitAngle: portraitAngle,
        isFrontFacing: isFrontFacing) == expectedAngle)
  }

  @Test(arguments: [
    (CGFloat(0), CGFloat(90)),
    (270, 0),
    (90, 180),
    (180, 270),
  ])
  func portraitRotationAngle_isAQuarterTurnFromTheInitialAngle(
    initialAngle: CGFloat, expectedPortraitAngle: CGFloat
  ) {
    #expect(
      DefaultCamera.portraitRotationAngle(forInitialAngle: initialAngle) == expectedPortraitAngle)
  }

  @available(iOS 17.0, *)
  @Test(arguments: [
    (UIDeviceOrientation.portrait, CGFloat(0)),
    (.landscapeLeft, 90),
    (.portraitUpsideDown, 180),
    (.landscapeRight, 270),
  ])
  func setDeviceOrientation_usesTheCamerasInitialAngle_forAFrontCameraWithARotatedSensor(
    deviceOrientation: UIDeviceOrientation, expectedAngle: CGFloat
  ) {
    // Like the iPhone 17 Pro front camera, whose new video connection starts at 270 degrees.
    let (camera, mockConnections) = createCamera(position: .front, initialVideoRotationAngle: 270)
    camera.deviceOrientation = .unknown
    var setAngles: [CGFloat] = []
    for connection in mockConnections {
      connection.setVideoRotationAngleStub = { setAngles.append($0) }
    }

    camera.deviceOrientation = deviceOrientation

    #expect(setAngles == [expectedAngle, expectedAngle])
  }

  @available(iOS 17.0, *)
  @Test func lockCaptureOrientation_usesTheCamerasInitialAngle_forAFrontCameraWithARotatedSensor() {
    let (camera, mockConnections) = createCamera(position: .front, initialVideoRotationAngle: 270)
    var setAngles: [CGFloat] = []
    for connection in mockConnections {
      connection.setVideoRotationAngleStub = { setAngles.append($0) }
    }

    camera.lockCaptureOrientation(PlatformDeviceOrientation.landscapeLeft)

    #expect(setAngles == [90, 90])
  }

  @available(iOS 17.0, *)
  @Test func setDeviceOrientation_readsTheInitialAngleOnlyOnce() {
    let (camera, mockConnections) = createCamera(position: .front, initialVideoRotationAngle: 270)
    var setAngles: [CGFloat] = []
    for connection in mockConnections {
      connection.setVideoRotationAngleStub = { setAngles.append($0) }
    }

    // The first update rotates the connection; later updates must not treat that angle as the
    // camera's initial angle.
    camera.deviceOrientation = .landscapeLeft
    camera.deviceOrientation = .portrait

    #expect(setAngles == [90, 90, 0, 0])
  }

  @available(iOS 17.0, *)
  @Test func setVideoFormat_keepsTheInitialAngle() {
    let (camera, mockConnections) = createCamera(position: .front, initialVideoRotationAngle: 270)
    var setAngles: [CGFloat] = []
    for connection in mockConnections {
      connection.setVideoRotationAngleStub = { setAngles.append($0) }
    }

    // CameraPlugin sets the video format while it initializes the camera, after the connections
    // were first rotated. That writes the video output's settings, which must not make the camera
    // read the rotated angle as its initial angle.
    camera.deviceOrientation = .landscapeLeft
    camera.videoFormat = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    camera.deviceOrientation = .portrait

    #expect(setAngles == [90, 90, 0, 0])
  }

  @available(iOS 17.0, *)
  @Test func rotateNewVideoConnection_mapsTheOrientationForTheNewCamera() {
    // Switching to a front camera with a rotated sensor while the old camera was rotated for
    // landscape left: the new connection needs the front camera's angle, not the old one.
    let (camera, _) = createCamera(position: .front, initialVideoRotationAngle: 0)
    camera.lockCaptureOrientation(PlatformDeviceOrientation.landscapeLeft)
    let newConnection = MockCaptureConnection()
    newConnection.isVideoRotationAngleSupported = true
    newConnection.videoRotationAngle = 270

    (camera as? DefaultCamera)?.rotateNewVideoConnection(newConnection)

    #expect(newConnection.videoRotationAngle == 90)
  }
}
