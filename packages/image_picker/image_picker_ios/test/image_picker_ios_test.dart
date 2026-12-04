// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_ios/image_picker_ios.dart';
import 'package:image_picker_ios/src/messages.g.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ImagePickerIOS picker;
  late _FakeImagePickerApi api;

  setUp(() {
    CrossFilePlatform.instance = CrossFileTest();
    api = _FakeImagePickerApi();
    picker = ImagePickerIOS(api: api);
  });

  test('registration', () async {
    ImagePickerIOS.registerWith();
    expect(ImagePickerPlatform.instance, isA<ImagePickerIOS>());
  });

  group('#pickImage', () {
    test('calls the method correctly with default arguments', () async {
      api.returnValue = <String>['/foo.png'];
      final XFile? result = await picker.pickImage(source: ImageSource.camera);

      expect((result as FileSystemXFile?)?.path, '/foo.png');
      expect(api.passedSelectionType, _SelectionType.image);
      expect(api.passedMaxSize?.width, null);
      expect(api.passedMaxSize?.height, null);
      expect(api.passedImageQuality, null);
      expect(api.passedSource?.camera, SourceCamera.rear);
      expect(api.passedRequestFullMetadata, true);
    });

    test('passes camera source argument correctly', () async {
      await picker.pickImage(source: ImageSource.camera);

      expect(api.passedSource?.type, SourceType.camera);
    });

    test('passes gallery source argument correctly', () async {
      await picker.pickImage(source: ImageSource.gallery);

      expect(api.passedSource?.type, SourceType.gallery);
    });

    test('passes width and height arguments correctly', () async {
      await picker.pickImage(
        source: ImageSource.camera,
        options: const ImagePickerOptions(imageOptions: ImageOptions(maxWidth: 10, maxHeight: 20)),
      );

      expect(api.passedMaxSize?.width, 10);
      expect(api.passedMaxSize?.height, 20);
    });

    test('passes image quality correctly', () async {
      await picker.pickImage(
        source: ImageSource.camera,
        options: const ImagePickerOptions(imageOptions: ImageOptions(imageQuality: 70)),
      );

      expect(api.passedImageQuality, 70);
    });

    test('does not accept an invalid imageQuality argument', () {
      expect(
        () => picker.pickImage(
          source: ImageSource.gallery,
          options: const ImagePickerOptions(imageOptions: ImageOptions(imageQuality: -1)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickImage(
          source: ImageSource.gallery,
          options: const ImagePickerOptions(imageOptions: ImageOptions(imageQuality: 101)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickImage(
          source: ImageSource.camera,
          options: const ImagePickerOptions(imageOptions: ImageOptions(imageQuality: -1)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickImage(
          source: ImageSource.camera,
          options: const ImagePickerOptions(imageOptions: ImageOptions(imageQuality: 101)),
        ),
        throwsArgumentError,
      );
    });

    test('does not accept a negative width or height argument', () {
      expect(
        () => picker.pickImage(
          source: ImageSource.camera,
          options: const ImagePickerOptions(imageOptions: ImageOptions(maxWidth: -1)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickImage(
          source: ImageSource.camera,
          options: const ImagePickerOptions(imageOptions: ImageOptions(maxHeight: -1)),
        ),
        throwsArgumentError,
      );
    });

    test('handles a null image path response gracefully', () async {
      api.returnValue = <String>[];

      expect(await picker.pickImage(source: ImageSource.gallery), isNull);
    });

    test('camera position can set to front', () async {
      await picker.pickImage(
        source: ImageSource.camera,
        options: const ImagePickerOptions(preferredCameraDevice: CameraDevice.front),
      );

      expect(api.passedSource?.camera, SourceCamera.front);
    });

    test('passes request full metadata argument correctly', () async {
      await picker.pickImage(
        source: ImageSource.gallery,
        options: const ImagePickerOptions(imageOptions: ImageOptions(requestFullMetadata: false)),
      );

      expect(api.passedRequestFullMetadata, false);
    });
  });

  group('#pickMultiImage', () {
    test('calls the method correctly with default arguments', () async {
      api.returnValue = <String>['/foo.png', '/bar.png'];
      final List<XFile> result = await picker.pickMultiImage();

      expect(result.length, 2);
      expect((result[0] as FileSystemXFile).path, '/foo.png');
      expect((result[1] as FileSystemXFile).path, '/bar.png');
      expect(api.passedSelectionType, _SelectionType.multiImage);
      expect(api.passedRequestFullMetadata, true);
      expect(api.passedMaxSize?.width, null);
      expect(api.passedMaxSize?.height, null);
      expect(api.passedImageQuality, null);
      expect(api.passedLimit, null);
    });

    test('passes the width and height arguments correctly', () async {
      await picker.pickMultiImage(
        options: const MultiImagePickerOptions(
          imageOptions: ImageOptions(maxWidth: 10, maxHeight: 20),
        ),
      );

      expect(api.passedMaxSize?.width, 10);
      expect(api.passedMaxSize?.height, 20);
    });

    test('passes the image quality argument correctly', () async {
      await picker.pickMultiImage(
        options: const MultiImagePickerOptions(imageOptions: ImageOptions(imageQuality: 70)),
      );

      expect(api.passedImageQuality, 70);
    });

    test('passes the limit argument correctly', () async {
      await picker.pickMultiImage(options: const MultiImagePickerOptions(limit: 5));

      expect(api.passedLimit, 5);
    });

    test('passes request full metadata argument correctly', () async {
      await picker.pickMultiImage(
        options: const MultiImagePickerOptions(
          imageOptions: ImageOptions(requestFullMetadata: false),
        ),
      );

      expect(api.passedRequestFullMetadata, false);
    });

    test('does not accept a negative width or height argument', () {
      expect(
        () => picker.pickMultiImage(
          options: const MultiImagePickerOptions(imageOptions: ImageOptions(maxWidth: -1)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickMultiImage(
          options: const MultiImagePickerOptions(imageOptions: ImageOptions(maxHeight: -1)),
        ),
        throwsArgumentError,
      );
    });

    test('does not accept an invalid imageQuality argument', () {
      expect(
        () => picker.pickMultiImage(
          options: const MultiImagePickerOptions(imageOptions: ImageOptions(imageQuality: -1)),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickMultiImage(
          options: const MultiImagePickerOptions(imageOptions: ImageOptions(imageQuality: 101)),
        ),
        throwsArgumentError,
      );
    });

    test('does not accept an invalid limit argument', () {
      expect(
        () => picker.pickMultiImage(options: const MultiImagePickerOptions(limit: -1)),
        throwsRangeError,
      );

      expect(
        () => picker.pickMultiImage(options: const MultiImagePickerOptions(limit: 0)),
        throwsRangeError,
      );

      expect(
        () => picker.pickMultiImage(options: const MultiImagePickerOptions(limit: 1)),
        throwsRangeError,
      );
    });

    test('returns empty list for an empty response', () async {
      api.returnValue = <String>[];

      expect(await picker.pickMultiImage(), isEmpty);
    });
  });

  group('#pickVideo', () {
    test('calls the method correctly with default arguments', () async {
      api.returnValue = <String>['/foo.mp4'];
      final XFile? result = await picker.pickVideo(source: ImageSource.camera);

      expect((result as FileSystemXFile?)?.path, '/foo.mp4');
      expect(api.passedSelectionType, _SelectionType.video);
      expect(api.passedMaxDurationSeconds, null);
    });

    test('passes the camera source argument correctly', () async {
      await picker.pickVideo(source: ImageSource.camera);

      expect(api.passedSource?.type, SourceType.camera);
    });

    test('passes the gallery source argument correctly', () async {
      await picker.pickVideo(source: ImageSource.gallery);

      expect(api.passedSource?.type, SourceType.gallery);
    });

    test('passes the duration argument correctly', () async {
      await picker.pickVideo(
        source: ImageSource.camera,
        options: const VideoPickerOptions(
          videoOptions: VideoOptions(maxDuration: Duration(minutes: 1)),
        ),
      );

      expect(api.passedMaxDurationSeconds, 60);
    });

    test('handles a null video path response gracefully', () async {
      api.returnValue = <String>[];

      expect(await picker.pickVideo(source: ImageSource.gallery), isNull);
      expect(await picker.pickVideo(source: ImageSource.camera), isNull);
    });

    test('camera position can set to front', () async {
      await picker.pickVideo(
        source: ImageSource.camera,
        options: const VideoPickerOptions(preferredCameraDevice: CameraDevice.front),
      );

      expect(api.passedSource?.camera, SourceCamera.front);
    });
  });

  group('#pickMedia', () {
    test('calls the method correctly with default arguments', () async {
      api.returnValue = <String>['/foo.png', '/bar.mp4'];
      final List<XFile> result = await picker.pickMedia(
        options: const MediaPickerOptions(allowMultiple: true),
      );

      expect(result.length, 2);
      expect((result[0] as FileSystemXFile).path, '/foo.png');
      expect((result[1] as FileSystemXFile).path, '/bar.mp4');
      expect(api.passedSelectionType, _SelectionType.media);
      expect(api.passedMediaSelectionOptions?.allowMultiple, true);
      expect(api.passedMediaSelectionOptions?.requestFullMetadata, true);
      expect(api.passedMediaSelectionOptions?.maxSize.width, null);
      expect(api.passedMediaSelectionOptions?.maxSize.height, null);
      expect(api.passedMediaSelectionOptions?.imageQuality, null);
      expect(api.passedMediaSelectionOptions?.limit, null);
    });

    test('passes the width and height arguments correctly', () async {
      await picker.pickMedia(
        options: const MediaPickerOptions(
          allowMultiple: true,
          imageOptions: ImageOptions(maxWidth: 10, maxHeight: 20),
        ),
      );

      expect(api.passedMediaSelectionOptions?.maxSize.width, 10);
      expect(api.passedMediaSelectionOptions?.maxSize.height, 20);
    });

    test('passes the image quality argument correctly', () async {
      await picker.pickMedia(
        options: const MediaPickerOptions(
          allowMultiple: true,
          imageOptions: ImageOptions(imageQuality: 70),
        ),
      );

      expect(api.passedMediaSelectionOptions?.imageQuality, 70);
    });

    test('passes request metadata argument correctly', () async {
      await picker.pickMedia(
        options: const MediaPickerOptions(
          allowMultiple: true,
          imageOptions: ImageOptions(requestFullMetadata: false),
        ),
      );

      expect(api.passedMediaSelectionOptions?.requestFullMetadata, false);
    });

    test('passes allowMultiple argument correctly', () async {
      await picker.pickMedia(options: const MediaPickerOptions(allowMultiple: false));

      expect(api.passedMediaSelectionOptions?.allowMultiple, false);
    });

    test('does not accept a negative width or height argument', () {
      expect(
        () => picker.pickMedia(
          options: const MediaPickerOptions(
            allowMultiple: true,
            imageOptions: ImageOptions(maxWidth: -1),
          ),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickMedia(
          options: const MediaPickerOptions(
            allowMultiple: true,
            imageOptions: ImageOptions(maxHeight: -1),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('does not accept an invalid imageQuality argument', () {
      expect(
        () => picker.pickMedia(
          options: const MediaPickerOptions(
            allowMultiple: true,
            imageOptions: ImageOptions(imageQuality: -1),
          ),
        ),
        throwsArgumentError,
      );

      expect(
        () => picker.pickMedia(
          options: const MediaPickerOptions(
            allowMultiple: true,
            imageOptions: ImageOptions(imageQuality: 101),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('does not accept an invalid limit argument', () {
      final Matcher throwsLimitArgumentError = throwsA(
        isA<ArgumentError>()
            .having((ArgumentError error) => error.name, 'name', 'limit')
            .having((ArgumentError error) => error.message, 'message', 'cannot be lower than 2'),
      );

      expect(
        () => picker.pickMedia(options: const MediaPickerOptions(allowMultiple: true, limit: -1)),
        throwsLimitArgumentError,
      );

      expect(
        () => picker.pickMedia(options: const MediaPickerOptions(allowMultiple: true, limit: 0)),
        throwsLimitArgumentError,
      );

      expect(
        () => picker.pickMedia(options: const MediaPickerOptions(allowMultiple: true, limit: 1)),
        throwsLimitArgumentError,
      );
    });

    test('does not accept a not null limit when allowMultiple is false', () {
      expect(
        () => picker.pickMedia(options: const MediaPickerOptions(allowMultiple: false, limit: 5)),
        throwsArgumentError,
      );
    });

    test('handles an empty path response gracefully', () async {
      api.returnValue = <String>[];

      expect(
        await picker.pickMedia(options: const MediaPickerOptions(allowMultiple: true)),
        isEmpty,
      );
    });
  });

  group('#pickMultiVideo', () {
    test('calls the method correctly', () async {
      api.returnValue = <String>['/foo.mp4', 'bar.mp4'];
      final List<XFile> result = await picker.pickMultiVideo();

      expect(result.length, 2);
      expect((result[0] as FileSystemXFile).path, '/foo.mp4');
      expect((result[1] as FileSystemXFile).path, 'bar.mp4');
      expect(api.passedSelectionType, _SelectionType.multiVideo);
      expect(api.passedMaxDurationSeconds, null);
      expect(api.passedLimit, null);
    });

    test('passes the arguments correctly', () async {
      api.returnValue = <String>[];
      await picker.pickMultiVideo(
        options: const MultiVideoPickerOptions(
          videoOptions: VideoOptions(maxDuration: Duration(seconds: 10)),
          limit: 5,
        ),
      );

      expect(api.passedMaxDurationSeconds, 10);
      expect(api.passedLimit, 5);
    });

    test('passes the limit argument correctly', () async {
      await picker.pickMultiVideo(options: const MultiVideoPickerOptions(limit: 5));

      expect(api.passedLimit, 5);
    });

    test('does not accept an invalid limit argument', () {
      expect(
        () => picker.pickMultiVideo(options: const MultiVideoPickerOptions(limit: -1)),
        throwsRangeError,
      );

      expect(
        () => picker.pickMultiVideo(options: const MultiVideoPickerOptions(limit: 0)),
        throwsRangeError,
      );

      expect(
        () => picker.pickMultiVideo(options: const MultiVideoPickerOptions(limit: 1)),
        throwsRangeError,
      );
    });

    test('returns empty list for an empty response', () async {
      api.returnValue = <String>[];

      expect(await picker.pickMultiVideo(), isEmpty);
    });
  });
}

enum _SelectionType { image, multiImage, media, video, multiVideo }

class _FakeImagePickerApi implements ImagePickerApi {
  // The value to return from calls.
  List<String> returnValue = <String>[];

  _SelectionType? passedSelectionType;

  // Passed arguments.
  SourceSpecification? passedSource;
  MaxSize? passedMaxSize;
  int? passedImageQuality;
  bool? passedRequestFullMetadata;
  int? passedLimit;
  MediaSelectionOptions? passedMediaSelectionOptions;
  int? passedMaxDurationSeconds;

  @override
  Future<String?> pickImage(
    SourceSpecification source,
    MaxSize maxSize,
    int? imageQuality,
    bool requestFullMetadata,
  ) async {
    passedSelectionType = _SelectionType.image;
    passedSource = source;
    passedMaxSize = maxSize;
    passedImageQuality = imageQuality;
    passedRequestFullMetadata = requestFullMetadata;
    return returnValue.firstOrNull;
  }

  @override
  Future<List<String>> pickMultiImage(
    MaxSize maxSize,
    int? imageQuality,
    bool requestFullMetadata,
    int? limit,
  ) async {
    passedSelectionType = _SelectionType.multiImage;
    passedMaxSize = maxSize;
    passedImageQuality = imageQuality;
    passedRequestFullMetadata = requestFullMetadata;
    passedLimit = limit;
    return returnValue;
  }

  @override
  Future<List<String>> pickMedia(MediaSelectionOptions mediaSelectionOptions) async {
    passedSelectionType = _SelectionType.media;
    passedMediaSelectionOptions = mediaSelectionOptions;
    return returnValue;
  }

  @override
  Future<String?> pickVideo(SourceSpecification source, int? maxDurationSeconds) async {
    passedSelectionType = _SelectionType.video;
    passedSource = source;
    passedMaxDurationSeconds = maxDurationSeconds;
    return returnValue.firstOrNull;
  }

  @override
  Future<List<String>> pickMultiVideo(int? maxDurationSeconds, int? limit) async {
    passedSelectionType = _SelectionType.multiVideo;
    passedMaxDurationSeconds = maxDurationSeconds;
    passedLimit = limit;
    return returnValue;
  }

  @override
  // ignore: non_constant_identifier_names
  BinaryMessenger? get pigeonVar_binaryMessenger => null;

  @override
  // ignore: non_constant_identifier_names
  String get pigeonVar_messageChannelSuffix => '';
}

final class CrossFileTest extends CrossFilePlatform {}
