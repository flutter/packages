// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation

#if os(iOS)
  import CoreMotion
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class DefaultCamera: NSObject, Camera {
  var dartAPI: CameraEventApi?
  var onFrameAvailable: (() -> Void)?

  var videoFormat: FourCharCode = kCVPixelFormatType_32BGRA {
    didSet {
      captureVideoOutput.videoSettings = DefaultCamera.videoSettings(for: videoFormat)
    }
  }

  private static func videoSettings(for videoFormat: FourCharCode) -> [String: Any] {
    // Specify IOSurface and Metal compatibility explicitly on both platforms:
    // iOS defaults to these, while macOS renders a black preview without them.
    return [
      kCVPixelBufferPixelFormatTypeKey as String: videoFormat,
      kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
      kCVPixelBufferMetalCompatibilityKey as String: true,
    ]
  }

  private(set) var isPreviewPaused = false

  var minimumAvailableZoomFactor: CGFloat { captureDevice.minAvailableVideoZoomFactor }
  var maximumAvailableZoomFactor: CGFloat { captureDevice.maxAvailableVideoZoomFactor }

  #if os(iOS)
    var minimumExposureOffset: CGFloat { CGFloat(captureDevice.minExposureTargetBias) }
    var maximumExposureOffset: CGFloat { CGFloat(captureDevice.maxExposureTargetBias) }
  #else
    var minimumExposureOffset: CGFloat { 0.0 }
    var maximumExposureOffset: CGFloat { 0.0 }
  #endif

  /// The queue on which `latestPixelBuffer` property is accessed.
  /// To avoid unnecessary contention, do not access `latestPixelBuffer` on the `captureSessionQueue`.
  private let pixelBufferSynchronizationQueue = DispatchQueue(
    label: "io.flutter.camera.pixelBufferSynchronizationQueue")

  /// The queue on which captured photos (not videos) are written to disk.
  /// Videos are written to disk by `videoAdaptor` on an internal queue managed by AVFoundation.
  private let photoIOQueue = DispatchQueue(label: "io.flutter.camera.photoIOQueue")

  /// All DefaultCamera's state access and capture session related operations should be run on this queue.
  private let captureSessionQueue: DispatchQueue

  private let mediaSettings: PlatformMediaSettings
  private var framesPerSecond: Double?
  private let mediaSettingsAVWrapper: FLTCamMediaSettingsAVWrapper

  let videoCaptureSession: CaptureSession
  let audioCaptureSession: CaptureSession

  /// A wrapper for AVCaptureDevice creation to allow for dependency injection in tests.
  private let videoCaptureDeviceFactory: VideoCaptureDeviceFactory
  private let audioCaptureDeviceFactory: AudioCaptureDeviceFactory
  private let captureDeviceInputFactory: CaptureDeviceInputFactory
  private let assetWriterFactory: AssetWriterFactory
  private let inputPixelBufferAdaptorFactory: InputPixelBufferAdaptorFactory

  /// A wrapper for CMVideoFormatDescriptionGetDimensions.
  /// Allows for alternate implementations in tests.
  private let videoDimensionsConverter: VideoDimensionsConverter

  #if os(iOS)
    private let deviceOrientationProvider: DeviceOrientationProvider
    private let motionManager = CMMotionManager()
  #endif

  private(set) var captureDevice: CaptureDevice
  // Setter exposed for tests.
  var captureVideoOutput: CaptureVideoDataOutput
  // Setter exposed for tests.
  var capturePhotoOutput: CapturePhotoOutput
  private var captureVideoInput: CaptureInput

  private var videoWriter: AssetWriter?
  private var videoWriterInput: AssetWriterInput?
  private var audioWriterInput: AssetWriterInput?
  private var assetWriterPixelBufferAdaptor: AssetWriterInputPixelBufferAdaptor?
  private var videoAdaptor: AssetWriterInputPixelBufferAdaptor?

  /// A dictionary to retain all in-progress SavePhotoDelegates. The key of the dictionary is the
  /// AVCapturePhotoSettings's uniqueID for each photo capture operation, and the value is the
  /// SavePhotoDelegate that handles the result of each photo capture operation. Note that photo
  /// capture operations may overlap, so FLTCam has to keep track of multiple delegates in progress,
  /// instead of just a single delegate reference.
  private(set) var inProgressSavePhotoDelegates = [Int64: SavePhotoDelegate]()

  private var imageStreamHandler: ImageStreamHandler?

  private var previewSize: CGSize?
  var deviceOrientation: PlatformDeviceOrientation {
    didSet {
      guard deviceOrientation != oldValue else { return }
      updateOrientation()
    }
  }

  /// Tracks the latest pixel buffer sent from AVFoundation's sample buffer delegate callback.
  /// Used to deliver the latest pixel buffer to the flutter engine via the `copyPixelBuffer` API.
  private var latestPixelBuffer: CVPixelBuffer?

  private var videoRecordingPath: String?
  private(set) var isRecording = false
  private var isRecordingPaused = false
  private var isFirstVideoSample = false
  private var isAudioSetup = false
  /// Time of the end of the last sample.
  private var lastSampleEndTime = CMTime.invalid
  /// Whether the recording is disconnected.
  private var isRecordingDisconnected = false
  /// Represents sum of all pauses/interruptions during recording.
  private var recordingTimeOffset = CMTime.invalid
  /// Output to use for adjusting of recording time offset.
  private var outputForOffsetAdjusting: AVCaptureOutput?
  /// Time of the last appended video sample.
  private var lastAppendedVideoSampleTime = CMTime.invalid

  /// True when images from the camera are being streamed.
  private(set) var isStreamingImages = false

  /// Number of frames currently pending processing.
  private var streamingPendingFramesCount = 0

  /// Maximum number of frames pending processing.
  /// To limit memory consumption, limit the number of frames pending processing.
  /// After some testing, 4 was determined to be the best maximum value.
  /// https://github.com/flutter/plugins/pull/4520#discussion_r766335637
  private var maxStreamingPendingFramesCount = 4

  private var fileFormat = PlatformImageFileFormat.jpeg
  private var imageQuality: Int64 = 100

  /// The zero-shutter-lag state last requested via [setZeroShutterLagEnabled],
  /// if any. Session reconfiguration (e.g. switching cameras) silently resets
  /// `isZeroShutterLagEnabled`, so the requested state is kept here and
  /// reapplied afterwards.
  private var zeroShutterLagRequested: Bool?
  private var lockedCaptureOrientation: PlatformDeviceOrientation?
  private var exposureMode = PlatformExposureMode.auto
  private var focusMode = PlatformFocusMode.auto
  private var flashMode: PlatformFlashMode

  private static func pigeonErrorFromNSError(_ error: NSError) -> PigeonError {
    return PigeonError(
      code: "Error \(error.code)",
      message: error.localizedDescription,
      details: error.domain)
  }

  #if os(iOS)
    private static func createConnection(
      captureDevice: CaptureDevice,
      videoFormat: FourCharCode,
      captureDeviceInputFactory: CaptureDeviceInputFactory
    ) throws -> (CaptureInput, CaptureVideoDataOutput, AVCaptureConnection) {
      // Setup video capture input.
      let captureVideoInput = try captureDeviceInputFactory.deviceInput(with: captureDevice)

      // Setup video capture output.
      let captureVideoOutput = AVCaptureVideoDataOutput()
      captureVideoOutput.videoSettings = videoSettings(for: videoFormat)
      captureVideoOutput.alwaysDiscardsLateVideoFrames = true

      // Setup video capture connection.
      let connection = AVCaptureConnection(
        inputPorts: captureVideoInput.ports,
        output: captureVideoOutput.avOutput)

      if captureDevice.position == .front {
        connection.isVideoMirrored = true
      }

      return (captureVideoInput, captureVideoOutput, connection)
    }
  #else
    private static func createVideoInputAndOutput(
      captureDevice: CaptureDevice,
      videoFormat: FourCharCode,
      captureDeviceInputFactory: CaptureDeviceInputFactory
    ) throws -> (CaptureInput, CaptureVideoDataOutput) {
      // Setup video capture input.
      let captureVideoInput = try captureDeviceInputFactory.deviceInput(with: captureDevice)

      // Setup video capture output.
      let captureVideoOutput = AVCaptureVideoDataOutput()
      captureVideoOutput.videoSettings = videoSettings(for: videoFormat)
      captureVideoOutput.alwaysDiscardsLateVideoFrames = true

      return (captureVideoInput, captureVideoOutput)
    }
  #endif

  init(configuration: CameraConfiguration) throws {
    captureSessionQueue = configuration.captureSessionQueue
    mediaSettings = configuration.mediaSettings
    mediaSettingsAVWrapper = configuration.mediaSettingsWrapper
    videoCaptureSession = configuration.videoCaptureSession
    audioCaptureSession = configuration.audioCaptureSession
    videoCaptureDeviceFactory = configuration.videoCaptureDeviceFactory
    audioCaptureDeviceFactory = configuration.audioCaptureDeviceFactory
    captureDeviceInputFactory = configuration.captureDeviceInputFactory
    assetWriterFactory = configuration.assetWriterFactory
    inputPixelBufferAdaptorFactory = configuration.inputPixelBufferAdaptorFactory
    videoDimensionsConverter = configuration.videoDimensionsConverter
    #if os(iOS)
      deviceOrientationProvider = configuration.deviceOrientationProvider
    #endif

    captureDevice = videoCaptureDeviceFactory(configuration.initialCameraName)
    flashMode = captureDevice.hasFlash ? .auto : .off

    capturePhotoOutput = AVCapturePhotoOutput()

    #if os(iOS)
      videoCaptureSession.automaticallyConfiguresApplicationAudioSession = false
      audioCaptureSession.automaticallyConfiguresApplicationAudioSession = false
    #endif

    deviceOrientation = configuration.orientation

    #if os(iOS)
      let connection: AVCaptureConnection
      (captureVideoInput, captureVideoOutput, connection) = try DefaultCamera.createConnection(
        captureDevice: captureDevice,
        videoFormat: videoFormat,
        captureDeviceInputFactory: configuration.captureDeviceInputFactory)
    #else
      (captureVideoInput, captureVideoOutput) = try DefaultCamera.createVideoInputAndOutput(
        captureDevice: captureDevice,
        videoFormat: videoFormat,
        captureDeviceInputFactory: configuration.captureDeviceInputFactory)
    #endif

    super.init()

    captureVideoOutput.setSampleBufferDelegate(self, queue: captureSessionQueue)

    #if os(macOS)
      // macOS uses automatic session connections because manual connections via
      // addInputWithNoConnections/addOutputWithNoConnections fail with
      // CMIOGraphInitialize (-67397 / -11800) on macOS.
      videoCaptureSession.addInput(captureVideoInput)
      videoCaptureSession.addOutput(captureVideoOutput.avOutput)
      if let videoConnection = captureVideoOutput.connection(with: .video),
        videoConnection.isVideoMirroringSupported,
        captureDevice.position == .front
      {
        videoConnection.isVideoMirrored = true
      }
    #else
      videoCaptureSession.addInputWithNoConnections(captureVideoInput)
      videoCaptureSession.addOutputWithNoConnections(captureVideoOutput.avOutput)
      videoCaptureSession.addConnection(connection)
    #endif

    videoCaptureSession.addOutput(capturePhotoOutput.avOutput)

    #if os(iOS)
      motionManager.startAccelerometerUpdates()
    #endif

    if configuration.mediaSettings.framesPerSecond != nil {
      // The frame rate can be changed only on a locked for configuration device.
      try mediaSettingsAVWrapper.lockDevice(captureDevice)
      defer { mediaSettingsAVWrapper.unlockDevice(captureDevice) }

      mediaSettingsAVWrapper.beginConfiguration(for: videoCaptureSession)
      defer { mediaSettingsAVWrapper.commitConfiguration(for: videoCaptureSession) }

      try setCaptureSessionPreset(mediaSettings.resolutionPreset)

      (captureDevice.flutterActiveFormat, framesPerSecond) = FormatUtils.findBestFormat(
        for: captureDevice,
        mediaSettings: mediaSettings,
        videoDimensionsConverter: videoDimensionsConverter)

      if let framesPerSecond = framesPerSecond {
        // Set frame rate with 1/10 precision allowing non-integral values.
        let fpsNominator = floor(framesPerSecond * 10.0)
        let duration = CMTimeMake(value: 10, timescale: Int32(fpsNominator))

        mediaSettingsAVWrapper.setMinFrameDuration(duration, on: captureDevice)
        mediaSettingsAVWrapper.setMaxFrameDuration(duration, on: captureDevice)
      }
    } else {
      // If the frame rate is not important fall to a less restrictive
      // behavior (no configuration locking).
      try setCaptureSessionPreset(mediaSettings.resolutionPreset)
    }

    updateOrientation()

    // Handle video and audio interruptions and errors. Interruption can happen for example by
    // an incoming call during video recording. Error can happen for example when recording starts
    // during an incoming call.
    // https://github.com/flutter/flutter/issues/151253
    for session in [videoCaptureSession, audioCaptureSession] {
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(captureSessionWasInterrupted),
        name: AVCaptureSession.wasInterruptedNotification,
        object: session)

      NotificationCenter.default.addObserver(
        self,
        selector: #selector(captureSessionRuntimeError),
        name: AVCaptureSession.runtimeErrorNotification,
        object: session)
    }
  }

  @objc private func captureSessionWasInterrupted(notification: NSNotification) {
    isRecordingDisconnected = true
  }

  @objc private func captureSessionRuntimeError(notification: NSNotification) {
    reportErrorMessage(
      "\(String(describing: notification.userInfo?[AVCaptureSessionErrorKey] as? Error))")
  }

  // Possible values for presets are hard-coded in FLT interface having
  // corresponding AVCaptureSessionPreset counterparts.
  // If _resolutionPreset is not supported by camera there is
  // fallback to lower resolution presets.
  // If none can be selected there is error condition.
  private func setCaptureSessionPreset(
    _ resolutionPreset: PlatformResolutionPreset
  ) throws {
    switch resolutionPreset {
    case .max:
      if let bestFormat = highestResolutionFormat(forCaptureDevice: captureDevice) {
        #if os(iOS)
          videoCaptureSession.sessionPreset = .inputPriority
        #endif
        do {
          try captureDevice.lockForConfiguration()
          // Set the best device format found and finish the device configuration.
          captureDevice.flutterActiveFormat = bestFormat
          captureDevice.unlockForConfiguration()
          break
        }
      }
      fallthrough
    case .ultraHigh:
      if videoCaptureSession.canSetSessionPreset(.hd4K3840x2160) {
        videoCaptureSession.sessionPreset = .hd4K3840x2160
        break
      }
      if videoCaptureSession.canSetSessionPreset(.high) {
        videoCaptureSession.sessionPreset = .high
        break
      }
      fallthrough
    case .veryHigh:
      if videoCaptureSession.canSetSessionPreset(.hd1920x1080) {
        videoCaptureSession.sessionPreset = .hd1920x1080
        break
      }
      fallthrough
    case .high:
      if videoCaptureSession.canSetSessionPreset(.hd1280x720) {
        videoCaptureSession.sessionPreset = .hd1280x720
        break
      }
      fallthrough
    case .medium:
      if videoCaptureSession.canSetSessionPreset(.vga640x480) {
        videoCaptureSession.sessionPreset = .vga640x480
        break
      }
      fallthrough
    case .low:
      if videoCaptureSession.canSetSessionPreset(.cif352x288) {
        videoCaptureSession.sessionPreset = .cif352x288
        break
      }
      fallthrough
    default:
      if videoCaptureSession.canSetSessionPreset(.low) {
        videoCaptureSession.sessionPreset = .low
      } else {
        throw NSError(
          domain: NSCocoaErrorDomain,
          code: URLError.unknown.rawValue,
          userInfo: [
            NSLocalizedDescriptionKey: "No capture session available for current capture session."
          ])
      }
    }

    let size = videoDimensionsConverter(captureDevice.flutterActiveFormat)
    previewSize = CGSize(width: CGFloat(size.width), height: CGFloat(size.height))
    audioCaptureSession.sessionPreset = videoCaptureSession.sessionPreset
  }

  /// Finds the highest available non-square resolution in terms of pixel count for the given device.
  /// Preferred are formats with the same subtype as current activeFormat.
  private func highestResolutionFormat(forCaptureDevice captureDevice: CaptureDevice)
    -> CaptureDeviceFormat?
  {
    let preferredSubType = CMFormatDescriptionGetMediaSubType(
      captureDevice.flutterActiveFormat.formatDescription)
    var bestFormat: CaptureDeviceFormat? = nil
    var maxPixelCount: UInt = 0
    var isBestSubTypePreferred = false

    // These formats are compressed and lossy, and unsupported by the Flutter Engine.
    let unsupportedSubTypes: [FourCharCode] = [
      1_651_798_066  // Hex for 'btp2', or kCVPixelFormatType_96VersatileBayerPacked12
    ]

    for format in captureDevice.flutterFormats {
      let subType = CMFormatDescriptionGetMediaSubType(format.formatDescription)

      // Skip formats that will crash the Flutter Engine
      if unsupportedSubTypes.contains(subType) {
        continue
      }

      let resolution = videoDimensionsConverter(format)
      let height = UInt(resolution.height)
      let width = UInt(resolution.width)

      // Guard against 1:1 resolutions provided by the iPhone 17 centre stage sensor.
      if height == width {
        continue
      }

      let pixelCount = height * width
      let isSubTypePreferred = subType == preferredSubType

      if pixelCount > maxPixelCount
        || (pixelCount == maxPixelCount && isSubTypePreferred && !isBestSubTypePreferred)
      {
        bestFormat = format
        maxPixelCount = pixelCount
        isBestSubTypePreferred = isSubTypePreferred
      }
    }
    return bestFormat
  }

  func setUpCaptureSessionForAudioIfNeeded() {
    // Don't setup audio twice or we will lose the audio.
    guard mediaSettings.enableAudio && !isAudioSetup else { return }

    let audioDevice = audioCaptureDeviceFactory()
    do {
      // Create a device input with the device and add it to the session.
      // Setup the audio input.
      let audioInput = try captureDeviceInputFactory.deviceInput(with: audioDevice)

      // Setup the audio output.
      let audioOutput = AVCaptureAudioDataOutput()

      #if os(iOS)
        let block = {
          // Set up options implicit to AVAudioSessionCategoryPlayback to avoid conflicts with other
          // plugins like video_player.
          DefaultCamera.upgradeAudioSessionCategory(
            requestedCategory: .playAndRecord,
            options: [.defaultToSpeaker, .allowBluetoothA2DP, .allowAirPlay]
          )
        }

        if !Thread.isMainThread {
          DispatchQueue.main.sync(execute: block)
        } else {
          block()
        }
      #endif

      if audioCaptureSession.canAddInput(audioInput) {
        audioCaptureSession.addInput(audioInput)

        if audioCaptureSession.canAddOutput(audioOutput) {
          audioCaptureSession.addOutput(audioOutput)
          audioOutput.setSampleBufferDelegate(self, queue: captureSessionQueue)
          isAudioSetup = true
        } else {
          reportErrorMessage("Unable to add Audio input/output to session capture")
          isAudioSetup = false
        }
      }
    } catch let error as NSError {
      reportErrorMessage(error.description)
    }
  }

  #if os(iOS)
    // This function, although slightly modified, is also in video_player_avfoundation (in ObjC).
    // Both need to do the same thing and run on the same thread (for example main thread).
    // Configure application wide audio session manually to prevent overwriting flag
    // MixWithOthers by capture session.
    // Only change category if it is considered an upgrade which means it can only enable
    // ability to play in silent mode or ability to record audio but never disables it,
    // that could affect other plugins which depend on this global state. Only change
    // category or options if there is change to prevent unnecessary lags and silence.
    private static func upgradeAudioSessionCategory(
      requestedCategory: AVAudioSession.Category,
      options: AVAudioSession.CategoryOptions
    ) {
      let playCategories: Set<AVAudioSession.Category> = [.playback, .playAndRecord]
      let recordCategories: Set<AVAudioSession.Category> = [.record, .playAndRecord]
      let requiredCategories: Set<AVAudioSession.Category> = [
        requestedCategory, AVAudioSession.sharedInstance().category,
      ]

      let requiresPlay = !requiredCategories.isDisjoint(with: playCategories)
      let requiresRecord = !requiredCategories.isDisjoint(with: recordCategories)

      var finalCategory = requestedCategory
      if requiresPlay && requiresRecord {
        finalCategory = .playAndRecord
      } else if requiresPlay {
        finalCategory = .playback
      } else if requiresRecord {
        finalCategory = .record
      }

      let finalOptions = AVAudioSession.sharedInstance().categoryOptions.union(options)

      if finalCategory == AVAudioSession.sharedInstance().category
        && finalOptions == AVAudioSession.sharedInstance().categoryOptions
      {
        return
      }

      try? AVAudioSession.sharedInstance().setCategory(finalCategory, options: finalOptions)
    }
  #endif

  func reportInitializationState() {
    // Get all the state on the current thread, not the main thread.
    let state = PlatformCameraState(
      previewSize: PlatformSize(
        // previewSize is set during init, so it will never be nil.
        width: previewSize!.width,
        height: previewSize!.height
      ),
      exposureMode: exposureMode,
      focusMode: focusMode,
      exposurePointSupported: captureDevice.isExposurePointOfInterestSupported,
      focusPointSupported: captureDevice.isFocusPointOfInterestSupported
    )

    ensureToRunOnMainQueue { [weak self] in
      self?.dartAPI?.initialized(initialState: state) { _ in
        // Ignore any errors, as this is just an event broadcast.
      }
    }
  }

  func receivedImageStreamData() {
    streamingPendingFramesCount -= 1
  }

  func start() {
    configureMaxPhotoDimensions()

    videoCaptureSession.startRunning()
    audioCaptureSession.startRunning()
  }

  /// Configures `capturePhotoOutput` to allow capturing at the active format's highest supported
  /// resolution. Must be called whenever `captureDevice` changes, since the active format's
  /// supported dimensions can change with it.
  private func configureMaxPhotoDimensions() {
    if #available(iOS 16.0, macOS 13.0, *) {
      // If the active format reports no supported dimensions, `capturePhotoOutput` keeps
      // AVFoundation's own default rather than being left unconfigured.
      if let maxSupportedDimensions = captureDevice.flutterActiveFormat.supportedMaxPhotoDimensions
        .max(by: { Int64($0.width) * Int64($0.height) < Int64($1.width) * Int64($1.height) })
      {
        capturePhotoOutput.maxPhotoDimensions = maxSupportedDimensions
      }
    } else {
      capturePhotoOutput.isHighResolutionCaptureEnabled = true
    }
  }

  func stop() {
    videoCaptureSession.stopRunning()
    audioCaptureSession.stopRunning()
  }

  func startVideoRecording(
    videoOutputPath: String?,
    completion: @escaping (Result<Void, any Error>) -> Void,
    messengerForStreaming messenger: FlutterBinaryMessenger?
  ) {
    guard !isRecording else {
      completion(
        .failure(
          PigeonError(
            code: "Error",
            message: "Video is already recording",
            details: nil)))
      return
    }

    if let messenger = messenger {
      startImageStream(with: messenger) { [weak self] error in
        self?.setUpVideoRecording(videoOutputPath: videoOutputPath, completion: completion)
      }
      return
    }

    setUpVideoRecording(videoOutputPath: videoOutputPath, completion: completion)
  }

  /// Main logic to setup the video recording.
  private func setUpVideoRecording(
    videoOutputPath: String?, completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    let path: String
    if let videoOutputPath = videoOutputPath {
      do {
        try validateOutputPath(videoOutputPath)
      } catch {
        completion(.failure(error))
        return
      }
      path = videoOutputPath
    } else {
      do {
        path = try getTemporaryFilePath(
          withExtension: "mp4",
          subfolder: "videos",
          prefix: "REC_")
      } catch let error as NSError {
        completion(.failure(DefaultCamera.pigeonErrorFromNSError(error)))
        return
      }
    }
    videoRecordingPath = path

    guard setupWriter(forPath: path) else {
      completion(
        .failure(
          PigeonError(
            code: "IOError",
            message: "Setup Writer Failed",
            details: nil)))
      return
    }

    // startWriting should not be called in didOutputSampleBuffer where it can cause state
    // in which isRecording is true but videoWriter.status is .unknown
    // in stopVideoRecording if it is called after startVideoRecording but before
    // didOutputSampleBuffer had chance to call startWriting and lag at start of video
    // https://github.com/flutter/flutter/issues/132016
    // https://github.com/flutter/flutter/issues/151319
    guard let videoWriter = videoWriter, videoWriter.startWriting() else {
      completion(
        .failure(
          PigeonError(
            code: "IOError",
            message: "AVAssetWriter failed to start writing",
            details: videoWriter?.error?.localizedDescription)))
      return
    }
    isFirstVideoSample = true
    isRecording = true
    isRecordingPaused = false
    isRecordingDisconnected = false
    recordingTimeOffset = CMTime.zero
    outputForOffsetAdjusting = captureVideoOutput.avOutput
    lastAppendedVideoSampleTime = CMTime.negativeInfinity
    completion(.success(()))
  }

  private func validateOutputPath(_ path: String) throws {
    var isDir: ObjCBool = false
    if FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
      throw PigeonError(code: "IOError", message: "Path is a directory: \(path)", details: nil)
    }
    let parentPath = (path as NSString).deletingLastPathComponent
    if !parentPath.isEmpty && !FileManager.default.fileExists(atPath: parentPath) {
      throw PigeonError(
        code: "IOError", message: "Parent directory does not exist: \(parentPath)", details: nil)
    }

    let lowerPath = path.lowercased()
    let validExtensions = [".mp4"]
    if !validExtensions.contains(where: { lowerPath.hasSuffix($0) }) {
      throw PigeonError(
        code: "IOError",
        message: "Invalid video extension. Supported: \(validExtensions.joined(separator: ", "))",
        details: nil)
    }

    // AVAssetWriter will fail to initialize if a file already exists at the destination path.
    // Delete any existing file to ensure consistent behavior with Android (which overwrites
    // automatically) and prevent recording failures when reusing a custom path.
    if FileManager.default.fileExists(atPath: path) {
      try FileManager.default.removeItem(atPath: path)
    }
  }

  private func setupWriter(forPath path: String) -> Bool {
    setUpCaptureSessionForAudioIfNeeded()

    let videoWriter: AssetWriter

    do {
      videoWriter = try assetWriterFactory(URL(fileURLWithPath: path), .mp4)
      self.videoWriter = videoWriter
    } catch let error as NSError {
      reportErrorMessage(error.description)
      return false
    }

    var videoSettings = mediaSettingsAVWrapper.recommendedVideoSettingsForAssetWriter(
      withFileType:
        AVFileType.mp4,
      for: captureVideoOutput
    )
    // recommendedVideoSettingsForAssetWriter copies pixel buffer keys from
    // captureVideoOutput.videoSettings on macOS, which causes AVAssetWriterInput
    // to throw NSInvalidArgumentException.
    videoSettings?.removeValue(forKey: kCVPixelBufferIOSurfacePropertiesKey as String)
    videoSettings?.removeValue(forKey: kCVPixelBufferMetalCompatibilityKey as String)

    if mediaSettings.videoBitrate != nil || framesPerSecond != nil {
      var compressionProperties: [String: Any] = [:]

      if let videoBitrate = mediaSettings.videoBitrate {
        compressionProperties[AVVideoAverageBitRateKey] = Int(videoBitrate)
      }

      if let framesPerSecond = framesPerSecond {
        compressionProperties[AVVideoExpectedSourceFrameRateKey] = framesPerSecond
      }

      videoSettings?[AVVideoCompressionPropertiesKey] = compressionProperties
    }

    let videoWriterInput = mediaSettingsAVWrapper.assetWriterVideoInput(
      withOutputSettings: videoSettings)
    self.videoWriterInput = videoWriterInput

    let sourcePixelBufferAttributes: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: videoFormat
    ]

    videoAdaptor = inputPixelBufferAdaptorFactory(videoWriterInput, sourcePixelBufferAttributes)

    videoWriterInput.expectsMediaDataInRealTime = true

    // Add the audio input
    if mediaSettings.enableAudio {
      var audioChannelLayout = AudioChannelLayout()
      audioChannelLayout.mChannelLayoutTag = kAudioChannelLayoutTag_Mono

      let audioChannelLayoutData = withUnsafeBytes(of: &audioChannelLayout) { Data($0) }

      var audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: 44100.0,
        AVNumberOfChannelsKey: 1,
        AVChannelLayoutKey: audioChannelLayoutData,
      ]

      if let audioBitrate = mediaSettings.audioBitrate {
        audioSettings[AVEncoderBitRateKey] = Int(audioBitrate)
      }

      let newAudioWriterInput = mediaSettingsAVWrapper.assetWriterAudioInput(
        withOutputSettings: audioSettings)
      newAudioWriterInput.expectsMediaDataInRealTime = true
      mediaSettingsAVWrapper.addInput(newAudioWriterInput, to: videoWriter)
      self.audioWriterInput = newAudioWriterInput
    }

    if flashMode == .torch {
      try? captureDevice.lockForConfiguration()
      captureDevice.torchMode = .on
      captureDevice.unlockForConfiguration()
    }

    mediaSettingsAVWrapper.addInput(videoWriterInput, to: videoWriter)

    captureVideoOutput.setSampleBufferDelegate(self, queue: captureSessionQueue)

    return true
  }

  func pauseVideoRecording() {
    isRecordingPaused = true
    isRecordingDisconnected = true
  }

  func resumeVideoRecording() {
    isRecordingPaused = false
  }

  func stopVideoRecording(completion: @escaping (Result<String, any Error>) -> Void) {
    guard isRecording else {
      let error = NSError(
        domain: NSCocoaErrorDomain,
        code: URLError.resourceUnavailable.rawValue,
        userInfo: [NSLocalizedDescriptionKey: "Video is not recording!"]
      )
      completion(.failure(DefaultCamera.pigeonErrorFromNSError(error)))
      return
    }

    isRecording = false

    // When `isRecording` is true `startWriting` was already called so `videoWriter.status`
    // is always either `.writing` or `.failed` and `finishWriting` does not throw exceptions so
    // there is no need to check `videoWriter.status`
    videoWriter?.finishWriting { [weak self] in
      guard let strongSelf = self else { return }

      if strongSelf.videoWriter?.status == .completed {
        strongSelf.updateOrientation()
        completion(.success(strongSelf.videoRecordingPath!))
        strongSelf.videoRecordingPath = nil
      } else {
        completion(
          .failure(
            PigeonError(
              code: "IOError",
              message: "AVAssetWriter could not finish writing!",
              details: nil)))
      }
    }
  }

  func captureToFile(completion: @escaping (Result<String, any Error>) -> Void) {
    var settings = AVCapturePhotoSettings()

    let fileExtension: String

    let isHEVCCodecAvailable = capturePhotoOutput.availablePhotoCodecTypes.contains(
      .hevc)

    if fileFormat == .heif, isHEVCCodecAvailable {
      settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
      fileExtension = "heif"
    } else {
      fileExtension = "jpg"
      if imageQuality < 100 {
        settings = AVCapturePhotoSettings(format: [
          AVVideoCodecKey: AVVideoCodecType.jpeg,
          AVVideoCompressionPropertiesKey: [
            AVVideoQualityKey: CGFloat(imageQuality) / 100.0
          ],
        ])
      }
    }

    if mediaSettings.resolutionPreset == .max {
      if #available(iOS 16.0, macOS 13.0, *) {
        settings.maxPhotoDimensions = capturePhotoOutput.maxPhotoDimensions
      } else {
        settings.isHighResolutionPhotoEnabled = true
      }
    }

    if flashMode != .torch {
      if #available(iOS 13.0, macOS 13.0, *) {
        settings.flashMode = getAVCaptureFlashMode(for: flashMode)
      }
    }

    let path: String
    do {
      path = try getTemporaryFilePath(
        withExtension: fileExtension,
        subfolder: "pictures",
        prefix: "CAP_")
    } catch let error as NSError {
      completion(.failure(DefaultCamera.pigeonErrorFromNSError(error)))
      return
    }

    let savePhotoDelegate = SavePhotoDelegate(
      path: path,
      ioQueue: photoIOQueue,
      completionHandler: { [weak self] path, error in
        guard let strongSelf = self else { return }

        strongSelf.captureSessionQueue.async { [weak self] in
          self?.inProgressSavePhotoDelegates.removeValue(forKey: settings.uniqueID)
        }

        if let error = error {
          completion(.failure(DefaultCamera.pigeonErrorFromNSError(error as NSError)))
        } else {
          assert(path != nil, "Path must not be nil if no error.")
          completion(.success(path!))
        }
      }
    )

    assert(
      DispatchQueue.getSpecific(key: captureSessionQueueSpecificKey)
        == captureSessionQueueSpecificValue,
      "save photo delegate references must be updated on the capture session queue")
    inProgressSavePhotoDelegates[settings.uniqueID] = savePhotoDelegate
    capturePhotoOutput.capturePhoto(with: settings, delegate: savePhotoDelegate)
  }

  private func getTemporaryFilePath(
    withExtension ext: String,
    subfolder: String,
    prefix: String
  ) throws -> String {
    let temporaryDirectory = FileManager.default.temporaryDirectory

    let fileDirectory = temporaryDirectory.appendingPathComponent("camera").appendingPathComponent(
      subfolder)
    let fileName = prefix + UUID().uuidString
    let file = fileDirectory.appendingPathComponent(fileName).appendingPathExtension(ext).path

    let fileManager = FileManager.default
    if !fileManager.fileExists(atPath: fileDirectory.path) {
      try fileManager.createDirectory(
        at: fileDirectory,
        withIntermediateDirectories: true,
        attributes: nil)
    }

    return file
  }

  private func updateOrientation() {
    guard !isRecording else { return }

    let orientation = lockedCaptureOrientation ?? deviceOrientation

    updateOrientation(orientation, forCaptureOutput: capturePhotoOutput)
    updateOrientation(orientation, forCaptureOutput: captureVideoOutput)
  }

  private func updateOrientation(
    _ pigeonOrientation: PlatformDeviceOrientation, forCaptureOutput captureOutput: CaptureOutput
  ) {
    #if os(iOS)
      let orientation = getUIDeviceOrientation(for: pigeonOrientation)
      guard let connection = captureOutput.connection(with: .video) else { return }

      if #available(iOS 17.0, *) {
        let angle = videoRotationAngle(forDeviceOrientation: orientation)
        if connection.isVideoRotationAngleSupported(angle) {
          connection.videoRotationAngle = angle
        }
      } else if connection.isVideoOrientationSupported {
        connection.videoOrientation = videoOrientation(forDeviceOrientation: orientation)
      }
    #endif
  }

  #if os(iOS)
    /// Matches the `AVCaptureVideoOrientation` mapping.
    private func videoRotationAngle(forDeviceOrientation deviceOrientation: UIDeviceOrientation)
      -> CGFloat
    {
      switch deviceOrientation {
      case .portrait:
        return 90
      case .landscapeLeft:
        return 0
      case .landscapeRight:
        return 180
      case .portraitUpsideDown:
        return 270
      default:
        return 90
      }
    }

    private func videoOrientation(forDeviceOrientation deviceOrientation: UIDeviceOrientation)
      -> AVCaptureVideoOrientation
    {
      switch deviceOrientation {
      case .portrait:
        return .portrait
      case .landscapeLeft:
        return .landscapeRight
      case .landscapeRight:
        return .landscapeLeft
      case .portraitUpsideDown:
        return .portraitUpsideDown
      default:
        return .portrait
      }
    }
  #endif

  func lockCaptureOrientation(_ pigeonOrientation: PlatformDeviceOrientation) {
    if lockedCaptureOrientation != pigeonOrientation {
      lockedCaptureOrientation = pigeonOrientation
      updateOrientation()
    }
  }

  func unlockCaptureOrientation() {
    lockedCaptureOrientation = nil
    updateOrientation()
  }

  func setImageFileFormat(_ fileFormat: PlatformImageFileFormat) {
    self.fileFormat = fileFormat
  }

  func setJpegImageQuality(_ quality: Int64) {
    self.imageQuality = quality
  }

  func isZeroShutterLagSupported() -> Bool {
    return capturePhotoOutput.flutterZeroShutterLagSupported
  }

  /// Applies the requested zero-shutter-lag state to the photo output.
  ///
  /// Enabling is guarded on `flutterZeroShutterLagSupported`: setting
  /// `isZeroShutterLagEnabled` to `true` while unsupported throws
  /// `NSInvalidArgumentException`, and the platform interface documents this
  /// setting as best-effort. Changing the value requires a reconfiguration of
  /// the capture pipeline, so the update is wrapped in
  /// `beginConfiguration`/`commitConfiguration`.
  func setZeroShutterLagEnabled(_ enabled: Bool) {
    zeroShutterLagRequested = enabled
    applyZeroShutterLag(enabled)
  }

  private func applyZeroShutterLag(_ enabled: Bool) {
    if enabled && !capturePhotoOutput.flutterZeroShutterLagSupported {
      return
    }
    if capturePhotoOutput.flutterZeroShutterLagEnabled == enabled {
      return
    }
    videoCaptureSession.beginConfiguration()
    capturePhotoOutput.flutterZeroShutterLagEnabled = enabled
    videoCaptureSession.commitConfiguration()
  }

  func setExposureMode(_ mode: PlatformExposureMode) {
    exposureMode = mode
    applyExposureMode()
  }

  private func applyExposureMode() {
    try? captureDevice.lockForConfiguration()
    switch exposureMode {
    case .locked:
      // AVCaptureExposureMode.autoExpose automatically adjusts the exposure one time, and then locks exposure for the device
      if captureDevice.isExposureModeSupported(.autoExpose) {
        captureDevice.exposureMode = .autoExpose
      } else if captureDevice.isExposureModeSupported(.locked) {
        captureDevice.exposureMode = .locked
      }
    case .auto:
      if captureDevice.isExposureModeSupported(.continuousAutoExposure) {
        captureDevice.exposureMode = .continuousAutoExposure
      } else if captureDevice.isExposureModeSupported(.autoExpose) {
        captureDevice.exposureMode = .autoExpose
      }
    @unknown default:
      assertionFailure("Unknown exposure mode")
    }
    captureDevice.unlockForConfiguration()
  }

  func setExposureOffset(_ offset: Double) {
    #if os(iOS)
      try? captureDevice.lockForConfiguration()
      captureDevice.setExposureTargetBias(Float(offset), completionHandler: nil)
      captureDevice.unlockForConfiguration()
    #endif
  }

  func setExposurePoint(
    _ point: PlatformPoint?, withCompletion completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    guard captureDevice.isExposurePointOfInterestSupported else {
      completion(
        .failure(
          PigeonError(
            code: "setExposurePointFailed",
            message: "Device does not have exposure point capabilities",
            details: nil)))
      return
    }

    #if os(iOS)
      let orientation = UIDevice.current.orientation
      try? captureDevice.lockForConfiguration()
      // A nil point resets to the center.
      let exposurePoint = cgPoint(
        for: point ?? PlatformPoint(x: 0.5, y: 0.5), withOrientation: orientation)
      captureDevice.exposurePointOfInterest = exposurePoint
    #else
      try? captureDevice.lockForConfiguration()
      captureDevice.exposurePointOfInterest = CGPoint(
        x: point?.x ?? 0.5,
        y: point?.y ?? 0.5)
    #endif
    captureDevice.unlockForConfiguration()
    // Retrigger auto exposure
    applyExposureMode()
    completion(.success(()))
  }

  func setFocusMode(_ mode: PlatformFocusMode) {
    focusMode = mode
    applyFocusMode()
  }

  func setFocusPoint(
    _ point: PlatformPoint?, completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    guard captureDevice.isFocusPointOfInterestSupported else {
      completion(
        .failure(
          PigeonError(
            code: "setFocusPointFailed",
            message: "Device does not have focus point capabilities",
            details: nil)))
      return
    }

    #if os(iOS)
      let orientation = deviceOrientationProvider.orientation
      try? captureDevice.lockForConfiguration()
      // A nil point resets to the center.
      captureDevice.focusPointOfInterest =
        cgPoint(
          for: point ?? PlatformPoint(x: 0.5, y: 0.5),
          withOrientation: orientation)
    #else
      try? captureDevice.lockForConfiguration()
      captureDevice.focusPointOfInterest = CGPoint(
        x: point?.x ?? 0.5,
        y: point?.y ?? 0.5)
    #endif

    captureDevice.unlockForConfiguration()
    // Retrigger auto focus
    applyFocusMode()
    completion(.success(()))
  }

  private func applyFocusMode() {
    applyFocusMode(focusMode, onDevice: captureDevice)
  }

  private func applyFocusMode(
    _ focusMode: PlatformFocusMode, onDevice captureDevice: CaptureDevice
  ) {
    try? captureDevice.lockForConfiguration()
    switch focusMode {
    case .locked:
      // AVCaptureFocusMode.autoFocus automatically adjusts the focus one time, and then locks focus
      if captureDevice.isFocusModeSupported(.autoFocus) {
        captureDevice.focusMode = .autoFocus
      }
    case .auto:
      if captureDevice.isFocusModeSupported(.continuousAutoFocus) {
        captureDevice.focusMode = .continuousAutoFocus
      } else if captureDevice.isFocusModeSupported(.autoFocus) {
        captureDevice.focusMode = .autoFocus
      }
    @unknown default:
      assertionFailure("Unknown focus mode")
    }
    captureDevice.unlockForConfiguration()
  }

  #if os(iOS)
    private func cgPoint(
      for point: PlatformPoint, withOrientation orientation: UIDeviceOrientation
    )
      -> CGPoint
    {
      var x = point.x
      var y = point.y
      switch orientation {
      case .portrait:  // 90 ccw
        y = 1 - point.x
        x = point.y
      case .portraitUpsideDown:  // 90 cw
        x = 1 - point.y
        y = point.x
      case .landscapeRight:  // 180
        x = 1 - point.x
        y = 1 - point.y
      case .landscapeLeft:
        // No rotation required
        break
      default:
        // No rotation required
        break
      }
      return CGPoint(x: x, y: y)
    }
  #endif

  func setZoomLevel(
    _ zoom: CGFloat, withCompletion completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    if zoom < captureDevice.minAvailableVideoZoomFactor
      || zoom > captureDevice.maxAvailableVideoZoomFactor
    {
      completion(
        .failure(
          PigeonError(
            code: "ZOOM_ERROR",
            message:
              "Zoom level out of bounds (zoom level should be between \(captureDevice.minAvailableVideoZoomFactor) and \(captureDevice.maxAvailableVideoZoomFactor).",
            details: nil)))
      return
    }

    do {
      try captureDevice.lockForConfiguration()
    } catch let error as NSError {
      completion(.failure(DefaultCamera.pigeonErrorFromNSError(error)))
      return
    }

    captureDevice.videoZoomFactor = zoom
    captureDevice.unlockForConfiguration()
    completion(.success(()))
  }

  func setVideoStabilizationMode(
    _ mode: PlatformVideoStabilizationMode,
    withCompletion completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    #if os(iOS)
      let stabilizationMode = getAvCaptureVideoStabilizationMode(mode)

      guard captureDevice.isVideoStabilizationModeSupported(stabilizationMode) else {
        completion(
          .failure(
            PigeonError(
              code: "VIDEO_STABILIZATION_ERROR",
              message: "Unavailable video stabilization mode.",
              details: [
                "requested_mode": stabilizationMode.rawValue
              ]
            ))
        )
        return
      }
      if let connection = captureVideoOutput.connection(with: .video) {
        connection.preferredVideoStabilizationMode = stabilizationMode
      }
      completion(.success(()))
    #else
      completion(
        .failure(
          PigeonError(
            code: "VIDEO_STABILIZATION_ERROR",
            message: "Video stabilization is not supported on macOS.",
            details: nil
          ))
      )
    #endif
  }

  func isVideoStabilizationModeSupported(_ mode: PlatformVideoStabilizationMode) -> Bool {
    #if os(iOS)
      let stabilizationMode = getAvCaptureVideoStabilizationMode(mode)
      return captureDevice.isVideoStabilizationModeSupported(stabilizationMode)
    #else
      return false
    #endif
  }

  func setFlashMode(
    _ mode: PlatformFlashMode,
    withCompletion completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    switch mode {
    case .torch:
      guard captureDevice.hasTorch else {
        completion(
          .failure(
            PigeonError(
              code: "setFlashModeFailed",
              message: "Device does not support torch mode",
              details: nil))
        )
        return
      }
      guard captureDevice.isTorchAvailable else {
        completion(
          .failure(
            PigeonError(
              code: "setFlashModeFailed",
              message: "Torch mode is currently not available",
              details: nil)))
        return
      }
      if captureDevice.torchMode != .on {
        try? captureDevice.lockForConfiguration()
        captureDevice.torchMode = .on
        captureDevice.unlockForConfiguration()
      }
    case .off, .auto, .always:
      guard captureDevice.hasFlash else {
        completion(
          .failure(
            PigeonError(
              code: "setFlashModeFailed",
              message: "Device does not have flash capabilities",
              details: nil)))
        return
      }
      let avFlashMode = getAVCaptureFlashMode(for: mode)
      guard capturePhotoOutput.supportedFlashModes.contains(avFlashMode)
      else {
        completion(
          .failure(
            PigeonError(
              code: "setFlashModeFailed",
              message: "Device does not support this specific flash mode",
              details: nil)))
        return
      }
      if captureDevice.torchMode != .off {
        try? captureDevice.lockForConfiguration()
        captureDevice.torchMode = .off
        captureDevice.unlockForConfiguration()
      }
    @unknown default:
      assertionFailure("Unknown flash mode")
    }

    flashMode = mode
    completion(.success(()))
  }

  func pausePreview() {
    isPreviewPaused = true
  }

  func resumePreview() {
    isPreviewPaused = false
  }

  func setDescriptionWhileRecording(
    _ cameraName: String, withCompletion completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    guard isRecording else {
      completion(
        .failure(
          PigeonError(
            code: "setDescriptionWhileRecordingFailed",
            message: "Device was not recording",
            details: nil)))
      return
    }

    captureDevice = videoCaptureDeviceFactory(cameraName)

    let oldConnection = captureVideoOutput.connection(with: .video)

    // Stop video capture from the old output.
    captureVideoOutput.setSampleBufferDelegate(nil, queue: nil)

    // Remove the old video capture connections.
    videoCaptureSession.beginConfiguration()
    videoCaptureSession.removeInput(captureVideoInput)
    videoCaptureSession.removeOutput(captureVideoOutput.avOutput)

    #if os(iOS)
      let newConnection: AVCaptureConnection
    #endif

    do {
      #if os(iOS)
        (captureVideoInput, captureVideoOutput, newConnection) = try DefaultCamera.createConnection(
          captureDevice: captureDevice,
          videoFormat: videoFormat,
          captureDeviceInputFactory: captureDeviceInputFactory)
      #else
        (captureVideoInput, captureVideoOutput) = try DefaultCamera.createVideoInputAndOutput(
          captureDevice: captureDevice,
          videoFormat: videoFormat,
          captureDeviceInputFactory: captureDeviceInputFactory)
      #endif

      captureVideoOutput.setSampleBufferDelegate(self, queue: captureSessionQueue)
    } catch {
      completion(
        .failure(
          PigeonError(
            code: "VideoError",
            message: "Unable to create video connection",
            details: nil)))
      return
    }

    #if os(iOS)
      // Keep the same orientation the old connections had.
      if let oldConnection = oldConnection {
        if #available(iOS 17.0, *) {
          let angle = oldConnection.videoRotationAngle
          if newConnection.isVideoRotationAngleSupported(angle) {
            newConnection.videoRotationAngle = angle
          }
        } else if newConnection.isVideoOrientationSupported {
          newConnection.videoOrientation = oldConnection.videoOrientation
        }
      }
    #endif

    // Add the new connections to the session.
    if !videoCaptureSession.canAddInput(captureVideoInput) {
      completion(
        .failure(
          PigeonError(
            code: "VideoError",
            message: "Unable to switch video input",
            details: nil)))
    }

    // Do not use addInputWithNoConnections. The session still has the disconnected
    // capturePhotoOutput, and we need to reconnect it to the captureVideoInput.
    videoCaptureSession.addInput(captureVideoInput)

    if !videoCaptureSession.canAddOutput(captureVideoOutput.avOutput) {
      completion(
        .failure(
          PigeonError(
            code: "VideoError",
            message: "Unable to switch video output",
            details: nil)))
    }
    #if os(macOS)
      // See init: manual connections fail with CMIOGraphInitialize on macOS.
      videoCaptureSession.addOutput(captureVideoOutput.avOutput)
      if let videoConnection = captureVideoOutput.connection(with: .video),
        videoConnection.isVideoMirroringSupported,
        captureDevice.position == .front
      {
        videoConnection.isVideoMirrored = true
      }
    #else
      videoCaptureSession.addOutputWithNoConnections(captureVideoOutput.avOutput)

      if !videoCaptureSession.canAddConnection(newConnection) {
        completion(
          .failure(
            PigeonError(
              code: "VideoError",
              message: "Unable to switch video connection",
              details: nil)))
      }
      videoCaptureSession.addConnection(newConnection)
    #endif
    videoCaptureSession.commitConfiguration()

    configureMaxPhotoDimensions()

    // Reconfiguring the session silently resets `isZeroShutterLagEnabled`;
    // reapply the state the caller last requested.
    if let zeroShutterLagRequested = zeroShutterLagRequested {
      applyZeroShutterLag(zeroShutterLagRequested)
    }

    completion(.success(()))
  }

  func startImageStream(
    with messenger: any FlutterBinaryMessenger,
    completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    startImageStream(
      with: messenger,
      imageStreamHandler: DefaultImageStreamHandler(captureSessionQueue: captureSessionQueue),
      completion: completion
    )
  }

  func startImageStream(
    with messenger: FlutterBinaryMessenger,
    imageStreamHandler: ImageStreamHandler,
    completion: @escaping (Result<Void, any Error>) -> Void
  ) {
    if isStreamingImages {
      reportErrorMessage("Images from camera are already streaming!")
      completion(.success(()))
      return
    }

    ensureToRunOnMainQueue { [weak self] in
      guard let self else {
        completion(.success(()))
        return
      }
      ImageDataStreamStreamHandler.register(with: messenger, streamHandler: imageStreamHandler)
      self.imageStreamHandler = imageStreamHandler
      self.captureSessionQueue.async { [weak self] in
        if let self {
          self.isStreamingImages = true
          self.streamingPendingFramesCount = 0
        }
        completion(.success(()))
      }
    }
  }

  func stopImageStream() {
    if isStreamingImages {
      isStreamingImages = false
      imageStreamHandler = nil
    } else {
      reportErrorMessage("Images from camera are not streaming!")
    }
  }

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    if output == captureVideoOutput.avOutput {
      if let newBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) {

        pixelBufferSynchronizationQueue.sync {
          latestPixelBuffer = newBuffer
        }

        onFrameAvailable?()
      }
    }

    guard CMSampleBufferDataIsReady(sampleBuffer) else {
      reportErrorMessage("sample buffer is not ready. Skipping sample")
      return
    }

    handleSampleBufferStreaming(sampleBuffer)

    if isRecording && !isRecordingPaused && videoCaptureSession.isRunning
      && audioCaptureSession.isRunning
    {
      if videoWriter?.status == .failed, let error = videoWriter?.error {
        reportErrorMessage("\(error)")
        return
      }

      // do not append sample buffer when readyForMoreMediaData is NO to avoid crash
      // https://github.com/flutter/flutter/issues/132073
      if output == captureVideoOutput.avOutput {
        if !(videoWriterInput?.isReadyForMoreMediaData ?? false) {
          return
        }
      } else {
        // ignore audio samples until the first video sample arrives to avoid black frames
        // https://github.com/flutter/flutter/issues/57831
        if isFirstVideoSample || !(audioWriterInput?.isReadyForMoreMediaData ?? false) {
          return
        }
        outputForOffsetAdjusting = output
      }

      let sampleTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

      if isFirstVideoSample {
        videoWriter?.startSession(atSourceTime: sampleTime)
        // fix sample times not being numeric when pause/resume happens before first sample buffer
        // arrives
        // https://github.com/flutter/flutter/issues/132014
        isRecordingDisconnected = false
        isFirstVideoSample = false
      }

      var currentSampleEndTime = sampleTime
      let duration = CMSampleBufferGetDuration(sampleBuffer)
      if CMTIME_IS_NUMERIC(duration) {
        currentSampleEndTime = CMTimeAdd(currentSampleEndTime, duration)
      }

      // Use a single time offset for both video and audio to avoid desync.
      // https://github.com/flutter/flutter/issues/149978
      if isRecordingDisconnected {
        if output == outputForOffsetAdjusting {
          let offset = CMTimeSubtract(currentSampleEndTime, lastSampleEndTime)
          recordingTimeOffset = CMTimeAdd(recordingTimeOffset, offset)
          lastSampleEndTime = currentSampleEndTime
          isRecordingDisconnected = false
        }
        return
      }

      if output == outputForOffsetAdjusting {
        lastSampleEndTime = currentSampleEndTime
      }

      if output == captureVideoOutput.avOutput {
        let nextBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        let nextSampleTime = CMTimeSubtract(sampleTime, recordingTimeOffset)
        if nextSampleTime > lastAppendedVideoSampleTime {
          let _ = videoAdaptor?.append(nextBuffer!, withPresentationTime: nextSampleTime)
          lastAppendedVideoSampleTime = nextSampleTime
        }
      } else {
        if recordingTimeOffset.value != 0 {
          if let adjustedSampleBuffer = copySampleBufferWithAdjustedTime(
            sampleBuffer,
            by: recordingTimeOffset)
          {
            newAudioSample(adjustedSampleBuffer)
          }
        } else {
          newAudioSample(sampleBuffer)
        }
      }
    }
  }

  private func handleSampleBufferStreaming(_ sampleBuffer: CMSampleBuffer) {
    guard isStreamingImages,
      let eventSink = imageStreamHandler?.eventSink,
      streamingPendingFramesCount < maxStreamingPendingFramesCount
    else {
      return
    }

    // Non-pixel buffer samples, such as audio samples, are ignored for streaming
    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
      return
    }

    streamingPendingFramesCount += 1

    // Must lock base address before accessing the pixel data
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)

    let imageWidth = CVPixelBufferGetWidth(pixelBuffer)
    let imageHeight = CVPixelBufferGetHeight(pixelBuffer)

    var planes: [PlatformCameraImagePlane] = []

    let isPlanar = CVPixelBufferIsPlanar(pixelBuffer)
    let planeCount = isPlanar ? CVPixelBufferGetPlaneCount(pixelBuffer) : 1

    for i in 0..<planeCount {
      let planeAddress: UnsafeMutableRawPointer?
      let bytesPerRow: Int
      let height: Int
      let width: Int

      if isPlanar {
        planeAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, i)
        bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, i)
        height = CVPixelBufferGetHeightOfPlane(pixelBuffer, i)
        width = CVPixelBufferGetWidthOfPlane(pixelBuffer, i)
      } else {
        planeAddress = CVPixelBufferGetBaseAddress(pixelBuffer)
        bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        height = CVPixelBufferGetHeight(pixelBuffer)
        width = CVPixelBufferGetWidth(pixelBuffer)
      }

      let length = bytesPerRow * height
      let bytes = Data(bytes: planeAddress!, count: length)

      let planeBuffer = PlatformCameraImagePlane(
        bytes: FlutterStandardTypedData(bytes: bytes),
        bytesPerRow: Int64(bytesPerRow),
        width: Int64(width),
        height: Int64(height)
      )
      planes.append(planeBuffer)
    }

    // Lock the base address before accessing pixel data, and unlock it afterwards.
    // Done accessing the `pixelBuffer` at this point.
    CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)

    let lensAperture: Double
    let sensorExposureTimeNanoseconds: Int64
    let sensorSensitivity: Double
    #if os(iOS)
      lensAperture = Double(captureDevice.lensAperture)
      sensorExposureTimeNanoseconds = Int64(
        captureDevice.exposureDuration.seconds * 1_000_000_000)
      sensorSensitivity = Double(captureDevice.iso)
    #else
      lensAperture = 0
      sensorExposureTimeNanoseconds = 0
      sensorSensitivity = 0
    #endif

    let imageBuffer = PlatformCameraImageData(
      formatCode: Int64(videoFormat),
      width: Int64(imageWidth),
      height: Int64(imageHeight),
      planes: planes,
      lensAperture: lensAperture,
      sensorExposureTimeNanoseconds: sensorExposureTimeNanoseconds,
      sensorSensitivity: sensorSensitivity
    )

    DispatchQueue.main.async {
      eventSink.success(imageBuffer)
    }
  }

  private func copySampleBufferWithAdjustedTime(_ sample: CMSampleBuffer, by offset: CMTime)
    -> CMSampleBuffer?
  {
    var count: CMItemCount = 0
    CMSampleBufferGetSampleTimingInfoArray(
      sample, entryCount: 0, arrayToFill: nil, entriesNeededOut: &count)

    let timingInfo = UnsafeMutablePointer<CMSampleTimingInfo>.allocate(capacity: Int(count))
    defer { timingInfo.deallocate() }

    CMSampleBufferGetSampleTimingInfoArray(
      sample, entryCount: count, arrayToFill: timingInfo, entriesNeededOut: &count)

    for i in 0..<count {
      timingInfo[Int(i)].decodeTimeStamp = CMTimeSubtract(
        timingInfo[Int(i)].decodeTimeStamp, offset)
      timingInfo[Int(i)].presentationTimeStamp = CMTimeSubtract(
        timingInfo[Int(i)].presentationTimeStamp, offset)
    }

    var adjustedSampleBuffer: CMSampleBuffer?
    CMSampleBufferCreateCopyWithNewTiming(
      allocator: nil,
      sampleBuffer: sample,
      sampleTimingEntryCount: count,
      sampleTimingArray: timingInfo,
      sampleBufferOut: &adjustedSampleBuffer)

    return adjustedSampleBuffer
  }

  private func newAudioSample(_ sampleBuffer: CMSampleBuffer) {
    guard videoWriter?.status == .writing else {
      if videoWriter?.status == .failed, let error = videoWriter?.error {
        reportErrorMessage("\(error)")
      }
      return
    }
    if !(audioWriterInput?.append(sampleBuffer) ?? false) {
      reportErrorMessage("Unable to write to audio input")
    }
  }

  func close() {
    stop()
    for input in videoCaptureSession.inputs {
      videoCaptureSession.removeInput(input)
    }
    for output in videoCaptureSession.outputs {
      videoCaptureSession.removeOutput(output)
    }
    for input in audioCaptureSession.inputs {
      audioCaptureSession.removeInput(input)
    }
    for output in audioCaptureSession.outputs {
      audioCaptureSession.removeOutput(output)
    }
  }

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    var pixelBuffer: CVPixelBuffer?
    pixelBufferSynchronizationQueue.sync {
      pixelBuffer = latestPixelBuffer
      latestPixelBuffer = nil
    }

    if let buffer = pixelBuffer {
      return Unmanaged.passRetained(buffer)
    } else {
      return nil
    }
  }

  /// Reports the given error message to the Dart side of the plugin.
  ///
  /// Can be called from any thread.
  private func reportErrorMessage(_ errorMessage: String) {
    ensureToRunOnMainQueue { [weak self] in
      self?.dartAPI?.error(message: errorMessage) { _ in
        // Ignore any errors, as this is just an event broadcast.
      }
    }
  }

  deinit {
    #if os(iOS)
      motionManager.stopAccelerometerUpdates()
    #endif
  }
}
