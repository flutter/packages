// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_for_web/image_picker_for_web.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:web/web.dart' as web;

const String expectedStringContents = 'Hello, world!';
const String otherStringContents = 'Hello again, world!';
final Uint8List bytes = const Utf8Encoder().convert(expectedStringContents);
final Uint8List otherBytes = const Utf8Encoder().convert(otherStringContents);
final web.FilePropertyBag options = web.FilePropertyBag(
  lastModified: DateTime.utc(2017, 12, 13).millisecondsSinceEpoch,
  type: 'text/plain',
);

final web.File textFile = web.File(<JSUint8Array>[bytes.toJS].toJS, 'hello.txt', options);
final web.File secondTextFile = web.File(<JSUint8Array>[otherBytes.toJS].toJS, 'secondFile.txt');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Under test...
  late ImagePickerPlugin plugin;

  setUp(() {
    plugin = ImagePickerPlugin();
  });

  testWidgets('pickImage can select a file', (WidgetTester _) async {
    final mockInput = web.HTMLInputElement()..type = 'file';
    final overrides = ImagePickerPluginTestOverrides()
      ..createInputElement = ((_, _) => mockInput)
      ..getMultipleFilesFromInput = ((_) => <web.File>[textFile]);

    final plugin = ImagePickerPlugin(overrides: overrides);

    // Init the pick file dialog...
    final Future<XFile?> image = plugin.pickImage(source: ImageSource.camera);

    expect(web.document.querySelector('flt-image-picker-inputs')?.children.length, isNonZero);

    // Mock the browser behavior of selecting a file...
    mockInput.dispatchEvent(web.Event('change'));

    // Now the file should be available
    expect(image, completes);

    // And readable
    final XFile? file = await image;
    expect(file, isNotNull);
    expect(file!.readAsBytes(), completion(isNotEmpty));
    expect(await file.name(), textFile.name);
    expect(file.length(), completion(textFile.size));
    expect(
      file.lastModified(),
      completion(DateTime.fromMillisecondsSinceEpoch(textFile.lastModified)),
    );
    expect(web.document.querySelector('flt-image-picker-inputs')?.children.length, isZero);
  });

  testWidgets('pickMultiImage can select multiple files', (WidgetTester _) async {
    final mockInput = web.HTMLInputElement()..type = 'file';

    final overrides = ImagePickerPluginTestOverrides()
      ..createInputElement = ((_, _) => mockInput)
      ..getMultipleFilesFromInput = ((_) => <web.File>[textFile, secondTextFile]);

    final plugin = ImagePickerPlugin(overrides: overrides);

    // Init the pick file dialog...
    final Future<List<XFile>> files = plugin.pickMultiImage();

    // Mock the browser behavior of selecting a file...
    mockInput.dispatchEvent(web.Event('change'));

    // Now the file should be available
    expect(files, completes);

    // And readable
    expect((await files).first.readAsBytes(), completion(isNotEmpty));

    // Peek into the second file...
    final XFile secondFile = (await files).elementAt(1);
    expect(secondFile.readAsBytes(), completion(isNotEmpty));
    expect(await secondFile.name(), secondTextFile.name);
    expect(secondFile.length(), completion(secondTextFile.size));
  });

  testWidgets('pickMedia can select multiple files', (WidgetTester _) async {
    final mockInput = web.HTMLInputElement()..type = 'file';

    final overrides = ImagePickerPluginTestOverrides()
      ..createInputElement = ((_, _) => mockInput)
      ..getMultipleFilesFromInput = ((_) => <web.File>[textFile, secondTextFile]);

    final plugin = ImagePickerPlugin(overrides: overrides);

    // Init the pick file dialog...
    final Future<List<XFile>> files = plugin.pickMedia(
      options: const MediaPickerOptions(allowMultiple: true),
    );

    // Mock the browser behavior of selecting a file...
    mockInput.dispatchEvent(web.Event('change'));

    // Now the file should be available
    expect(files, completes);

    // And readable
    expect((await files).first.readAsBytes(), completion(isNotEmpty));

    // Peek into the second file...
    final XFile secondFile = (await files).elementAt(1);
    expect(secondFile.readAsBytes(), completion(isNotEmpty));
    expect(await secondFile.name(), secondTextFile.name);
    expect(secondFile.length(), completion(secondTextFile.size));
  });

  testWidgets('pickMultiVideo can select multiple files', (WidgetTester _) async {
    final mockInput = web.HTMLInputElement()..type = 'file';

    final overrides = ImagePickerPluginTestOverrides()
      ..createInputElement = ((_, _) => mockInput)
      ..getMultipleFilesFromInput = ((_) => <web.File>[textFile, secondTextFile]);

    final plugin = ImagePickerPlugin(overrides: overrides);

    // Init the pick file dialog...
    final Future<List<XFile>> files = plugin.pickMultiVideo();

    // Mock the browser behavior of selecting a file...
    mockInput.dispatchEvent(web.Event('change'));

    // Now the file should be available
    expect(files, completes);

    // And readable
    expect((await files).first.readAsBytes(), completion(isNotEmpty));

    // Peek into the second file...
    final XFile secondFile = (await files).elementAt(1);
    expect(secondFile.readAsBytes(), completion(isNotEmpty));
    expect(await secondFile.name(), secondTextFile.name);
    expect(secondFile.length(), completion(secondTextFile.size));
  });

  group('cancel event', () {
    late web.HTMLInputElement mockInput;
    late ImagePickerPluginTestOverrides overrides;
    late ImagePickerPlugin plugin;

    setUp(() {
      mockInput = web.HTMLInputElement()..type = 'file';
      overrides = ImagePickerPluginTestOverrides()
        ..createInputElement = ((_, _) => mockInput)
        ..getMultipleFilesFromInput = ((_) => <web.File>[textFile]);
      plugin = ImagePickerPlugin(overrides: overrides);
    });

    void mockCancel() {
      mockInput.dispatchEvent(web.Event('cancel'));
    }

    testWidgets('getFiles - returns empty list', (WidgetTester _) async {
      final Future<List<XFile>> files = plugin.getFiles();
      mockCancel();

      expect(files, completes);
      expect(await files, isEmpty);
    });

    testWidgets('pickMedia - returns empty list', (WidgetTester _) async {
      final Future<List<XFile>?> files = plugin.pickMedia(
        options: const MediaPickerOptions(allowMultiple: true),
      );
      mockCancel();

      expect(files, completes);
      expect(await files, isEmpty);
    });

    testWidgets('pickMultiImage - returns empty list', (WidgetTester _) async {
      final Future<List<XFile>?> files = plugin.pickMultiImage();
      mockCancel();

      expect(files, completes);
      expect(await files, isEmpty);
    });

    testWidgets('pickImage - returns null', (WidgetTester _) async {
      final Future<XFile?> file = plugin.pickImage(source: ImageSource.gallery);
      mockCancel();

      expect(file, completes);
      expect(await file, isNull);
    });

    testWidgets('pickVideo - returns null', (WidgetTester _) async {
      final Future<XFile?> file = plugin.pickVideo(source: ImageSource.gallery);
      mockCancel();

      expect(file, completes);
      expect(await file, isNull);
    });

    testWidgets('pickMultiVideo - returns empty list', (WidgetTester _) async {
      final Future<List<XFile>?> files = plugin.pickMultiVideo();
      mockCancel();

      expect(files, completes);
      expect(await files, isEmpty);
    });
  });

  testWidgets('computeCaptureAttribute', (WidgetTester tester) async {
    expect(plugin.computeCaptureAttribute(ImageSource.gallery, CameraDevice.front), isNull);
    expect(plugin.computeCaptureAttribute(ImageSource.gallery, CameraDevice.rear), isNull);
    expect(plugin.computeCaptureAttribute(ImageSource.camera, CameraDevice.front), 'user');
    expect(plugin.computeCaptureAttribute(ImageSource.camera, CameraDevice.rear), 'environment');
  });

  group('createInputElement', () {
    testWidgets('accept: any, capture: null', (WidgetTester tester) async {
      final web.Element input = plugin.createInputElement('any', null);

      expect(input.getAttribute('accept'), 'any');
      expect(input.hasAttribute('capture'), false);
      expect(input.hasAttribute('multiple'), false);
    });

    testWidgets('accept: any, capture: something', (WidgetTester tester) async {
      final web.Element input = plugin.createInputElement('any', 'something');

      expect(input.getAttribute('accept'), 'any');
      expect(input.getAttribute('capture'), 'something');
      expect(input.hasAttribute('multiple'), false);
    });

    testWidgets('accept: any, capture: null, multi: true', (WidgetTester tester) async {
      final web.Element input = plugin.createInputElement('any', null, multiple: true);

      expect(input.getAttribute('accept'), 'any');
      expect(input.hasAttribute('capture'), false);
      expect(input.hasAttribute('multiple'), true);
    });

    testWidgets('accept: any, capture: something, multi: true', (WidgetTester tester) async {
      final web.Element input = plugin.createInputElement('any', 'something', multiple: true);

      expect(input.getAttribute('accept'), 'any');
      expect(input.getAttribute('capture'), 'something');
      expect(input.hasAttribute('multiple'), true);
    });
  });
}
