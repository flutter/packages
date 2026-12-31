// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Returns [style] with the font family of [defaultStyle] filled in if [style]
/// doesn't specify a [TextStyle.fontFamily].
///
/// Components replace their default text style, which is usually derived from
/// `ThemeData.textTheme` and so uses `ThemeData.fontFamily`, with the text style
/// provided by the widget or its component theme. Without this, a text style
/// that only changes, for example, the font size would be rendered with the
/// platform's default font instead of the theme's font. See
/// https://github.com/flutter/flutter/issues/162748.
///
/// Only the [TextStyle.fontFamily] of [defaultStyle], and its
/// [TextStyle.fontFamilyFallback] if [style] doesn't specify one, are used. The
/// other properties of [defaultStyle] are ignored.
///
/// Returns [style] unchanged if [style] or [defaultStyle] is null, if
/// [TextStyle.inherit] of [style] is false, if [style] specifies a
/// [TextStyle.fontFamily], or if [defaultStyle] doesn't specify one.
@internal
TextStyle? fillDefaultFontFamily(TextStyle? style, TextStyle? defaultStyle) {
  if (style == null ||
      defaultStyle == null ||
      !style.inherit ||
      style.fontFamily != null ||
      defaultStyle.fontFamily == null) {
    return style;
  }
  // The getters of a TextStyle return the font families with the
  // `packages/<package>/` prefix already applied, so they are passed on as is.
  // This is safe because a style without a font family has no package.
  return style.copyWith(
    fontFamily: defaultStyle.fontFamily,
    fontFamilyFallback: style.fontFamilyFallback ?? defaultStyle.fontFamilyFallback,
  );
}
