// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:math' show Point;

import 'package:async/async.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/services.dart' show DeviceOrientation, PlatformException;
import 'package:flutter/widgets.dart' show Texture, ValueKey, Widget, visibleForTesting;
import 'package:stream_transform/stream_transform.dart';

import 'camerax_library.dart';
import 'rotated_preview.dart';
import 'rotated_preview_utils.dart' show computePreviewTargetRotation;

/// The Android implementation of [CameraPlatform] that uses the CameraX library.
class AndroidCameraCameraX extends CameraPlatform {
  /// Constructs an [AndroidCameraCameraX].
  AndroidCameraCameraX();

  /// Registers this class as the default instance of [CameraPlatform].
  static void registerWith() {
    CameraPlatform.instance = AndroidCameraCameraX();
  }

  /// The [ProcessCameraProvider] instance used to access camera functionality.
  @visibleForTesting
  ProcessCameraProvider? processCameraProvider;

  /// The [Camera] instance returned by the [processCameraProvider] when a [UseCase] is
  /// bound to the lifecycle of the camera it manages.
  @visibleForTesting
  Camera? camera;

  /// The [CameraInfo] instance that corresponds to the [camera] instance.
  @visibleForTesting
  CameraInfo? cameraInfo;

  /// The [CameraControl] instance that corresponds to the [camera] instance.
  late CameraControl cameraControl;

  /// The [LiveData] of the [CameraState] that represents the state of the
  /// [camera] instance.
  LiveData<CameraState>? liveCameraState;

  /// The [Preview] instance that can be configured to present a live camera preview.
  @visibleForTesting
  Preview? preview;

  /// The [VideoCapture] instance that can be instantiated and configured to
  /// handle video recording
  @visibleForTesting
  VideoCapture? videoCapture;

  /// The [Recorder] instance handling the current creating a new [PendingRecording].
  @visibleForTesting
  Recorder? recorder;

  /// The [PendingRecording] instance used to create an active [Recording].
  @visibleForTesting
  PendingRecording? pendingRecording;

  /// The [Recording] instance representing the current recording.
  @visibleForTesting
  Recording? recording;

  /// The path at which the video file will be saved for the current [Recording].
  @visibleForTesting
  String? videoOutputPath;

  /// Handles access to system resources.
  late final SystemServicesManager systemServicesManager = SystemServicesManager(
    onCameraError: (_, String errorDescription) {
      cameraErrorStreamController.add(errorDescription);
    },
  );

  /// Handles retrieving media orientation for a device.
  late final DeviceOrientationManager deviceOrientationManager = DeviceOrientationManager(
    onDeviceOrientationChanged: (_, String orientation) {
      final DeviceOrientation deviceOrientation = _deserializeDeviceOrientation(orientation);
      deviceOrientationChangedStreamController.add(
        DeviceOrientationChangedEvent(deviceOrientation),
      );
    },
  );

  /// Receives the [TransformationInfo] of every `SurfaceRequest` made for the
  /// current [preview].
  ///
  /// A new listener is created for every [preview] so that updates still sent
  /// for a previous [preview] can be ignored. This is held by the plugin so that
  /// it stays alive as long as the `SurfaceProvider` it was given to.
  TransformationInfoListener? _transformationInfoListener;

  /// Stream that emits the [TransformationInfo] of [preview] whenever it becomes
  /// available or changes like when CameraX starts or stops stream sharing.
  final StreamController<TransformationInfo> _transformationInfoStreamController =
      StreamController<TransformationInfo>.broadcast();

  /// The most recent [TransformationInfo] of [preview], if any has been received.
  TransformationInfo? _latestTransformationInfo;

  /// The target rotation of [preview], as a [Surface] rotation constant (see
  /// [computePreviewTargetRotation]).
  ///
  /// This is never changed after [preview] is configured, so the
  /// [TransformationInfo.rotationDegrees] of [preview] is always relative to it.
  late int _previewTargetRotation;

  /// Stream that emits an event when the corresponding video recording is finalized.
  static final StreamController<VideoRecordEvent> videoRecordingEventStreamController =
      StreamController<VideoRecordEvent>.broadcast();

  /// Stream that emits the errors caused by camera usage on the native side.
  static final StreamController<String> cameraErrorStreamController =
      StreamController<String>.broadcast();

  /// Stream that emits the device orientation whenever it is changed.
  ///
  /// Values may start being added to the stream once
  /// `startListeningForDeviceOrientationChange(...)` is called.
  static final StreamController<DeviceOrientationChangedEvent>
  deviceOrientationChangedStreamController =
      StreamController<DeviceOrientationChangedEvent>.broadcast();

  /// Stream queue to pick up finalized video recording events in
  /// [stopVideoRecording].
  @visibleForTesting
  StreamQueue<VideoRecordEvent> videoRecordingEventStreamQueue = StreamQueue<VideoRecordEvent>(
    videoRecordingEventStreamController.stream,
  );

  late final VideoRecordEventListener _videoRecordingEventListener = VideoRecordEventListener(
    onEvent: (_, VideoRecordEvent event) {
      videoRecordingEventStreamController.add(event);
    },
  );

  /// Whether or not [preview] has been bound to the lifecycle of the camera by
  /// [createCamera].
  @visibleForTesting
  bool previewInitiallyBound = false;

  bool _previewIsPaused = false;

  /// The prefix used to create the filename for video recording files.
  @visibleForTesting
  final String videoPrefix = 'REC';

  /// The [ImageCapture] instance that can be configured to capture a still image.
  @visibleForTesting
  ImageCapture? imageCapture;

  /// The flash mode requested via [setFlashMode] for [imageCapture].
  CameraXFlashMode? _requestedFlashMode;

  /// The flash mode last applied to [imageCapture], so that [takePicture]
  /// only calls `setFlashMode` when it would change.
  CameraXFlashMode? _appliedFlashMode;

  /// Whether or not torch flash mode has been enabled for the [camera].
  @visibleForTesting
  bool torchEnabled = false;

  /// The torch strength set with [setTorchLevel], as a fraction of the
  /// maximum strength, or null if it has not been set for the [camera] in use.
  double? _torchLevel;

  /// The flash strength levels of the [camera] in use, or null if the torch
  /// strength cannot be adjusted.
  ///
  /// Only valid once [_flashStrengthLevelsLoaded] is true.
  _FlashStrengthLevels? _flashStrengthLevels;
  bool _flashStrengthLevelsLoaded = false;

  /// The [ImageAnalysis] instance that can be configured to analyze individual
  /// frames.
  ImageAnalysis? imageAnalysis;

  /// The [CameraSelector] used to configure the [processCameraProvider] to use
  /// the desired camera.
  @visibleForTesting
  CameraSelector? cameraSelector;

  /// The controller we need to broadcast the different camera events.
  ///
  /// It is a `broadcast` because multiple controllers will connect to
  /// different stream views of this Controller.
  /// This is only exposed for test purposes. It shouldn't be used by clients of
  /// the plugin as it may break or change at any time.
  @visibleForTesting
  final StreamController<CameraEvent> cameraEventStreamController =
      StreamController<CameraEvent>.broadcast();

  /// The stream of camera events for the camera with ID cameraId.
  Stream<CameraEvent> _cameraEvents(int cameraId) =>
      cameraEventStreamController.stream.where((CameraEvent event) => event.cameraId == cameraId);

  /// The controller we need to stream image data.
  @visibleForTesting
  StreamController<CameraImageData>? cameraImageDataStreamController;

  /// Constant representing the multi-plane Android YUV 420 image format used by ImageProxy.
  ///
  /// See https://developer.android.com/reference/android/graphics/ImageFormat#YUV_420_888.
  static const int imageProxyFormatYuv420_888 = 35;

  /// Constant representing the NV21 image format used by ImageProxy.
  ///
  /// See https://developer.android.com/reference/android/graphics/ImageFormat#NV21.
  static const int imageProxyFormatNv21 = 17;

  /// Constant representing the compressed JPEG image format used by ImageProxy.
  ///
  /// See https://developer.android.com/reference/android/graphics/ImageFormat#JPEG.
  static const int imageProxyFormatJpeg = 256;

  /// Constant representing the YUV 420 image format used for configuring ImageAnalysis.
  ///
  /// See https://developer.android.com/reference/androidx/camera/core/ImageAnalysis#OUTPUT_IMAGE_FORMAT_YUV_420_888()
  static const int imageAnalysisOutputImageFormatYuv420_888 = 1;

  /// Constant representing the NV21 image format used for configuring ImageAnalysis.
  ///
  /// See https://developer.android.com/reference/androidx/camera/core/ImageAnalysis#OUTPUT_IMAGE_FORMAT_NV21().
  static const int imageAnalysisOutputImageFormatNv21 = 3;

  /// Error code indicating a [ZoomState] was requested, but one has not been
  /// set for the camera in use.
  static const String zoomStateNotSetErrorCode = 'zoomStateNotSet';

  /// Whether or not the capture orientation is locked.
  ///
  /// Indicates a new target rotation should not be set as it has been locked by
  /// [lockCaptureOrientation].
  @visibleForTesting
  bool captureOrientationLocked = false;

  /// The target rotation set by [lockCaptureOrientation], if any.
  ///
  int? _lockedCaptureOrientation;

  /// Whether zero-shutter-lag capture was requested via
  /// [setZeroShutterLagEnabled].
  bool _zeroShutterLagEnabled = false;

  /// The JPEG compression quality requested via [setJpegImageQuality], if
  /// any.
  int? _jpegQuality;

  /// Whether or not the default rotation for [UseCase]s needs to be set
  /// manually because the capture orientation was previously locked.
  ///
  /// Currently, CameraX provides no way to unset target rotations for
  /// [UseCase]s, so once they are set and unset, this plugin must start setting
  /// the default orientation manually.
  ///
  /// See https://developer.android.com/reference/androidx/camera/core/ImageCapture#setTargetRotation(int)
  /// for an example on how setting target rotations for [UseCase]s works.
  bool shouldSetDefaultRotation = false;

  /// Error code indicating that an exposure offset value failed to be set.
  static const String setExposureOffsetFailedErrorCode = 'setExposureOffsetFailed';

  /// The currently set [FocusMeteringAction] used to enable auto-focus and
  /// auto-exposure.
  @visibleForTesting
  FocusMeteringAction? currentFocusMeteringAction;

  /// Current focus mode set via [setFocusMode].
  ///
  /// CameraX defaults to auto focus mode.
  FocusMode _currentFocusMode = FocusMode.auto;

  /// Current exposure mode set via [setExposureMode].
  ///
  /// CameraX defaults to auto exposure mode.
  ExposureMode _currentExposureMode = ExposureMode.auto;

  /// Whether or not a default focus point of the entire sensor area was focused
  /// and locked.
  ///
  /// This should only be true if [setExposureMode] was called to set
  /// [FocusMode.locked] and no previous focus point was set via
  /// [setFocusPoint].
  bool _defaultFocusPointLocked = false;

  /// Error code indicating that exposure compensation is not supported by
  /// CameraX for the device.
  static const String exposureCompensationNotSupported = 'exposureCompensationNotSupported';

  /// Whether or not the created camera is front facing.
  @visibleForTesting
  late bool cameraIsFrontFacing;

  /// The camera sensor orientation.
  ///
  /// This can change if the camera being used changes. Also, it is independent
  /// of the device orientation or user interface orientation.
  @visibleForTesting
  late double sensorOrientationDegrees;

  /// Whether or not the Android surface producer automatically handles
  /// correcting the rotation of camera previews for the device this plugin runs on.
  late bool _handlesCropAndRotation;

  /// Whether or not CameraX mirroring is turned off for the [preview], in which
  /// case the front camera preview is mirrored by [RotatedPreview] instead.
  late bool _previewMirroringDisabled;

  /// The initial orientation of the device when the camera is created.
  late DeviceOrientation _initialDeviceOrientation;

  /// The initial rotation of the Android default display when the camera is created.
  ///
  /// This is expressed in terms of one of the [Surface] rotation constant.
  late int _initialDefaultDisplayRotation;

  /// Whether or not audio should be enabled for recording video if permission is
  /// granted.
  @visibleForTesting
  late bool enableRecordingAudio;

  /// A map to associate a [CameraInfo] with its camera name.
  final Map<String, CameraInfo> _savedCameras = <String, CameraInfo>{};

  /// The preset resolution selector for the camera.
  ResolutionSelector? _presetResolutionSelector;

  /// The configured target FPS range for the camera.
  CameraIntegerRange? _targetFpsRange;

  /// The ID of the surface texture that the camera preview is drawn to.
  late int _flutterSurfaceTextureId;

  /// The configured format of outputted images from image streaming.
  int? _imageAnalysisOutputImageFormat;

  /// Returns list of all available cameras and their descriptions.
  @override
  Future<List<CameraDescription>> availableCameras() async {
    setUpGenerics();

    final cameraDescriptions = <CameraDescription>[];

    processCameraProvider ??= await ProcessCameraProvider.getInstance();
    final List<CameraInfo> cameraInfos = (await processCameraProvider!.getAvailableCameraInfos())
        .cast();

    CameraLensDirection? cameraLensDirection;
    int? cameraSensorOrientation;
    String? cameraName;

    for (final cameraInfo in cameraInfos) {
      final LensFacing lensFacing = cameraInfo.lensFacing;
      switch (lensFacing) {
        case LensFacing.front:
          cameraLensDirection = CameraLensDirection.front;
        case LensFacing.back:
          cameraLensDirection = CameraLensDirection.back;
        case LensFacing.external:
          cameraLensDirection = CameraLensDirection.external;
        case LensFacing.unknown:
          // Skip this CameraInfo as its lens direction is unknown
          continue;
      }

      cameraSensorOrientation = cameraInfo.sensorRotationDegrees;
      cameraName = await Camera2CameraInfo.from(cameraInfo: cameraInfo).getCameraId();

      _savedCameras[cameraName] = cameraInfo;

      cameraDescriptions.add(
        CameraDescription(
          name: cameraName,
          lensDirection: cameraLensDirection,
          sensorOrientation: cameraSensorOrientation,
        ),
      );
    }

    return cameraDescriptions;
  }

  /// Creates an uninitialized camera instance with default settings and returns the camera ID.
  ///
  /// See [createCameraWithSettings]
  @override
  Future<int> createCamera(
    CameraDescription description,
    ResolutionPreset? resolutionPreset, {
    bool enableAudio = false,
  }) => createCameraWithSettings(
    description,
    MediaSettings(resolutionPreset: resolutionPreset, enableAudio: enableAudio),
  );

  /// Creates an uninitialized camera instance and returns the camera ID.
  ///
  /// In the CameraX library, cameras are accessed by combining [UseCase]s
  /// to an instance of a [ProcessCameraProvider]. Thus, to create an
  /// uninitialized camera instance, this method retrieves a
  /// [ProcessCameraProvider] instance.
  ///
  /// The specified `mediaSettings.resolutionPreset` is the target resolution
  /// that CameraX will attempt to select for the [UseCase]s constructed in this
  /// method ([preview], [imageCapture], [imageAnalysis], [videoCapture]). If
  /// unavailable, a fallback behavior of targeting the next highest resolution
  /// will be attempted. See https://developer.android.com/media/camera/camerax/configuration#specify-resolution.
  ///
  /// To return the camera ID, which is equivalent to the ID of the surface texture
  /// that a camera preview can be drawn to, a [Preview] instance is configured
  /// and bound to the [ProcessCameraProvider] instance.
  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings? mediaSettings,
  ) async {
    enableRecordingAudio = mediaSettings?.enableAudio ?? false;
    final CameraPermissionsError? error = await systemServicesManager.requestCameraPermissions(
      enableRecordingAudio,
    );

    if (error != null) {
      throw CameraException(error.errorCode, error.description);
    }
    // Choose CameraInfo to create CameraSelector by name associated with desired camera.
    final CameraInfo? chosenCameraInfo = _savedCameras[cameraDescription.name];

    // Save CameraSelector that matches cameraDescription.
    final LensFacing cameraSelectorLensDirection = _getCameraSelectorLensDirection(
      cameraDescription.lensDirection,
    );
    cameraIsFrontFacing = cameraSelectorLensDirection == LensFacing.front;
    cameraSelector = CameraSelector(cameraInfoForFilter: chosenCameraInfo);
    // Start listening for device orientation changes preceding camera creation.
    unawaited(deviceOrientationManager.startListeningForDeviceOrientationChange());
    // Determine ResolutionSelector and QualitySelector based on
    // resolutionPreset for camera UseCases.
    _presetResolutionSelector = _getResolutionSelectorFromPreset(mediaSettings?.resolutionPreset);

    final int? targetFps = mediaSettings?.fps;
    if (targetFps != null) {
      _targetFpsRange = CameraIntegerRange(lower: targetFps, upper: targetFps);
    }

    final QualitySelector? presetQualitySelector = _getQualitySelectorFromPreset(
      mediaSettings?.resolutionPreset,
    );

    // Retrieve a fresh ProcessCameraProvider instance.
    processCameraProvider ??= await ProcessCameraProvider.getInstance();
    unawaited(processCameraProvider!.unbindAll());

    // Configure Preview instance. Its target rotation is pinned below and never
    // changed, so the preview rotation can be derived from its TransformationInfo
    // (see RotatedPreview).
    _latestTransformationInfo = null;
    preview = Preview(
      resolutionSelector: _presetResolutionSelector,
      targetFpsRange: _targetFpsRange,
    );
    _transformationInfoListener = _createTransformationInfoListener();
    _flutterSurfaceTextureId = await preview!.setSurfaceProvider(
      systemServicesManager,
      _transformationInfoListener,
    );

    // Configure ImageCapture instance.
    _appliedFlashMode = null;
    final int defaultDisplayRotation = await deviceOrientationManager.getDefaultDisplayRotation();
    imageCapture = ImageCapture(
      resolutionSelector: _presetResolutionSelector,
      /* use CameraX default target rotation */ targetRotation: defaultDisplayRotation,
      jpegQuality: _jpegQuality,
      zeroShutterLagEnabled: _zeroShutterLagEnabled,
    );

    // Configure VideoCapture and Recorder instances.
    recorder = Recorder(
      qualitySelector: presetQualitySelector,
      targetVideoEncodingBitRate: mediaSettings?.videoBitrate,
    );
    videoCapture = VideoCapture.withOutput(videoOutput: recorder!, targetFpsRange: _targetFpsRange);

    // Retrieve info required for correcting the rotation of the camera preview
    // if necessary.
    sensorOrientationDegrees = cameraDescription.sensorOrientation.toDouble();
    _handlesCropAndRotation = await preview!.surfaceProducerHandlesCropAndRotation();
    _previewMirroringDisabled = await preview!.isMirroringDisabled();

    // Pin the Preview target rotation so that buffers CameraX copies for stream
    // sharing look the same as buffers from the camera directly.
    _previewTargetRotation = computePreviewTargetRotation(
      handlesCropAndRotation: _handlesCropAndRotation,
      cameraIsFrontFacing: cameraIsFrontFacing,
      sensorOrientationDegrees: sensorOrientationDegrees.toInt(),
    );
    await preview!.setTargetRotation(_previewTargetRotation);
    _initialDeviceOrientation = _deserializeDeviceOrientation(
      await deviceOrientationManager.getUiOrientation(),
    );
    _initialDefaultDisplayRotation = defaultDisplayRotation;

    return _flutterSurfaceTextureId;
  }

  /// Initializes the camera with ID [cameraId] on the device.
  ///
  /// Specifically, this method:
  ///  * Configures the [ImageAnalysis] instance according to the specified
  ///   [imageFormatGroup]
  ///  * Binds the configured [Preview], [ImageCapture], and [ImageAnalysis]
  ///    instances to the [ProcessCameraProvider] instance.
  ///  * Retrieves information about the camera and sends a [CameraInitializedEvent].
  ///
  /// [imageFormatGroup] is used to specify the image format used for image
  /// streaming, but CameraX currently only supports YUV_420_888 (the CameraX default),
  /// NV21, and RGBA (not supported by Flutter).
  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    // If preview has not been created, then no camera has been created, which signals that
    // createCamera was not called before initializeCamera.
    if (preview == null) {
      throw CameraException(
        'cameraNotFound',
        "Camera not found. Please call the 'create' method before calling 'initialize'",
      );
    }
    // Configure ImageAnalysis instance.
    // Defaults to YUV_420_888 image format.
    _imageAnalysisOutputImageFormat = _imageAnalysisOutputFormatFromImageFormatGroup(
      imageFormatGroup,
    );
    imageAnalysis = ImageAnalysis(
      resolutionSelector: _presetResolutionSelector,
      targetFpsRange: _targetFpsRange,
      outputImageFormat: _imageAnalysisOutputImageFormat,
    );

    // Bind configured UseCases to ProcessCameraProvider instance & mark Preview
    // instance as bound but not paused. Video capture is bound at first use
    // instead of here.
    camera = await processCameraProvider!.bindToLifecycle(cameraSelector!, <UseCase>[
      preview!,
      imageCapture!,
      imageAnalysis!,
    ]);
    await _updateCameraInfoAndLiveCameraState(_flutterSurfaceTextureId);
    previewInitiallyBound = true;
    _previewIsPaused = false;

    // Configure CameraInitializedEvent to send as representation of a
    // configured camera:

    // Retrieve preview resolution.
    final ResolutionInfo previewResolutionInfo = (await preview!.getResolutionInfo())!;

    // Mark auto-focus, auto-exposure and setting points for focus & exposure
    // as available operations as CameraX does its best across devices to
    // support these by default.
    const ExposureMode exposureMode = ExposureMode.auto;
    const FocusMode focusMode = FocusMode.auto;
    const exposurePointSupported = true;
    const focusPointSupported = true;

    cameraEventStreamController.add(
      CameraInitializedEvent(
        cameraId,
        previewResolutionInfo.resolution.width.toDouble(),
        previewResolutionInfo.resolution.height.toDouble(),
        exposureMode,
        exposurePointSupported,
        focusMode,
        focusPointSupported,
      ),
    );
  }

  /// Releases the resources of the accessed camera with ID [cameraId].
  @override
  Future<void> dispose(int cameraId) async {
    await preview?.releaseSurfaceProvider();
    await liveCameraState?.removeObservers();
    await processCameraProvider?.unbindAll();
    await imageAnalysis?.clearAnalyzer();
    await deviceOrientationManager.stopListeningForDeviceOrientationChange();

    // `processCameraProvider.unbindAll()` implicitly finalizes active recordings natively.
    // Clear the Dart state here to prevent an exception on resume.
    recording = null;
    pendingRecording = null;
    videoOutputPath = null;

    // The TransformationInfo belongs to the released preview surface.
    _transformationInfoListener = null;
    _latestTransformationInfo = null;
  }

  /// The camera with ID [cameraId] has been initialized.
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) {
    return _cameraEvents(cameraId).whereType<CameraInitializedEvent>();
  }

  /// The resolution of camera with ID [cameraId] has changed.
  ///
  /// This stream currently has no events being added to it from this plugin.
  @override
  Stream<CameraResolutionChangedEvent> onCameraResolutionChanged(int cameraId) {
    return _cameraEvents(cameraId).whereType<CameraResolutionChangedEvent>();
  }

  /// The camera with ID [cameraId] has started to close.
  @override
  Stream<CameraClosingEvent> onCameraClosing(int cameraId) {
    return _cameraEvents(cameraId).whereType<CameraClosingEvent>();
  }

  /// The camera with ID [cameraId] experienced an error.
  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) {
    return StreamGroup.mergeBroadcast<CameraErrorEvent>(<Stream<CameraErrorEvent>>[
      cameraErrorStreamController.stream.map<CameraErrorEvent>((String errorDescription) {
        return CameraErrorEvent(cameraId, errorDescription);
      }),
      _cameraEvents(cameraId).whereType<CameraErrorEvent>(),
    ]);
  }

  /// The camera with ID [cameraId] finished recording a video.
  @override
  Stream<VideoRecordedEvent> onVideoRecordedEvent(int cameraId) {
    return _cameraEvents(cameraId).whereType<VideoRecordedEvent>();
  }

  /// Creates a listener that forwards [TransformationInfo] updates to
  /// [_transformationInfoStreamController] while it is the current
  /// [_transformationInfoListener].
  TransformationInfoListener _createTransformationInfoListener() {
    final weakThis = WeakReference<AndroidCameraCameraX>(this);
    return TransformationInfoListener(
      onTransformationInfoUpdate:
          (TransformationInfoListener listener, TransformationInfo transformationInfo) {
            final AndroidCameraCameraX? self = weakThis.target;
            if (self == null || !identical(listener, self._transformationInfoListener)) {
              return;
            }

            self._latestTransformationInfo = transformationInfo;
            self._transformationInfoStreamController.add(transformationInfo);
          },
    );
  }

  /// Locks the capture orientation of camera with ID [cameraId].
  @override
  Future<void> lockCaptureOrientation(int cameraId, DeviceOrientation orientation) async {
    // Flag that (1) default rotation for UseCases will need to be set manually
    // if orientation is ever unlocked and (2) the capture orientation is locked
    // and should not be changed until unlocked.
    shouldSetDefaultRotation = true;
    captureOrientationLocked = true;

    // Get target rotation based on locked orientation.
    final int targetLockedRotation = _getRotationConstantFromDeviceOrientation(orientation);
    _lockedCaptureOrientation = targetLockedRotation;

    // Update UseCases to use target device orientation.
    await imageCapture!.setTargetRotation(targetLockedRotation);
    await imageAnalysis!.setTargetRotation(targetLockedRotation);
    await videoCapture!.setTargetRotation(targetLockedRotation);
  }

  /// Unlocks the capture orientation of camera with ID [cameraId].
  @override
  Future<void> unlockCaptureOrientation(int cameraId) async {
    // Flag that default rotation should be set for UseCases as needed.
    captureOrientationLocked = false;
    _lockedCaptureOrientation = null;
  }

  /// Sets the exposure point for automatically determining the exposure values for
  /// camera with ID [cameraId].
  ///
  /// Supplying `null` for the [point] argument will result in resetting to the
  /// original exposure point value.
  ///
  /// Supplied non-null point must be mapped to the entire un-altered preview
  /// surface for the exposure point to be applied accurately.
  @override
  Future<void> setExposurePoint(int cameraId, Point<double>? point) async {
    // We lock the new focus and metering action if focus mode has been locked
    // to ensure that the current focus point remains locked. Any exposure mode
    // setting will not be impacted by this lock (setting an exposure mode
    // is implemented with Camera2 interop that will override settings to
    // achieve the expected exposure mode as needed).
    await _startFocusAndMeteringForPoint(
      point: point,
      meteringMode: MeteringMode.ae,
      disableAutoCancel: _currentFocusMode == FocusMode.locked,
    );
  }

  /// Gets the minimum supported exposure offset for the camera with ID [cameraId] in EV units.
  @override
  Future<double> getMinExposureOffset(int cameraId) async {
    final ExposureState exposureState = cameraInfo!.exposureState;
    return exposureState.exposureCompensationRange.lower * exposureState.exposureCompensationStep;
  }

  /// Gets the maximum supported exposure offset for the camera with ID [cameraId] in EV units.
  @override
  Future<double> getMaxExposureOffset(int cameraId) async {
    final ExposureState exposureState = cameraInfo!.exposureState;
    return exposureState.exposureCompensationRange.upper * exposureState.exposureCompensationStep;
  }

  /// Sets the focus mode for taking pictures with camera with ID [cameraId]
  ///
  /// Setting [FocusMode.locked] will lock the current focus point if one exists
  /// or the center of entire sensor area if not, and will stay locked until
  /// either:
  ///   * Another focus point is set via [setFocusPoint] (which will then become
  ///     the locked focus point), or
  ///   * Locked focus mode is unset by setting [FocusMode.auto].
  @override
  Future<void> setFocusMode(int cameraId, FocusMode mode) async {
    if (_currentFocusMode == mode) {
      // Desired focus mode is already set.
      return;
    }

    MeteringPoint? autoFocusPoint;
    bool? disableAutoCancel;
    switch (mode) {
      case FocusMode.auto:
        // Determine auto-focus point to restore, if any. We do not restore
        // default auto-focus point if set previously to lock focus.
        final List<MeteringPoint> possibleCurrentAfPoints =
            currentFocusMeteringAction?.meteringPointsAf ?? [];
        final MeteringPoint? unLockedFocusPoint =
            _defaultFocusPointLocked || possibleCurrentAfPoints.isEmpty
            ? null
            : possibleCurrentAfPoints.first;
        _defaultFocusPointLocked = false;
        autoFocusPoint = unLockedFocusPoint;
        disableAutoCancel = false;
      case FocusMode.locked:
        MeteringPoint? lockedFocusPoint;

        // Determine if there is an auto-focus point set currently to lock.
        if (currentFocusMeteringAction != null) {
          final List<MeteringPoint> possibleCurrentAfPoints =
              currentFocusMeteringAction!.meteringPointsAf;
          lockedFocusPoint = possibleCurrentAfPoints.isEmpty ? null : possibleCurrentAfPoints.first;
        }

        // If there isn't, lock center of entire sensor area by default.
        if (lockedFocusPoint == null) {
          final meteringPointFactory = DisplayOrientedMeteringPointFactory(
            cameraInfo: cameraInfo!,
            width: 1,
            height: 1,
          );
          lockedFocusPoint = await meteringPointFactory.createPointWithSize(0.5, 0.5, 1);
          _defaultFocusPointLocked = true;
        }

        autoFocusPoint = lockedFocusPoint;
        disableAutoCancel = true;
    }
    // Start appropriate focus and metering action.
    final bool focusAndMeteringWasSuccessful = await _startFocusAndMeteringFor(
      meteringPoint: autoFocusPoint,
      meteringMode: MeteringMode.af,
      disableAutoCancel: disableAutoCancel,
    );

    if (!focusAndMeteringWasSuccessful) {
      // Do not update current focus mode.
      return;
    }

    // Update current focus mode.
    _currentFocusMode = mode;

    // If focus mode was just locked and exposure mode is not, set auto exposure
    // mode to ensure that disabling auto-cancel does not interfere with
    // automatic exposure metering.
    if (_currentExposureMode == ExposureMode.auto && _currentFocusMode == FocusMode.locked) {
      await setExposureMode(cameraId, _currentExposureMode);
    }
  }

  /// Gets the supported step size for exposure offset for the camera with ID [cameraId] in EV units.
  ///
  /// Returns -1 if exposure compensation is not supported for the device.
  @override
  Future<double> getExposureOffsetStepSize(int cameraId) async {
    final ExposureState exposureState = cameraInfo!.exposureState;
    final double exposureOffsetStepSize = exposureState.exposureCompensationStep;
    if (exposureOffsetStepSize == 0) {
      // CameraX returns a step size of 0 if exposure compensation is not
      // supported for the device.
      return -1;
    }
    return exposureOffsetStepSize;
  }

  /// Sets the exposure offset for the camera with ID [cameraId].
  ///
  /// The supplied [offset] value should be in EV units. 1 EV unit represents a
  /// doubling in brightness. It should be between the minimum and maximum offsets
  /// obtained through `getMinExposureOffset` and `getMaxExposureOffset` respectively.
  /// Throws a `CameraException` when trying to set exposure offset on a device
  /// that doesn't support exposure compensationan or if setting the offset fails,
  /// like in the case that an illegal offset is supplied.
  ///
  /// When the supplied [offset] value does not align with the step size obtained
  /// through `getExposureStepSize`, it will automatically be rounded to the nearest step.
  ///
  /// Returns the (rounded) offset value that was set.
  @override
  Future<double> setExposureOffset(int cameraId, double offset) async {
    final double exposureOffsetStepSize = cameraInfo!.exposureState.exposureCompensationStep;
    if (exposureOffsetStepSize == 0) {
      throw CameraException(
        exposureCompensationNotSupported,
        'Exposure compensation not supported',
      );
    }

    // (Exposure compensation index) * (exposure offset step size) =
    // (exposure offset).
    final int roundedExposureCompensationIndex = (offset / exposureOffsetStepSize).round();

    try {
      final int? newIndex = await cameraControl.setExposureCompensationIndex(
        roundedExposureCompensationIndex,
      );

      if (newIndex == null) {
        // The operation to set exposure was cancelled. Return rounded exposure
        // compensation index so the UI doesn't revert.
        return roundedExposureCompensationIndex * exposureOffsetStepSize;
      }

      return newIndex * exposureOffsetStepSize;
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(
        e.message ?? 'Setting the camera exposure compensation index failed.',
      );
      // Surfacing error to plugin layer to maintain consistency of
      // setExposureOffset implementation across platform implementations.

      throw CameraException(
        setExposureOffsetFailedErrorCode,
        e.message ?? 'Setting the camera exposure compensation index failed.',
      );
    }
  }

  /// Sets the focus point for automatically determining the focus values for the
  /// camera with ID [cameraId].
  ///
  /// Supplying `null` for the [point] argument will result in resetting to the
  /// original focus point value.
  ///
  /// Supplied non-null point must be mapped to the entire un-altered preview
  /// surface for the focus point to be applied accurately.
  @override
  Future<void> setFocusPoint(int cameraId, Point<double>? point) async {
    // We lock the new focus and metering action if focus mode has been locked
    // to ensure that the current focus point remains locked. Any exposure mode
    // setting will not be impacted by this lock (setting an exposure mode
    // is implemented with Camera2 interop that will override settings to
    // achieve the expected exposure mode as needed).
    await _startFocusAndMeteringForPoint(
      point: point,
      meteringMode: MeteringMode.af,
      disableAutoCancel: _currentFocusMode == FocusMode.locked,
    );
  }

  /// Sets the exposure mode for taking pictures with the camera with ID [cameraId].
  ///
  /// Setting [ExposureMode.locked] will lock current exposure point until it
  /// is unset by setting [ExposureMode.auto].
  @override
  Future<void> setExposureMode(int cameraId, ExposureMode mode) async {
    final camera2Control = Camera2CameraControl.from(cameraControl: cameraControl);
    final lockExposureMode = mode == ExposureMode.locked;

    final captureRequestOptions = CaptureRequestOptions(
      options: <CaptureRequestKey, Object?>{CaptureRequest.controlAELock: lockExposureMode},
    );

    try {
      await camera2Control.addCaptureRequestOptions(captureRequestOptions);
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(
        e.message ??
            'The camera was unable to set new capture request options due to new options being unavailable or the camera being closed.',
      );
    }

    _currentExposureMode = mode;
  }

  /// Gets the maximum supported zoom level for the camera with ID [cameraId].
  @override
  Future<double> getMaxZoomLevel(int cameraId) async {
    final LiveData<ZoomState> liveZoomState = await cameraInfo!.getZoomState();
    final ZoomState? zoomState = await liveZoomState.getValue();

    if (zoomState == null) {
      throw CameraException(
        zoomStateNotSetErrorCode,
        'No explicit ZoomState has been set on the LiveData instance for the camera in use.',
      );
    }
    return zoomState.maxZoomRatio;
  }

  /// Gets the minimum supported zoom level for the camera with ID [cameraId].
  @override
  Future<double> getMinZoomLevel(int cameraId) async {
    final LiveData<ZoomState> liveZoomState = await cameraInfo!.getZoomState();
    final ZoomState? zoomState = await liveZoomState.getValue();

    if (zoomState == null) {
      throw CameraException(
        zoomStateNotSetErrorCode,
        'No explicit ZoomState has been set on the LiveData instance for the camera in use.',
      );
    }
    return zoomState.minZoomRatio;
  }

  /// Set the zoom level for the camera with ID [cameraId].
  ///
  /// The supplied [zoom] value should be between the minimum and the maximum
  /// supported zoom level returned by [getMinZoomLevel] and [getMaxZoomLevel].
  /// Throws a `CameraException` when an illegal zoom level is supplied.
  @override
  Future<void> setZoomLevel(int cameraId, double zoom) async {
    try {
      await cameraControl.setZoomRatio(zoom);
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(
        e.message ??
            'Zoom ratio was unable to be set. If ratio was not out of range, newer value may have been set; otherwise, the camera may be closed.',
      );
    }
  }

  @override
  Future<Iterable<VideoStabilizationMode>> getSupportedVideoStabilizationModes(int cameraId) async {
    return (await _getSupportedVideoStabilizationModeMap(cameraId)).keys;
  }

  /// Throws a [ArgumentError] when an unsupported [mode] is
  /// supplied.
  @override
  Future<void> setVideoStabilizationMode(int cameraId, VideoStabilizationMode mode) async {
    final Map<VideoStabilizationMode, int> availableModes =
        await _getSupportedVideoStabilizationModeMap(cameraId);

    final int? controlMode = availableModes[mode];
    if (controlMode == null) {
      throw ArgumentError('Unavailable video stabilization mode.', 'mode');
    }

    final captureRequestOptions = CaptureRequestOptions(
      options: <CaptureRequestKey, Object?>{
        CaptureRequest.controlVideoStabilizationMode: controlMode,
      },
    );

    final camera2Control = Camera2CameraControl.from(cameraControl: cameraControl);
    await camera2Control.addCaptureRequestOptions(captureRequestOptions);
  }

  /// Gets a map of video stabilization control modes that are supported for the
  /// selected camera, indexed by the respective [VideoStabilizationMode].
  Future<Map<VideoStabilizationMode, int>> _getSupportedVideoStabilizationModeMap(
    int cameraId,
  ) async {
    if (cameraInfo == null) {
      return <VideoStabilizationMode, int>{};
    }

    final camera2CameraInfo = Camera2CameraInfo.from(cameraInfo: cameraInfo!);

    final List<int> controlModes =
        await camera2CameraInfo.getCameraCharacteristic(
              CameraCharacteristics.controlAvailableVideoStabilizationModes,
            )
            as List<int>? ??
        const <int>[];

    final modes = <VideoStabilizationMode, int>{
      for (final int controlMode in controlModes)
        // https://developer.android.com/reference/android/hardware/camera2/CameraMetadata#CONTROL_VIDEO_STABILIZATION_MODE_OFF
        if (controlMode == 0)
          VideoStabilizationMode.off: 0
        // https://developer.android.com/reference/android/hardware/camera2/CameraMetadata#CONTROL_VIDEO_STABILIZATION_MODE_ON
        else if (controlMode == 1)
          VideoStabilizationMode.level1: 1,
    };

    return modes;
  }

  /// The ui orientation changed.
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() {
    return deviceOrientationChangedStreamController.stream;
  }

  /// Pause the active preview on the current frame for the camera with ID [cameraId].
  @override
  Future<void> pausePreview(int cameraId) async {
    _previewIsPaused = true;
    await _unbindUseCaseFromLifecycle(preview!);
  }

  /// Sets the active camera while recording.
  ///
  /// To avoid cancelling any active recording when this method is called,
  /// you must start the recording with [startVideoCapturing]
  /// with `enablePersistentRecording` set to `true`.
  @override
  Future<void> setDescriptionWhileRecording(CameraDescription description) async {
    if (recording == null) {
      cameraErrorStreamController.add('Camera description not set. No active video recording.');
      return;
    }
    final CameraInfo? chosenCameraInfo = _savedCameras[description.name];

    // Save CameraSelector that matches cameraDescription.
    final LensFacing cameraSelectorLensDirection = _getCameraSelectorLensDirection(
      description.lensDirection,
    );
    cameraIsFrontFacing = cameraSelectorLensDirection == LensFacing.front;
    cameraSelector = CameraSelector(cameraInfoForFilter: chosenCameraInfo);

    // Unbind all use cases and rebind to new CameraSelector
    final useCases = <UseCase>[videoCapture!];
    if (!_previewIsPaused) {
      useCases.add(preview!);
    }
    if (imageCapture != null && await processCameraProvider!.isBound(imageCapture!)) {
      useCases.add(imageCapture!);
    }
    if (imageAnalysis != null && await processCameraProvider!.isBound(imageAnalysis!)) {
      useCases.add(imageAnalysis!);
    }
    await processCameraProvider?.unbindAll();

    // The Preview target rotation is pinned per camera (see
    // computePreviewTargetRotation), so re-pin it if the new camera needs a
    // different one; otherwise buffers CameraX copies for stream sharing no
    // longer look like buffers from the new camera directly.
    final int newPreviewTargetRotation = computePreviewTargetRotation(
      handlesCropAndRotation: _handlesCropAndRotation,
      cameraIsFrontFacing: cameraIsFrontFacing,
      sensorOrientationDegrees: description.sensorOrientation,
    );
    if (newPreviewTargetRotation != _previewTargetRotation) {
      _previewTargetRotation = newPreviewTargetRotation;
      await preview!.setTargetRotation(_previewTargetRotation);
      // TransformationInfo is relative to the target rotation it was reported for.
      _latestTransformationInfo = null;
    }

    camera = await processCameraProvider?.bindToLifecycle(cameraSelector!, useCases);

    // Retrieve info required for correcting the rotation of the camera preview
    sensorOrientationDegrees = description.sensorOrientation.toDouble();

    await _updateCameraInfoAndLiveCameraState(_flutterSurfaceTextureId);
  }

  /// Resume the paused preview for the camera with ID [cameraId].
  @override
  Future<void> resumePreview(int cameraId) async {
    _previewIsPaused = false;
    await _bindUseCaseToLifecycle(preview!, cameraId);
  }

  /// Returns a widget showing a live camera preview for the camera with ID [cameraId].
  ///
  /// [createCamera] must be called before attempting to build this preview, and
  /// [cameraId] can be retrieved from that call.
  @override
  Widget buildPreview(int cameraId) {
    if (!previewInitiallyBound) {
      // No camera has been created, and thus, the preview UseCase has not been
      // bound to the camera lifecycle, restricting this preview from being
      // built.
      throw CameraException(
        'cameraNotFound',
        "Camera not found. Please call the 'create' method before calling 'buildPreview'",
      );
    }

    final Stream<DeviceOrientation> deviceOrientationStream = onDeviceOrientationChanged().map(
      (DeviceOrientationChangedEvent e) => e.orientation,
    );
    final Widget preview = Texture(textureId: cameraId);

    return RotatedPreview(
      key: ValueKey<int>(cameraId),
      handlesCropAndRotation: _handlesCropAndRotation,
      previewMirroringDisabled: _previewMirroringDisabled,
      initialDeviceOrientation: _initialDeviceOrientation,
      initialDefaultDisplayRotation: _initialDefaultDisplayRotation,
      deviceOrientationStream: deviceOrientationStream,
      initialTransformationInfo: _latestTransformationInfo,
      transformationInfoStream: _transformationInfoStreamController.stream,
      previewTargetRotation: _previewTargetRotation,
      sensorOrientationDegrees: sensorOrientationDegrees,
      cameraIsFrontFacing: cameraIsFrontFacing,
      deviceOrientationManager: deviceOrientationManager,
      child: preview,
    );
  }

  /// Captures an image using the camera with ID [cameraId] and returns the file where it was saved.
  @override
  Future<XFile> takePicture(int cameraId) async {
    await _bindUseCaseToLifecycle(imageCapture!, cameraId);
    // Set flash mode. When torch mode has been enabled, ensure any previously
    // set flash modes are unset.
    final CameraXFlashMode? flashMode =
        _requestedFlashMode ?? (torchEnabled ? CameraXFlashMode.off : null);
    if (flashMode != null && flashMode != _appliedFlashMode) {
      await imageCapture!.setFlashMode(flashMode);
      _appliedFlashMode = flashMode;
    }

    // Set target rotation to the current default CameraX rotation if
    // the capture orientation is not locked.
    if (!captureOrientationLocked) {
      await imageCapture!.setTargetRotation(
        await deviceOrientationManager.getDefaultDisplayRotation(),
      );
    }

    final String picturePath = await imageCapture!.takePicture(systemServicesManager);
    return XFile(picturePath);
  }

  /// Sets the flash mode for the camera with ID [cameraId].
  ///
  /// When the [FlashMode.torch] is enabled, any previously set [FlashMode] with
  /// this method will be disabled, just as with any other [FlashMode]; while
  /// this is not default native Android behavior as defined by the CameraX API,
  /// this behavior is compliant with the plugin platform interface.
  ///
  /// This method combines the notion of setting the flash mode of the
  /// [imageCapture] UseCase and enabling the camera torch, as described
  /// by https://developer.android.com/reference/androidx/camera/core/ImageCapture
  /// and https://developer.android.com/reference/androidx/camera/core/CameraControl#enableTorch(boolean),
  /// respectively.
  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {
    // Turn off torch mode if it is enabled and not being redundantly set.
    if (mode != FlashMode.torch && torchEnabled) {
      await _enableTorchMode(false);
      torchEnabled = false;

      // FLASH_STRENGTH_LEVEL also sets the strength of the single flash, so
      // restore its default once the torch is off.
      final int? singleDefaultLevel = _flashStrengthLevels?.singleDefault;
      if (_torchLevel != null && singleDefaultLevel != null) {
        await _setFlashStrengthLevel(singleDefaultLevel);
      }
    }

    switch (mode) {
      case FlashMode.off:
        _requestedFlashMode = CameraXFlashMode.off;
      case FlashMode.auto:
        _requestedFlashMode = CameraXFlashMode.auto;
      case FlashMode.always:
        _requestedFlashMode = CameraXFlashMode.on;
      case FlashMode.torch:
        _requestedFlashMode = null;
        if (torchEnabled) {
          // Torch mode enabled already.
          return;
        }

        await _enableTorchMode(true);
        torchEnabled = true;

        final double? torchLevel = _torchLevel;
        final _FlashStrengthLevels? levels = _flashStrengthLevels;
        if (torchLevel != null && levels != null) {
          await _setFlashStrengthLevel(levels.torchLevelFor(torchLevel));
        }
    }
  }

  /// Returns whether the torch strength of the [camera] in use can be
  /// adjusted.
  ///
  /// This requires API level 35 or above, and a camera whose
  /// `FLASH_TORCH_STRENGTH_MAX_LEVEL` is greater than 1.
  ///
  /// [cameraId] is not used.
  @override
  Future<bool> isTorchLevelSupported(int cameraId) async {
    return (await _getFlashStrengthLevels()) != null;
  }

  /// Gets the torch strength of the [camera] in use, as a fraction of the
  /// maximum strength.
  ///
  /// [cameraId] is not used.
  @override
  Future<double> getTorchLevel(int cameraId) async {
    final _FlashStrengthLevels? levels = await _getFlashStrengthLevels();
    if (levels == null) {
      return 1.0;
    }
    return _torchLevel ?? levels.torchDefault / levels.max;
  }

  /// Sets the torch strength of the [camera] in use, as a fraction of the
  /// maximum strength.
  ///
  /// The level is sent as `CaptureRequest.FLASH_STRENGTH_LEVEL` with Camera2
  /// interop while [FlashMode.torch] is the active flash mode.
  ///
  /// [cameraId] is not used.
  @override
  Future<void> setTorchLevel(int cameraId, double level) async {
    final _FlashStrengthLevels? levels = await _getFlashStrengthLevels();
    if (levels == null) {
      throw CameraException(
        'setTorchLevelFailed',
        'The torch strength of this camera cannot be adjusted.',
      );
    }

    _torchLevel = level.clamp(0.0, 1.0);
    if (torchEnabled) {
      await _setFlashStrengthLevel(levels.torchLevelFor(_torchLevel!));
    }
  }

  /// Reads the flash strength levels of the [camera] in use once, and returns
  /// null if its torch strength cannot be adjusted.
  Future<_FlashStrengthLevels?> _getFlashStrengthLevels() async {
    if (_flashStrengthLevelsLoaded) {
      return _flashStrengthLevels;
    }

    final camera2CameraInfo = Camera2CameraInfo.from(cameraInfo: cameraInfo!);
    final int? max = await camera2CameraInfo.getTorchStrengthMaxLevel();
    if (max != null && max > 1) {
      final int? torchDefault = await camera2CameraInfo.getTorchStrengthDefaultLevel();
      _flashStrengthLevels = _FlashStrengthLevels(
        max: max,
        torchDefault: (torchDefault ?? max).clamp(1, max),
        singleDefault: await camera2CameraInfo.getSingleStrengthDefaultLevel(),
      );
    } else {
      _flashStrengthLevels = null;
    }
    _flashStrengthLevelsLoaded = true;
    return _flashStrengthLevels;
  }

  /// Sends [level] as `CaptureRequest.FLASH_STRENGTH_LEVEL` with Camera2
  /// interop.
  ///
  /// Only call this for a camera with [_flashStrengthLevels], which requires
  /// API level 35 or above.
  Future<void> _setFlashStrengthLevel(int level) async {
    final camera2Control = Camera2CameraControl.from(cameraControl: cameraControl);
    final captureRequestOptions = CaptureRequestOptions(
      options: <CaptureRequestKey, Object?>{CaptureRequest.flashStrengthLevel: level},
    );

    try {
      await camera2Control.addCaptureRequestOptions(captureRequestOptions);
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(
        e.message ??
            'The camera was unable to set the torch strength level due to new options being unavailable or the camera being closed.',
      );
    }
  }

  /// Sets the JPEG compression quality for still image capture.
  ///
  /// CameraX only supports setting JPEG quality via `ImageCapture.Builder`
  /// at construction time, so this recreates the `ImageCapture` use case
  /// with the requested quality. The next call to [takePicture] will bind
  /// the new instance automatically.
  @override
  Future<void> setJpegImageQuality(int cameraId, int quality) async {
    _jpegQuality = quality;
    await _recreateImageCapture();
  }

  /// Returns whether the selected camera supports zero-shutter-lag capture.
  ///
  /// The default implementation returns `false`.
  @override
  Future<bool> isZeroShutterLagSupported(int cameraId) async {
    return cameraInfo?.isZslSupported() ?? false;
  }

  /// Enables or disables zero-shutter-lag capture for still image capture.
  ///
  /// CameraX only supports setting the capture mode via `ImageCapture.Builder`
  /// at construction time, so this recreates the `ImageCapture` use case with
  /// the requested mode. The next call to [takePicture] will bind the new
  /// instance automatically.
  ///
  /// If the selected camera does not support zero-shutter-lag, this only
  /// records the requested mode and skips recreating the use case.
  @override
  Future<void> setZeroShutterLagEnabled(int cameraId, bool enabled) async {
    _zeroShutterLagEnabled = enabled;
    if (!await isZeroShutterLagSupported(cameraId)) {
      return;
    }
    await _recreateImageCapture();
  }

  /// Recreates [imageCapture] from the currently requested settings
  /// ([_jpegQuality], [_zeroShutterLagEnabled]).
  ///
  /// CameraX only supports several `ImageCapture` settings via
  /// `ImageCapture.Builder` at construction time, so any change to one of
  /// them requires unbinding and recreating the whole use case. The next
  /// call to [takePicture] will bind the new instance automatically.
  ///
  /// If no camera has been created yet, this only updates the requested
  /// settings; [createCamera] applies them when the camera is created.
  Future<void> _recreateImageCapture() async {
    if (imageCapture == null) {
      return;
    }

    // Unbind the current ImageCapture if it exists and is bound.
    await _unbindUseCaseFromLifecycle(imageCapture!);

    // Recreate ImageCapture with the requested settings.
    // Preserve locked orientation if set, otherwise use default display rotation.
    final int targetRotation =
        _lockedCaptureOrientation ?? await deviceOrientationManager.getDefaultDisplayRotation();
    _appliedFlashMode = null;
    imageCapture = ImageCapture(
      resolutionSelector: _presetResolutionSelector,
      targetRotation: targetRotation,
      jpegQuality: _jpegQuality,
      zeroShutterLagEnabled: _zeroShutterLagEnabled,
    );
  }

  /// Prepare the capture session for video recording.
  ///
  /// This optimization is not used on Android, so this implementation is a
  /// no-op.
  @override
  Future<void> prepareForVideoRecording() {
    return Future<void>.value();
  }

  /// Configures and starts a video recording with the camera with ID [cameraId].
  /// Returns silently without doing anything if there is currently an active
  /// recording.
  ///
  /// If [videoOutputPath] is specified, the video will be saved to that path.
  /// Otherwise, it will be saved to a temporary directory.
  ///
  /// Note that the preset resolution is used to configure the recording, but
  /// 240p ([ResolutionPreset.low]) is unsupported and will fallback to
  /// configure the recording as the next highest available quality.
  ///
  /// This method is deprecated in favour of [startVideoCapturing].
  @override
  Future<void> startVideoRecording(
    int cameraId, {
    Duration? maxVideoDuration,
    String? videoOutputPath,
  }) async {
    // Ignore maxVideoDuration, as it is unimplemented and deprecated.
    return startVideoCapturing(VideoCaptureOptions(cameraId, videoOutputPath: videoOutputPath));
  }

  /// Starts a video recording and/or streaming session.
  ///
  /// Please see [VideoCaptureOptions] for documentation on the
  /// configuration options. `streamOptions` is ignored, since
  /// [CameraImageStreamOptions] does not currently define any options.
  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async {
    if (recording != null) {
      // There is currently an active recording, so do not start a new one.
      return;
    }
    unawaited(videoRecordingEventStreamQueue.cancel());
    videoRecordingEventStreamQueue = StreamQueue<VideoRecordEvent>(
      videoRecordingEventStreamController.stream,
    );
    final dynamic Function(CameraImageData)? streamCallback = options.streamCallback;
    if (streamCallback == null) {
      // For potential performance improvements, unbind imageAnalysis if not in use.
      // See https://developer.android.com/media/camera/camerax/architecture#combine-use-cases
      // for details.
      await _unbindUseCaseFromLifecycle(imageAnalysis!);
    } else {
      // Bind imageAnalysis before videoCapture and before the recording starts.
      // Binding it during a recording makes CameraX switch the preview and video
      // to stream sharing mid-recording, which can fail and leave the camera
      // session broken.
      await _bindUseCaseToLifecycle(imageAnalysis!, options.cameraId);
    }

    await _bindUseCaseToLifecycle(videoCapture!, options.cameraId);

    // Set target rotation to default CameraX rotation only if capture
    // orientation not locked.
    if (!captureOrientationLocked && shouldSetDefaultRotation) {
      await videoCapture!.setTargetRotation(
        await deviceOrientationManager.getDefaultDisplayRotation(),
      );
    }

    videoOutputPath =
        options.videoOutputPath ?? await systemServicesManager.getTempFilePath(videoPrefix, '.mp4');
    pendingRecording = await recorder!.prepareRecording(videoOutputPath!);

    if (options.enablePersistentRecording) {
      pendingRecording = await pendingRecording?.asPersistentRecording();
    }

    // Enable/disable recording audio as requested. If enabling audio is requested
    // and permission was not granted when the camera was created, then recording
    // audio will be disabled to respect the denied permission.
    pendingRecording = await pendingRecording!.withAudioEnabled(
      /* initialMuted */
      !enableRecordingAudio,
    );

    recording = await pendingRecording!.start(_videoRecordingEventListener);

    if (streamCallback != null) {
      onStreamedFrameAvailable(options.cameraId).listen(streamCallback);
    }

    // Wait for video recording to start and for the first frame to be recorded.
    await _waitForRecordingToStart();
  }

  /// Waits for the video recording to start and for the first frame to be recorded.
  Future<void> _waitForRecordingToStart() async {
    VideoRecordEvent event = await videoRecordingEventStreamQueue.next;
    while (true) {
      if (event is VideoRecordEventFinalize) {
        final int errorCode = event.error;
        recording = null;
        pendingRecording = null;
        await _unbindUseCaseFromLifecycle(videoCapture!);
        throw CameraException(
          'videoRecordingFailed',
          'Video recording finalized before recording started with error code $errorCode.',
        );
      }
      if (event is VideoRecordEventStatus) {
        final RecordingStats stats = await event.getRecordingStats();
        if (stats.numBytesRecorded > 0 || stats.recordedDurationNanos > 0) {
          break;
        }
      }
      event = await videoRecordingEventStreamQueue.next;
    }
  }

  /// Stops the video recording and returns the file where it was saved.
  /// Throws a CameraException if the recording is currently null, or if the
  /// videoOutputPath is null.
  ///
  /// If the videoOutputPath is null the recording objects are cleaned up
  /// so starting a new recording is possible.
  @override
  Future<XFile> stopVideoRecording(int cameraId) async {
    if (recording == null) {
      throw CameraException(
        'videoRecordingFailed',
        'Attempting to stop a '
            'video recording while no recording is in progress.',
      );
    }

    /// Stop the active recording and wait for the video recording to be finalized.
    await recording!.close();
    VideoRecordEvent event = await videoRecordingEventStreamQueue.next;
    while (event is! VideoRecordEventFinalize) {
      event = await videoRecordingEventStreamQueue.next;
    }
    recording = null;
    pendingRecording = null;

    if (videoOutputPath == null) {
      // Handle any errors with finalizing video recording.
      throw CameraException(
        'INVALID_PATH',
        'The platform did not return a path '
            'while reporting success. The platform should always '
            'return a valid path or report an error.',
      );
    }

    await _unbindUseCaseFromLifecycle(videoCapture!);

    if (event.hasError) {
      final int errorCode = event.error;
      throw CameraException(
        'videoRecordingFailed',
        'Video recording finalized with error: $errorCode',
      );
    }

    final videoFile = XFile(videoOutputPath!);
    cameraEventStreamController.add(VideoRecordedEvent(cameraId, videoFile, /* duration */ null));
    return videoFile;
  }

  /// Pause the current video recording of the camera with ID [cameraId] if it is not null.
  @override
  Future<void> pauseVideoRecording(int cameraId) async {
    if (recording != null) {
      await recording!.pause();
    }
  }

  /// Resume the current video recording of the camera with ID [cameraId] if it is not null.
  @override
  Future<void> resumeVideoRecording(int cameraId) async {
    if (recording != null) {
      await recording!.resume();
    }
  }

  @override
  bool supportsImageStreaming() => true;

  /// A new streamed frame is available from the camera with ID [cameraId].
  ///
  /// Listening to this stream will start streaming, and canceling will stop.
  /// To temporarily stop receiving frames, cancel, then listen again later.
  /// Pausing/resuming is not supported, as pausing the stream would cause
  /// very high memory usage, and will throw an exception due to the
  /// implementation using a broadcast [StreamController], which does not
  /// support those operations.
  ///
  /// If the camera was initialized with [ImageFormatGroup.nv21], then the
  /// streamed images will still have format [ImageFormatGroup.yuv420], but
  /// their image data will be formatted in NV21.
  ///
  /// [options] are not used.
  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) {
    cameraImageDataStreamController = StreamController<CameraImageData>(
      onListen: () async => _configureImageAnalysis(cameraId),
      onCancel: _onFrameStreamCancel,
    );
    return cameraImageDataStreamController!.stream;
  }

  // Methods for binding UseCases to the lifecycle of the camera controlled
  // by a ProcessCameraProvider instance:

  /// Binds [useCase] to the camera lifecycle controlled by the
  /// [processCameraProvider] if not already bound.
  ///
  /// [cameraId] used to build [CameraEvent]s should you wish to filter
  /// these based on a reference to a cameraId received from calling
  /// [createCamera].
  Future<void> _bindUseCaseToLifecycle(UseCase useCase, int cameraId) async {
    final bool useCaseIsBound = await processCameraProvider!.isBound(useCase);
    final bool useCaseIsPausedPreview = useCase is Preview && _previewIsPaused;

    if (useCaseIsBound || useCaseIsPausedPreview) {
      // Only bind if useCase is not already bound or preview is intentionally
      // paused.
      return;
    }

    camera = await processCameraProvider!.bindToLifecycle(cameraSelector!, <UseCase>[useCase]);

    await _updateCameraInfoAndLiveCameraState(cameraId);
  }

  /// Configures the [imageAnalysis] instance for image streaming.
  Future<void> _configureImageAnalysis(int cameraId) async {
    await _bindUseCaseToLifecycle(imageAnalysis!, cameraId);

    // Set target rotation to default CameraX rotation only if capture
    // orientation not locked.
    if (!captureOrientationLocked && shouldSetDefaultRotation) {
      await imageAnalysis!.setTargetRotation(
        await deviceOrientationManager.getDefaultDisplayRotation(),
      );
    }

    // Create and set Analyzer that can read image data for image streaming.
    final weakThis = WeakReference<AndroidCameraCameraX>(this);
    Future<void> analyze(ImageProxy imageProxy) async {
      final List<PlaneProxy> planes = await imageProxy.getPlanes();
      final cameraImagePlanes = <CameraImagePlane>[];

      // Determine image planes.
      if (_imageAnalysisOutputImageFormat == imageAnalysisOutputImageFormatNv21) {
        // Convert three generically YUV_420_888 formatted image planes into one singular
        // NV21 formatted image plane if NV21 was requested for image streaming. The conversion
        // should be null safe.
        final Uint8List bytes = await ImageProxyUtils.getNv21Buffer(
          imageProxy.width,
          imageProxy.height,
          planes,
        );

        cameraImagePlanes.add(
          CameraImagePlane(
            bytes: bytes,
            bytesPerRow: imageProxy.width,
            // NV21 has 1.5 bytes per pixel (Y plane has width * height; VU plane has width * height / 2),
            // but this is rounded up because an int is expected. camera_android reports the same.
            bytesPerPixel: 1,
          ),
        );
      } else {
        for (final plane in planes) {
          cameraImagePlanes.add(
            CameraImagePlane(
              bytes: plane.buffer,
              bytesPerRow: plane.rowStride,
              bytesPerPixel: plane.pixelStride,
            ),
          );
        }
      }

      // Determine image format.
      CameraImageFormat? cameraImageFormat;

      if (_imageAnalysisOutputImageFormat == imageAnalysisOutputImageFormatNv21) {
        // Manually override ImageFormat to NV21 if set for image streaming as CameraX
        // still reports YUV_420_888 if the underlying format is NV21.
        cameraImageFormat = const CameraImageFormat(
          ImageFormatGroup.nv21,
          raw: imageProxyFormatNv21,
        );
      } else {
        final int imageRawFormat = imageProxy.format;
        cameraImageFormat = CameraImageFormat(
          _imageFormatGroupFromPlatformData(imageRawFormat),
          raw: imageRawFormat,
        );
      }

      // Send out CameraImageData.
      final cameraImageData = CameraImageData(
        format: cameraImageFormat,
        planes: cameraImagePlanes,
        height: imageProxy.height,
        width: imageProxy.width,
      );

      weakThis.target!.cameraImageDataStreamController!.add(cameraImageData);
      await imageProxy.close();
    }

    await imageAnalysis!.setAnalyzer(Analyzer(analyze: (_, ImageProxy image) => analyze(image)));
  }

  /// Unbinds [useCase] from camera lifecycle controlled by the
  /// [processCameraProvider] if not already unbound.
  Future<void> _unbindUseCaseFromLifecycle(UseCase useCase) async {
    final bool useCaseIsBound = await processCameraProvider!.isBound(useCase);
    if (!useCaseIsBound) {
      return;
    }

    await processCameraProvider!.unbind(<UseCase>[useCase]);
  }

  // Methods for configuring image streaming:

  /// The [onCancel] callback for the stream controller used for image
  /// streaming.
  ///
  /// Removes the previously set analyzer on the [imageAnalysis] instance, since
  /// image information should no longer be streamed.
  FutureOr<void> _onFrameStreamCancel() async {
    await imageAnalysis!.clearAnalyzer();
  }

  /// Converts [ImageFormatGroup]s to Android ImageAnalysis output format constants.
  ///
  /// See https://developer.android.com/reference/androidx/camera/core/ImageAnalysis.
  int? _imageAnalysisOutputFormatFromImageFormatGroup(dynamic format) {
    switch (format) {
      case ImageFormatGroup.yuv420:
        return imageAnalysisOutputImageFormatYuv420_888;
      case ImageFormatGroup.nv21:
        return imageAnalysisOutputImageFormatNv21;
    }

    return null;
  }

  /// Converts from Android ImageFormat constants to [ImageFormatGroup]s.
  ///
  /// See https://developer.android.com/reference/android/graphics/ImageFormat.
  ImageFormatGroup _imageFormatGroupFromPlatformData(dynamic data) {
    switch (data) {
      case imageProxyFormatYuv420_888: // android.graphics.ImageFormat.YUV_420_888
        return ImageFormatGroup.yuv420;
      case imageProxyFormatNv21: // android.graphics.ImageFormat.NV21
        return ImageFormatGroup.nv21;
      case imageProxyFormatJpeg: // android.graphics.ImageFormat.JPEG
        return ImageFormatGroup.jpeg;
    }

    return ImageFormatGroup.unknown;
  }

  // Methods concerning camera state:

  /// Updates [cameraInfo] and [cameraControl] to the information corresponding
  /// to [camera] and adds observers to the [LiveData] of the [CameraState] of
  /// the current [camera], saved as [liveCameraState].
  ///
  /// If a previous [liveCameraState] was stored, existing observers are
  /// removed, as well.
  Future<void> _updateCameraInfoAndLiveCameraState(int cameraId) async {
    cameraInfo = (await camera!.getCameraInfo()) as CameraInfo;
    cameraControl = camera!.cameraControl;
    _torchLevel = null;
    _flashStrengthLevels = null;
    _flashStrengthLevelsLoaded = false;
    await liveCameraState?.removeObservers();
    liveCameraState = await cameraInfo!.getCameraState();
    await liveCameraState!.observe(_createCameraClosingObserver(cameraId));
  }

  /// Creates [Observer] of the [CameraState] that will:
  ///
  ///  * Send a [CameraClosingEvent] if the [CameraState] indicates that the
  ///    camera has begun to close.
  ///  * Send a [CameraErrorEvent] if the [CameraState] indicates that the
  ///    camera is in error state.
  Observer<CameraState> _createCameraClosingObserver(int cameraId) {
    final weakThis = WeakReference<AndroidCameraCameraX>(this);

    // Callback method used to implement the behavior described above:
    void onChanged(CameraState state) {
      if (state.type == CameraStateType.closing) {
        weakThis.target!.cameraEventStreamController.add(CameraClosingEvent(cameraId));
      }
      if (state.error != null) {
        late final String errorDescription;
        switch (state.error!.code) {
          case CameraStateErrorCode.cameraInUse:
            errorDescription =
                'The camera was already in use, possibly by a higher-priority camera client.';
          case CameraStateErrorCode.maxCamerasInUse:
            errorDescription =
                'The limit number of open cameras has been reached, and more cameras cannot be opened until other instances are closed.';
          case CameraStateErrorCode.otherRecoverableError:
            errorDescription =
                'The camera device has encountered a recoverable error. CameraX will attempt to recover from the error.';
          case CameraStateErrorCode.streamConfig:
            errorDescription = 'Configuring the camera has failed.';
          case CameraStateErrorCode.cameraDisabled:
            errorDescription =
                'The camera device could not be opened due to a device policy. Thia may be caused by a client from a background process attempting to open the camera.';
          case CameraStateErrorCode.cameraFatalError:
            errorDescription =
                'The camera was closed due to a fatal error. This may require the Android device be shut down and restarted to restore camera function or may indicate a persistent camera hardware problem.';
          case CameraStateErrorCode.doNotDisturbModeEnabled:
            errorDescription =
                'The camera could not be opened because "Do Not Disturb" mode is enabled. Please disable this mode, and try opening the camera again.';
          case CameraStateErrorCode.unknown:
            errorDescription = 'There was an unspecified issue with the current camera state.';
        }
        weakThis.target!.cameraEventStreamController.add(
          CameraErrorEvent(cameraId, errorDescription),
        );
      }
    }

    return Observer<CameraState>(onChanged: (_, CameraState value) => onChanged(value));
  }

  // Methods for mapping Flutter camera constants to CameraX constants:

  /// Returns [CameraSelector] lens direction that maps to specified
  /// [CameraLensDirection].
  LensFacing _getCameraSelectorLensDirection(CameraLensDirection lensDirection) {
    switch (lensDirection) {
      case CameraLensDirection.front:
        return LensFacing.front;
      case CameraLensDirection.back:
        return LensFacing.back;
      case CameraLensDirection.external:
        return LensFacing.external;
    }
  }

  /// Returns [Surface] constant for counter-clockwise degrees of rotation from
  /// [DeviceOrientation.portraitUp] required to reach the specified
  /// [DeviceOrientation].
  int _getRotationConstantFromDeviceOrientation(DeviceOrientation orientation) {
    switch (orientation) {
      case DeviceOrientation.portraitUp:
        return Surface.rotation0;
      case DeviceOrientation.landscapeLeft:
        return Surface.rotation90;
      case DeviceOrientation.portraitDown:
        return Surface.rotation180;
      case DeviceOrientation.landscapeRight:
        return Surface.rotation270;
    }
  }

  /// Returns the [ResolutionSelector] that maps to the specified resolution
  /// preset for camera [UseCase]s.
  ///
  /// If the specified [preset] is unavailable, the camera will fall back to the
  /// closest lower resolution available.
  ResolutionSelector? _getResolutionSelectorFromPreset(ResolutionPreset? preset) {
    const ResolutionStrategyFallbackRule fallbackRule =
        ResolutionStrategyFallbackRule.closestLowerThenHigher;

    CameraSize? boundSize;
    AspectRatio? aspectRatio;
    ResolutionStrategy? resolutionStrategy;
    switch (preset) {
      case ResolutionPreset.low:
        boundSize = CameraSize(width: 320, height: 240);
        aspectRatio = AspectRatio.ratio4To3;
      case ResolutionPreset.medium:
        boundSize = CameraSize(width: 720, height: 480);
      case ResolutionPreset.high:
        boundSize = CameraSize(width: 1280, height: 720);
        aspectRatio = AspectRatio.ratio16To9;
      case ResolutionPreset.veryHigh:
        boundSize = CameraSize(width: 1920, height: 1080);
        aspectRatio = AspectRatio.ratio16To9;
      case ResolutionPreset.ultraHigh:
        boundSize = CameraSize(width: 3840, height: 2160);
        aspectRatio = AspectRatio.ratio16To9;
      case ResolutionPreset.max:
        // Automatically set strategy to choose highest available.
        resolutionStrategy = ResolutionStrategy.highestAvailableStrategy;
        return ResolutionSelector(
          resolutionStrategy: resolutionStrategy,
          allowedResolutionMode:
              ResolutionSelectorAllowedResolutionMode.preferHigherResolutionOverCaptureRate,
        );
      case null:
        // If no preset is specified, default to CameraX's default behavior
        // for each UseCase.
        return null;
    }

    resolutionStrategy = ResolutionStrategy(
      boundSize: CameraSize(width: boundSize.width, height: boundSize.height),
      fallbackRule: fallbackRule,
    );
    final resolutionFilter = ResolutionFilter.createWithOnePreferredSize(preferredSize: boundSize);
    final AspectRatioStrategy? aspectRatioStrategy = aspectRatio == null
        ? null
        : AspectRatioStrategy(
            preferredAspectRatio: aspectRatio,
            fallbackRule: AspectRatioStrategyFallbackRule.auto,
          );
    return ResolutionSelector(
      resolutionStrategy: resolutionStrategy,
      resolutionFilter: resolutionFilter,
      aspectRatioStrategy: aspectRatioStrategy,
    );
  }

  /// Returns the [QualitySelector] that maps to the specified resolution
  /// preset for the camera used only for video capture.
  ///
  /// If the specified [preset] is unavailable, the camera will fall back to the
  /// closest lower resolution available.
  QualitySelector? _getQualitySelectorFromPreset(ResolutionPreset? preset) {
    VideoQuality? videoQuality;
    switch (preset) {
      case ResolutionPreset.low:
      // 240p is not supported by CameraX.
      case ResolutionPreset.medium:
        videoQuality = VideoQuality.SD;
      case ResolutionPreset.high:
        videoQuality = VideoQuality.HD;
      case ResolutionPreset.veryHigh:
        videoQuality = VideoQuality.FHD;
      case ResolutionPreset.ultraHigh:
        videoQuality = VideoQuality.UHD;
      case ResolutionPreset.max:
        videoQuality = VideoQuality.highest;
      case null:
        // If no preset is specified, default to CameraX's default behavior
        // for each UseCase.
        return null;
    }

    // We will choose the next highest video quality if the one desired
    // is unavailable.
    final fallbackStrategy = FallbackStrategy.lowerQualityOrHigherThan(quality: videoQuality);

    return QualitySelector.from(quality: videoQuality, fallbackStrategy: fallbackStrategy);
  }

  // Methods for configuring auto-focus and auto-exposure:

  Future<bool> _startFocusAndMeteringForPoint({
    required Point<double>? point,
    required MeteringMode meteringMode,
    bool disableAutoCancel = false,
  }) async {
    MeteringPoint? meteringPoint;
    if (point != null) {
      if (point.x < 0 || point.x > 1 || point.y < 0 || point.y > 1) {
        throw CameraException(
          'pointInvalid',
          'The coordinates of a metering point for an auto-focus or auto-exposure action must be within (0,0) and (1,1), but a point with coordinates (${point.x}, ${point.y}) was provided for metering mode $meteringMode.',
        );
      }

      final meteringPointFactory = DisplayOrientedMeteringPointFactory(
        width: 1.0,
        height: 1.0,
        cameraInfo: cameraInfo!,
      );
      meteringPoint = await meteringPointFactory.createPoint(point.x, point.y);
    }
    return _startFocusAndMeteringFor(
      meteringPoint: meteringPoint,
      meteringMode: meteringMode,
      disableAutoCancel: disableAutoCancel,
    );
  }

  /// Starts a focus and metering action and returns whether or not it was
  /// successful.
  ///
  /// This method will modify and start the current action's [MeteringPoint]s
  /// overriden with the [meteringPoint] provided for the specified
  /// [meteringMode] type only, with all other metering points of other modes
  /// left untouched. If no current action exists, only the specified
  /// [meteringPoint] will be set. Thus, the focus and metering action started
  /// will only contain at most the one most recently set metering point for
  /// each metering mode: AF, AE, AWB.
  ///
  /// Thus, if [meteringPoint] is non-null, this action includes:
  ///   * metering points and their modes previously added to
  ///     [currentFocusMeteringAction] that do not share a metering mode with
  ///     [meteringPoint] (if [currentFocusMeteringAction] is non-null) and
  ///   * [meteringPoint] with the specified [meteringMode].
  /// If [meteringPoint] is null and [currentFocusMeteringAction] is non-null,
  /// this action includes only metering points and their modes previously added
  /// to [currentFocusMeteringAction] that do not share a metering mode with
  /// [meteringPoint]. If [meteringPoint] and [currentFocusMeteringAction] are
  /// null, then focus and metering will be canceled.
  Future<bool> _startFocusAndMeteringFor({
    required MeteringPoint? meteringPoint,
    required MeteringMode meteringMode,
    bool disableAutoCancel = false,
  }) async {
    if (meteringPoint == null) {
      // Try to clear any metering point from previous action with the specified
      // meteringMode.
      if (currentFocusMeteringAction == null) {
        // Attempting to clear a metering point from a previous action, but no
        // such action exists.
        return false;
      }

      final Iterable<(MeteringPoint, MeteringMode)> originalMeteringPoints = _combineMeteringPoints(
        currentFocusMeteringAction!,
      );

      // Remove metering point with specified meteringMode from current focus
      // and metering action, as only one focus or exposure point may be set
      // at once in this plugin.
      final List<(MeteringPoint, MeteringMode)> newMeteringPointInfos = originalMeteringPoints
          .where(
            ((MeteringPoint, MeteringMode) meteringPointInfo) =>
                // meteringPointInfo may technically include points without a
                // mode specified, but this logic is safe because this plugin
                // only uses points that explicitly have mode
                // FocusMeteringAction.flagAe or FocusMeteringAction.flagAf.
                meteringPointInfo.$2 != meteringMode,
          )
          .toList();

      if (newMeteringPointInfos.isEmpty) {
        // If no other metering points were specified, cancel any previously
        // started focus and metering actions.
        await cameraControl.cancelFocusAndMetering();
        currentFocusMeteringAction = null;
        return true;
      }
      // Create builder to potentially add more MeteringPoints to.
      final actionBuilder = FocusMeteringActionBuilder.withMode(
        point: newMeteringPointInfos.first.$1,
        mode: newMeteringPointInfos.first.$2,
      );
      if (disableAutoCancel) {
        unawaited(actionBuilder.disableAutoCancel());
      }

      // Add any additional metering points in order as specified by input lists.
      newMeteringPointInfos.skip(1).forEach(((MeteringPoint point, MeteringMode) info) {
        actionBuilder.addPointWithMode(info.$1, info.$2);
      });
      currentFocusMeteringAction = await actionBuilder.build();
    } else {
      // Add new metering point with specified meteringMode, which may involve
      // replacing a metering point with the same specified meteringMode from
      // the current focus and metering action.
      var newMeteringPointInfos = <(MeteringPoint, MeteringMode)>[];

      if (currentFocusMeteringAction != null) {
        final Iterable<(MeteringPoint, MeteringMode)> originalMeteringPoints =
            _combineMeteringPoints(currentFocusMeteringAction!);

        newMeteringPointInfos = originalMeteringPoints
            .where(
              ((MeteringPoint, MeteringMode) meteringPointInfo) =>
                  // meteringPointInfo may technically include points without a
                  // mode specified, but this logic is safe because this plugin
                  // only uses points that explicitly have mode
                  // FocusMeteringAction.flagAe or FocusMeteringAction.flagAf.
                  meteringPointInfo.$2 != meteringMode,
            )
            .toList();
      }

      newMeteringPointInfos.add((meteringPoint, meteringMode));

      final actionBuilder = FocusMeteringActionBuilder.withMode(
        point: newMeteringPointInfos.first.$1,
        mode: newMeteringPointInfos.first.$2,
      );

      if (disableAutoCancel) {
        unawaited(actionBuilder.disableAutoCancel());
      }

      newMeteringPointInfos.skip(1).forEach(((MeteringPoint point, MeteringMode mode) info) {
        actionBuilder.addPointWithMode(info.$1, info.$2);
      });
      currentFocusMeteringAction = await actionBuilder.build();
    }

    try {
      final FocusMeteringResult? result = await cameraControl.startFocusAndMetering(
        currentFocusMeteringAction!,
      );

      return result?.isFocusSuccessful ?? false;
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(e.message ?? 'Starting focus and metering failed.');
      // Surfacing error to differentiate an operation cancellation from an
      // illegal argument exception at a plugin layer.
      rethrow;
    }
  }

  // Combines the metering points and metering modes of a `FocusMeteringAction`
  // into a single list.
  Iterable<(MeteringPoint, MeteringMode)> _combineMeteringPoints(
    FocusMeteringAction focusMeteringAction,
  ) {
    Iterable<(MeteringPoint, MeteringMode)> toMeteringPointRecords(
      Iterable<MeteringPoint> points,
      MeteringMode mode,
    ) {
      return points.map((MeteringPoint point) => (point, mode));
    }

    return <(MeteringPoint, MeteringMode)>[
      ...toMeteringPointRecords(focusMeteringAction.meteringPointsAf, MeteringMode.af),
      ...toMeteringPointRecords(focusMeteringAction.meteringPointsAe, MeteringMode.ae),
      ...toMeteringPointRecords(focusMeteringAction.meteringPointsAwb, MeteringMode.awb),
    ];
  }

  Future<void> _enableTorchMode(bool value) async {
    try {
      await cameraControl.enableTorch(value);
    } on PlatformException catch (e) {
      cameraErrorStreamController.add(e.message ?? 'The camera was unable to change torch modes.');
    }
  }

  static DeviceOrientation _deserializeDeviceOrientation(String orientation) {
    switch (orientation) {
      case 'LANDSCAPE_LEFT':
        return DeviceOrientation.landscapeLeft;
      case 'LANDSCAPE_RIGHT':
        return DeviceOrientation.landscapeRight;
      case 'PORTRAIT_DOWN':
        return DeviceOrientation.portraitDown;
      case 'PORTRAIT_UP':
        return DeviceOrientation.portraitUp;
      default:
        throw ArgumentError('"$orientation" is not a valid DeviceOrientation value');
    }
  }
}

/// The flash strength levels of a camera that supports adjusting the torch
/// strength.
class _FlashStrengthLevels {
  const _FlashStrengthLevels({
    required this.max,
    required this.torchDefault,
    required this.singleDefault,
  });

  /// `FLASH_TORCH_STRENGTH_MAX_LEVEL`, greater than 1.
  final int max;

  /// `FLASH_TORCH_STRENGTH_DEFAULT_LEVEL`, between 1 and [max].
  final int torchDefault;

  /// `FLASH_SINGLE_STRENGTH_DEFAULT_LEVEL`, if the camera reports it.
  final int? singleDefault;

  /// The `FLASH_STRENGTH_LEVEL` for a torch strength given as a fraction of
  /// the maximum strength.
  int torchLevelFor(double fraction) => (fraction * max).round().clamp(1, max);
}
