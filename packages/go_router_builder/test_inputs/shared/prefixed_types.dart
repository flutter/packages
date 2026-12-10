// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

class ExtraPayload {
  const ExtraPayload();
}

typedef ExtraAlias = ExtraPayload;

enum PrefixedEnum { firstValue, secondValue }

enum HiddenEnum { alpha, beta }

typedef HiddenEnumAlias = HiddenEnum;

extension type const StringId(String value) {}

extension type const IntId(int value) {}

extension type const EnumId(PrefixedEnum value) {}

class JsonModel {
  const JsonModel(this.id);

  factory JsonModel.fromJson(Map<String, dynamic> json) => JsonModel(json['id'] as String);

  final String id;

  Map<String, dynamic> toJson() => <String, dynamic>{'id': id};
}

class JsonWrapper<T> {
  const JsonWrapper(this.data);

  factory JsonWrapper.fromJson(Map<String, dynamic> json, T Function(Object? json) fromJsonT) =>
      JsonWrapper<T>(fromJsonT(json['data']));

  final T data;

  Map<String, dynamic> toJson() => <String, dynamic>{'data': data};
}

typedef _PrivateExtraAlias = ExtraPayload;

String encodeString(String value) => value;

String decodeString(String value) => value;

class PrefixedCodec {
  const PrefixedCodec(this.value);

  final String value;

  static String encode(PrefixedCodec codec) => codec.value;

  static PrefixedCodec decode(String value) => PrefixedCodec(value);

  static bool compare(PrefixedCodec a, PrefixedCodec b) => a.value != b.value;
}

class UnimportedExtra {
  const UnimportedExtra();
}

class _PrivateExtra {
  const _PrivateExtra();
}

mixin $PrefixedChildRoute on GoRouteData {}

class PrefixedChildRoute extends GoRouteData with $PrefixedChildRoute {
  const PrefixedChildRoute({required this.$extra});

  static final GlobalKey<NavigatorState> $parentNavigatorKey = GlobalKey<NavigatorState>();

  final _PrivateExtraAlias $extra;
}

class PrefixedShellRoute extends ShellRouteData {
  const PrefixedShellRoute();

  static final GlobalKey<NavigatorState> $navigatorKey = GlobalKey<NavigatorState>();
}

mixin $UnimportedExtraRoute on GoRouteData {}

class UnimportedExtraRoute extends GoRouteData with $UnimportedExtraRoute {
  const UnimportedExtraRoute({required this.$extra});

  final UnimportedExtra $extra;
}

mixin $PrivateExtraRoute on GoRouteData {}

class PrivateExtraRoute extends GoRouteData with $PrivateExtraRoute {
  const PrivateExtraRoute({required this.$extra});

  final _PrivateExtra $extra;
}
