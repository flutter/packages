// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';

/// Class wrapping all authentication messages needed on macOS.
@immutable
class MacOSAuthMessages extends AuthMessages {
  /// Constructs a new instance.
  const MacOSAuthMessages({this.localizedFallbackTitle});

  /// The localized title for the fallback button in the dialog presented to
  /// the user during authentication.
  ///
  /// Set this to an empty string to hide the fallback button.
  final String? localizedFallbackTitle;

  @override
  Map<String, String> get args {
    return <String, String>{
      if (localizedFallbackTitle != null) 'localizedFallbackTitle': localizedFallbackTitle!,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MacOSAuthMessages &&
          runtimeType == other.runtimeType &&
          localizedFallbackTitle == other.localizedFallbackTitle;

  @override
  int get hashCode => Object.hash(runtimeType, localizedFallbackTitle);
}
