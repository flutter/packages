// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Version: 42.2.5

// dart format off
import 'color_role.dart';
import 'shape_struct.dart';
import 'typescale.dart';
import 'typescale_struct.dart';

class TokenTimePickers {
  /// md.comp.time-pickers.dial.face.container.color
  static const TokenColorRole dialFaceContainerColor =
      TokenColorRole.surfaceContainerLowest;

  /// md.comp.time-pickers.dial.face.container.size
  static const double dialFaceContainerSize = 256.00;

  /// md.comp.time-pickers.dial.gap.vertical
  static const double dialGapVertical = 12.00;

  /// md.comp.time-pickers.dial.horizontal.gap.fields-periods
  static const double dialHorizontalGapFieldsPeriods = 16.00;

  /// md.comp.time-pickers.dial.horizontal.gap.horizontal
  static const double dialHorizontalGapHorizontal = 52.00;

  /// md.comp.time-pickers.dial.horizontal.gap.vertical
  static const double dialHorizontalGapVertical = 24.00;

  /// md.comp.time-pickers.dial.horizontal.padding.horizontal
  static const double dialHorizontalPaddingHorizontal = 24.00;

  /// md.comp.time-pickers.dial.horizontal.padding.vertical
  static const double dialHorizontalPaddingVertical = 24.00;

  /// md.comp.time-pickers.dial.horizontal.period-selector.gap
  static const double dialHorizontalPeriodSelectorGap = 16.00;

  /// md.comp.time-pickers.dial.horizontal.period-selector.selected.shape
  static const ShapeStruct dialHorizontalPeriodSelectorSelectedShape =
      ShapeStruct(
        family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
        topLeft: 12.00,
        topRight: 12.00,
        bottomLeft: 12.00,
        bottomRight: 12.00,
      );

  /// md.comp.time-pickers.dial.horizontal.period-selector.width
  static const double dialHorizontalPeriodSelectorWidth = 100.00;

  /// md.comp.time-pickers.dial.hour.label-text.type
  static const TypescaleStruct dialHourLabelTextType = TokenTypescale.bodyLarge;

  /// md.comp.time-pickers.dial.hour.selected.label-text.color
  static const TokenColorRole dialHourSelectedLabelTextColor =
      TokenColorRole.onPrimary;

  /// md.comp.time-pickers.dial.hour.unselected.label-text.color
  static const TokenColorRole dialHourUnselectedLabelTextColor =
      TokenColorRole.onSurface;

  /// md.comp.time-pickers.dial.selector.center.container.color
  static const TokenColorRole dialSelectorCenterContainerColor =
      TokenColorRole.primary;

  /// md.comp.time-pickers.dial.selector.center.container.size
  static const double dialSelectorCenterContainerSize = 8.00;

  /// md.comp.time-pickers.dial.selector.handle.container.color
  static const TokenColorRole dialSelectorHandleContainerColor =
      TokenColorRole.primary;

  /// md.comp.time-pickers.dial.selector.handle.container.size
  static const double dialSelectorHandleContainerSize = 48.00;

  /// md.comp.time-pickers.dial.selector.selected.state-layer.color
  static const TokenColorRole dialSelectorSelectedStateLayerColor =
      TokenColorRole.onPrimary;

  /// md.comp.time-pickers.dial.selector.track.color
  static const TokenColorRole dialSelectorTrackColor = TokenColorRole.primary;

  /// md.comp.time-pickers.dial.selector.track.width
  static const double dialSelectorTrackWidth = 2.00;

  /// md.comp.time-pickers.dial.vertical.scroll-field.container.width
  static const double dialVerticalScrollFieldContainerWidth = 132.00;

  /// md.comp.time-pickers.focused.indicator.color
  static const TokenColorRole focusedIndicatorColor = TokenColorRole.secondary;

  /// md.comp.time-pickers.focused.indicator.outline.offset
  static const double focusedIndicatorOutlineOffset = 2.00;

  /// md.comp.time-pickers.focused.indicator.thickness
  static const double focusedIndicatorThickness = 3.00;

  /// md.comp.time-pickers.focused.state-layer.opacity
  static const double focusedStateLayerOpacity = 0.10;

  /// md.comp.time-pickers.gap.actions
  static const double gapActions = 8.00;

  /// md.comp.time-pickers.gap.fields-periods
  static const double gapFieldsPeriods = 8.00;

  /// md.comp.time-pickers.hovered.state-layer.opacity
  static const double hoveredStateLayerOpacity = 0.08;

  /// md.comp.time-pickers.inline.gap.periods-input-toggle
  static const double inlineGapPeriodsInputToggle = 8.00;

  /// md.comp.time-pickers.inline.period-selector.selected.shape
  static const ShapeStruct inlinePeriodSelectorSelectedShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 12.00,
    topRight: 12.00,
    bottomLeft: 12.00,
    bottomRight: 12.00,
  );

  /// md.comp.time-pickers.inline.period-selector.width
  static const double inlinePeriodSelectorWidth = 40.00;

  /// md.comp.time-pickers.inline.scroll-field.items.gap
  static const double inlineScrollFieldItemsGap = 24.00;

  /// md.comp.time-pickers.modal.container.color
  static const TokenColorRole modalContainerColor =
      TokenColorRole.surfaceContainer;

  /// md.comp.time-pickers.modal.container.shape
  static const ShapeStruct modalContainerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 28.00,
    topRight: 28.00,
    bottomLeft: 28.00,
    bottomRight: 28.00,
  );

  /// md.comp.time-pickers.modal.period-selector.selected.shape
  static const ShapeStruct modalPeriodSelectorSelectedShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 16.00,
    topRight: 16.00,
    bottomLeft: 16.00,
    bottomRight: 16.00,
  );

  /// md.comp.time-pickers.modal.period-selector.selected.state-layer.color
  static const TokenColorRole modalPeriodSelectorSelectedStateLayerColor =
      TokenColorRole.onPrimaryContainer;

  /// md.comp.time-pickers.modal.period-selector.unselected.shape
  static const ShapeStruct modalPeriodSelectorUnselectedShape = ShapeStruct(
    family: 'SHAPE_FAMILY_CIRCULAR',
    topLeft: 0.00,
    topRight: 0.00,
    bottomLeft: 0.00,
    bottomRight: 0.00,
  );

  /// md.comp.time-pickers.modal.period-selector.unselected.state-layer.color
  static const TokenColorRole modalPeriodSelectorUnselectedStateLayerColor =
      TokenColorRole.onSurface;

  /// md.comp.time-pickers.modal.period-selector.width
  static const double modalPeriodSelectorWidth = 56.00;

  /// md.comp.time-pickers.padding.horizontal
  static const double paddingHorizontal = 12.00;

  /// md.comp.time-pickers.padding.vertical
  static const double paddingVertical = 12.00;

  /// md.comp.time-pickers.period-selector.gap
  static const double periodSelectorGap = 8.00;

  /// md.comp.time-pickers.period-selector.selected.container.color
  static const TokenColorRole periodSelectorSelectedContainerColor =
      TokenColorRole.primaryContainer;

  /// md.comp.time-pickers.period-selector.selected.label-text.color
  static const TokenColorRole periodSelectorSelectedLabelTextColor =
      TokenColorRole.onPrimaryContainer;

  /// md.comp.time-pickers.period-selector.selected.label-text.type
  static const TypescaleStruct periodSelectorSelectedLabelTextType =
      TypescaleStruct(
        name: 'period-selector.selected.label-text.type',
        fontFamily: 'Roboto',
        fontSize: 16.00,
        fontWeight: 700,
        lineHeight: 24.00,
        letterSpacing: 0.15,
      );

  /// md.comp.time-pickers.period-selector.unselected.container.color
  static const TokenColorRole periodSelectorUnselectedContainerColor =
      TokenColorRole.surfaceContainerLowest;

  /// md.comp.time-pickers.period-selector.unselected.label-text.color
  static const TokenColorRole periodSelectorUnselectedLabelTextColor =
      TokenColorRole.onSurfaceVariant;

  /// md.comp.time-pickers.period-selector.unselected.label-text.type
  static const TypescaleStruct periodSelectorUnselectedLabelTextType =
      TokenTypescale.titleMedium;

  /// md.comp.time-pickers.pressed.state-layer.opacity
  static const double pressedStateLayerOpacity = 0.10;

  /// md.comp.time-pickers.scroll-field.container.height
  static const double scrollFieldContainerHeight = 120.00;

  /// md.comp.time-pickers.scroll-field.container.width
  static const double scrollFieldContainerWidth = 100.00;

  /// md.comp.time-pickers.separator.color
  static const TokenColorRole separatorColor = TokenColorRole.onSurface;

  /// md.comp.time-pickers.separator.label-text.type
  static const TypescaleStruct separatorLabelTextType = TypescaleStruct(
    name: 'separator.label-text.type',
    fontFamily: 'Roboto',
    fontSize: 57.00,
    fontWeight: 500,
    lineHeight: 64.00,
    letterSpacing: -0.25,
  );

  /// md.comp.time-pickers.separator.width
  static const double separatorWidth = 16.00;
}
