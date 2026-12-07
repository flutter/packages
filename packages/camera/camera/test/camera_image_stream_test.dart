// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'camera_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockStreamingCameraPlatform mockPlatform;

  setUp(() {
    mockPlatform = MockStreamingCameraPlatform();
    CameraPlatform.instance = mockPlatform;
  });

  test('startImageStream() throws $CameraException when uninitialized', () {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );

    expect(
      () => cameraController.startImageStream((CameraImage image) {}),
      throwsA(
        isA<CameraException>()
            .having((CameraException error) => error.code, 'code', 'Uninitialized CameraController')
            .having(
              (CameraException error) => error.description,
              'description',
              'startImageStream() was called on an uninitialized CameraController.',
            ),
      ),
    );
  });

  test('startImageStream() throws $CameraException when recording videos', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );

    await cameraController.initialize();

    cameraController.value = cameraController.value.copyWith(isRecordingVideo: true);

    expect(
      () => cameraController.startImageStream((CameraImage image) {}),
      throwsA(
        isA<CameraException>().having(
          (CameraException error) => error.description,
          'A video recording is already started.',
          'startImageStream was called while a video is being recorded.',
        ),
      ),
    );
  });
  test('startImageStream() throws $CameraException when already streaming images', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );
    await cameraController.initialize();

    cameraController.value = cameraController.value.copyWith(isStreamingImages: true);
    expect(
      () => cameraController.startImageStream((CameraImage image) {}),
      throwsA(
        isA<CameraException>().having(
          (CameraException error) => error.description,
          'A camera has started streaming images.',
          'startImageStream was called while a camera was streaming images.',
        ),
      ),
    );
  });

  test('startImageStream() calls CameraPlatform', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );
    await cameraController.initialize();

    await cameraController.startImageStream((CameraImage image) {});

    expect(mockPlatform.streamCallLog, <String>[
      'supportsImageStreaming',
      'onStreamedFrameAvailable',
      'listen',
    ]);
  });

  test('stopImageStream() throws $CameraException when uninitialized', () {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );

    expect(
      cameraController.stopImageStream,
      throwsA(
        isA<CameraException>()
            .having((CameraException error) => error.code, 'code', 'Uninitialized CameraController')
            .having(
              (CameraException error) => error.description,
              'description',
              'stopImageStream() was called on an uninitialized CameraController.',
            ),
      ),
    );
  });

  test('stopImageStream() throws $CameraException when not streaming images', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );
    await cameraController.initialize();

    expect(
      cameraController.stopImageStream,
      throwsA(
        isA<CameraException>().having(
          (CameraException error) => error.description,
          'No camera is streaming images',
          'stopImageStream was called when no camera is streaming images.',
        ),
      ),
    );
  });

  test('stopImageStream() intended behaviour', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );
    await cameraController.initialize();
    await cameraController.startImageStream((CameraImage image) {});
    await cameraController.stopImageStream();

    expect(mockPlatform.streamCallLog, <String>[
      'supportsImageStreaming',
      'onStreamedFrameAvailable',
      'listen',
      'supportsImageStreaming',
      'cancel',
    ]);
  });

  test('A pending stop keeps a restarted stream available to stop', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );
    addTearDown(cameraController.dispose);
    await cameraController.initialize();
    await cameraController.startImageStream((CameraImage image) {});

    final cancellation = Completer<void>();
    mockPlatform.pendingCancellation = cancellation.future;
    final Future<void> stopping = cameraController.stopImageStream();
    await cameraController.startImageStream((CameraImage image) {});
    cancellation.complete();
    await stopping;

    await cameraController.stopImageStream();
    expect(mockPlatform.streamCallLog.where((String call) => call == 'cancel'), hasLength(2));
  });

  test('startVideoRecording() can stream images', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );

    await cameraController.initialize();

    await cameraController.startVideoRecording(onAvailable: (CameraImage image) {});

    expect(mockPlatform.streamCallLog.contains('startVideoCapturing with stream'), isTrue);
  });

  test('startVideoRecording() by default does not stream', () async {
    final cameraController = CameraController(
      const CameraDescription(
        name: 'cam',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      ),
      ResolutionPreset.max,
    );

    await cameraController.initialize();

    await cameraController.startVideoRecording();

    expect(mockPlatform.streamCallLog.contains('startVideoCapturing'), isTrue);
  });
}

class MockStreamingCameraPlatform extends MockCameraPlatform {
  List<String> streamCallLog = <String>[];
  Future<void>? pendingCancellation;

  StreamController<CameraImageData>? _streamController;

  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) {
    streamCallLog.add('onStreamedFrameAvailable');
    _streamController = StreamController<CameraImageData>(
      onListen: _onFrameStreamListen,
      onCancel: _onFrameStreamCancel,
    );
    return _streamController!.stream;
  }

  @override
  Future<void> startVideoRecording(int cameraId, {Duration? maxVideoDuration}) {
    streamCallLog.add('startVideoRecording');
    // Ignore maxVideoDuration, as it is unimplemented and deprecated.
    return super.startVideoRecording(cameraId);
  }

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) {
    if (options.streamCallback == null) {
      streamCallLog.add('startVideoCapturing');
    } else {
      streamCallLog.add('startVideoCapturing with stream');
    }
    return super.startVideoCapturing(options);
  }

  void _onFrameStreamListen() {
    streamCallLog.add('listen');
  }

  @override
  bool supportsImageStreaming() {
    streamCallLog.add('supportsImageStreaming');
    return true;
  }

  FutureOr<void> _onFrameStreamCancel() async {
    streamCallLog.add('cancel');
    _streamController = null;
    await pendingCancellation;
  }
}
