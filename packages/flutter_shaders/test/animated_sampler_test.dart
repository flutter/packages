// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_shaders/flutter_shaders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('does not call builder when not enabled', (tester) async {
    final AnimatedSamplerBuilder builder = expectAsync3((image, size, canvas) {}, count: 0);

    await tester.pumpWidget(
      MaterialApp(home: AnimatedSampler(builder, enabled: false, child: const SizedBox())),
    );
  });

  testWidgets('starts calling builder once enabled', (tester) async {
    final AnimatedSamplerBuilder builder = expectAsync3((image, size, canvas) {});

    await tester.pumpWidget(
      MaterialApp(home: AnimatedSampler(builder, enabled: false, child: const SizedBox())),
    );

    await tester.pumpWidget(MaterialApp(home: AnimatedSampler(builder, child: const SizedBox())));
  });

  testWidgets('rebuilds when child layer is updated', (tester) async {
    final AnimatedSamplerBuilder builder = expectAsync3((image, size, canvas) {}, count: 2);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedSampler(
          builder,
          child: const RepaintBoundary(child: CircularProgressIndicator()),
        ),
      ),
    );

    // Pump the next frame to animate `CircularProgressIndicator`.
    await tester.pump(const Duration(seconds: 1));
  });
}
