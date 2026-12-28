// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import '../data/progress_indicator.dart';
import '../data/progress_indicator_circular.dart';
import '../data/progress_indicator_linear.dart';
import '../data/shape_struct.dart';
import 'template.dart';

class ProgressIndicatorTemplateM3 extends TokenTemplateM3 {
  const ProgressIndicatorTemplateM3();

  @override
  String get name => 'Progress Indicator';

  @override
  String get parentFilePath => 'progress_indicator.dart';

  @override
  String get className => '';

  @override
  String generateContents(String className) =>
      '''
class _CircularProgressIndicatorDefaultsM3 extends ProgressIndicatorThemeData {
  _CircularProgressIndicatorDefaultsM3(this.context, { required this.indeterminate });

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;
  final bool indeterminate;

  @override
  Color get color => ${color(TokenProgressIndicator.activeIndicatorColor)};

  @override
  Color? get circularTrackColor => indeterminate ? null : ${color(TokenProgressIndicator.trackColor)};

  @override
  double get strokeWidth => ${TokenProgressIndicatorCircular.trackThickness};

  @override
  double? get strokeAlign => CircularProgressIndicator.strokeAlignInside;

  @override
  BoxConstraints get constraints => const BoxConstraints(
    minWidth: 40.0,
    minHeight: 40.0,
  );

  @override
  double? get trackGap => ${TokenProgressIndicatorCircular.trackActiveIndicatorSpace};

  @override
  EdgeInsetsGeometry? get circularTrackPadding => const EdgeInsets.all(4.0);
}

class _LinearProgressIndicatorDefaultsM3 extends ProgressIndicatorThemeData {
  _LinearProgressIndicatorDefaultsM3(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => ${color(TokenProgressIndicator.activeIndicatorColor)};

  @override
  Color get linearTrackColor => ${color(TokenProgressIndicator.trackColor)};

  @override
  double get linearMinHeight => ${TokenProgressIndicatorLinear.trackThickness};

  @override
  BorderRadius get borderRadius => const BorderRadius.all(Radius.circular(${TokenProgressIndicatorLinear.trackThickness} / 2));

  @override
  Color get stopIndicatorColor => ${color(TokenProgressIndicator.stopIndicatorColor)};

  @override
  double? get stopIndicatorRadius => ${TokenProgressIndicatorLinear.stopIndicatorSize} / 2;

  @override
  double? get trackGap => ${TokenProgressIndicatorLinear.trackActiveIndicatorSpace};
}
''';
}

class CircularProgressIndicatorTemplateM3E extends TokenTemplateM3E {
  const CircularProgressIndicatorTemplateM3E();

  @override
  String get name => 'Circular Progress Indicator';

  @override
  String get parentFilePath => 'progress_indicator.dart';

  @override
  String get className => '';

  // A fully rounded shape maps to round ends, and any other shape to flat
  // ends.
  String _strokeCap(ShapeStruct shape) {
    return shape.family == 'SHAPE_FAMILY_CIRCULAR' ? 'StrokeCap.round' : 'StrokeCap.butt';
  }

  @override
  String generateContents(String className) =>
      '''
class _WavyCircularProgressIndicatorDefaultsM3E extends ProgressIndicatorThemeData {
  _WavyCircularProgressIndicatorDefaultsM3E(this.context);

  final BuildContext context;
  late final ColorScheme _colors = Theme.of(context).colorScheme;

  @override
  Color get color => ${color(TokenProgressIndicator.activeIndicatorColor)};

  @override
  Color get circularTrackColor => ${color(TokenProgressIndicator.trackColor)};

  @override
  double get strokeWidth => ${TokenProgressIndicatorCircular.activeIndicatorThickness};

  @override
  double get strokeAlign => CircularProgressIndicator.strokeAlignInside;

  @override
  StrokeCap get strokeCap => ${_strokeCap(TokenProgressIndicator.activeIndicatorShape)};

  @override
  BoxConstraints get constraints => const BoxConstraints(
    minWidth: ${TokenProgressIndicatorCircular.withWaveSize},
    minHeight: ${TokenProgressIndicatorCircular.withWaveSize},
  );

  @override
  double get trackGap => ${TokenProgressIndicatorCircular.trackActiveIndicatorSpace};

  // The size token is the size of the ring, so there is no padding around it.
  @override
  EdgeInsetsGeometry get circularTrackPadding => EdgeInsets.zero;

  @override
  double get circularWaveAmplitude => ${TokenProgressIndicatorCircular.activeIndicatorWaveAmplitude};

  @override
  double get circularWavelength => ${TokenProgressIndicatorCircular.activeIndicatorWaveWavelength};
}
''';
}
