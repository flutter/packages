// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// #region body
import 'package:material_ui/material_ui.dart';

/// Flutter code sample for [FloatingActionButton] color styles.

void main() => runApp(const FloatingActionButtonExampleApp());

class FloatingActionButtonExampleApp extends StatelessWidget {
  const FloatingActionButtonExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: FloatingActionButtonExample());
  }
}

class FloatingActionButtonExample extends StatefulWidget {
  const FloatingActionButtonExample({super.key});

  @override
  State<FloatingActionButtonExample> createState() =>
      _FloatingActionButtonExampleState();
}

class _FloatingActionButtonExampleState
    extends State<FloatingActionButtonExample> {
  StyleVariant _variant = StyleVariant.material3Expressive;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isExpressive = _variant == StyleVariant.material3Expressive;

    // Each color style sets backgroundColor and foregroundColor to a pair of
    // colors from the ColorScheme.
    final material3Styles = <(String, Color, Color)>[
      // The surface color style is no longer recommended in Material 3
      // Expressive.
      ('Surface', colorScheme.surface, colorScheme.primary),
      (
        'Secondary',
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
      (
        'Tertiary',
        colorScheme.tertiaryContainer,
        colorScheme.onTertiaryContainer,
      ),
    ];
    final tonalStyles = <(String, Color, Color)>[
      (
        'Primary container',
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
      (
        'Secondary container',
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
      (
        'Tertiary container',
        colorScheme.tertiaryContainer,
        colorScheme.onTertiaryContainer,
      ),
    ];
    final toneStyles = <(String, Color, Color)>[
      ('Primary', colorScheme.primary, colorScheme.onPrimary),
      ('Secondary', colorScheme.secondary, colorScheme.onSecondary),
      ('Tertiary', colorScheme.tertiary, colorScheme.onTertiary),
    ];

    Widget colorStyleRow(List<(String, Color, Color)> styles) {
      return Wrap(
        alignment: .center,
        spacing: 12,
        runSpacing: 24,
        children: <Widget>[
          for (final (String name, Color background, Color foreground)
              in styles)
            SizedBox(
              width: 96,
              child: Column(
                children: <Widget>[
                  FloatingActionButton.large(
                    heroTag: name,
                    backgroundColor: background,
                    foregroundColor: foreground,
                    onPressed: () {
                      // Add your onPressed code here!
                    },
                    child: const Icon(Icons.edit),
                  ),
                  const SizedBox(height: 8),
                  Text(name, textAlign: .center),
                ],
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('FAB Additional Color Mappings')),
      body: ListView(
        padding: const .all(16),
        children: <Widget>[
          Center(
            child: SegmentedButton<StyleVariant>(
              segments: const <ButtonSegment<StyleVariant>>[
                ButtonSegment<StyleVariant>(
                  value: StyleVariant.material3,
                  label: Text('Material 3'),
                ),
                ButtonSegment<StyleVariant>(
                  value: StyleVariant.material3Expressive,
                  label: Text('Expressive'),
                ),
              ],
              selected: <StyleVariant>{_variant},
              onSelectionChanged: (Set<StyleVariant> selection) {
                setState(() {
                  _variant = selection.single;
                });
              },
            ),
          ),
          const SizedBox(height: 32),
          // Opts the floating action buttons below into the selected style.
          FloatingActionButtonTheme(
            data: FloatingActionButtonThemeData(variant: _variant),
            child: Column(
              children: <Widget>[
                if (isExpressive) ...<Widget>[
                  // The tonal color styles. Primary container is the default.
                  colorStyleRow(tonalStyles),
                  const SizedBox(height: 40),
                  // The tone color styles.
                  colorStyleRow(toneStyles),
                ] else
                  colorStyleRow(material3Styles),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
// #endregion body
