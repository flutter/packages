// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// #region body
import 'package:material_ui/material_ui.dart';

/// Flutter code sample for [FloatingActionButton].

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
    final bool isExpressive = _variant == StyleVariant.material3Expressive;

    return Scaffold(
      appBar: AppBar(title: const Text('FloatingActionButton Sample')),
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
          const SizedBox(height: 16),
          // Opts the floating action buttons below into the selected style.
          FloatingActionButtonTheme(
            data: FloatingActionButtonThemeData(variant: _variant),
            child: Center(
              child: Column(
                children: <Widget>[
                  // The small floating action button is no longer recommended
                  // in Material 3 Expressive.
                  if (!isExpressive)
                    _LabeledFab(
                      label: 'Small',
                      fab: FloatingActionButton.small(
                        heroTag: 'small',
                        onPressed: () {},
                        child: const Icon(Icons.add),
                      ),
                    ),
                  _LabeledFab(
                    label: 'Regular',
                    fab: FloatingActionButton(
                      heroTag: 'regular',
                      onPressed: () {},
                      child: const Icon(Icons.add),
                    ),
                  ),
                  // The medium floating action button is new in Material 3
                  // Expressive, and is the recommended size for compact and
                  // medium windows.
                  //
                  // https://m3.material.io/components/floating-action-button/guidelines
                  if (isExpressive)
                    _LabeledFab(
                      label: 'Medium',
                      fab: FloatingActionButton.medium(
                        heroTag: 'medium',
                        onPressed: () {},
                        child: const Icon(Icons.add),
                      ),
                    ),
                  _LabeledFab(
                    label: 'Large',
                    fab: FloatingActionButton.large(
                      heroTag: 'large',
                      onPressed: () {},
                      child: const Icon(Icons.add),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledFab extends StatelessWidget {
  const _LabeledFab({required this.label, required this.fab});

  final String label;
  final Widget fab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .symmetric(vertical: 8),
      child: Row(
        mainAxisSize: .min,
        children: <Widget>[
          SizedBox(width: 128, child: Text(label)),
          SizedBox(width: 112, child: Center(child: fab)),
        ],
      ),
    );
  }
}
// #endregion body
