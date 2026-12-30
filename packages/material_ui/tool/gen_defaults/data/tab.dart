// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Version: 42.2.5

// dart format off
import 'color_role.dart';
import 'shape_struct.dart';
import 'typescale.dart';
import 'typescale_struct.dart';

class TokenTab {
  /// md.comp.tab.container.elevation
  static const double containerElevation = 0.00;

  /// md.comp.tab.container.height
  static const double containerHeight = 40.00;

  /// md.comp.tab.container.shadow-color
  static const TokenColorRole containerShadowColor = TokenColorRole.shadow;

  /// md.comp.tab.container.shape
  static const ShapeStruct containerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_CIRCULAR',
    topLeft: 0.00,
    topRight: 0.00,
    bottomLeft: 0.00,
    bottomRight: 0.00,
  );

  /// md.comp.tab.disabled.container.opacity
  static const double disabledContainerOpacity = 0.10;

  /// md.comp.tab.disabled.icon.opacity
  static const double disabledIconOpacity = 0.38;

  /// md.comp.tab.disabled.label-text.opacity
  static const double disabledLabelTextOpacity = 0.38;

  /// md.comp.tab.focus.indicator.color
  static const TokenColorRole focusIndicatorColor = TokenColorRole.secondary;

  /// md.comp.tab.focus.indicator.outline.offset
  static const double focusIndicatorOutlineOffset = 2.00;

  /// md.comp.tab.focus.indicator.thickness
  static const double focusIndicatorThickness = 3.00;

  /// md.comp.tab.focused.state-layer.opacity
  static const double focusedStateLayerOpacity = 0.10;

  /// md.comp.tab.gap
  static const double gap = 4.00;

  /// md.comp.tab.group.container.color
  static const TokenColorRole groupContainerColor =
      TokenColorRole.surfaceContainerLow;

  /// md.comp.tab.group.container.elevation
  static const double groupContainerElevation = 0.00;

  /// md.comp.tab.group.container.height
  static const double groupContainerHeight = 48.00;

  /// md.comp.tab.group.container.shadow-color
  static const TokenColorRole groupContainerShadowColor = TokenColorRole.shadow;

  /// md.comp.tab.group.container.shape
  static const ShapeStruct groupContainerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_CIRCULAR',
    topLeft: 0.00,
    topRight: 0.00,
    bottomLeft: 0.00,
    bottomRight: 0.00,
  );

  /// md.comp.tab.group.gap
  static const double groupGap = 0.00;

  /// md.comp.tab.group.padding.horizontal
  static const double groupPaddingHorizontal = 4.00;

  /// md.comp.tab.group.padding.vertical
  static const double groupPaddingVertical = 4.00;

  /// md.comp.tab.hovered.state-layer.opacity
  static const double hoveredStateLayerOpacity = 0.08;

  /// md.comp.tab.icon.color
  static const TokenColorRole iconColor = TokenColorRole.onSurfaceVariant;

  /// md.comp.tab.icon.size
  static const double iconSize = 20.00;

  /// md.comp.tab.label-text.color
  static const TokenColorRole labelTextColor = TokenColorRole.onSurfaceVariant;

  /// md.comp.tab.label-text.type
  static const TypescaleStruct labelTextType = TokenTypescale.titleSmall;

  /// md.comp.tab.padding.horizontal
  static const double paddingHorizontal = 16.00;

  /// md.comp.tab.pressed.state-layer.opacity
  static const double pressedStateLayerOpacity = 0.10;

  /// md.comp.tab.selected.container.color
  static const TokenColorRole selectedContainerColor =
      TokenColorRole.surfaceContainerHigh;

  /// md.comp.tab.selected.icon.color
  static const TokenColorRole selectedIconColor = TokenColorRole.onSurface;

  /// md.comp.tab.selected.label-text.color
  static const TokenColorRole selectedLabelTextColor = TokenColorRole.onSurface;

  /// md.comp.tab.selected.label-text.type
  static const TypescaleStruct selectedLabelTextType = TypescaleStruct(
    name: 'selected.label-text.type',
    fontFamily: 'Roboto',
    fontSize: 14.00,
    fontWeight: 700,
    lineHeight: 20.00,
    letterSpacing: 0.10,
  );

  /// md.comp.tab.state-layer.color
  static const TokenColorRole stateLayerColor = TokenColorRole.onSurface;
}
