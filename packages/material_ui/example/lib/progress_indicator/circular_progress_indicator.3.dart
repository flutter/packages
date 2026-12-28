// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// #region body
import 'package:material_ui/material_ui.dart';

/// Flutter code sample for [CircularProgressIndicator.wavy].

void main() => runApp(const WavyProgressIndicatorExampleApp());

class WavyProgressIndicatorExampleApp extends StatelessWidget {
  const WavyProgressIndicatorExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(colorSchemeSeed: const Color(0xff6750a4)),
      home: const WavyProgressIndicatorExample(),
    );
  }
}

class WavyProgressIndicatorExample extends StatefulWidget {
  const WavyProgressIndicatorExample({super.key});

  @override
  State<WavyProgressIndicatorExample> createState() =>
      _WavyProgressIndicatorExampleState();
}

class _WavyProgressIndicatorExampleState
    extends State<WavyProgressIndicatorExample> {
  static const BoxConstraints _largeConstraints = BoxConstraints.tightFor(
    width: 96.0,
    height: 96.0,
  );

  double _value = 0.5;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wavy Circular Progress Indicator Sample'),
      ),
      body: Center(
        child: Column(
          mainAxisSize: .min,
          spacing: 16.0,
          children: <Widget>[
            Text('Indeterminate', style: textTheme.titleMedium),
            const Row(
              mainAxisAlignment: .center,
              spacing: 32.0,
              children: <Widget>[
                CircularProgressIndicator.wavy(semanticsLabel: 'Loading'),
                CircularProgressIndicator.wavy(
                  constraints: _largeConstraints,
                  strokeWidth: 8.0,
                  trackGap: 8.0,
                  waveAmplitude: 3.0,
                  wavelength: 30.0,
                  semanticsLabel: 'Loading',
                ),
              ],
            ),
            const SizedBox(height: 16.0),
            Text('Determinate', style: textTheme.titleMedium),
            Row(
              mainAxisAlignment: .center,
              spacing: 32.0,
              children: <Widget>[
                CircularProgressIndicator.wavy(
                  value: _value,
                  semanticsLabel: 'Progress',
                ),
                CircularProgressIndicator.wavy(
                  value: _value,
                  constraints: _largeConstraints,
                  strokeWidth: 8.0,
                  trackGap: 8.0,
                  waveAmplitude: 3.0,
                  wavelength: 30.0,
                  semanticsLabel: 'Progress',
                ),
              ],
            ),
            SizedBox(
              width: 300.0,
              child: Slider(
                value: _value,
                onChanged: (double value) => setState(() => _value = value),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// #endregion body
