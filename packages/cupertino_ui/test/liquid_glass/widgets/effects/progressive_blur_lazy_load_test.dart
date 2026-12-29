// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui/src/liquid_glass/widgets/effects/progressive_blur.dart'
    show ProgressiveBlur;
import 'package:flutter/rendering.dart' show BackdropFilterLayer;
import 'package:flutter_test/flutter_test.dart';

/// Kept in its own file so [ProgressiveBlur]'s static shader cache starts empty
/// regardless of test ordering (`progressive_blur_test.dart` calls
/// [ProgressiveBlur.preload] in `setUpAll`).
void main() {
  final bool shaderFilters = ui.ImageFilter.isShaderFilterSupported;

  Widget host(Widget child) => CupertinoApp(
    home: Stack(
      children: <Widget>[
        const Positioned.fill(child: ColoredBox(color: CupertinoColors.systemBlue)),
        Positioned(top: 0, left: 0, right: 0, height: 96, child: child),
      ],
    ),
  );

  testWidgets(
    'renders the uniform fallback first, then switches to the shader once loaded',
    (WidgetTester tester) async {
      // Mount the host first so the next pumpWidget mounts ProgressiveBlur
      // inside handleDrawFrame instead of synchronously in attachRootWidget.
      // Otherwise pump() flushes FragmentProgram.fromAsset's microtask before
      // the first frame draws and skips past the fallback frame.
      await tester.pumpWidget(host(const SizedBox.shrink()));

      await tester.pumpWidget(host(const ProgressiveBlur(maxSigma: 20)));

      // First frame: the shader is still loading, so the uniform fallback runs.
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(tester.layers.whereType<BackdropFilterLayer>(), hasLength(1));

      // The load microtask finished at the end of pumpWidget and called
      // setState; pump the next frame to verify the switch to the shader path.
      await tester.pump();

      expect(find.byType(BackdropFilter), findsNothing);
      final List<BackdropFilterLayer> layers = tester.layers
          .whereType<BackdropFilterLayer>()
          .toList();
      expect(layers, hasLength(1));
      expect(layers.single.filter.toString(), contains('ImageFilter.compose'));
    },
    // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
    // See https://github.com/flutter/flutter/issues/197718.
    skip: !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
  );
}
