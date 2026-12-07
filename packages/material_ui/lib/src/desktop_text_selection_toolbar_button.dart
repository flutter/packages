// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'constants.dart';
import 'text_button.dart';
import 'text_button_theme.dart';
import 'theme.dart';
import 'theme_data.dart';

const TextStyle _kToolbarButtonFontStyle = TextStyle(
  inherit: false,
  fontSize: 14.0,
  letterSpacing: -0.15,
  fontWeight: FontWeight.w400,
);

const EdgeInsets _kToolbarButtonPadding = EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 3.0);

/// A [TextButton] for the Material desktop text selection toolbar.
class DesktopTextSelectionToolbarButton extends StatelessWidget {
  /// Creates an instance of DesktopTextSelectionToolbarButton.
  const DesktopTextSelectionToolbarButton({
    super.key,
    required this.onPressed,
    required this.child,
  });

  /// Create an instance of [DesktopTextSelectionToolbarButton] whose child is
  /// a [Text] widget in the style of the Material text selection toolbar.
  DesktopTextSelectionToolbarButton.text({
    super.key,
    required BuildContext context,
    required this.onPressed,
    required String text,
  }) : child = Text(
         text,
         overflow: TextOverflow.ellipsis,
         style: _kToolbarButtonFontStyle.copyWith(
           color: Theme.of(context).colorScheme.brightness == Brightness.dark
               ? Colors.white
               : Colors.black87,
         ),
       );

  /// {@macro material_ui.TextSelectionToolbarTextButton.onPressed}
  final VoidCallback? onPressed;

  /// {@macro material_ui.TextSelectionToolbarTextButton.child}
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // TODO(hansmuller): Should be colorScheme.onSurface
    final ThemeData theme = Theme.of(context);
    final isDark = theme.colorScheme.brightness == Brightness.dark;
    final Color foregroundColor = isDark ? Colors.white : Colors.black87;

    return SizedBox(
      width: double.infinity,
      child: TextButtonTheme(
        // DesktopTextSelectionToolbarButton relies on Material 3 TextButton
        // defaults for density, tap target size, and disabled background color.
        data: TextButtonThemeData(
          style: TextButtonTheme.of(context).style,
          variant: StyleVariant.material3,
        ),
        child: TextButton(
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            enabledMouseCursor: SystemMouseCursors.basic,
            disabledMouseCursor: SystemMouseCursors.basic,
            foregroundColor: foregroundColor,
            shape: const RoundedRectangleBorder(),
            minimumSize: const Size(kMinInteractiveDimension, 36.0),
            padding: _kToolbarButtonPadding,
          ),
          onPressed: onPressed,
          child: child,
        ),
      ),
    );
  }
}
