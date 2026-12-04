// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:image_picker_windows/image_picker_windows.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ImagePickerWindows', () {
    late ImagePickerWindows plugin;
    late FakeFileSelectorPlatform mockFileSelectorPlatform;

    setUp(() {
      CrossFilePlatform.instance = FakeCrossFile();
      plugin = ImagePickerWindows();
      ImagePickerWindows.fileSelector = mockFileSelectorPlatform = FakeFileSelectorPlatform();
    });

    test('registered instance', () {
      ImagePickerWindows.registerWith();
      expect(ImagePickerPlatform.instance, isA<ImagePickerWindows>());
    });

    group('images', () {
      test('pickImage passes the accepted type groups correctly', () async {
        late final List<XTypeGroup>? acceptedTypeGroups;
        mockFileSelectorPlatform.onOpenFile = ({required OpenFileDialogOptions options}) async {
          acceptedTypeGroups = options.acceptedTypeGroups;
          return null;
        };

        await plugin.pickImage(source: ImageSource.gallery);

        expect(acceptedTypeGroups?.single.extensions, ImagePickerWindows.imageFormats);
      });

      test('pickImage throws StateError when source is camera with no delegate', () async {
        await expectLater(plugin.pickImage(source: ImageSource.camera), throwsStateError);
      });

      test('pickImage passes parameters to delegate', () async {
        ImagePickerOptions? delegateOptions;
        final cameraDelegate = FakeCameraDelegate()
          ..onTakePhoto = ({ImagePickerOptions options = const ImagePickerOptions()}) async {
            delegateOptions = options;
            return null;
          };
        plugin = ImagePickerWindows()..cameraDelegate = cameraDelegate;

        const options = ImagePickerOptions(preferredCameraDevice: CameraDevice.front);
        await plugin.pickImage(source: ImageSource.camera, options: options);

        expect(delegateOptions, options);
      });

      test('pickMultiImage passes the accepted type groups correctly', () async {
        late final List<XTypeGroup>? acceptedTypeGroups;
        mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async {
          acceptedTypeGroups = options.acceptedTypeGroups;
          return <XFile>[];
        };

        await plugin.pickMultiImage();

        expect(acceptedTypeGroups?.single.extensions, ImagePickerWindows.imageFormats);
      });
    });

    group('videos', () {
      test('pickVideo passes the accepted type groups correctly', () async {
        late final List<XTypeGroup>? acceptedTypeGroups;
        mockFileSelectorPlatform.onOpenFile = ({required OpenFileDialogOptions options}) async {
          acceptedTypeGroups = options.acceptedTypeGroups;
          return null;
        };

        await plugin.pickVideo(source: ImageSource.gallery);

        expect(acceptedTypeGroups?.single.extensions, ImagePickerWindows.videoFormats);
      });

      test('pickImage passes parameters to delegate', () async {
        VideoPickerOptions? delegateOptions;
        final cameraDelegate = FakeCameraDelegate()
          ..onTakeVideo = ({VideoPickerOptions options = const VideoPickerOptions()}) async {
            delegateOptions = options;
            return null;
          };
        plugin = ImagePickerWindows()..cameraDelegate = cameraDelegate;

        const options = VideoPickerOptions(preferredCameraDevice: CameraDevice.front);
        await plugin.pickVideo(source: ImageSource.camera, options: options);

        expect(delegateOptions, options);
      });

      test('pickVideo calls delegate when source is camera', () async {
        const fakePath = '/tmp/foo';
        final cameraDelegate = FakeCameraDelegate()
          ..onTakeVideo = ({VideoPickerOptions options = const VideoPickerOptions()}) async =>
              XFile.scopedStorage(uri: fakePath);
        plugin.cameraDelegate = cameraDelegate;
        expect((await plugin.pickVideo(source: ImageSource.camera))!.uri, fakePath);
      });

      test('pickVideo throws StateError when source is camera with no delegate', () async {
        await expectLater(plugin.pickVideo(source: ImageSource.camera), throwsStateError);
      });

      test('pickMultiVideo passes the accepted type groups correctly', () async {
        late final List<XTypeGroup>? acceptedTypeGroups;
        mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async {
          acceptedTypeGroups = options.acceptedTypeGroups;
          return <XFile>[];
        };

        await plugin.pickMultiVideo();

        expect(acceptedTypeGroups?.single.extensions, ImagePickerWindows.videoFormats);
      });
    });

    group('media', () {
      test('pickMedia passes the accepted type groups correctly', () async {
        late final List<XTypeGroup>? acceptedTypeGroups;
        mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async {
          acceptedTypeGroups = options.acceptedTypeGroups;
          return <XFile>[];
        };

        await plugin.pickMedia(options: const MediaPickerOptions(allowMultiple: true));

        expect(acceptedTypeGroups?.single.extensions, <String>[
          ...ImagePickerWindows.imageFormats,
          ...ImagePickerWindows.videoFormats,
        ]);
      });

      test('multiple media handles an empty path response gracefully', () async {
        mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async =>
            <XFile>[];

        expect(
          await plugin.pickMedia(options: const MediaPickerOptions(allowMultiple: true)),
          <String>[],
        );
      });

      test('single media handles an empty path response gracefully', () async {
        mockFileSelectorPlatform.onOpenFile = ({required OpenFileDialogOptions options}) async =>
            null;

        expect(
          await plugin.pickMedia(options: const MediaPickerOptions(allowMultiple: false)),
          <String>[],
        );
      });
    });
  });
}

final class FakeCameraDelegate extends ImagePickerCameraDelegate {
  FakeCameraDelegate();

  Future<XFile?> Function({ImagePickerOptions options})? onTakePhoto;
  Future<XFile?> Function({VideoPickerOptions options})? onTakeVideo;

  @override
  Future<XFile?> takePhoto({ImagePickerOptions options = const ImagePickerOptions()}) async {
    return onTakePhoto?.call(options: options);
  }

  @override
  Future<XFile?> takeVideo({VideoPickerOptions options = const VideoPickerOptions()}) async {
    return onTakeVideo?.call(options: options);
  }
}

final class FakeCrossFile extends CrossFilePlatform {}

final class FakeFileSelectorPlatform extends FileSelectorPlatform {
  FakeFileSelectorPlatform();

  late Future<XFile?> Function({required OpenFileDialogOptions options}) onOpenFile;
  late Future<List<XFile>> Function({required OpenFilesDialogOptions options}) onOpenFiles;

  @override
  Future<XFile?> openFile({OpenFileDialogOptions options = const OpenFileDialogOptions()}) =>
      onOpenFile(options: options);

  @override
  Future<List<XFile>> openFiles({
    OpenFilesDialogOptions options = const OpenFilesDialogOptions(),
  }) => onOpenFiles(options: options);
}
