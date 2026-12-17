// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/circle_avatar/circle_avatar.snippet.0.dart'
    as example;

void main() {
  late ui.Image testImage;

  setUpAll(() async {
    testImage = await createTestImage(cache: false);
  });

  tearDownAll(() {
    testImage.dispose();
  });

  testWidgets(
    'CircleAvatar configures circular DecorationImage from NetworkImage',
    (WidgetTester tester) async {
      // Seed imageCache so NetworkImage resolves offline on both VM and web
      // without dart:io HttpOverrides, which does not intercept web requests.
      imageCache.putIfAbsent(
        const NetworkImage(example.userAvatarUrl),
        () => OneFrameImageStreamCompleter(
          SynchronousFuture<ImageInfo>(ImageInfo(image: testImage.clone())),
        ),
      );
      addTearDown(imageCache.clear);

      await tester.pumpWidget(const example.ExampleApp());
      await tester.pumpAndSettle();

      final RenderConstrainedBox box = tester.renderObject(
        find.byType(CircleAvatar),
      );
      final RenderDecoratedBox decoratedBox = box.child! as RenderDecoratedBox;
      final BoxDecoration decoration = decoratedBox.decoration as BoxDecoration;

      expect(decoration.shape, BoxShape.circle);
      expect(decoration.image?.fit, BoxFit.cover);
      expect(
        decoration.image?.image,
        const NetworkImage(example.userAvatarUrl),
      );
      expect(
        find.byType(CircleAvatar),
        paints
          ..clipPath()
          ..drawImageRect(),
      );
    },
  );
}
