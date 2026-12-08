// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';

/// Class wrapping all authentication messages needed on macOS.
@immutable
class MacOSAuthMessages extends AuthMessages {
  /// Constructs a new instance.
  const MacOSAuthMessages({
    @Deprecated('This parameter is unused and will be removed in a future release.')
    this.cancelButton,
    this.localizedFallbackTitle,
  });

  /// Message shown on a button that the user can click to leave the current
  /// dialog.
  /// Maximum 30 characters.
  @Deprecated('This field is unused and will be removed in a future release.')
  final String? cancelButton;

  /// The localized title for the fallback button in the dialog presented to
  /// the user during authentication.
  ///
  /// Set this to an empty string to hide the fallback button.
  final String? localizedFallbackTitle;

  @override
  Map<String, String> get args {
    return <String, String>{
      // TODO(team-ecosystem): Remove unused localization messages.
      // See: https://github.com/flutter/flutter/issues/198178
      'okButton': cancelButton ?? macOSCancelButton,
      if (localizedFallbackTitle != null) 'localizedFallbackTitle': localizedFallbackTitle!,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MacOSAuthMessages &&
          runtimeType == other.runtimeType &&
          // TODO(team-ecosystem): Remove unused localization messages.
          // See: https://github.com/flutter/flutter/issues/198178
          cancelButton == other.cancelButton &&
          localizedFallbackTitle == other.localizedFallbackTitle;

  @override
  // TODO(team-ecosystem): Remove unused localization messages.
  // See: https://github.com/flutter/flutter/issues/198178
  int get hashCode => Object.hash(super.hashCode, cancelButton, localizedFallbackTitle);
}

// Default Strings for MacOSAuthMessages plugin. Currently supports English.
// Intl.message must be string literals.

/// Message shown on a button that the user can click to leave the current
/// dialog.
@Deprecated('This getter is unused and will be removed in a future release.')
String get macOSCancelButton => Intl.message(
  'OK',
  desc:
      'Message showed on a button that the user can click to leave the '
      'current dialog. Maximum 30 characters.',
);
