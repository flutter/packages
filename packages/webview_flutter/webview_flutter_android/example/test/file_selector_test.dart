// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_android_example/readme_excerpts.dart';

void main() {
  late _FileSelector selector;

  setUp(() {
    final FileSelectorPlatform original = FileSelectorPlatform.instance;
    addTearDown(() => FileSelectorPlatform.instance = original);
    selector = _FileSelector();
    FileSelectorPlatform.instance = selector;
  });

  const single = FileSelectorParams(
    isCaptureEnabled: false,
    acceptTypes: <String>['image/png'],
    mode: FileSelectorMode.open,
  );
  const multiple = FileSelectorParams(
    isCaptureEnabled: false,
    acceptTypes: <String>[''],
    mode: FileSelectorMode.openMultiple,
  );

  test('selects one file with the requested MIME type and encodes its URI', () async {
    selector.file = XFile('/cache/photo #1.png');
    expect(await selectFiles(single), <String>['file:///cache/photo%20%231.png']);
    expect(selector.types.single.mimeTypes, <String>['image/png']);
  });

  test('passes file extensions without leading dots to the picker', () async {
    await selectFiles(
      const FileSelectorParams(
        isCaptureEnabled: false,
        acceptTypes: <String>['.pdf', '.PNG'],
        mode: FileSelectorMode.open,
      ),
    );
    expect(selector.types.single.extensions, <String>['pdf', 'png']);
    expect(selector.types.single.mimeTypes, isEmpty);
  });

  test('keeps extensions separate from MIME types for multiple selection', () async {
    await selectFiles(
      const FileSelectorParams(
        isCaptureEnabled: false,
        acceptTypes: <String>['image/*', '', '.pdf', 'text/plain'],
        mode: FileSelectorMode.openMultiple,
      ),
    );
    expect(selector.types.single.mimeTypes, <String>['image/*', 'text/plain']);
    expect(selector.types.single.extensions, <String>['pdf']);
  });

  test('returns every selected file in order without filtering an empty accept type', () async {
    selector.files = <XFile>[XFile('/cache/a'), XFile('/cache/b')];
    expect(await selectFiles(multiple), <String>['file:///cache/a', 'file:///cache/b']);
    expect(selector.types, isEmpty);
  });

  test('registers the file selection callback on the controller', () async {
    final controller = _Controller();
    await enableFileSelection(controller);
    selector.file = XFile('/cache/upload.txt');
    expect(await controller.onSelect(single), <String>['file:///cache/upload.txt']);
  });

  test('cancelling either picker returns an empty list', () async {
    expect(await selectFiles(single), isEmpty);
    expect(await selectFiles(multiple), isEmpty);
  });

  for (final params in <FileSelectorParams>[single, multiple]) {
    test('a picker failure for ${params.mode} returns no files and allows retry', () async {
      final controller = _Controller();
      await enableFileSelection(controller);
      final file = XFile('/cache/retry.png');
      selector.file = file;
      selector.files = <XFile>[file];
      selector.pickerError = PlatformException(code: 'read_failed');

      expect(await controller.onSelect(params), isEmpty);

      selector.pickerError = null;
      expect(await controller.onSelect(params), <String>['file:///cache/retry.png']);
    });
  }

  test('save requests do not open a file picker', () async {
    const save = FileSelectorParams(
      isCaptureEnabled: false,
      acceptTypes: <String>[],
      mode: FileSelectorMode.save,
    );
    expect(await selectFiles(save), isEmpty);
    expect(selector.opened, isFalse);
  });
}

class _Controller implements AndroidWebViewController {
  late Future<List<String>> Function(FileSelectorParams) onSelect;

  @override
  Future<void> setOnShowFileSelector(
    Future<List<String>> Function(FileSelectorParams)? callback,
  ) async {
    onSelect = callback!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FileSelector extends FileSelectorPlatform {
  XFile? file;
  List<XFile> files = <XFile>[];
  List<XTypeGroup> types = <XTypeGroup>[];
  bool opened = false;
  Exception? pickerError;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    opened = true;
    if (pickerError case final Exception error) {
      throw error;
    }
    types = acceptedTypeGroups!;
    return file;
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    opened = true;
    if (pickerError case final Exception error) {
      throw error;
    }
    types = acceptedTypeGroups!;
    return files;
  }
}
