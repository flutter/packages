// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import CoreMotion
import Flutter

/// A class that manages camera's state and performs camera operations.
protocol Camera: FlutterTexture, AVCaptureVideoDataOutputSampleBufferDelegate,
  AVCaptureAudioDataOutputSampleBufferDelegate
{
  /// The API instance used to communicate with the Dart side of the plugin.
  /// Once initially set, this should only ever be accessed on the main thread.
  var dartAPI: CameraEventApi? { get set }

  var onFrameAvailable: (() -> Void)? { get set }

  /// Format used for video and image streaming.
  var videoFormat: FourCharCode { get set }

  var isPreviewPaused: Bool { get }
  var isStreamingImages: Bool { get }

  var deviceOrientation: UIDeviceOrientation { get set }

  var minimumAvailableZoomFactor: CGFloat { get }
  var maximumAvailableZoomFactor: CGFloat { get }
  var minimumExposureOffset: CGFloat { get }
  var maximumExposureOffset: CGFloat { get }

  /// The maximum supported torch strength level, or 1.0 when the device only
  /// supports the default torch strength.
  var maximumAvailableTorchLevel: CGFloat { get }

  /// The currently configured torch strength level, applied while the flash
  /// mode is torch. 1.0 corresponds to the default torch strength.
  var currentTorchLevel: CGFloat { get }

  func setUpCaptureSessionForAudioIfNeeded()

  /// Informs the Dart side of the plugin of the current camera state and capabilities.
  func reportInitializationState()

  /// Acknowledges the receipt of one image stream frame.
  ///
  /// This should be called each time a frame is received. Failing to call it may
  /// cause later frames to be dropped instead of streamed.
  func receivedImageStreamData()

  func start()
  func stop()

  /// Starts recording a video with an optional streaming messenger.
  /// If the messenger is non-nil then it will be called for each
  /// captured frame, allowing streaming concurrently with recording.
  ///
  /// @param messenger Nullable messenger for capturing each frame.
  func startVideoRecording(
    videoOutputPath: String?,
    completion: @escaping (Result<Void, any Error>) -> Void,
    messengerForStreaming: FlutterBinaryMessenger?
  )
  func pauseVideoRecording()
  func resumeVideoRecording()
  func stopVideoRecording(completion: @escaping (Result<String, any Error>) -> Void)

  func captureToFile(completion: @escaping (Result<String, any Error>) -> Void)

  func lockCaptureOrientation(_ orientation: PlatformDeviceOrientation)
  func unlockCaptureOrientation()

  func setImageFileFormat(_ fileFormat: PlatformImageFileFormat)
  func setJpegImageQuality(_ quality: Int64)

  func isZeroShutterLagSupported() -> Bool
  func setZeroShutterLagEnabled(_ enabled: Bool)

  func setExposureMode(_ mode: PlatformExposureMode)
  func setExposureOffset(_ offset: Double)

  /// Sets the exposure point, in a (0,1) coordinate system.
  ///
  /// If @c point is nil, the exposure point will reset to the center.
  func setExposurePoint(
    _ point: PlatformPoint?,
    withCompletion: @escaping (Result<Void, any Error>) -> Void
  )

  /// Sets FocusMode on the current AVCaptureDevice.
  ///
  /// If the @c focusMode is set to FocusModeAuto the AVCaptureDevice is configured to use
  /// AVCaptureFocusModeContinuousModeAutoFocus when supported, otherwise it is set to
  /// AVCaptureFocusModeAutoFocus. If neither AVCaptureFocusModeContinuousModeAutoFocus nor
  /// AVCaptureFocusModeAutoFocus are supported focus mode will not be set.
  /// If @c focusMode is set to FocusModeLocked the AVCaptureDevice is configured to use
  /// AVCaptureFocusModeAutoFocus. If AVCaptureFocusModeAutoFocus is not supported focus mode will not
  /// be set.
  ///
  /// @param mode The focus mode that should be applied.
  func setFocusMode(_ mode: PlatformFocusMode)

  /// Sets the focus point, in a (0,1) coordinate system.
  ///
  /// If @c point is nil, the focus point will reset to the center.
  func setFocusPoint(
    _ point: PlatformPoint?,
    completion: @escaping (Result<Void, any Error>) -> Void
  )

  func setZoomLevel(_ zoom: CGFloat, withCompletion: @escaping (Result<Void, any Error>) -> Void)

  func setVideoStabilizationMode(
    _ mode: PlatformVideoStabilizationMode,
    withCompletion: @escaping (Result<Void, any Error>) -> Void)

  func isVideoStabilizationModeSupported(_ mode: PlatformVideoStabilizationMode) -> Bool

  func setFlashMode(
    _ mode: PlatformFlashMode,
    withCompletion: @escaping (Result<Void, any Error>) -> Void
  )

  func setTorchLevel(
    _ level: CGFloat,
    withCompletion: @escaping (Result<Void, any Error>) -> Void
  )

  func pausePreview()
  func resumePreview()

  func setDescriptionWhileRecording(
    _ cameraName: String,
    withCompletion: @escaping (Result<Void, any Error>) -> Void
  )

  func startImageStream(
    with: FlutterBinaryMessenger, completion: @escaping (Result<Void, any Error>) -> Void)
  func stopImageStream()

  // Override to make `AVCaptureVideoDataOutputSampleBufferDelegate`/
  // `AVCaptureAudioDataOutputSampleBufferDelegate` method non optional
  override func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  )

  func close()
}

extension Camera {
  func startVideoRecording(
    completion: @escaping (Result<Void, any Error>) -> Void,
    messengerForStreaming messenger: FlutterBinaryMessenger?
  ) {
    self.startVideoRecording(
      videoOutputPath: nil,
      completion: completion,
      messengerForStreaming: messenger
    )
  }
}
