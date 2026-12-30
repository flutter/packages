// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui';

import 'package:async/async.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
// ignore_for_file: implementation_imports
import 'package:camera_web/src/camera.dart';
import 'package:camera_web/src/types/types.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mockito/mockito.dart';
import 'package:web/web.dart';

import 'helpers/helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Camera', () {
    const textureId = 1;

    late MockWindow mockWindow;
    late MockNavigator mockNavigator;
    late MockMediaDevices mockMediaDevices;

    late Window window;
    late Navigator navigator;
    late MediaDevices mediaDevices;

    late MediaStream mediaStream;
    late MockCameraService cameraService;

    setUp(() {
      mockWindow = MockWindow();
      mockNavigator = MockNavigator();
      mockMediaDevices = MockMediaDevices();

      window = createJSInteropWrapper(mockWindow) as Window;
      navigator = createJSInteropWrapper(mockNavigator) as Navigator;
      mediaDevices = createJSInteropWrapper(mockMediaDevices) as MediaDevices;

      mockWindow.navigator = navigator;
      mockNavigator.mediaDevices = mediaDevices;

      cameraService = MockCameraService();

      final HTMLVideoElement videoElement = getVideoElementWithBlankStream(const Size(10, 10));
      mediaStream = videoElement.captureStream();

      when(
        cameraService.getMediaStreamForOptions(any, cameraId: anyNamed('cameraId')),
      ).thenAnswer((_) => Future<MediaStream>.value(mediaStream));

      when(cameraService.hasPropertyOffScreenCanvas()).thenAnswer((_) => true);

      when(cameraService.hasMediaStreamTrackProcessor()).thenAnswer((_) => true);
    });

    group('initialize', () {
      testWidgets('calls CameraService.getMediaStreamForOptions '
          'with provided options', (WidgetTester tester) async {
        final options = CameraOptions(
          video: VideoConstraints(
            facingMode: FacingModeConstraint.exact(CameraType.user),
            width: const VideoSizeConstraint(ideal: 200),
          ),
        );

        final camera = Camera(textureId: textureId, options: options, cameraService: cameraService);

        await camera.initialize();

        verify(cameraService.getMediaStreamForOptions(options, cameraId: textureId)).called(1);
      });

      testWidgets('creates a video element '
          'with correct properties', (WidgetTester tester) async {
        const audioConstraints = AudioConstraints(enabled: true);
        final videoConstraints = VideoConstraints(
          facingMode: FacingModeConstraint(CameraType.user),
        );

        final camera = Camera(
          textureId: textureId,
          options: CameraOptions(audio: audioConstraints, video: videoConstraints),
          cameraService: cameraService,
        );

        await camera.initialize();

        expect(camera.videoElement, isNotNull);
        expect(camera.videoElement.autoplay, isFalse);
        expect(camera.videoElement.muted, isTrue);
        expect(camera.videoElement.srcObject, mediaStream);
        expect(camera.videoElement.attributes.getNamedItem('playsinline'), isNotNull);

        expect(camera.videoElement.style.transformOrigin, equals('center center'));
        expect(camera.videoElement.style.pointerEvents, equals('none'));
        expect(camera.videoElement.style.width, equals('100%'));
        expect(camera.videoElement.style.height, equals('100%'));
        expect(camera.videoElement.style.objectFit, equals('cover'));
      });

      testWidgets('flips the video element horizontally '
          'for a back camera', (WidgetTester tester) async {
        final videoConstraints = VideoConstraints(
          facingMode: FacingModeConstraint(CameraType.environment),
        );

        final camera = Camera(
          textureId: textureId,
          options: CameraOptions(video: videoConstraints),
          cameraService: cameraService,
        );

        await camera.initialize();

        expect(camera.videoElement.style.transform, equals('scaleX(-1)'));
      });

      testWidgets('creates a wrapping div element '
          'with correct properties', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.divElement, isNotNull);
        expect(camera.divElement.style.objectFit, equals('cover'));
        final array =
            (globalContext['Array']! as JSObject).callMethod(
                  'from'.toJS,
                  camera.divElement.children,
                )
                as JSArray<Element>?;
        expect(array?.toDart, contains(camera.videoElement));
      });

      testWidgets('initializes the camera stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.stream, mediaStream);
      });

      testWidgets('throws an exception '
          'when CameraService.getMediaStreamForOptions throws', (WidgetTester tester) async {
        final exception = Exception('A media stream exception occured.');

        when(
          cameraService.getMediaStreamForOptions(any, cameraId: anyNamed('cameraId')),
        ).thenThrow(exception);

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        expect(camera.initialize, throwsA(exception));
      });
    });

    group('play', () {
      testWidgets('starts playing the video element', (WidgetTester tester) async {
        var startedPlaying = false;

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        final StreamSubscription<Event> cameraPlaySubscription = camera.videoElement.onPlay.listen(
          (Event event) => startedPlaying = true,
        );

        await camera.play();

        expect(startedPlaying, isTrue);

        await cameraPlaySubscription.cancel();
      });

      testWidgets('initializes the camera stream '
          'from CameraService.getMediaStreamForOptions '
          'if it does not exist', (WidgetTester tester) async {
        const options = CameraOptions(
          video: VideoConstraints(width: VideoSizeConstraint(ideal: 100)),
        );

        final camera = Camera(textureId: textureId, options: options, cameraService: cameraService);

        await camera.initialize();

        /// Remove the video element's source
        /// by stopping the camera.
        camera.stop();

        await camera.play();

        // Should be called twice: for initialize and play.
        verify(cameraService.getMediaStreamForOptions(options, cameraId: textureId)).called(2);

        expect(camera.videoElement.srcObject, mediaStream);
        expect(camera.stream, mediaStream);
      });
    });

    group('pause', () {
      testWidgets('pauses the camera stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.play();

        expect(camera.videoElement.paused, isFalse);

        camera.pause();

        expect(camera.videoElement.paused, isTrue);
      });
    });

    group('stop', () {
      testWidgets('resets the camera stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.play();

        camera.stop();

        expect(camera.videoElement.srcObject, isNull);
        expect(camera.stream, isNull);
      });
    });

    group('takePicture', () {
      testWidgets('returns a captured picture', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.play();

        final XFile pictureFile = await camera.takePicture();

        expect(pictureFile, isNotNull);
      });

      testWidgets('respects jpegImageQuality when capturing a picture', (
        WidgetTester tester,
      ) async {
        const width = 200;
        const height = 200;
        final sourceCanvas = HTMLCanvasElement()
          ..width = width
          ..height = height;
        final CanvasRenderingContext2D context = sourceCanvas.context2D;
        // Draw a multi-colored pattern so JPEG compression quality produces
        // noticeably different file sizes.
        void drawPattern() {
          for (var y = 0; y < height; y += 10) {
            for (var x = 0; x < width; x += 10) {
              final int r = x * 255 ~/ width;
              final int g = y * 255 ~/ height;
              final int b = (x + y) * 127 ~/ (width + height);
              context
                ..fillStyle = 'rgb($r, $g, $b)'.toJS
                ..fillRect(x, y, 10, 10);
            }
          }
        }

        final MediaStream patternedStream = sourceCanvas.captureStream();
        final timer = Timer.periodic(const Duration(milliseconds: 16), (_) => drawPattern());
        addTearDown(timer.cancel);
        drawPattern();
        when(
          cameraService.getMediaStreamForOptions(any, cameraId: anyNamed('cameraId')),
        ).thenAnswer((_) => Future<MediaStream>.value(patternedStream));

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.play();

        camera.setJpegImageQuality(10);
        final XFile lowQualityPicture = await camera.takePicture();
        final Uint8List lowQualityBytes = await lowQualityPicture.readAsBytes();

        camera.setJpegImageQuality(100);
        final XFile highQualityPicture = await camera.takePicture();
        final Uint8List highQualityBytes = await highQualityPicture.readAsBytes();

        // Both files should be valid JPEG images (SOI marker 0xFF 0xD8).
        expect(lowQualityBytes.length, greaterThan(2));
        expect(lowQualityBytes[0], equals(0xFF));
        expect(lowQualityBytes[1], equals(0xD8));
        expect(highQualityBytes.length, greaterThan(2));
        expect(highQualityBytes[0], equals(0xFF));
        expect(highQualityBytes[1], equals(0xD8));

        expect(highQualityBytes.length, greaterThan(lowQualityBytes.length));
      });

      testWidgets('throws a CameraWebException '
          'when the video has no dimensions', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..videoElement = HTMLVideoElement();

        expect(
          camera.takePicture,
          throwsA(
            isA<CameraWebException>()
                .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                .having((CameraWebException e) => e.code, 'code', CameraErrorCode.unknown),
          ),
        );
      });

      group('enables the torch mode '
          'when taking a picture', () {
        late MockMediaStreamTrack mockVideoTrack;
        late List<MediaStreamTrack> videoTracks;
        late MediaStream videoStream;
        late HTMLVideoElement videoElement;

        setUp(() {
          mockVideoTrack = MockMediaStreamTrack();
          videoTracks = <MediaStreamTrack>[
            createJSInteropWrapper(mockVideoTrack) as MediaStreamTrack,
            createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
          ];
          videoStream = createJSInteropWrapper(FakeMediaStream(videoTracks)) as MediaStream;

          videoElement = getVideoElementWithBlankStream(const Size(100, 100))..muted = true;

          mockVideoTrack.getCapabilities = () {
            return capabilitiesWithTorch(true.toJS);
          }.toJS;
        });

        testWidgets('if the flash mode is auto', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..window = window
            ..stream = videoStream
            ..videoElement = videoElement
            ..flashMode = FlashMode.auto;

          await camera.play();

          final capturedConstraints = <MediaTrackConstraints>[];
          mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
            if (constraints != null) {
              capturedConstraints.add(constraints);
            }
            return Future<JSAny?>.value().toJS;
          }.toJS;

          final XFile _ = await camera.takePicture();

          expect(capturedConstraints.length, 2);
          expect(capturedConstraints[0].torch.dartify(), true);
          expect(capturedConstraints[1].torch.dartify(), false);
        });

        testWidgets('if the flash mode is always', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..window = window
            ..stream = videoStream
            ..videoElement = videoElement
            ..flashMode = FlashMode.always;

          await camera.play();

          final capturedConstraints = <MediaTrackConstraints>[];
          mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
            if (constraints != null) {
              capturedConstraints.add(constraints);
            }
            return Future<JSAny?>.value().toJS;
          }.toJS;

          final XFile _ = await camera.takePicture();

          expect(capturedConstraints.length, 2);
          expect(capturedConstraints[0].torch.dartify(), true);
          expect(capturedConstraints[1].torch.dartify(), false);
        });
      });
    });

    group('setJpegImageQuality', () {
      testWidgets('sets jpegImageQuality to the provided value', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        expect(camera.jpegImageQuality, isNull);

        camera.setJpegImageQuality(1);
        expect(camera.jpegImageQuality, equals(1));

        camera.setJpegImageQuality(50);
        expect(camera.jpegImageQuality, equals(50));

        camera.setJpegImageQuality(100);
        expect(camera.jpegImageQuality, equals(100));
      });

      testWidgets('throws ArgumentError when quality is out of range', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        expect(() => camera.setJpegImageQuality(-1), throwsA(isA<ArgumentError>()));
        expect(() => camera.setJpegImageQuality(0), throwsA(isA<ArgumentError>()));
        expect(() => camera.setJpegImageQuality(101), throwsA(isA<ArgumentError>()));
        expect(camera.jpegImageQuality, isNull);
      });
    });

    group('getVideoSize', () {
      testWidgets('returns a size '
          'based on the first video track settings', (WidgetTester tester) async {
        const videoSize = Size(1280, 720);

        final HTMLVideoElement videoElement = getVideoElementWithBlankStream(videoSize);
        mediaStream = videoElement.captureStream();

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.getVideoSize(), equals(videoSize));
      });

      testWidgets('returns Size.zero '
          'if the camera is missing video tracks', (WidgetTester tester) async {
        // Create a video stream with no video tracks.
        final videoElement = HTMLVideoElement();
        mediaStream = videoElement.captureStream();

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.getVideoSize(), equals(Size.zero));
      });
    });

    group('setFlashMode', () {
      late MockMediaStreamTrack mockVideoTrack;
      late List<MediaStreamTrack> videoTracks;
      late MediaStream videoStream;

      setUp(() {
        mockVideoTrack = MockMediaStreamTrack();
        videoTracks = <MediaStreamTrack>[
          createJSInteropWrapper(mockVideoTrack) as MediaStreamTrack,
          createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
        ];
        videoStream = createJSInteropWrapper(FakeMediaStream(videoTracks)) as MediaStream;

        mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
          return Future<JSAny?>.value().toJS;
        }.toJS;

        mockVideoTrack.getCapabilities = () {
          return MediaTrackCapabilities();
        }.toJS;
      });

      testWidgets('sets the camera flash mode', (WidgetTester tester) async {
        mockMediaDevices.getSupportedConstraints = () {
          return MediaTrackSupportedConstraints(torch: true);
        }.toJS;

        mockVideoTrack.getCapabilities = () {
          return MediaTrackCapabilities(torch: <JSBoolean>[true.toJS].toJS);
        }.toJS;

        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..window = window
          ..stream = videoStream;

        const FlashMode flashMode = FlashMode.always;

        camera.setFlashMode(flashMode);

        expect(camera.flashMode, equals(flashMode));
      });

      testWidgets('enables the torch mode '
          'if the flash mode is torch', (WidgetTester tester) async {
        mockMediaDevices.getSupportedConstraints = () {
          return MediaTrackSupportedConstraints(torch: true);
        }.toJS;

        mockVideoTrack.getCapabilities = () {
          return MediaTrackCapabilities(torch: <JSBoolean>[true.toJS].toJS);
        }.toJS;

        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..window = window
          ..stream = videoStream;

        final capturedConstraints = <MediaTrackConstraints>[];
        mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
          if (constraints != null) {
            capturedConstraints.add(constraints);
          }
          return Future<JSAny?>.value().toJS;
        }.toJS;

        camera.setFlashMode(FlashMode.torch);

        expect(capturedConstraints.length, 1);
        expect(capturedConstraints[0].torch.dartify(), true);
      });

      testWidgets('disables the torch mode '
          'if the flash mode is not torch', (WidgetTester tester) async {
        mockMediaDevices.getSupportedConstraints = () {
          return MediaTrackSupportedConstraints(torch: true);
        }.toJS;

        mockVideoTrack.getCapabilities = () {
          return MediaTrackCapabilities(torch: <JSBoolean>[true.toJS].toJS);
        }.toJS;

        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..window = window
          ..stream = videoStream;

        final capturedConstraints = <MediaTrackConstraints>[];
        mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
          if (constraints != null) {
            capturedConstraints.add(constraints);
          }
          return Future<JSAny?>.value().toJS;
        }.toJS;

        camera.setFlashMode(FlashMode.auto);

        expect(capturedConstraints.length, 1);
        expect(capturedConstraints[0].torch.dartify(), false);
      });

      // Regression tests for https://github.com/flutter/flutter/issues/191384.
      group('reads the torch capability', () {
        late List<String> warnings;
        late DebugPrintCallback originalDebugPrint;

        setUp(() {
          warnings = <String>[];
          originalDebugPrint = debugPrint;
          debugPrint = (String? message, {int? wrapWidth}) {
            if (message != null) {
              warnings.add(message);
            }
          };
        });

        tearDown(() {
          debugPrint = originalDebugPrint;
        });

        final torchCapabilities = <String, (JSAny?, bool)>{
          'reported as a bare true by Chromium and WebKit': (true.toJS, true),
          'reported as a bare false by Chromium and WebKit': (false.toJS, false),
          'reported as a sequence by a browser following the specification': (
            <JSBoolean>[false.toJS, true.toJS].toJS,
            true,
          ),
          'reported as a sequence holding only true': (<JSBoolean>[true.toJS].toJS, true),
          'reported as a sequence holding only false': (<JSBoolean>[false.toJS].toJS, false),
          'reported as an empty sequence': (<JSBoolean>[].toJS, false),
          'not reported by the browser at all': (null, false),
        };

        for (final MapEntry<String, (JSAny?, bool)> testCase in torchCapabilities.entries) {
          final (JSAny? capability, bool canEnableTorch) = testCase.value;

          testWidgets(testCase.key, (WidgetTester tester) async {
            mockMediaDevices.getSupportedConstraints = () {
              return MediaTrackSupportedConstraints(torch: true);
            }.toJS;

            mockVideoTrack.getCapabilities = () {
              return capabilitiesWithTorch(capability);
            }.toJS;

            final camera = Camera(textureId: textureId, cameraService: cameraService)
              ..window = window
              ..stream = videoStream;

            final capturedConstraints = <MediaTrackConstraints>[];
            mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
              if (constraints != null) {
                capturedConstraints.add(constraints);
              }
              return Future<JSAny?>.value().toJS;
            }.toJS;

            if (canEnableTorch) {
              camera.setFlashMode(FlashMode.torch);

              expect(capturedConstraints.length, 1);
              expect(capturedConstraints[0].torch.dartify(), true);
            } else {
              expect(
                () => camera.setFlashMode(FlashMode.torch),
                throwsA(
                  isA<CameraWebException>()
                      .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                      .having(
                        (CameraWebException e) => e.code,
                        'code',
                        CameraErrorCode.torchModeNotSupported,
                      ),
                ),
              );
              expect(capturedConstraints, isEmpty);
            }

            expect(warnings, isEmpty, reason: 'a recognized shape must not warn');
          });
        }

        final unrecognizedCapabilities = <String, JSAny>{
          'a value that is not a boolean': 'yes'.toJS,
          'a sequence holding something other than booleans': <JSAny>['yes'.toJS].toJS,
        };

        for (final MapEntry<String, JSAny> testCase in unrecognizedCapabilities.entries) {
          testWidgets('warns while debugging when the browser reports '
              '${testCase.key}', (WidgetTester tester) async {
            mockMediaDevices.getSupportedConstraints = () {
              return MediaTrackSupportedConstraints(torch: true);
            }.toJS;

            mockVideoTrack.getCapabilities = () {
              return capabilitiesWithTorch(testCase.value);
            }.toJS;

            final camera = Camera(textureId: textureId, cameraService: cameraService)
              ..window = window
              ..stream = videoStream;

            expect(
              () => camera.setFlashMode(FlashMode.torch),
              throwsA(
                isA<CameraWebException>().having(
                  (CameraWebException e) => e.code,
                  'code',
                  CameraErrorCode.torchModeNotSupported,
                ),
              ),
            );

            expect(warnings, hasLength(1));
            expect(warnings.single, contains('torch'));
            expect(warnings.single, contains('github.com/flutter/flutter/issues'));
          });
        }
      });

      group('throws a CameraWebException', () {
        testWidgets('with torchModeNotSupported error '
            'when the torch mode is not supported '
            'in the browser', (WidgetTester tester) async {
          mockMediaDevices.getSupportedConstraints = () {
            return MediaTrackSupportedConstraints(torch: false);
          }.toJS;

          mockVideoTrack.getCapabilities = () {
            return MediaTrackCapabilities(torch: <JSBoolean>[true.toJS].toJS);
          }.toJS;

          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..window = window
            ..stream = videoStream;

          expect(
            () => camera.setFlashMode(FlashMode.always),
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (CameraWebException e) => e.code,
                    'code',
                    CameraErrorCode.torchModeNotSupported,
                  ),
            ),
          );
        });

        testWidgets('with torchModeNotSupported error '
            'when the torch mode is not supported '
            'by the camera', (WidgetTester tester) async {
          mockMediaDevices.getSupportedConstraints = () {
            return MediaTrackSupportedConstraints(torch: true);
          }.toJS;

          mockVideoTrack.getCapabilities = () {
            return MediaTrackCapabilities(torch: <JSBoolean>[false.toJS].toJS);
          }.toJS;

          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..window = window
            ..stream = videoStream;

          expect(
            () => camera.setFlashMode(FlashMode.always),
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (CameraWebException e) => e.code,
                    'code',
                    CameraErrorCode.torchModeNotSupported,
                  ),
            ),
          );
        });

        testWidgets('with notStarted error '
            'when the camera stream has not been initialized', (WidgetTester tester) async {
          mockMediaDevices.getSupportedConstraints = () {
            return MediaTrackSupportedConstraints(torch: true);
          }.toJS;

          mockVideoTrack.getCapabilities = () {
            return MediaTrackCapabilities(torch: <JSBoolean>[true.toJS].toJS);
          }.toJS;

          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..window = window;

          expect(
            () => camera.setFlashMode(FlashMode.always),
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having((CameraWebException e) => e.code, 'code', CameraErrorCode.notStarted),
            ),
          );
        });
      });
    });

    group('zoomLevel', () {
      group('getMaxZoomLevel', () {
        testWidgets('returns maximum '
            'from CameraService.getZoomLevelCapabilityForCamera', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          final zoomLevelCapability = ZoomLevelCapability(
            minimum: 50.0,
            maximum: 100.0,
            videoTrack: createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
          );

          when(
            cameraService.getZoomLevelCapabilityForCamera(camera),
          ).thenReturn(zoomLevelCapability);

          final double maximumZoomLevel = camera.getMaxZoomLevel();

          verify(cameraService.getZoomLevelCapabilityForCamera(camera)).called(1);

          expect(maximumZoomLevel, equals(zoomLevelCapability.maximum));
        });
      });

      group('getMinZoomLevel', () {
        testWidgets('returns minimum '
            'from CameraService.getZoomLevelCapabilityForCamera', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          final zoomLevelCapability = ZoomLevelCapability(
            minimum: 50.0,
            maximum: 100.0,
            videoTrack: createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
          );

          when(
            cameraService.getZoomLevelCapabilityForCamera(camera),
          ).thenReturn(zoomLevelCapability);

          final double minimumZoomLevel = camera.getMinZoomLevel();

          verify(cameraService.getZoomLevelCapabilityForCamera(camera)).called(1);

          expect(minimumZoomLevel, equals(zoomLevelCapability.minimum));
        });
      });

      group('setZoomLevel', () {
        testWidgets('applies zoom on the video track '
            'from CameraService.getZoomLevelCapabilityForCamera', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          final mockVideoTrack = MockMediaStreamTrack();
          final videoTrack = createJSInteropWrapper(mockVideoTrack) as MediaStreamTrack;

          final zoomLevelCapability = ZoomLevelCapability(
            minimum: 50.0,
            maximum: 100.0,
            videoTrack: videoTrack,
          );

          final capturedConstraints = <MediaTrackConstraints>[];
          mockVideoTrack.applyConstraints = ([MediaTrackConstraints? constraints]) {
            if (constraints != null) {
              capturedConstraints.add(constraints);
            }
            return Future<JSAny?>.value().toJS;
          }.toJS;

          when(
            cameraService.getZoomLevelCapabilityForCamera(camera),
          ).thenReturn(zoomLevelCapability);

          const zoom = 75.0;

          camera.setZoomLevel(zoom);

          expect(capturedConstraints.length, 1);
          expect(capturedConstraints[0].zoom.dartify(), zoom);
        });

        group('throws a CameraWebException', () {
          testWidgets('with zoomLevelInvalid error '
              'when the provided zoom level is below minimum', (WidgetTester tester) async {
            final camera = Camera(textureId: textureId, cameraService: cameraService);

            final zoomLevelCapability = ZoomLevelCapability(
              minimum: 50.0,
              maximum: 100.0,
              videoTrack: createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
            );

            when(
              cameraService.getZoomLevelCapabilityForCamera(camera),
            ).thenReturn(zoomLevelCapability);

            expect(
              () => camera.setZoomLevel(45.0),
              throwsA(
                isA<CameraWebException>()
                    .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                    .having(
                      (CameraWebException e) => e.code,
                      'code',
                      CameraErrorCode.zoomLevelInvalid,
                    ),
              ),
            );
          });

          testWidgets('with zoomLevelInvalid error '
              'when the provided zoom level is below minimum', (WidgetTester tester) async {
            final camera = Camera(textureId: textureId, cameraService: cameraService);

            final zoomLevelCapability = ZoomLevelCapability(
              minimum: 50.0,
              maximum: 100.0,
              videoTrack: createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
            );

            when(
              cameraService.getZoomLevelCapabilityForCamera(camera),
            ).thenReturn(zoomLevelCapability);

            expect(
              () => camera.setZoomLevel(105.0),
              throwsA(
                isA<CameraWebException>()
                    .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                    .having(
                      (CameraWebException e) => e.code,
                      'code',
                      CameraErrorCode.zoomLevelInvalid,
                    ),
              ),
            );
          });
        });
      });
    });

    group('getLensDirection', () {
      testWidgets('returns a lens direction '
          'based on the first video track settings', (WidgetTester tester) async {
        final mockVideoElement = MockVideoElement();
        final videoElement = createJSInteropWrapper(mockVideoElement) as HTMLVideoElement;

        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..videoElement = videoElement;

        final firstVideoTrack = MockMediaStreamTrack();

        mockVideoElement.srcObject =
            createJSInteropWrapper(
                  FakeMediaStream(<MediaStreamTrack>[
                    createJSInteropWrapper(firstVideoTrack) as MediaStreamTrack,
                    createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
                  ]),
                )
                as MediaStream;

        firstVideoTrack.getSettings = () {
          return MediaTrackSettings(facingMode: 'environment');
        }.toJS;

        when(
          cameraService.mapFacingModeToLensDirection('environment'),
        ).thenReturn(CameraLensDirection.external);

        expect(camera.getLensDirection(), equals(CameraLensDirection.external));
      });

      testWidgets('returns null '
          'if the first video track is missing the facing mode', (WidgetTester tester) async {
        final mockVideoElement = MockVideoElement();
        final videoElement = createJSInteropWrapper(mockVideoElement) as HTMLVideoElement;

        final camera = Camera(textureId: textureId, cameraService: cameraService)
          ..videoElement = videoElement;

        final firstVideoTrack = MockMediaStreamTrack();

        videoElement.srcObject =
            createJSInteropWrapper(
                  FakeMediaStream(<MediaStreamTrack>[
                    createJSInteropWrapper(firstVideoTrack) as MediaStreamTrack,
                    createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack,
                  ]),
                )
                as MediaStream;

        firstVideoTrack.getSettings = () {
          return MediaTrackSettings();
        }.toJS;

        expect(camera.getLensDirection(), isNull);
      });

      testWidgets('returns null '
          'if the camera is missing video tracks', (WidgetTester tester) async {
        // Create a video stream with no video tracks.
        final videoElement = HTMLVideoElement();
        mediaStream = videoElement.captureStream();

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.getLensDirection(), isNull);
      });
    });

    group('getViewType', () {
      testWidgets('returns a correct view type', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();

        expect(camera.getViewType(), equals('plugins.flutter.io/camera_$textureId'));
      });
    });

    group('video recording', () {
      const supportedVideoType = 'video/webm';

      late MockMediaRecorder mockMediaRecorder;
      late MediaRecorder mediaRecorder;

      bool isVideoTypeSupported(String type) => type == supportedVideoType;

      setUp(() {
        mockMediaRecorder = MockMediaRecorder();
        mediaRecorder = createJSInteropWrapper(mockMediaRecorder) as MediaRecorder;
      });

      group('startVideoRecording', () {
        testWidgets('creates a media recorder '
            'with appropriate options', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          await camera.startVideoRecording();

          expect(camera.mediaRecorder!.stream, equals(camera.stream));

          expect(camera.mediaRecorder!.mimeType, equals(supportedVideoType));

          expect(camera.mediaRecorder!.state, equals('recording'));
        });

        testWidgets('listens to the media recorder data events', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          final capturedEvents = <String>[];
          mockMediaRecorder.addEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                capturedEvents.add(type);
              }.toJS;

          await camera.startVideoRecording();

          expect(capturedEvents.where((String e) => e == 'dataavailable').length, 1);
        });

        testWidgets('listens to the media recorder stop events', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          final capturedEvents = <String>[];
          mockMediaRecorder.addEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                capturedEvents.add(type);
              }.toJS;

          await camera.startVideoRecording();

          expect(capturedEvents.where((String e) => e == 'stop').length, 1);
        });

        testWidgets('starts a video recording', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          final capturedStarts = <int?>[];
          mockMediaRecorder.start = ([int? timeslice]) {
            capturedStarts.add(timeslice);
          }.toJS;

          await camera.startVideoRecording();

          expect(capturedStarts.length, 1);
        });

        group('throws a CameraWebException', () {
          testWidgets('with notSupported error '
              'when no video types are supported', (WidgetTester tester) async {
            final camera = Camera(textureId: 1, cameraService: cameraService)
              ..isVideoTypeSupported = (String type) => false;

            await camera.initialize();
            await camera.play();

            expect(
              camera.startVideoRecording,
              throwsA(
                isA<CameraWebException>()
                    .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                    .having((CameraWebException e) => e.code, 'code', CameraErrorCode.notSupported),
              ),
            );
          });
        });
      });

      group('pauseVideoRecording', () {
        testWidgets('pauses a video recording', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder;

          var pauses = 0;
          mockMediaRecorder.pause = () {
            pauses++;
          }.toJS;

          await camera.pauseVideoRecording();

          expect(pauses, 1);
        });

        testWidgets('throws a CameraWebException '
            'with videoRecordingNotStarted error '
            'if the video recording was not started', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService);

          expect(
            camera.pauseVideoRecording,
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (CameraWebException e) => e.code,
                    'code',
                    CameraErrorCode.videoRecordingNotStarted,
                  ),
            ),
          );
        });
      });

      group('resumeVideoRecording', () {
        testWidgets('resumes a video recording', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder;

          var resumes = 0;
          mockMediaRecorder.resume = () {
            resumes++;
          }.toJS;

          await camera.resumeVideoRecording();

          expect(resumes, 1);
        });

        testWidgets('throws a CameraWebException '
            'with videoRecordingNotStarted error '
            'if the video recording was not started', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService);

          expect(
            camera.resumeVideoRecording,
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (CameraWebException e) => e.code,
                    'code',
                    CameraErrorCode.videoRecordingNotStarted,
                  ),
            ),
          );
        });
      });

      group('stopVideoRecording', () {
        testWidgets('stops a video recording and '
            'returns the captured file '
            'based on all video data parts', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          late EventListener videoDataAvailableListener;
          late EventListener videoRecordingStoppedListener;

          mockMediaRecorder.addEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                if (type == 'dataavailable') {
                  videoDataAvailableListener = callback!;
                } else if (type == 'stop') {
                  videoRecordingStoppedListener = callback!;
                }
              }.toJS;

          Blob? finalVideo;
          List<Blob>? videoParts;
          camera.blobBuilder = (List<Blob> blobs, String videoType) {
            videoParts = <Blob>[...blobs];
            finalVideo = Blob(blobs.toJS, BlobPropertyBag(type: videoType));
            return finalVideo!;
          };

          await camera.startVideoRecording();

          var stops = 0;
          mockMediaRecorder.stop = () {
            stops++;
          }.toJS;

          final Future<XFile> videoFileFuture = camera.stopVideoRecording();

          final capturedVideoPartOne = Blob(<JSAny>[].toJS);
          final capturedVideoPartTwo = Blob(<JSAny>[].toJS);

          final capturedVideoParts = <Blob>[capturedVideoPartOne, capturedVideoPartTwo];

          videoDataAvailableListener.callAsFunction(
            null,
            createJSInteropWrapper(FakeBlobEvent(capturedVideoPartOne)) as BlobEvent,
          );
          videoDataAvailableListener.callAsFunction(
            null,
            createJSInteropWrapper(FakeBlobEvent(capturedVideoPartTwo)) as BlobEvent,
          );

          videoRecordingStoppedListener.callAsFunction(null, Event('stop'));

          final XFile videoFile = await videoFileFuture;

          expect(stops, 1);

          expect(videoFile, isNotNull);

          expect(videoFile.mimeType, equals(supportedVideoType));

          expect(videoFile.name, equals(finalVideo.hashCode.toString()));

          expect(videoParts, equals(capturedVideoParts));
        });

        testWidgets('throws a CameraWebException '
            'with videoRecordingNotStarted error '
            'if the video recording was not started', (WidgetTester tester) async {
          final camera = Camera(textureId: 1, cameraService: cameraService);

          expect(
            camera.stopVideoRecording,
            throwsA(
              isA<CameraWebException>()
                  .having((CameraWebException e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (CameraWebException e) => e.code,
                    'code',
                    CameraErrorCode.videoRecordingNotStarted,
                  ),
            ),
          );
        });
      });

      group('on video recording stopped', () {
        late EventListener videoRecordingStoppedListener;

        setUp(() {
          mockMediaRecorder.addEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                if (type == 'stop') {
                  videoRecordingStoppedListener = callback!;
                }
              }.toJS;
        });

        testWidgets('stops listening to the media recorder data events', (
          WidgetTester tester,
        ) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          await camera.startVideoRecording();

          final capturedEvents = <String>[];
          mockMediaRecorder.removeEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                capturedEvents.add(type);
              }.toJS;

          videoRecordingStoppedListener.callAsFunction(null, Event('stop'));

          await Future<void>.microtask(() {});

          expect(capturedEvents.where((String e) => e == 'dataavailable').length, 1);
        });

        testWidgets('stops listening to the media recorder stop events', (
          WidgetTester tester,
        ) async {
          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported;

          await camera.initialize();
          await camera.play();

          await camera.startVideoRecording();

          final capturedEvents = <String>[];
          mockMediaRecorder.removeEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                capturedEvents.add(type);
              }.toJS;

          videoRecordingStoppedListener.callAsFunction(null, Event('stop'));

          await Future<void>.microtask(() {});

          expect(capturedEvents.where((String e) => e == 'stop').length, 1);
        });

        testWidgets('stops listening to the media recorder errors', (WidgetTester tester) async {
          final onErrorStreamController = StreamController<ErrorEvent>();
          final provider = MockEventStreamProvider<Event>();

          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = isVideoTypeSupported
            ..mediaRecorderOnErrorProvider = provider;

          when(provider.forTarget(mediaRecorder)).thenAnswer((_) => onErrorStreamController.stream);

          await camera.initialize();
          await camera.play();

          await camera.startVideoRecording();

          videoRecordingStoppedListener.callAsFunction(null, Event('stop'));

          await Future<void>.microtask(() {});

          expect(onErrorStreamController.hasListener, isFalse);
        });
      });
    });

    group('dispose', () {
      testWidgets("resets the video element's source", (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.dispose();

        expect(camera.videoElement.srcObject, isNull);
      });

      testWidgets('closes the onEnded stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.dispose();

        expect(camera.onEndedController.isClosed, isTrue);
      });

      testWidgets('closes the onVideoRecordedEvent stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.dispose();

        expect(camera.videoRecorderController.isClosed, isTrue);
      });

      testWidgets('closes the onVideoRecordingError stream', (WidgetTester tester) async {
        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.dispose();

        expect(camera.videoRecordingErrorController.isClosed, isTrue);
      });
    });

    group('events', () {
      group('onVideoRecordedEvent', () {
        testWidgets('emits a VideoRecordedEvent '
            'when a video recording is created', (WidgetTester tester) async {
          const supportedVideoType = 'video/webm';

          final mockMediaRecorder = MockMediaRecorder();
          final mediaRecorder = createJSInteropWrapper(mockMediaRecorder) as MediaRecorder;

          final camera = Camera(textureId: 1, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..isVideoTypeSupported = (String type) => type == 'video/webm';

          await camera.initialize();
          await camera.play();

          late EventListener videoDataAvailableListener;
          late EventListener videoRecordingStoppedListener;

          mockMediaRecorder.addEventListener =
              (String type, EventListener? callback, [JSAny? options]) {
                if (type == 'dataavailable') {
                  videoDataAvailableListener = callback!;
                } else if (type == 'stop') {
                  videoRecordingStoppedListener = callback!;
                }
              }.toJS;

          final streamQueue = StreamQueue<VideoRecordedEvent>(camera.onVideoRecordedEvent);

          await camera.startVideoRecording();

          Blob? finalVideo;
          camera.blobBuilder = (List<Blob> blobs, String videoType) {
            finalVideo = Blob(blobs.toJS, BlobPropertyBag(type: videoType));
            return finalVideo!;
          };

          videoDataAvailableListener.callAsFunction(
            null,
            createJSInteropWrapper(FakeBlobEvent(Blob(<JSAny>[].toJS))),
          );
          videoRecordingStoppedListener.callAsFunction(null, Event('stop'));

          expect(
            await streamQueue.next,
            equals(
              isA<VideoRecordedEvent>()
                  .having((VideoRecordedEvent e) => e.cameraId, 'cameraId', textureId)
                  .having(
                    (VideoRecordedEvent e) => e.file,
                    'file',
                    isA<XFile>()
                        .having((XFile f) => f.mimeType, 'mimeType', supportedVideoType)
                        .having((XFile f) => f.name, 'name', finalVideo.hashCode.toString()),
                  ),
            ),
          );

          await streamQueue.cancel();
        });
      });

      group('onEnded', () {
        testWidgets('emits the default video track '
            'when it emits an ended event', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          final streamQueue = StreamQueue<MediaStreamTrack>(camera.onEnded);

          await camera.initialize();

          final List<MediaStreamTrack> videoTracks = camera.stream!.getVideoTracks().toDart;
          final MediaStreamTrack defaultVideoTrack = videoTracks.first;

          defaultVideoTrack.dispatchEvent(Event('ended'));

          expect(await streamQueue.next, equals(defaultVideoTrack));

          await streamQueue.cancel();
        });

        testWidgets('emits the default video track '
            'when the camera is stopped', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          final streamQueue = StreamQueue<MediaStreamTrack>(camera.onEnded);

          await camera.initialize();

          final List<MediaStreamTrack> videoTracks = camera.stream!.getVideoTracks().toDart;
          final MediaStreamTrack defaultVideoTrack = videoTracks.first;

          camera.stop();

          expect(await streamQueue.next, equals(defaultVideoTrack));

          await streamQueue.cancel();
        });
      });

      group('onVideoRecordingError', () {
        testWidgets('emits an ErrorEvent '
            'when the media recorder fails '
            'when recording a video', (WidgetTester tester) async {
          final mockMediaRecorder = MockMediaRecorder();
          final mediaRecorder = createJSInteropWrapper(mockMediaRecorder) as MediaRecorder;
          final errorController = StreamController<ErrorEvent>();
          final provider = MockEventStreamProvider<Event>();

          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..mediaRecorder = mediaRecorder
            ..mediaRecorderOnErrorProvider = provider;

          when(provider.forTarget(mediaRecorder)).thenAnswer((_) => errorController.stream);

          final streamQueue = StreamQueue<ErrorEvent>(camera.onVideoRecordingError);

          await camera.initialize();
          await camera.play();

          await camera.startVideoRecording();

          final errorEvent = ErrorEvent('type');
          errorController.add(errorEvent);

          expect(await streamQueue.next, equals(errorEvent));

          await streamQueue.cancel();
        });
      });
    });
    group('cameraFrameStream', () {
      Future<void> expectCameraFrameStreamError(Exception? exception) async {
        final errors = <Object?>[];
        final done = Completer<void>();

        final camera = Camera(textureId: textureId, cameraService: cameraService);

        await camera.initialize();
        await camera.play();

        camera.cameraFrameStream().listen(
          (_) => {},
          onError: errors.add,
          onDone: () => done.complete(),
        );

        await done.future.timeout(const Duration(seconds: 5));

        if (exception != null) {
          expect(errors, hasLength(1));
          expect(errors.first, equals(exception));
        }
      }

      group('MediaStreamTrackProcessor is supported', () {
        final mockMediaStreamTrack =
            createJSInteropWrapper(MockMediaStreamTrack()) as MediaStreamTrack;
        final mockVideoFrame = MockVideoFrame(width: 10, height: 10, bufferSize: 32);

        setUp(() {
          when(
            cameraService.getMediaStreamVideoTrack(any, cameraId: anyNamed('cameraId')),
          ).thenReturn(mockMediaStreamTrack);
          when(
            cameraService.getMediaStreamTrackReader(
              any,
              maxBufferSize: anyNamed('maxBufferSize'),
              cameraId: anyNamed('cameraId'),
            ),
          ).thenReturn(
            createJSInteropWrapper(MockReadableStreamDefaultReader())
                as ReadableStreamDefaultReader,
          );
          when(cameraService.readVideoTrack(any, cameraId: anyNamed('cameraId'))).thenAnswer(
            (_) => Future<VideoFrame>.value(createJSInteropWrapper(mockVideoFrame) as VideoFrame),
          );
          when(
            cameraService.copyVideoFrameToBufferAndGetStride(
              any,
              cameraId: anyNamed('cameraId'),
              copyOptions: anyNamed('copyOptions'),
              destination: anyNamed('destination'),
            ),
          ).thenAnswer((_) => Future.value(mockVideoFrame.width * 4));
          when(
            cameraService.getCameraImageData(
              width: anyNamed('width'),
              height: anyNamed('height'),
              bytes: anyNamed('bytes'),
              bytesPerRow: anyNamed('bytesPerRow'),
            ),
          ).thenReturn(
            CameraImageData(
              format: const CameraImageFormat(ImageFormatGroup.unknown, raw: 0),
              planes: <CameraImagePlane>[
                CameraImagePlane(
                  bytes: Uint8List(mockVideoFrame.bufferSize),
                  bytesPerRow: mockVideoFrame.width * 4,
                ),
              ],
              height: mockVideoFrame.height,
              width: mockVideoFrame.width,
            ),
          );
        });

        testWidgets('emits CameraImageData when frame processing succeeds', (
          WidgetTester tester,
        ) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          await camera.initialize();
          await camera.play();

          final CameraImageData cameraImageData = await camera.cameraFrameStream().first.timeout(
            const Duration(seconds: 5),
          );

          expect(cameraImageData.width, equals(mockVideoFrame.width));
          expect(cameraImageData.height, equals(mockVideoFrame.height));
          expect(cameraImageData.planes.first.bytes.length, equals(mockVideoFrame.bufferSize));
        });

        testWidgets('closes stream and emits error when readVideoTrack fails', (
          WidgetTester tester,
        ) async {
          final exception = Exception('readVideoTrack failure');

          when(
            cameraService.readVideoTrack(any, cameraId: anyNamed('cameraId')),
          ).thenAnswer((_) => Future<VideoFrame>.error(exception));

          await expectCameraFrameStreamError(exception);
        });

        testWidgets('closes stream and emits error when getCameraImageData fails', (
          WidgetTester tester,
        ) async {
          final exception = Exception('getCameraImageData failure');

          when(
            cameraService.getCameraImageData(
              width: anyNamed('width'),
              height: anyNamed('height'),
              bytes: anyNamed('bytes'),
              bytesPerRow: anyNamed('bytesPerRow'),
            ),
          ).thenThrow(exception);

          await expectCameraFrameStreamError(exception);
        });

        testWidgets('closes stream without error when reader is closed', (
          WidgetTester tester,
        ) async {
          when(cameraService.readVideoTrack(any, cameraId: anyNamed('cameraId'))).thenAnswer(
            (_) => Future.error(
              CameraWebException(
                textureId,
                CameraErrorCode.videoTrackReaderClosed,
                'reader closed',
              ),
            ),
          );

          await expectCameraFrameStreamError(null);
        });

        testWidgets('closes the stream on dispose', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          await camera.initialize();
          await camera.play();

          final Future<void> done = camera.cameraFrameStream().drain<void>();
          await camera.dispose();

          await done.timeout(const Duration(seconds: 5));
        });

        testWidgets('emits a separate buffer for each frame', (WidgetTester tester) async {
          var frame = 0;
          when(
            cameraService.copyVideoFrameToBufferAndGetStride(
              any,
              cameraId: anyNamed('cameraId'),
              copyOptions: anyNamed('copyOptions'),
              destination: anyNamed('destination'),
            ),
          ).thenAnswer((Invocation invocation) async {
            final Uint8List bytes =
                (invocation.namedArguments[#destination] as JSUint8Array).toDart;
            bytes.fillRange(0, bytes.length, ++frame);
            return mockVideoFrame.width * 4;
          });
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          await camera.initialize();
          await camera.play();
          await camera.cameraFrameStream().take(2).drain<void>();

          final List<Object?> bytes = verify(
            cameraService.getCameraImageData(
              width: anyNamed('width'),
              height: anyNamed('height'),
              bytes: captureAnyNamed('bytes'),
              bytesPerRow: anyNamed('bytesPerRow'),
            ),
          ).captured;
          expect((bytes[0]! as Uint8List).first, 1);
          expect((bytes[1]! as Uint8List).first, 2);
        });

        testWidgets('continues streaming after unableToCloneFrame error', (
          WidgetTester tester,
        ) async {
          var calls = 0;
          when(
            cameraService.copyVideoFrameToBufferAndGetStride(
              any,
              cameraId: anyNamed('cameraId'),
              copyOptions: anyNamed('copyOptions'),
              destination: anyNamed('destination'),
            ),
          ).thenAnswer((_) {
            calls++;

            if (calls == 1) {
              throw CameraWebException(
                textureId,
                CameraErrorCode.unableToCloneFrame,
                'frame copy failed',
              );
            }

            return Future.value(mockVideoFrame.width * 4);
          });

          final camera = Camera(textureId: textureId, cameraService: cameraService);
          await camera.initialize();
          await camera.play();

          final CameraImageData image = await camera.cameraFrameStream().first.timeout(
            const Duration(seconds: 5),
          );

          expect(image.width, mockVideoFrame.width);
          expect(calls, greaterThan(1));
        });
      });

      group('MediaStreamTrackProcessor is NOT supported', () {
        setUp(() {
          when(cameraService.hasMediaStreamTrackProcessor()).thenReturn(false);
        });

        testWidgets('Target cameraStreamFPS is 60', (WidgetTester tester) async {
          final camera = Camera(textureId: textureId, cameraService: cameraService);

          expect(camera.cameraStreamFPS, equals(60));
        });

        testWidgets('CameraImageData bytes is multiple of 4 '
            'regardless of OffscreenCanvas support', (WidgetTester tester) async {
          final VideoElement videoElement = getVideoElementWithBlankStream(const Size(10, 10));
          final camera = Camera(textureId: textureId, cameraService: cameraService)
            ..videoElement = videoElement;

          for (final supportsOffscreenCanvas in <bool>[true, false]) {
            when(cameraService.hasPropertyOffScreenCanvas()).thenReturn(supportsOffscreenCanvas);

            when(cameraService.takeFrame(videoElement, cameraId: anyNamed('cameraId'))).thenAnswer(
              (_) => CameraImageData(
                format: const CameraImageFormat(ImageFormatGroup.unknown, raw: 0),
                planes: <CameraImagePlane>[
                  CameraImagePlane(bytes: Uint8List(32), bytesPerRow: videoElement.width * 4),
                ],
                height: videoElement.height,
                width: videoElement.width,
              ),
            );

            final CameraImageData cameraImageData = await camera.cameraFrameStream().first;

            expect(cameraImageData.width, equals(videoElement.width));
            expect(cameraImageData.height, equals(videoElement.height));
            expect(cameraImageData.planes.first.bytes.length % 4, equals(0));
          }
        });

        testWidgets('emits and closes stream when takeFrame throws error', (
          WidgetTester tester,
        ) async {
          final exception = Exception('takeFrame failure');

          when(cameraService.takeFrame(any, cameraId: anyNamed('cameraId'))).thenThrow(exception);

          await expectCameraFrameStreamError(exception);
        });
      });
    });
  });
}

/// Builds a [MediaTrackCapabilities] reporting [torch] as its torch
/// capability, or omitting the capability entirely when [torch] is null.
///
/// Browser engines disagree on the shape of this value, so it cannot be built
/// with the typed `MediaTrackCapabilities` constructor from `package:web`,
/// which only accepts the `sequence<boolean>` the specification describes.
MediaTrackCapabilities capabilitiesWithTorch(JSAny? torch) {
  final capabilities = JSObject();
  if (torch != null) {
    capabilities.setProperty('torch'.toJS, torch);
  }
  return capabilities as MediaTrackCapabilities;
}
