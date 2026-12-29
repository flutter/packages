// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import Testing
import UIKit

@testable import camera_avfoundation

struct CameraSetDeviceOrientationTests {
  private func createCamera() -> (Camera, [MockCaptureConnection]) {
    let camera = CameraTestUtils.createTestCamera()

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

  private func createCameraForCapture(physicalOrientation: UIDeviceOrientation) -> (
    camera: DefaultCamera, photoConnection: MockCaptureConnection,
    videoConnection: MockCaptureConnection, captureSessionQueue: DispatchQueue,
    mediaSettingsWrapper: RecordingMediaSettingsAVWrapper
  ) {
    let captureSessionQueue = DispatchQueue(label: "capture_session_queue")
    captureSessionQueue.setSpecific(
      key: captureSessionQueueSpecificKey, value: captureSessionQueueSpecificValue)
    let configuration = CameraTestUtils.createTestCameraConfiguration()
    configuration.captureSessionQueue = captureSessionQueue
    let mockDeviceOrientationProvider = MockDeviceOrientationProvider()
    mockDeviceOrientationProvider.orientationStub = { physicalOrientation }
    configuration.deviceOrientationProvider = mockDeviceOrientationProvider
    let mediaSettingsWrapper = RecordingMediaSettingsAVWrapper()
    configuration.mediaSettingsWrapper = mediaSettingsWrapper
    let camera = CameraTestUtils.createTestCamera(configuration)

    let mockCapturePhotoOutput = MockCapturePhotoOutput()
    let photoConnection = MockCaptureConnection()
    photoConnection.isVideoOrientationSupported = true
    photoConnection.isVideoRotationAngleSupported = true
    mockCapturePhotoOutput.connectionWithMediaTypeStub = { _ in photoConnection }
    camera.capturePhotoOutput = mockCapturePhotoOutput

    let mockCaptureVideoDataOutput = MockCaptureVideoDataOutput()
    let videoConnection = MockCaptureConnection()
    videoConnection.isVideoOrientationSupported = true
    videoConnection.isVideoRotationAngleSupported = true
    mockCaptureVideoDataOutput.connectionWithMediaTypeStub = { _ in videoConnection }
    camera.captureVideoOutput = mockCaptureVideoDataOutput

    return (camera, photoConnection, videoConnection, captureSessionQueue, mediaSettingsWrapper)
  }

  /// Returns the photo connection orientation in effect when the photo is captured.
  private func captureOrientation(
    of camera: DefaultCamera, photoConnection: MockCaptureConnection,
    captureSessionQueue: DispatchQueue
  ) -> AVCaptureVideoOrientation? {
    var currentOrientation: AVCaptureVideoOrientation?
    stubOrientationUpdates(on: photoConnection) { currentOrientation = $0 }
    var orientationAtCapture: AVCaptureVideoOrientation?
    (camera.capturePhotoOutput as! MockCapturePhotoOutput).capturePhotoWithSettingsStub = {
      _, _ in
      orientationAtCapture = currentOrientation
    }
    captureSessionQueue.sync {
      camera.captureToFile { _ in }
    }
    return orientationAtCapture
  }

  @Test func captureToFile_capturesInPhysicalOrientation() {
    let (camera, photoConnection, _, captureSessionQueue, _) = createCameraForCapture(
      physicalOrientation: .landscapeLeft)
    camera.deviceOrientation = .portrait

    #expect(
      captureOrientation(
        of: camera, photoConnection: photoConnection, captureSessionQueue: captureSessionQueue)
        == .landscapeRight)
  }

  @Test func captureToFile_capturesInLockedOrientation_ifCaptureOrientationIsLocked() {
    let (camera, photoConnection, _, captureSessionQueue, _) = createCameraForCapture(
      physicalOrientation: .landscapeLeft)
    camera.lockCaptureOrientation(PlatformDeviceOrientation.portraitDown)

    #expect(
      captureOrientation(
        of: camera, photoConnection: photoConnection, captureSessionQueue: captureSessionQueue)
        == .portraitUpsideDown)
  }

  @Test func captureToFile_capturesInDeviceOrientation_ifPhysicalOrientationIsUnknown() {
    let (camera, photoConnection, _, captureSessionQueue, _) = createCameraForCapture(
      physicalOrientation: .unknown)
    camera.deviceOrientation = .landscapeRight

    #expect(
      captureOrientation(
        of: camera, photoConnection: photoConnection, captureSessionQueue: captureSessionQueue)
        == .landscapeLeft)
  }

  private func expectTransform(_ transform: CGAffineTransform, rotatedBy degrees: CGFloat) {
    let expected = CGAffineTransform(rotationAngle: degrees * .pi / 180)
    #expect(abs(transform.a - expected.a) < 1e-9)
    #expect(abs(transform.b - expected.b) < 1e-9)
    #expect(abs(transform.c - expected.c) < 1e-9)
    #expect(abs(transform.d - expected.d) < 1e-9)
  }

  @Test func startVideoRecording_rotatesRecordingToPhysicalOrientation() {
    let (camera, _, _, _, mediaSettingsWrapper) = createCameraForCapture(
      physicalOrientation: .landscapeLeft)
    camera.deviceOrientation = .portrait

    camera.startVideoRecording(completion: { _ in }, messengerForStreaming: nil)

    expectTransform(mediaSettingsWrapper.videoInput.transform, rotatedBy: -90)
  }

  @Test func startVideoRecording_rotatesMirroredRecordingTheOtherWay() {
    let (camera, _, videoConnection, _, mediaSettingsWrapper) = createCameraForCapture(
      physicalOrientation: .landscapeLeft)
    videoConnection.isVideoMirrored = true
    camera.deviceOrientation = .portrait

    camera.startVideoRecording(completion: { _ in }, messengerForStreaming: nil)

    expectTransform(mediaSettingsWrapper.videoInput.transform, rotatedBy: 90)
  }

  @Test func startVideoRecording_doesNotRotateRecording_ifCaptureOrientationIsLocked() {
    let (camera, _, _, _, mediaSettingsWrapper) = createCameraForCapture(
      physicalOrientation: .landscapeLeft)
    camera.lockCaptureOrientation(PlatformDeviceOrientation.portraitUp)

    camera.startVideoRecording(completion: { _ in }, messengerForStreaming: nil)

    #expect(mediaSettingsWrapper.videoInput.transform == .identity)
  }

  @Test(arguments: [
    (0.0, -1.0, 0.0, UIDeviceOrientation.portrait),
    (0.0, 1.0, 0.0, .portraitUpsideDown),
    (-1.0, 0.0, 0.0, .landscapeLeft),
    (1.0, 0.0, 0.0, .landscapeRight),
    (-0.6, -0.3, 0.2, .landscapeLeft),
    (0.1, -0.2, -0.9, .unknown),
  ])
  func defaultDeviceOrientationProvider_mapsGravityToOrientation(
    x: Double, y: Double, z: Double, expected: UIDeviceOrientation
  ) {
    #expect(DefaultDeviceOrientationProvider.orientation(forGravityX: x, y: y, z: z) == expected)
  }
}

/// Keeps the video writer input so that tests can inspect it.
final class RecordingMediaSettingsAVWrapper: FLTCamMediaSettingsAVWrapper {
  let videoInput = MockAssetWriterInput()

  override func assetWriterVideoInput(withOutputSettings outputSettings: [String: Any]?)
    -> AssetWriterInput
  {
    return videoInput
  }

  override func assetWriterAudioInput(withOutputSettings outputSettings: [String: Any]?)
    -> AssetWriterInput
  {
    return MockAssetWriterInput()
  }

  override func addInput(_ writerInput: AssetWriterInput, to writer: AssetWriter) {}

  override func recommendedVideoSettingsForAssetWriter(
    withFileType fileType: AVFileType, for output: CaptureVideoDataOutput
  ) -> [String: Any]? {
    return [:]
  }
}
