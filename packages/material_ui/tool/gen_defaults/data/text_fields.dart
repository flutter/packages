// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Version: 42.2.5

// dart format off
import 'color_role.dart';
import 'shape_struct.dart';
import 'typescale.dart';
import 'typescale_struct.dart';

class TokenTextFields {
  /// md.comp.text-fields.caret.color
  static const TokenColorRole caretColor = TokenColorRole.primary;

  /// md.comp.text-fields.container.min-height
  static const double containerMinHeight = 56.00;

  /// md.comp.text-fields.container.shape
  static const ShapeStruct containerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 12.00,
    topRight: 12.00,
    bottomLeft: 12.00,
    bottomRight: 12.00,
  );

  /// md.comp.text-fields.disabled.active-indicator.opacity
  static const double disabledActiveIndicatorOpacity = 0.38;

  /// md.comp.text-fields.disabled.container.opacity
  static const double disabledContainerOpacity = 0.10;

  /// md.comp.text-fields.disabled.input-text.opacity
  static const double disabledInputTextOpacity = 0.38;

  /// md.comp.text-fields.disabled.label-text.opacity
  static const double disabledLabelTextOpacity = 0.38;

  /// md.comp.text-fields.disabled.leading-icon.opacity
  static const double disabledLeadingIconOpacity = 0.38;

  /// md.comp.text-fields.disabled.supporting-text.opacity
  static const double disabledSupportingTextOpacity = 0.38;

  /// md.comp.text-fields.disabled.trailing-icon.opacity
  static const double disabledTrailingIconOpacity = 0.38;

  /// md.comp.text-fields.error.caret.color
  static const TokenColorRole errorCaretColor = TokenColorRole.error;

  /// md.comp.text-fields.error.container.color
  static const TokenColorRole errorContainerColor =
      TokenColorRole.errorContainer;

  /// md.comp.text-fields.error.container.outline
  static const TokenColorRole errorContainerOutline = TokenColorRole.error;

  /// md.comp.text-fields.error.input-text.color
  static const TokenColorRole errorInputTextColor = TokenColorRole.onSurface;

  /// md.comp.text-fields.error.input-text.placeholder.color
  static const TokenColorRole errorInputTextPlaceholderColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.error.label-text.color
  static const TokenColorRole errorLabelTextColor = TokenColorRole.error;

  /// md.comp.text-fields.error.leading-icon.color
  static const TokenColorRole errorLeadingIconColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.error.state-layer.color
  static const TokenColorRole errorStateLayerColor = TokenColorRole.onError;

  /// md.comp.text-fields.error.supporting-text.color
  static const TokenColorRole errorSupportingTextColor = TokenColorRole.error;

  /// md.comp.text-fields.error.trailing-icon.color
  static const TokenColorRole errorTrailingIconColor = TokenColorRole.error;

  /// md.comp.text-fields.filled.container.color
  static const TokenColorRole filledContainerColor =
      TokenColorRole.surfaceContainer;

  /// md.comp.text-fields.focused.indicator.color
  static const TokenColorRole focusedIndicatorColor = TokenColorRole.primary;

  /// md.comp.text-fields.focused.indicator.outline.offset
  static const double focusedIndicatorOutlineOffset = -3.00;

  /// md.comp.text-fields.focused.indicator.thickness
  static const double focusedIndicatorThickness = 3.00;

  /// md.comp.text-fields.focused.state-layer.opacity
  static const double focusedStateLayerOpacity = 0.10;

  /// md.comp.text-fields.gap.container-supporting-text
  static const double gapContainerSupportingText = 2.00;

  /// md.comp.text-fields.gap.horizontal
  static const double gapHorizontal = 16.00;

  /// md.comp.text-fields.hovered.state-layer.opacity
  static const double hoveredStateLayerOpacity = 0.08;

  /// md.comp.text-fields.input-text.color
  static const TokenColorRole inputTextColor = TokenColorRole.onSurface;

  /// md.comp.text-fields.input-text.placeholder.color
  static const TokenColorRole inputTextPlaceholderColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.input-text.prefix.color
  static const TokenColorRole inputTextPrefixColor = TokenColorRole.onSurface;

  /// md.comp.text-fields.input-text.suffix.color
  static const TokenColorRole inputTextSuffixColor = TokenColorRole.onSurface;

  /// md.comp.text-fields.input-text.type
  static const TypescaleStruct inputTextType = TokenTypescale.bodyLarge;

  /// md.comp.text-fields.label-text.color
  static const TokenColorRole labelTextColor = TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.label-text.type
  static const TypescaleStruct labelTextType = TokenTypescale.labelSmall;

  /// md.comp.text-fields.label-text.without-placeholder.type
  static const TypescaleStruct labelTextWithoutPlaceholderType =
      TokenTypescale.bodyLarge;

  /// md.comp.text-fields.leading-icon.color
  static const TokenColorRole leadingIconColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.leading-icon.size
  static const double leadingIconSize = 24.00;

  /// md.comp.text-fields.outline.color
  static const TokenColorRole outlineColor = TokenColorRole.outlineVariant;

  /// md.comp.text-fields.outline.width
  static const double outlineWidth = 1.00;

  /// md.comp.text-fields.padding.horizontal
  static const double paddingHorizontal = 16.00;

  /// md.comp.text-fields.padding.vertical
  static const double paddingVertical = 8.00;

  /// md.comp.text-fields.state-layer.color
  static const TokenColorRole stateLayerColor = TokenColorRole.onSurface;

  /// md.comp.text-fields.supporting-text.color
  static const TokenColorRole supportingTextColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.supporting-text.gap.horizontal
  static const double supportingTextGapHorizontal = 16.00;

  /// md.comp.text-fields.supporting-text.padding.horizontal
  static const double supportingTextPaddingHorizontal = 16.00;

  /// md.comp.text-fields.supporting-text.type
  static const TypescaleStruct supportingTextType = TokenTypescale.labelSmall;

  /// md.comp.text-fields.trailing-icon.color
  static const TokenColorRole trailingIconColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.text-fields.trailing-icon.size
  static const double trailingIconSize = 24.00;

  /// md.comp.text-fields.with-input-text.padding.vertical
  static const double withInputTextPaddingVertical = 16.00;
}
