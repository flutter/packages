// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

import 'shared/prefixed_types.dart' as p hide HiddenEnum;

typedef Id<T> = T;

@TypedGoRoute<PrefixedParamsRoute>(path: '/items/:enumId')
class PrefixedParamsRoute extends GoRouteData with $PrefixedParamsRoute {
  const PrefixedParamsRoute({
    required this.enumId,
    required this.kind,
    required this.hiddenKind,
    required this.kinds,
    required this.stringId,
    this.intId = const p.IntId(1),
    required this.model,
    required this.aliasedModel,
    required this.wrapped,
    required this.models,
    required this.encodedInt,
    @TypedQueryParameter<p.PrefixedCodec>(
      encoder: p.PrefixedCodec.encode,
      decoder: p.PrefixedCodec.decode,
      compare: p.PrefixedCodec.compare,
    )
    this.customCodec = const p.PrefixedCodec('default'),
    required this.$extra,
  });

  final p.EnumId enumId;
  final p.PrefixedEnum kind;
  final p.HiddenEnumAlias hiddenKind;
  final List<p.PrefixedEnum> kinds;
  final p.StringId stringId;
  final p.IntId intId;
  final p.JsonModel model;
  final Id<p.JsonModel> aliasedModel;
  final p.JsonWrapper<p.JsonModel> wrapped;
  final List<p.JsonModel> models;
  @CustomParameterCodec(encode: p.encodeString, decode: p.decodeString)
  final int encodedInt;
  final p.PrefixedCodec customCodec;
  final (p.ExtraPayload, List<p.ExtraAlias?>) $extra;
}

mixin $PrefixedParamsRoute on GoRouteData {}
