// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Do not edit by hand. The code is generated from data in the Material
// Design token database by the script:
//   packages/material_ui/tool/gen_defaults/bin/gen_defaults.dart.
part of '../progress_indicator.dart';

class _WavyCircularProgressIndicatorDefaultsM3E extends ProgressIndicatorThemeData {
  _WavyCircularProgressIndicatorDefaultsM3E(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => _colors.primary;

  @override
  Color get circularTrackColor => _colors.secondaryContainer;

  @override
  double get strokeWidth => 4.0;

  @override
  double get strokeAlign => CircularProgressIndicator.strokeAlignInside;

  @override
  StrokeCap get strokeCap => StrokeCap.round;

  @override
  BoxConstraints get constraints => const BoxConstraints(minWidth: 48.0, minHeight: 48.0);

  @override
  double get trackGap => 4.0;

  // The size token is the size of the ring, so there is no padding around it.
  @override
  EdgeInsetsGeometry get circularTrackPadding => EdgeInsets.zero;

  @override
  double get circularWaveAmplitude => 1.6;

  @override
  double get circularWavelength => 15.0;
}
