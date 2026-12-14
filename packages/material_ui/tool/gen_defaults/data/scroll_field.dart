// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Version: 42.2.5

// dart format off
import 'color_role.dart';
import 'shape_struct.dart';
import 'typescale.dart';
import 'typescale_struct.dart';

class TokenScrollField {
  /// md.comp.scroll-field.active.caret.color
  static const TokenColorRole activeCaretColor = TokenColorRole.primary;

  /// md.comp.scroll-field.active.container.disabled.outline.color
  static const TokenColorRole activeContainerDisabledOutlineColor =
      TokenColorRole.onSurface;

  /// md.comp.scroll-field.active.container.disabled.outline.opacity
  static const double activeContainerDisabledOutlineOpacity = 0.38;

  /// md.comp.scroll-field.active.container.outline.color
  static const TokenColorRole activeContainerOutlineColor =
      TokenColorRole.primary;

  /// md.comp.scroll-field.active.container.outline.width
  static const double activeContainerOutlineWidth = 2.00;

  /// md.comp.scroll-field.active.item.selected.color
  static const TokenColorRole activeItemSelectedColor = TokenColorRole.primary;

  /// md.comp.scroll-field.active.item.selected.disabled.color
  static const TokenColorRole activeItemSelectedDisabledColor =
      TokenColorRole.onSurface;

  /// md.comp.scroll-field.container-2-digits.min-width
  static const double container2DigitsMinWidth = 100.00;

  /// md.comp.scroll-field.container-3-digits.min-width
  static const double container3DigitsMinWidth = 120.00;

  /// md.comp.scroll-field.container-4-digits.min-width
  static const double container4DigitsMinWidth = 186.00;

  /// md.comp.scroll-field.container.color
  static const TokenColorRole containerColor =
      TokenColorRole.surfaceContainerLowest;

  /// md.comp.scroll-field.container.disabled.opacity
  static const double containerDisabledOpacity = 0.38;

  /// md.comp.scroll-field.container.height
  static const double containerHeight = 200.00;

  /// md.comp.scroll-field.container.min-height
  static const double containerMinHeight = 120.00;

  /// md.comp.scroll-field.container.shape
  static const ShapeStruct containerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 16.00,
    topRight: 16.00,
    bottomLeft: 16.00,
    bottomRight: 16.00,
  );

  /// md.comp.scroll-field.focused.indicator.color
  static const TokenColorRole focusedIndicatorColor = TokenColorRole.secondary;

  /// md.comp.scroll-field.focused.indicator.outline.outer-offset
  static const double focusedIndicatorOutlineOuterOffset = 2.00;

  /// md.comp.scroll-field.focused.indicator.thickness
  static const double focusedIndicatorThickness = 3.00;

  /// md.comp.scroll-field.focused.state-layer.opacity
  static const double focusedStateLayerOpacity = 0.10;

  /// md.comp.scroll-field.hovered.state-layer.opacity
  static const double hoveredStateLayerOpacity = 0.08;

  /// md.comp.scroll-field.item.disabled.opacity
  static const double itemDisabledOpacity = 0.38;

  /// md.comp.scroll-field.item.selected.color
  static const TokenColorRole itemSelectedColor = TokenColorRole.onSurface;

  /// md.comp.scroll-field.item.selected.label-text.type
  static const TypescaleStruct itemSelectedLabelTextType = TypescaleStruct(
    name: 'item.selected.label-text.type',
    fontFamily: 'Roboto',
    fontSize: 57.00,
    fontWeight: 500,
    lineHeight: 64.00,
    letterSpacing: -0.25,
  );

  /// md.comp.scroll-field.item.unselected.color
  static const TokenColorRole itemUnselectedColor = TokenColorRole.outline;

  /// md.comp.scroll-field.item.unselected.label-text.type
  static const TypescaleStruct itemUnselectedLabelTextType =
      TokenTypescale.displayMedium;

  /// md.comp.scroll-field.items.gap
  static const double itemsGap = 16.00;

  /// md.comp.scroll-field.state-layer.color
  static const TokenColorRole stateLayerColor = TokenColorRole.onSurface;
}
