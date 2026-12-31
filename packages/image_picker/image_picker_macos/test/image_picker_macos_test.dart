// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_macos/image_picker_macos.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ImagePickerMacOS plugin;
  late FakeFileSelectorPlatform mockFileSelectorPlatform;

  setUp(() {
    CrossFilePlatform.instance = FakeCrossFile();
    plugin = ImagePickerMacOS();
    ImagePickerMacOS.fileSelector = mockFileSelectorPlatform = FakeFileSelectorPlatform();
  });

  test('registered instance', () {
    ImagePickerMacOS.registerWith();
    expect(ImagePickerPlatform.instance, isA<ImagePickerMacOS>());
  });

  group('images', () {
    test('pickImage passes the accepted type groups correctly', () async {
      late final List<XTypeGroup>? acceptedTypeGroups;
      mockFileSelectorPlatform.onOpenFile = ({required OpenFileDialogOptions options}) async {
        acceptedTypeGroups = options.acceptedTypeGroups;
        return null;
      };

      await plugin.pickImage(source: ImageSource.gallery);

      expect(acceptedTypeGroups?.single.uniformTypeIdentifiers, <String>['public.image']);
    });

    test('pickImage calls delegate when source is camera', () async {
      const fakePath = '/tmp/foo';
      plugin.cameraDelegate = FakeCameraDelegate(result: XFile.scopedStorage(uri: fakePath));
      expect((await plugin.pickImage(source: ImageSource.camera))!.uri, fakePath);
    });

    test('pickImage throws StateError when source is camera with no delegate', () async {
      await expectLater(plugin.pickImage(source: ImageSource.camera), throwsStateError);
    });

    test('pickMultiImage passes the accepted type groups correctly', () async {
      late final List<XTypeGroup>? acceptedTypeGroups;
      mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async {
        acceptedTypeGroups = options.acceptedTypeGroups;
        return <XFile>[];
      };

      await plugin.pickMultiImage();

      expect(acceptedTypeGroups?.single.uniformTypeIdentifiers, <String>['public.image']);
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

      expect(acceptedTypeGroups?.single.uniformTypeIdentifiers, <String>['public.movie']);
    });

    test('pickVideo calls delegate when source is camera', () async {
      const fakePath = '/tmp/foo';
      plugin.cameraDelegate = FakeCameraDelegate(result: XFile.scopedStorage(uri: fakePath));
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

      expect(acceptedTypeGroups?.single.uniformTypeIdentifiers, <String>['public.movie']);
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

      expect(acceptedTypeGroups?.single.uniformTypeIdentifiers, <String>['public.image', 'public.movie']);
    });

    test('multiple media handles an empty path response gracefully', () async {
      mockFileSelectorPlatform.onOpenFiles = ({required OpenFilesDialogOptions options}) async {
        return <XFile>[];
      };

      expect(
        await plugin.pickMedia(options: const MediaPickerOptions(allowMultiple: true)),
        <String>[],
      );
    });

    test('single media handles an empty path response gracefully', () async {
      mockFileSelectorPlatform.onOpenFile = ({required OpenFileDialogOptions options}) async {
        return null;
      };

      expect(
        await plugin.pickMedia(options: const MediaPickerOptions(allowMultiple: false)),
        <String>[],
      );
    });
  });
}

base class FakeCameraDelegate extends ImagePickerCameraDelegate {
  FakeCameraDelegate({this.result});

  XFile? result;

  @override
  Future<XFile?> takePhoto({ImagePickerOptions options = const ImagePickerOptions()}) async {
    return result;
  }

  @override
  Future<XFile?> takeVideo({VideoPickerOptions options = const VideoPickerOptions()}) async {
    return result;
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
