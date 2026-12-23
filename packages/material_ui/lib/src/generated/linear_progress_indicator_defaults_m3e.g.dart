// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Do not edit by hand. The code is generated from data in the Material
// Design token database by the script:
//   packages/material_ui/tool/gen_defaults/bin/gen_defaults.dart.
part of '../progress_indicator.dart';

class _LinearProgressIndicatorDefaultsM3E extends ProgressIndicatorThemeData {
  _LinearProgressIndicatorDefaultsM3E(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => _colors.primary;

  @override
  Color get linearTrackColor => _colors.secondaryContainer;

  @override
  BorderRadius get borderRadius => const BorderRadius.all(Radius.circular(4.0 / 2));

  @override
  Color get stopIndicatorColor => _colors.primary;

  @override
  double? get stopIndicatorRadius => 4.0 / 2;

  @override
  double? get trackGap => 4.0;

  @override
  double get waveAmplitude => 3.0;

  double get trackThickness => 4.0;

  double get determinateWavelength => 40.0;

  double get indeterminateWavelength => 20.0;
}
