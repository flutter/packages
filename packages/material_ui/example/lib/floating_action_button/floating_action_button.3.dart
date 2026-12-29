// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// #region body
import 'package:material_ui/material_ui.dart';

/// Flutter code sample for Material 3 Expressive extended
/// [FloatingActionButton] sizes.

void main() => runApp(const ExtendedFloatingActionButtonExampleApp());

class ExtendedFloatingActionButtonExampleApp extends StatelessWidget {
  const ExtendedFloatingActionButtonExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: ExtendedFloatingActionButtonExample());
  }
}

class ExtendedFloatingActionButtonExample extends StatefulWidget {
  const ExtendedFloatingActionButtonExample({super.key});

  @override
  State<ExtendedFloatingActionButtonExample> createState() =>
      _ExtendedFloatingActionButtonExampleState();
}

class _ExtendedFloatingActionButtonExampleState
    extends State<ExtendedFloatingActionButtonExample> {
  StyleVariant _variant = StyleVariant.material3Expressive;
  bool _isExtended = true;

  Widget _extendedFab(String heroTag, {FloatingActionButtonSizeVariant? size}) {
    return FloatingActionButton.extended(
      heroTag: heroTag,
      extendedSizeVariant: size,
      // When isExtended is false, the label is hidden and the extended
      // floating action button is as wide as it is tall.
      isExtended: _isExtended,
      onPressed: () {},
      icon: const Icon(Icons.add),
      label: const Text('Create'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isExpressive = _variant == StyleVariant.material3Expressive;

    return Scaffold(
      appBar: AppBar(title: const Text('Extended FAB Sample')),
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
          const SizedBox(height: 8),
          _LabeledSwitch(
            label: 'Extended',
            value: _isExtended,
            onChanged: (bool value) {
              setState(() {
                _isExtended = value;
              });
            },
          ),
          const SizedBox(height: 8),
          // Opts the extended floating action buttons below into the
          // selected style.
          FloatingActionButtonTheme(
            data: FloatingActionButtonThemeData(variant: _variant),
            child: Center(
              child: Column(
                crossAxisAlignment: .start,
                children: <Widget>[
                  if (isExpressive) ...<Widget>[
                    // In Material 3 Expressive, extendedSizeVariant chooses
                    // one of three sizes. Each size is the same height as a
                    // floating action button size.
                    _LabeledFab(
                      label: 'Small',
                      fab: _extendedFab(
                        'small',
                        size: FloatingActionButtonSizeVariant.small,
                      ),
                    ),
                    _LabeledFab(
                      label: 'Medium',
                      fab: _extendedFab(
                        'medium',
                        size: FloatingActionButtonSizeVariant.medium,
                      ),
                    ),
                    _LabeledFab(
                      label: 'Large',
                      fab: _extendedFab(
                        'large',
                        size: FloatingActionButtonSizeVariant.large,
                      ),
                    ),
                  ] else
                    // Material 3 has a single extended floating action button
                    // size, and extendedSizeVariant is ignored.
                    _LabeledFab(
                      label: 'Baseline',
                      fab: _extendedFab('baseline'),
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

class _LabeledSwitch extends StatelessWidget {
  const _LabeledSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: .min,
        children: <Widget>[
          Text(label),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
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
          SizedBox(width: 96, child: Text(label)),
          // A minimum width keeps the labels in place when the floating
          // action buttons collapse.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 200),
            child: Align(alignment: .centerStart, child: fab),
          ),
        ],
      ),
    );
  }
}
// #endregion body
