// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/session.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:collection/collection.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

/// The name of the generated, private helper for converting [String] to [bool].
const String boolConverterHelperName = r'_$boolConverter';

/// The name of the generated, private helper for handling nullable value
/// conversion.
const String convertMapValueHelperName = r'_$convertMapValue';

/// The name of the generated, private helper for converting [Duration] to
/// [bool].
const String durationDecoderHelperName = r'_$durationConverter';

/// The name of the generated, private helper for converting [String] to [Enum].
const String enumExtensionHelperName = r'_$fromName';

/// The property/parameter name used to represent the `extra` data that may
/// be passed to a route.
const String extraFieldName = r'$extra';

/// The name of the generated, private getter for casting `this` (the mixin) to the class type.
const String selfFieldName = '_self';

/// Shared start of error message related to a likely code issue.
const String likelyIssueMessage = 'Should never get here! File an issue!';

/// The name of the generated, private helper for comparing iterables.
const String iterablesEqualHelperName = r'_$iterablesEqual';

const List<_TypeHelper> _helpers = <_TypeHelper>[
  _TypeHelperBigInt(),
  _TypeHelperBool(),
  _TypeHelperDateTime(),
  _TypeHelperDouble(),
  _TypeHelperEnum(),
  _TypeHelperExtensionType(),
  _TypeHelperInt(),
  _TypeHelperNum(),
  _TypeHelperString(),
  _TypeHelperUri(),
  _TypeHelperIterable(),
  _TypeHelperJson(),
];

/// Checks if has a function that converts string to string, such as encode and decode.
bool _isStringToStringFunction(ExecutableElement? executableElement, String name) {
  if (executableElement == null) {
    return false;
  }
  final List<FormalParameterElement> parameters = executableElement.formalParameters;
  return parameters.length == 1 &&
      parameters.first.type.isDartCoreString &&
      executableElement.returnType.isDartCoreString;
}

/// Returns the custom codec for the annotation.
String? _getCustomCodec(ElementAnnotation annotation, String name) {
  final ExecutableElement? executableElement = annotation
      .computeConstantValue()
      ?.getField(name)
      ?.toFunctionValue();
  if (_isStringToStringFunction(executableElement, name)) {
    return executableElement!.displayName;
  }
  return null;
}

/// Returns Dart source for [type] that is valid in [targetLibrary] (and its
/// `part` files), throwing an [InvalidGenerationSourceError] if a declaration
/// cannot be referred to in [targetLibrary].
String typeToCode(DartType type, LibraryElement targetLibrary, {bool forceNullable = false}) {
  final DartType target = forceNullable && !type.isNullableType
      ? _makeNullable(type, targetLibrary)
      : type;
  return typeToSource(
    target,
    library: targetLibrary,
    onUnresolvable: (Element element) => _throwUnresolvable(element, targetLibrary),
  );
}

/// Unwraps any leading type alias whose target is a type parameter.
///
/// Dart forbids constructor invocation and static member access on such aliases
/// (`instantiate_type_alias_expands_to_type_parameter`).
DartType unwrapTypeParameterAlias(DartType type) {
  var current = type;
  while (true) {
    final InstantiatedTypeAliasElement? alias = current.alias;
    if (alias == null) {
      return current;
    }
    if (alias.element.aliasedType case final TypeParameterType aliasedParam) {
      final int index = alias.element.typeParameters.indexOf(aliasedParam.element);
      if (index >= 0) {
        current = alias.typeArguments[index];
        continue;
      }
    }
    return current;
  }
}

/// Like [staticTypeToCode], but returns `null` if [type] cannot be referred to
/// in [targetLibrary] instead of throwing.
String? tryStaticTargetTypeCode(DartType type, LibraryElement targetLibrary) {
  final DartType unwrapped = targetLibrary.typeSystem.promoteToNonNull(
    unwrapTypeParameterAlias(type),
  );
  // Return '' for unresolvable elements so private or unimported type arguments
  // (stripped below) do not fail resolution; if the target itself is
  // unresolvable, `target` is empty and callers can fall back or throw.
  final String code = typeToSource(unwrapped, library: targetLibrary, onUnresolvable: (_) => '');
  final String target = _stripTypeArguments(code);
  return target.isEmpty ? null : target;
}

/// Returns Dart source for referencing static members or constructors on
/// [type] in [targetLibrary], preserving any import prefix or non-identity
/// alias and omitting type arguments.
String staticTypeToCode(DartType type, LibraryElement targetLibrary) =>
    tryStaticTargetTypeCode(type, targetLibrary) ??
    typeToCode(
      targetLibrary.typeSystem.promoteToNonNull(unwrapTypeParameterAlias(type)),
      targetLibrary,
    );

DartType _makeNullable(DartType type, LibraryElement targetLibrary) {
  if (type.alias case final InstantiatedTypeAliasElement alias) {
    return alias.element.instantiate(
      typeArguments: alias.typeArguments,
      nullabilitySuffix: NullabilitySuffix.question,
    );
  }
  return targetLibrary.typeSystem.leastUpperBound(type, targetLibrary.typeProvider.nullType);
}

String _stripTypeArguments(String code) {
  final int genericStart = code.indexOf('<');
  return genericStart == -1 ? code : code.substring(0, genericStart);
}

Never _throwUnresolvable(Element element, LibraryElement targetLibrary) {
  final String name = element.displayName;
  final String source = switch (element.library?.uri) {
    final Uri uri => ' from `$uri`',
    null => '',
  };
  final hint = element.isPrivate
      ? '`$name` is private to its declaring library.'
      : targetLibrary.firstFragment.scope.lookup(name).getter != null
      ? 'Add a prefixed import for `$name`.'
      : 'Add an import for `$name`.';
  throw InvalidGenerationSourceError(
    'Cannot refer to `$name`$source in `${targetLibrary.uri}`. $hint',
    element: element,
  );
}

/// Returns the decoded [String] value for [element], if its type is supported.
///
/// Otherwise, throws an [InvalidGenerationSourceError].
String decodeParameter(
  FormalParameterElement element,
  Set<String> pathParameters,
  List<ElementAnnotation>? metadata,
  LibraryElement targetLibrary,
) {
  if (element.isExtraField) {
    return 'state.${_stateValueAccess(element, pathParameters, targetLibrary)}';
  }

  final DartType paramType = element.type;
  final String? annotatedDecoder = element.decoder;

  if (annotatedDecoder != null) {
    // If there is a custom decoder, use it directly.
    final stateValueAccess = 'state.${_stateValueAccess(element, pathParameters, targetLibrary)}';
    String decoded;
    if (!element.type.isNullableType && !element.hasDefaultValue) {
      decoded = '$annotatedDecoder($stateValueAccess)';
    } else {
      decoded = '($stateValueAccess == null ? null : $annotatedDecoder($stateValueAccess!))';
    }

    if (element.isOptional && element.hasDefaultValue) {
      if (element.type.isNullableType) {
        throw NullableDefaultValueError(element);
      }
      decoded += ' ?? ${element.defaultValueCode!}';
    }
    return decoded;
  }

  for (final _TypeHelper helper in _helpers) {
    if (helper._matchesType(paramType)) {
      String? decoder;

      final ElementAnnotation? annotation = metadata?.firstWhereOrNull((
        ElementAnnotation annotation,
      ) {
        return annotation.computeConstantValue()?.type?.getDisplayString() ==
            'CustomParameterCodec';
      });
      if (annotation != null) {
        final String? decode = _getCustomCodec(annotation, 'decode');
        final String? encode = _getCustomCodec(annotation, 'encode');
        if (decode != null && encode != null) {
          decoder = decode;
        } else {
          throw InvalidGenerationSourceError(
            'The parameter type '
            '`${paramType.toStringNonNullable()}` not have a well defined CustomParameterCodec decorator.',
            element: element,
          );
        }
      }
      String decoded = helper._decode(element, pathParameters, decoder, targetLibrary);
      if (element.isOptional && element.hasDefaultValue) {
        if (element.type.isNullableType) {
          throw NullableDefaultValueError(element);
        }
        decoded += ' ?? ${element.defaultValueCode!}';
      }
      if (helper is _TypeHelperString && decoder != null) {
        return _fieldWithEncoder(decoded, decoder);
      }
      return decoded;
    }
  }

  throw InvalidGenerationSourceError(
    'The parameter type '
    '`${paramType.toStringNonNullable()}` is not supported. '
    'Consider using @TypedQueryParameter with a custom encoder and decoder.',
    element: element,
  );
}

/// Returns the encoded [String] value for [element], if its type is supported.
///
/// Otherwise, throws an [InvalidGenerationSourceError].
String encodeField(
  PropertyAccessorElement element,
  List<ElementAnnotation>? metadata,
  LibraryElement targetLibrary,
) {
  final String? annotatedEncoder = element.encoder;
  if (annotatedEncoder != null) {
    final fieldAccess = '$selfFieldName.${element.displayName}';
    final bool isNullable = element.returnType.isNullableType;
    final encoded = '$annotatedEncoder($fieldAccess${isNullable ? '!' : ''})';
    if (isNullable) {
      return '$fieldAccess != null ? $encoded : null';
    } else {
      return encoded;
    }
  }

  for (final _TypeHelper helper in _helpers) {
    if (helper._matchesType(element.returnType)) {
      String? encoder;
      final ElementAnnotation? annotation = metadata?.firstWhereOrNull((
        ElementAnnotation annotation,
      ) {
        final DartObject? constant = annotation.computeConstantValue();
        return constant?.type?.getDisplayString() == 'CustomParameterCodec';
      });
      if (annotation != null) {
        final String? decode = _getCustomCodec(annotation, 'decode');
        final String? encode = _getCustomCodec(annotation, 'encode');
        if (decode != null && encode != null) {
          encoder = encode;
        } else {
          throw InvalidGenerationSourceError(
            'The parameter type '
            '`${element.type.toStringNonNullable()}` not have a well defined CustomParameterCodec decorator.',
            element: element,
          );
        }
      }
      final String encoded = helper._encode(
        '$selfFieldName.${element.displayName}',
        element.returnType,
        encoder,
        targetLibrary,
      );
      return encoded;
    }
  }

  throw InvalidGenerationSourceError(
    'The return type `${element.returnType}` is not supported. '
    'Consider using @TypedQueryParameter with a custom encoder and decoder.',
    element: element,
  );
}

/// Returns an AstNode type from a InterfaceElement2.
T? getNodeDeclaration<T extends AstNode>(InterfaceElement element) {
  final AnalysisSession? session = element.session;
  if (session == null) {
    return null;
  }

  final parsedLibrary = session.getParsedLibraryByElement(element.library) as ParsedLibraryResult;
  final FragmentDeclarationResult? declaration = parsedLibrary.getFragmentDeclaration(
    element.firstFragment,
  );
  final AstNode? node = declaration?.node;

  return node is T ? node : null;
}

/// Returns the comparison of a parameter with its default value.
///
/// Otherwise, throws an [InvalidGenerationSourceError].
String compareField(FormalParameterElement param) {
  final String? annotatedCompare = param.compare;
  if (annotatedCompare != null) {
    return '$annotatedCompare($selfFieldName.${param.displayName}, ${param.defaultValueCode!})';
  }

  for (final _TypeHelper helper in _helpers) {
    if (helper._matchesType(param.type)) {
      return helper._compare('$selfFieldName.${param.displayName}', param.defaultValueCode!);
    }
  }

  throw InvalidGenerationSourceError(
    'The type `${param.type}` is not supported. '
    'Consider using @TypedQueryParameter with a custom compare function.',
    element: param,
  );
}

/// Gets the name of the `const` map generated to help encode [Enum] types.
String enumMapName(InterfaceType type, LibraryElement targetLibrary) {
  if (tryStaticTargetTypeCode(type.element.thisType, targetLibrary) == null) {
    final String? aliasName = unwrapTypeParameterAlias(type).alias?.element.name;
    if (aliasName != null) {
      return '_\$${aliasName}EnumMap';
    }
  }
  return '_\$${type.element.displayName}EnumMap';
}

String _stateValueAccess(
  FormalParameterElement element,
  Set<String> pathParameters,
  LibraryElement targetLibrary,
) {
  if (element.isExtraField) {
    return 'extra as ${typeToCode(element.type, targetLibrary)}';
  }

  late String access;
  final suffix = !element.type.isNullableType && !element.hasDefaultValue ? '!' : '';
  if (pathParameters.contains(element.displayName)) {
    access = 'pathParameters[${escapeDartString(element.displayName)}]$suffix';
  } else {
    access = 'uri.queryParameters[${element.uriName}]$suffix';
  }

  return access;
}

String _fieldWithEncoder(String field, String? customEncoder) {
  return customEncoder != null ? '$customEncoder($field)' : field;
}

abstract class _TypeHelper {
  const _TypeHelper();

  /// Decodes the value from its string representation in the URL.
  String _decode(
    FormalParameterElement parameterElement,
    Set<String> pathParameters,
    String? customDecoder,
    LibraryElement targetLibrary,
  );

  /// Encodes the value from its string representation in the URL.
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  );

  bool _matchesType(DartType type);

  String _compare(String value1, String value2) => '$value1 != $value2';
}

class _TypeHelperBigInt extends _TypeHelperWithHelper {
  const _TypeHelperBigInt();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'BigInt.tryParse';
    }
    return 'BigInt.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) =>
      const TypeChecker.typeNamed(BigInt, inSdk: true).isAssignableFromType(type);
}

class _TypeHelperBool extends _TypeHelperWithHelper {
  const _TypeHelperBool();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) => boolConverterHelperName;

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) => type.isDartCoreBool;
}

class _TypeHelperDateTime extends _TypeHelperWithHelper {
  const _TypeHelperDateTime();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'DateTime.tryParse';
    }
    return 'DateTime.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) =>
      const TypeChecker.typeNamed(DateTime, inSdk: true).isAssignableFromType(type);
}

class _TypeHelperDouble extends _TypeHelperWithHelper {
  const _TypeHelperDouble();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'double.tryParse';
    }
    return 'double.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) => type.isDartCoreDouble;
}

class _TypeHelperEnum extends _TypeHelperWithHelper {
  const _TypeHelperEnum();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) =>
      '${enumMapName(paramType as InterfaceType, targetLibrary)}.$enumExtensionHelperName';

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder(
    '${enumMapName(type as InterfaceType, targetLibrary)}[$fieldName${type.ensureNotNull}]',
    customEncoder,
  );

  @override
  bool _matchesType(DartType type) => type.isEnum;
}

/// A type helper for extension types.
/// Supported extension types are:
/// - [String]
/// - [int]
/// - [double]
/// - [num]
/// - [bool]
/// - [Enum]
/// - [BigInt]
/// - [DateTime]
/// - [Uri]
class _TypeHelperExtensionType extends _TypeHelper {
  const _TypeHelperExtensionType();

  @override
  String _decode(
    FormalParameterElement parameterElement,
    Set<String> pathParameters,
    String? customDecoder,
    LibraryElement targetLibrary,
  ) {
    final DartType paramType = parameterElement.type;
    if (paramType.isNullableType && parameterElement.hasDefaultValue) {
      throw NullableDefaultValueError(parameterElement);
    }

    final stateValue =
        'state.${_stateValueAccess(parameterElement, pathParameters, targetLibrary)}';
    final String castType = typeToCode(
      paramType,
      targetLibrary,
      forceNullable: paramType.isNullableType || parameterElement.hasDefaultValue,
    );

    final DartType representationType = paramType.extensionTypeErasure;
    if (representationType.isDartCoreString) {
      return '$stateValue as $castType';
    }

    if (representationType.isEnum) {
      return '${enumMapName(representationType as InterfaceType, targetLibrary)}'
          '.$enumExtensionHelperName($stateValue) as $castType';
    }

    final String representationTypeName = staticTypeToCode(representationType, targetLibrary);
    if (paramType.isNullableType || parameterElement.hasDefaultValue) {
      return "$representationTypeName.tryParse($stateValue ?? '') as $castType";
    } else {
      return '$representationTypeName.parse($stateValue) as $castType';
    }
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customDecoder,
    LibraryElement targetLibrary,
  ) {
    final DartType representationType = type.extensionTypeErasure;
    if (representationType.isDartCoreString) {
      return '$fieldName${type.ensureNotNull} as String';
    }

    if (representationType.isEnum) {
      return '${enumMapName(representationType as InterfaceType, targetLibrary)}'
          '[$fieldName${type.ensureNotNull} as ${typeToCode(targetLibrary.typeSystem.promoteToNonNull(representationType), targetLibrary)}]!';
    }

    return '$fieldName${representationType.ensureNotNull}.toString()';
  }

  @override
  bool _matchesType(DartType type) {
    final DartType representationType = type.extensionTypeErasure;
    if (type == representationType) {
      // `type` is not an extension type.
      return false;
    }

    return representationType.isDartCoreString ||
        representationType.isDartCoreInt ||
        representationType.isDartCoreDouble ||
        representationType.isDartCoreNum ||
        representationType.isDartCoreBool ||
        representationType.isEnum ||
        const TypeChecker.typeNamed(BigInt, inSdk: true).isAssignableFromType(representationType) ||
        const TypeChecker.typeNamed(
          DateTime,
          inSdk: true,
        ).isAssignableFromType(representationType) ||
        const TypeChecker.typeNamed(Uri, inSdk: true).isAssignableFromType(representationType);
  }
}

class _TypeHelperInt extends _TypeHelperWithHelper {
  const _TypeHelperInt();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'int.tryParse';
    }
    return 'int.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) => type.isDartCoreInt;
}

class _TypeHelperNum extends _TypeHelperWithHelper {
  const _TypeHelperNum();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'num.tryParse';
    }
    return 'num.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) => type.isDartCoreNum;
}

class _TypeHelperString extends _TypeHelper {
  const _TypeHelperString();

  @override
  String _decode(
    FormalParameterElement parameterElement,
    Set<String> pathParameters,
    String? customDecoder,
    LibraryElement targetLibrary,
  ) => 'state.${_stateValueAccess(parameterElement, pathParameters, targetLibrary)}';

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder(fieldName, customEncoder);

  @override
  bool _matchesType(DartType type) => type.isDartCoreString;
}

class _TypeHelperUri extends _TypeHelperWithHelper {
  const _TypeHelperUri();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    if (paramType.isNullableType) {
      return 'Uri.tryParse';
    }
    return 'Uri.parse';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('$fieldName${type.ensureNotNull}.toString()', customEncoder);

  @override
  bool _matchesType(DartType type) =>
      const TypeChecker.typeNamed(Uri, inSdk: true).isAssignableFromType(type);
}

class _TypeHelperIterable extends _TypeHelperWithHelper {
  const _TypeHelperIterable();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) => iterablesEqualHelperName;

  @override
  String _decode(
    FormalParameterElement parameterElement,
    Set<String> pathParameters,
    String? customDecoder,
    LibraryElement targetLibrary,
  ) {
    if (parameterElement.type is ParameterizedType) {
      final DartType iterableType =
          (parameterElement.type as ParameterizedType).typeArguments.first;

      // get a type converter for values in iterable
      var entriesTypeDecoder = '(e) => e';
      var convertToNotNull = '';

      for (final _TypeHelper helper in _helpers) {
        if (helper._matchesType(iterableType) && helper is _TypeHelperWithHelper) {
          if (!iterableType.isNullableType) {
            convertToNotNull = '.cast<${typeToCode(iterableType, targetLibrary)}>()';
          }
          entriesTypeDecoder = helper.helperName(iterableType, targetLibrary);
          if (customDecoder != null) {
            entriesTypeDecoder = '(e) => $entriesTypeDecoder($customDecoder(e))';
          }
        }
      }

      // get correct type for iterable
      var iterableCaster = '';
      var fallBack = '';
      if (const TypeChecker.typeNamed(
        List,
        inSdk: true,
      ).isAssignableFromType(parameterElement.type)) {
        iterableCaster += '.toList()';
        if (!parameterElement.type.isNullableType && !parameterElement.hasDefaultValue) {
          fallBack = '?? const []';
        }
      } else if (const TypeChecker.typeNamed(
        Set,
        inSdk: true,
      ).isAssignableFromType(parameterElement.type)) {
        iterableCaster += '.toSet()';
        if (!parameterElement.type.isNullableType && !parameterElement.hasDefaultValue) {
          fallBack = '?? const {}';
        }
      }

      return '''
state.uri.queryParametersAll[
        ${parameterElement.uriName}]
        ?.map($entriesTypeDecoder)$convertToNotNull$iterableCaster$fallBack''';
    }
    return '''
state.uri.queryParametersAll[${parameterElement.uriName}]''';
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) {
    final nullAwareAccess = type.isNullableType ? '?' : '';
    if (type is ParameterizedType) {
      final DartType iterableType = type.typeArguments.first;

      // get a type encoder for values in iterable
      var entriesTypeEncoder = '';
      for (final _TypeHelper helper in _helpers) {
        if (helper._matchesType(iterableType)) {
          entriesTypeEncoder = '''
$nullAwareAccess.map((e) => ${helper._encode('e', iterableType, customEncoder, targetLibrary)}).toList()''';
        }
      }
      return '''
$fieldName$entriesTypeEncoder''';
    }

    return '''
$fieldName$nullAwareAccess.map((e) => e.toString()).toList()''';
  }

  @override
  bool _matchesType(DartType type) =>
      const TypeChecker.typeNamed(Iterable, inSdk: true).isAssignableFromType(type);

  @override
  String _compare(String value1, String value2) => '!$iterablesEqualHelperName($value1, $value2)';
}

class _TypeHelperJson extends _TypeHelperWithHelper {
  const _TypeHelperJson();

  @override
  String helperName(DartType paramType, LibraryElement targetLibrary) {
    return _helperNameN(paramType, 0, targetLibrary);
  }

  @override
  String _encode(
    String fieldName,
    DartType type,
    String? customEncoder,
    LibraryElement targetLibrary,
  ) => _fieldWithEncoder('jsonEncode($fieldName${type.ensureNotNull}.toJson())', customEncoder);

  @override
  bool _matchesType(DartType type) {
    if (type is! InterfaceType) {
      return false;
    }

    final MethodElement? toJsonMethod = type.lookUpMethod('toJson', type.element.library);
    if (toJsonMethod == null ||
        !toJsonMethod.isPublic ||
        toJsonMethod.formalParameters.isNotEmpty) {
      return false;
    }

    // test for template
    if (_isNestedTemplate(type)) {
      // check for deep compatibility
      return _matchesType(type.typeArguments.first);
    }

    final ConstructorElement? fromJsonMethod = type.element.getNamedConstructor('fromJson');

    if (fromJsonMethod == null ||
        !fromJsonMethod.isPublic ||
        fromJsonMethod.formalParameters.length != 1 ||
        fromJsonMethod.formalParameters.first.type.toStringNonNullable() !=
            'Map<String, dynamic>') {
      throw InvalidGenerationSourceError(
        'The parameter type '
        '`${type.toStringNonNullable()}` not have a supported fromJson definition.',
        element: type.element,
      );
    }

    return true;
  }

  String _helperNameN(DartType paramType, int index, LibraryElement targetLibrary) {
    final mainType = index == 0 ? 'String' : 'Object?';
    final mainDecoder = index == 0
        ? 'jsonDecode(json$index) as Map<String, dynamic>'
        : 'json$index as Map<String, dynamic>';
    if (_isNestedTemplate(paramType as InterfaceType)) {
      return '''
($mainType json$index) {
  return ${staticTypeToCode(paramType, targetLibrary)}.fromJson(
    $mainDecoder,
    ${_helperNameN(paramType.typeArguments.first, index + 1, targetLibrary)},
  );
}''';
    }
    return '''
($mainType json$index) {
  return ${staticTypeToCode(paramType, targetLibrary)}.fromJson($mainDecoder);
}''';
  }

  bool _isNestedTemplate(InterfaceType type) {
    // check if has fromJson constructor
    final ConstructorElement? fromJsonMethod = type.element.getNamedConstructor('fromJson');
    if (fromJsonMethod == null || !fromJsonMethod.isPublic) {
      return false;
    }

    if (type.typeArguments.length != 1) {
      return false;
    }

    // check if fromJson method receive two parameters
    final List<FormalParameterElement> parameters = fromJsonMethod.formalParameters;
    if (parameters.length != 2) {
      return false;
    }

    final FormalParameterElement firstParam = parameters[0];
    if (firstParam.type.toStringNonNullable() != 'Map<String, dynamic>') {
      throw InvalidGenerationSourceError(
        'The parameter type '
        '`${type.toStringNonNullable()}` not have a supported fromJson definition.',
        element: type.element,
      );
    }

    // Test for (T Function(Object? json)).
    final FormalParameterElement secondParam = parameters[1];
    if (secondParam.type is! FunctionType) {
      return false;
    }

    final functionType = secondParam.type as FunctionType;
    if (functionType.formalParameters.length != 1 ||
        functionType.returnType.getDisplayString() !=
            type.element.typeParameters.first.displayName ||
        functionType.formalParameters[0].type.getDisplayString() != 'Object?') {
      throw InvalidGenerationSourceError(
        'The parameter type '
        '`${type.toStringNonNullable()}` not have a supported fromJson definition.',
        element: type.element,
      );
    }

    return true;
  }
}

abstract class _TypeHelperWithHelper extends _TypeHelper {
  const _TypeHelperWithHelper();

  String helperName(DartType paramType, LibraryElement targetLibrary);

  @override
  String _decode(
    FormalParameterElement parameterElement,
    Set<String> pathParameters,
    String? customDecoder,
    LibraryElement targetLibrary,
  ) {
    final DartType paramType = parameterElement.type;
    final String parameterName = parameterElement.displayName;

    if (!pathParameters.contains(parameterName) &&
        (paramType.isNullableType || parameterElement.hasDefaultValue)) {
      return '$convertMapValueHelperName('
          '${parameterElement.uriName}, '
          'state.uri.queryParameters, '
          '${helperName(paramType, targetLibrary)})';
    }
    final nullableSuffix =
        paramType.isNullableType || (paramType.isEnum && !paramType.isNullableType) ? '!' : '';

    final String decode = _fieldWithEncoder(
      'state.${_stateValueAccess(parameterElement, pathParameters, targetLibrary)} ${!parameterElement.isRequired ? " ?? '' " : ''}',
      customDecoder,
    );
    return '${helperName(paramType, targetLibrary)}($decode)$nullableSuffix';
  }
}

/// Extension helpers on [DartType].
extension DartTypeExtension on DartType {
  /// Convenient helper for nullability checks.parameterElement.isRequired
  String get ensureNotNull => isNullableType ? '!' : '';
}

/// Extension helpers on [FormalParameterElement].
extension FormalParameterElementExtension on FormalParameterElement {
  /// Convenient helper on top of [isRequiredPositional] and [isRequiredNamed].
  bool get isRequired => isRequiredPositional || isRequiredNamed;

  /// Returns `true` if `this` has a name that matches [extraFieldName];
  bool get isExtraField => displayName == extraFieldName;

  /// Returns the URI name for this parameter, taking into account any
  /// `TypedQueryParameter` annotation that may override the name.
  String get uriName {
    final typedQueryParameterReader = ConstantReader(
      _typedQueryParameterChecker.firstAnnotationOf(this),
    );
    final String name = typedQueryParameterReader.peek('name')?.stringValue ?? displayName.kebab;
    return escapeDartString(name);
  }

  /// Returns the name of the decoder function for this parameter, if it has a
  /// `TypedQueryParameter` annotation with a decoder specified.
  String? get decoder {
    final typedQueryParameterReader = ConstantReader(
      _typedQueryParameterChecker.firstAnnotationOf(this),
    );

    return typedQueryParameterReader.peek('decoder')?.objectValue.toFunctionValue()?.qualifiedName;
  }

  /// Returns the name of the encoder function for this parameter, if it has a
  /// `TypedQueryParameter` annotation with an encoder specified.
  String? get encoder {
    final typedQueryParameterReader = ConstantReader(
      _typedQueryParameterChecker.firstAnnotationOf(this),
    );

    return typedQueryParameterReader.peek('encoder')?.objectValue.toFunctionValue()?.qualifiedName;
  }

  /// Returns the name of the compare function for this parameter, if it has a
  /// `TypedQueryParameter` annotation with a compare function specified.
  String? get compare {
    final typedQueryParameterReader = ConstantReader(
      _typedQueryParameterChecker.firstAnnotationOf(this),
    );

    return typedQueryParameterReader.peek('compare')?.objectValue.toFunctionValue()?.qualifiedName;
  }
}

/// Extension helpers on [PropertyAccessorElement].
extension PropertyAccessorElementExtension on PropertyAccessorElement {
  /// Returns the name of the encoder function for this property, if it has a
  /// `TypedQueryParameter` annotation with an encoder specified.
  String? get encoder {
    return (enclosingElement as InterfaceElement).unnamedConstructor?.formalParameters
        .firstWhereOrNull((parameter) => parameter.displayName == displayName)
        ?.encoder;
  }
}

/// An error thrown when a default value is used with a nullable type.
class NullableDefaultValueError extends InvalidGenerationSourceError {
  /// An error thrown when a default value is used with a nullable type.
  NullableDefaultValueError(Element element)
    : super(
        'Default value used with a nullable type. Only non-nullable type can have a default value.',
        todo: 'Remove the default value or make the type non-nullable.',
        element: element,
      );
}

const _typedQueryParameterChecker = TypeChecker.fromUrl(
  'package:go_router/src/route_data.dart#TypedQueryParameter',
);
