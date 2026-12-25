// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:code_builder/code_builder.dart' as cb;
import 'package:collection/collection.dart';
import 'package:dart_style/dart_style.dart';
import 'package:path/path.dart' as path;
import 'package:pub_semver/pub_semver.dart';

import '../ast.dart';
import '../functional.dart';
import '../generator.dart';
import '../generator_tools.dart';
import 'proxy_api_generator_helper.dart' as proxy_api_helper;
import 'templates.dart';

/// Documentation comment open symbol.
const String _docCommentPrefix = '///';

/// Name of the variable that contains the message channel suffix for APIs.
const String _suffixVarName = '${varNamePrefix}messageChannelSuffix';

/// Name of the `InstanceManager` variable for the Dart proxy class of a ProxyAPI.
const String instanceManagerVarName = '${classMemberNamePrefix}instanceManager';

/// Name of field used for host API codec.
const String pigeonChannelCodec = 'pigeonChannelCodec';

/// Documentation comment spec.
const DocumentCommentSpecification docCommentSpec = DocumentCommentSpecification(_docCommentPrefix);

/// The custom codec used for all pigeon APIs.
const String _pigeonMessageCodec = '_PigeonCodec';

const String _overflowClassName = '_PigeonCodecOverflow';

/// The default library import prefix for generated Dart FFI bridge code.
const String _ffiBridgePrefix = 'ffi_bridge';

/// The default library import prefix for generated Dart JNI bridge code.
const String _jniBridgePrefix = 'jni_bridge';

/// Name of the overrides class for overriding constructors and static members
/// of Dart proxy classes.
const String proxyApiOverridesClassName = '${proxyApiClassNamePrefix}Overrides';

/// Options that control how Dart code will be generated.
class DartOptions {
  /// Constructor for DartOptions.
  const DartOptions({
    this.copyrightHeader,
    this.sourceOutPath,
    this.testOutPath,
    this.dartOut,
    this._ignoreLints = true,
  });

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// Path to output generated Dart file.
  final String? sourceOutPath;

  /// Path to output generated Test file for tests.
  final String? testOutPath;

  /// Path to output generated Dart file.
  final String? dartOut;

  /// Whether to ignore lint violations in generated Dart code.
  final bool _ignoreLints;

  /// Creates a [DartOptions] from a Map representation where:
  /// `x = DartOptions.fromMap(x.toMap())`.
  static DartOptions fromMap(Map<String, Object> map) {
    final copyrightHeader = map['copyrightHeader'] as Iterable<dynamic>?;
    return DartOptions(
      copyrightHeader: copyrightHeader?.cast<String>(),
      sourceOutPath: map['sourceOutPath'] as String?,
      testOutPath: map['testOutPath'] as String?,
      dartOut: map['dartOut'] as String?,
      ignoreLints: (map['ignoreLints'] as bool?) ?? true,
    );
  }

  /// Converts a [DartOptions] to a Map representation where:
  /// `x = DartOptions.fromMap(x.toMap())`.
  Map<String, Object> toMap() {
    final result = <String, Object>{
      if (copyrightHeader != null) 'copyrightHeader': copyrightHeader!,
      if (sourceOutPath != null) 'sourceOutPath': sourceOutPath!,
      if (testOutPath != null) 'testOutPath': testOutPath!,
      if (dartOut != null) 'dartOut': dartOut!,
      'ignoreLints': _ignoreLints,
    };
    return result;
  }

  /// Overrides any non-null parameters from [options] into this to make a new
  /// [DartOptions].
  DartOptions merge(DartOptions options) {
    return DartOptions.fromMap(mergePigeonMaps(toMap(), options.toMap()));
  }
}

/// A recursive representation of a Dart [TypeDeclaration] specifically adapted
/// for Native Interop generation (FFI and JNI).
///
/// This class parses type declarations recursively to capture sub-types (such
/// as elements of a [List] or keys and values of a [Map]), which is essential
/// for mapping nested collection types at the native interop boundary.
///
/// [T] is the concrete subclass type (e.g., `_FfiType` or `_JniType`), allowing
/// recursive type arguments ([subTypeOne], [subTypeTwo]) to resolve to the same subclass.
abstract class _NativeInteropType<T extends _NativeInteropType<T>> {
  /// Creates a native interop type wrapper for [type] with optional nested
  /// type arguments ([subTypeOne] for `List` elements or `Map` keys, [subTypeTwo] for `Map` values).
  _NativeInteropType({required this.type, this.subTypeOne, this.subTypeTwo});

  /// The underlying Dart type declaration.
  final TypeDeclaration type;

  /// The first component type argument (element type for `List`, key type for `Map`).
  final T? subTypeOne;

  /// The second component type argument (value type for `Map`).
  final T? subTypeTwo;

  /// Recursively constructs a native interop type wrapper of type [T] from a [type] declaration.
  ///
  /// Extracts nested type arguments for generic collections (`List` and `Map`) and parses them
  /// into [subTypeOne] and [subTypeTwo] using the provided [creator] function.
  static T fromTypeDeclaration<T extends _NativeInteropType<T>>(
    TypeDeclaration? type,
    T Function({required TypeDeclaration type, T? subTypeOne, T? subTypeTwo}) creator,
  ) {
    if (type == null) {
      return creator(type: const TypeDeclaration(baseName: 'type was null', isNullable: false));
    }
    if (type.baseName == 'List') {
      final T? subType = type.typeArguments.firstOrNull != null
          ? fromTypeDeclaration<T>(type.typeArguments.firstOrNull, creator)
          : null;
      return creator(type: type, subTypeOne: subType);
    } else if (type.baseName == 'Map') {
      final T? subTypeOne = type.typeArguments.firstOrNull != null
          ? fromTypeDeclaration<T>(type.typeArguments.firstOrNull, creator)
          : null;
      final T? subTypeTwo = type.typeArguments.lastOrNull != null
          ? fromTypeDeclaration<T>(type.typeArguments.lastOrNull, creator)
          : null;
      return creator(type: type, subTypeOne: subTypeOne, subTypeTwo: subTypeTwo);
    }
    return creator(type: type);
  }

  /// Constructs a native interop type wrapper of type [T] representing a user-defined [classDefinition].
  static T fromClass<T extends _NativeInteropType<T>>(
    Class classDefinition,
    T Function({required TypeDeclaration type}) creator,
  ) {
    final fakeType = TypeDeclaration(
      baseName: classDefinition.name,
      isNullable: true,
      associatedClass: classDefinition,
    );
    return creator(type: fakeType);
  }

  /// Constructs a native interop type wrapper of type [T] representing a user-defined [enumDefinition].
  static T fromEnum<T extends _NativeInteropType<T>>(
    Enum enumDefinition,
    T Function({required TypeDeclaration type}) creator,
  ) {
    final fakeType = TypeDeclaration(
      baseName: enumDefinition.name,
      isNullable: true,
      associatedEnum: enumDefinition,
    );
    return creator(type: fakeType);
  }

  /// Returns whether a non-nullable native object wrapper type (such as non-primitive custom classes or collections)
  /// requires explicit unwrapping when passed back to Dart.
  bool get nonNullableNeedsUnwrapping {
    return !isPrimitiveType(type) && type.baseName != 'void';
  }

  /// Returns the Dart return type signature string corresponding to this interop type.
  ///
  /// If [forceUnwrap] is true, nullability symbols and generic collection annotations are included.
  String getDartReturnType(bool forceUnwrap) {
    if (forceUnwrap || type.isNullable || nonNullableNeedsUnwrapping) {
      return '${type.baseName}$dartCollectionTypeAnnotations${getNullabilitySymbol(type.isNullable)}';
    }
    return type.baseName;
  }

  /// Returns whether this interop type represents a collection (`List` or `Map`).
  bool get isCollection => type.baseName == 'List' || type.baseName == 'Map';

  /// Returns generic type annotation arguments (e.g., `<String, int?>`) for Dart `List` or `Map` collection types.
  String get dartCollectionTypeAnnotations {
    if (isCollection) {
      return '<$dartCollectionTypes>';
    }
    return '';
  }

  /// Returns the inner Dart element or key/value type argument string(s) for `List` or `Map` collections.
  String get dartCollectionTypes {
    if (type.baseName == 'List') {
      return subTypeOne?.getDartReturnType(true) ?? 'Object?';
    } else if (type.baseName == 'Map') {
      return '${subTypeOne?.getDartReturnType(true) ?? 'Object?'}, ${subTypeTwo?.getDartReturnType(true) ?? 'Object?'}';
    }
    return '';
  }
}

/// Represents FFI / Objective-C interop type metadata and code generation helpers.
///
/// Used when generating Dart FFI bindings for iOS/macOS host interfaces.
class _FfiType extends _NativeInteropType<_FfiType> {
  /// Creates an FFI interop type wrapper.
  _FfiType({required super.type, super.subTypeOne, super.subTypeTwo});

  /// Constructs an [_FfiType] from a [type] declaration, recursively parsing collection type arguments.
  static _FfiType fromTypeDeclaration(TypeDeclaration? type) {
    return _NativeInteropType.fromTypeDeclaration<_FfiType>(type, _FfiType.new);
  }

  /// Constructs an [_FfiType] representing a user-defined Pigeon [classDefinition].
  static _FfiType fromClass(Class classDefinition) {
    return _NativeInteropType.fromClass<_FfiType>(classDefinition, _FfiType.new);
  }

  /// Returns the corresponding Objective-C/FFI class or bridge type name.
  ///
  /// If [withPrefix] is true (default), types defined in the bridge module include the bridge namespace prefix (`$_ffiBridgePrefix.`).
  String getFfiName({bool withPrefix = true}) {
    final prefix = withPrefix ? '$_ffiBridgePrefix.' : '';
    return switch (type.baseName) {
      'String' => 'NSString',
      'void' => 'NSVoid',
      'bool' || 'int' || 'double' => 'NSNumber',
      'Uint8List' ||
      'Int32List' ||
      'Int64List' ||
      'Float32List' ||
      'Float64List' => '$prefix${_classNamePrefix}PigeonTypedData',
      'Object' => 'NSObject',
      'List' => 'NSMutableArray',
      'Map' => 'NSDictionary',
      _ =>
        type.isClass
            ? '$prefix${type.baseName}Bridge'
            : type.isEnum
            ? 'NSNumber'
            : 'There is something wrong, a type is not classified',
    };
  }

  /// Returns the method or property name used to extract primitive Dart values from Objective-C wrapper objects
  /// (e.g., `toDartString()`, `longValue`, `doubleValue`, `boolValue`).
  String get primitiveToDartMethodName => switch (type.baseName) {
    'String' => 'toDartString()',
    'int' => 'longValue',
    'double' => 'doubleValue',
    'bool' => 'boolValue',
    _ => '',
  };

  /// Generates a Dart code expression that converts an FFI/Objective-C object representation back to its corresponding Dart value.
  String getToDartCall(
    TypeDeclaration type, {
    String varName = '',
    bool forceConversion = false,
    bool classField = false,
    bool forceNullable = false,
  }) {
    if (type.isClass) {
      return '${_nativeInteropExtensionName(type.baseName)}.fromFfi($varName)${getForceNonNullSymbol(!type.isNullable)}';
    }
    if (type.isEnum && classField) {
      if (type.isNullable) {
        return _wrapInNullCheckIfNullable(
          nullable: type.isNullable,
          varName: varName,
          code:
              '${type.baseName}.values[$varName${getForceNonNullSymbol(type.isNullable)}.longValue]',
        );
      }
      return '${type.baseName}.values[$varName.index]';
    }
    var asType = ' as ${getDartReturnType(true)}';
    var castCall = '';
    String getHint(TypeDeclaration type) {
      if (type.isEnum || isPrimitiveType(type)) {
        return type.baseName;
      }
      return 'null';
    }

    final String type1Hint = type.isEnum
        ? type.baseName
        : type.typeArguments.isNotEmpty
        ? getHint(type.typeArguments.first)
        : 'null';
    final String type2Hint = type.typeArguments.length > 1
        ? getHint(type.typeArguments.last)
        : 'null';

    final String typeArg;
    if (type.isEnum) {
      typeArg = ', ${type.baseName}';
    } else if (type2Hint != 'null') {
      typeArg = ', $type1Hint, $type2Hint';
    } else if (type1Hint != 'null') {
      typeArg = ', $type1Hint';
    } else {
      typeArg = '';
    }

    final codecCall =
        '_PigeonFfiCodec.readValue($varName$typeArg)${getForceNonNullSymbol(!type.isNullable)}';
    String primitiveGetter(String converter, bool classField) {
      return classField && !type.isNullable && isPrimitiveType(type)
          ? varName
          : '$varName${type.isNullable ? '?' : (forceNullable ? '!' : '')}.$converter';
    }

    switch (type.baseName) {
      case 'String' || 'int' || 'double' || 'bool':
        return primitiveGetter(primitiveToDartMethodName, classField);
      case 'Uint8List' || 'Int32List' || 'Int64List' || 'Float32List' || 'Float64List':
        return '_PigeonFfiCodec.readTypedData($varName)${getForceNonNullSymbol(!type.isNullable)} as ${type.baseName}${getNullabilitySymbol(type.isNullable)}';
      case 'Object':
        asType = '';
      case 'List':
        asType = ' as List<Object?>${getNullabilitySymbol(type.isNullable)}';
        castCall = '${getNullabilitySymbol(type.isNullable)}.cast$dartCollectionTypeAnnotations()';
      case 'Map':
        asType = ' as Map<Object?, Object?>${getNullabilitySymbol(type.isNullable)}';
        castCall = '${getNullabilitySymbol(type.isNullable)}.cast$dartCollectionTypeAnnotations()';
    }
    return '${wrapConditionally('$codecCall$asType', '(', ')', type.baseName != 'Object' && castCall.isNotEmpty)}$castCall';
  }

  /// Generates a Dart code expression that converts a Dart value into its FFI/Objective-C object representation.
  String getToFfiCall(
    TypeDeclaration type,
    String name,
    _FfiType ffiType, {
    bool classField = false,
    bool forceNonNull = false,
  }) {
    if (type.isClass) {
      return '$name${getNullabilitySymbol(type.isNullable)}.toFfi()';
    }
    if (type.isEnum && !type.isNullable) {
      return '$_ffiBridgePrefix.${type.baseName}.values[$name]';
    }
    if (!type.isNullable && isPrimitiveType(type)) {
      return name;
    }
    return '_PigeonFfiCodec.writeValue<${ffiType.getFfiName()}${getNullabilitySymbol(type.isNullable && type.baseName != 'Object')}>($name${type.baseName == 'Object' ? ', generic: true' : ''})';
  }

  /// Returns the FFI type signature string for native function calls or completion blocks.
  String getFfiCallReturnType({
    bool forceNullable = false,
    bool forceNonNullable = false,
    bool withPrefix = true,
    bool asyncBlockMethod = false,
  }) {
    if (type.baseName == 'List') {
      return forceNonNullable ? 'NSArray' : 'NSArray?';
    }
    if (type.baseName == 'Object') {
      return 'NSObject${getNullabilitySymbol((forceNullable || type.isNullable) && !forceNonNullable)}';
    }

    final String name = getFfiName(withPrefix: withPrefix);
    final bool isNullable = (forceNullable || type.isNullable) && !forceNonNullable;
    return '$name${getNullabilitySymbol(isNullable)}';
  }

  /// Returns generic type annotation arguments for FFI collection types (e.g., `<NSString>`).
  String get ffiCollectionTypeAnnotations {
    if (isCollection) {
      return '<$ffiCollectionTypes>';
    }
    return '';
  }

  /// Returns the inner FFI element or key/value type arguments for `List` or `Map` collections.
  String get ffiCollectionTypes {
    if (type.baseName == 'List') {
      return subTypeOne?.getFfiCallReturnType() ?? 'NSObject?';
    } else if (type.baseName == 'Map') {
      return '${subTypeOne?.getFfiCallReturnType() ?? 'NSObject'}, ${subTypeTwo?.getFfiCallReturnType() ?? 'NSObject?'}';
    }
    return '';
  }
}

/// Represents JNI / Java interop type metadata and code generation helpers.
///
/// Used when generating Dart JNI bindings for Android host interfaces.
class _JniType extends _NativeInteropType<_JniType> {
  /// Creates a JNI interop type wrapper.
  _JniType({required super.type, super.subTypeOne, super.subTypeTwo});

  /// Constructs a [_JniType] from a [type] declaration, recursively parsing collection type arguments.
  static _JniType fromTypeDeclaration(TypeDeclaration? type) {
    return _NativeInteropType.fromTypeDeclaration<_JniType>(type, _JniType.new);
  }

  /// Constructs a [_JniType] representing a user-defined Pigeon [classDefinition].
  static _JniType fromClass(Class classDefinition) {
    return _NativeInteropType.fromClass<_JniType>(classDefinition, _JniType.new);
  }

  /// Constructs a [_JniType] representing a user-defined Pigeon [enumDefinition].
  static _JniType fromEnum(Enum enumDefinition) {
    return _NativeInteropType.fromEnum<_JniType>(enumDefinition, _JniType.new);
  }

  /// Returns the base JNI wrapper class name (e.g., `JString`, `JLong`, `JList`, `JMap`, `jni_bridge.MyClass`).
  String get jniName => switch (type.baseName) {
    'String' => 'JString',
    'void' => 'JVoid',
    'bool' => 'JBoolean',
    'int' => 'JLong',
    'double' => 'JDouble',
    'Uint8List' => 'JByteArray',
    'Int32List' => 'JIntArray',
    'Int64List' => 'JLongArray',
    'Float32List' => 'JFloatArray',
    'Float64List' => 'JDoubleArray',
    'Object' => 'JObject',
    'List' => 'JList',
    'Map' => 'JMap',
    _ =>
      type.isClass || type.isEnum
          ? '$_jniBridgePrefix.${type.baseName}'
          : 'There is something wrong, a type is not classified',
  };

  /// Returns the complete JNI type string including generic type annotations for collection types (e.g., `JList<JString>`).
  String get fullJniName {
    if (isCollection) {
      return jniName + jniCollectionTypeAnnotations;
    }
    return jniName;
  }

  /// Returns the method name on JNI primitive wrapper objects used to convert them to Dart primitives (e.g., `toDartString`, `toDartInt`).
  String get primitiveToDartMethodName => switch (type.baseName) {
    'String' => 'toDartString',
    'int' => 'toDartInt',
    'double' => 'toDartDouble',
    'bool' => 'toDartBool',
    _ => '',
  };

  /// Generates a Dart code expression that converts a JNI object representation back to its corresponding Dart value.
  String getToDartCall(TypeDeclaration type, {String varName = '', bool forceConversion = false}) {
    if (type.isClass || type.isEnum) {
      return '${_nativeInteropExtensionName(type.baseName)}.fromJni($varName)${getForceNonNullSymbol(!type.isNullable)}';
    }
    var asType = ' as ${getDartReturnType(true)}';
    var castCall = '';
    final codecCall =
        '_PigeonJniCodec.readValue($varName)${getForceNonNullSymbol(!type.isNullable)}';
    String primitiveGetter(String converter, bool unwrap) {
      return unwrap
          ? '$varName${getNullabilitySymbol(type.isNullable)}.$converter${'(releaseOriginal: true)'}'
          : varName;
    }

    switch (type.baseName) {
      case 'String' || 'int' || 'double' || 'bool':
        return primitiveGetter(
          primitiveToDartMethodName,
          type.baseName == 'String' || type.isNullable || forceConversion,
        );
      case 'Uint8List' || 'Int32List' || 'Int64List' || 'Float32List' || 'Float64List':
        return '${_jniTypedDataToDartFunction(type.baseName)}($varName, release: true)${getForceNonNullSymbol(!type.isNullable)}';
      case 'Object':
        asType = '';
      case 'List':
        asType = ' as List<Object?>${getNullabilitySymbol(type.isNullable)}';
        castCall = '${getNullabilitySymbol(type.isNullable)}.cast$dartCollectionTypeAnnotations()';
      case 'Map':
        asType = ' as Map<Object?, Object?>${getNullabilitySymbol(type.isNullable)}';
        castCall = '${getNullabilitySymbol(type.isNullable)}.cast$dartCollectionTypeAnnotations()';
    }
    return '${wrapConditionally('$codecCall$asType', '(', ')', type.baseName != 'Object' && castCall.isNotEmpty)}$castCall';
  }

  /// Generates a Dart code expression that converts a Dart value into its JNI object representation.
  String getToJniCall(
    TypeDeclaration type,
    String name,
    _JniType jniType, {
    bool forceNonNull = false,
  }) {
    if (type.isClass || type.isEnum) {
      return '$name${getNullabilitySymbol(type.isNullable)}.toJni()';
    } else if (!type.isNullable && isPrimitiveType(type)) {
      return name;
    }
    return '_PigeonJniCodec.writeValue<${getJniCallReturnType(true)}>($name)';
  }

  /// Returns the JNI type signature string for method return types or parameter signatures.
  String getJniCallReturnType(
    bool forceUnwrap, {
    bool isParameter = false,
    bool isAsynchronous = false,
  }) {
    if (forceUnwrap || type.isNullable || nonNullableNeedsUnwrapping) {
      return '$jniName${getJniCollectionTypeAnnotations(isParameter: isParameter, isAsynchronous: isAsynchronous)}${getNullabilitySymbol(type.isNullable)}';
    }
    return type.baseName;
  }

  /// Returns generic type annotation arguments for JNI collection types, accounting for parameter signature and asynchronous context rules.
  String getJniCollectionTypeAnnotations({bool isParameter = false, bool isAsynchronous = false}) {
    if (isCollection) {
      return '<${getJniCollectionTypes(isParameter: isParameter, isAsynchronous: isAsynchronous)}>';
    }
    return '';
  }

  /// Returns generic type annotation arguments for JNI collection types with default options.
  String get jniCollectionTypeAnnotations => getJniCollectionTypeAnnotations();

  /// Returns comma-separated JNI component types for `JList` or `JMap` collections, accounting for parameter signature and asynchronous context rules.
  String getJniCollectionTypes({bool isParameter = false, bool isAsynchronous = false}) {
    if (type.baseName == 'List') {
      final String? subType = subTypeOne?.getJniCallReturnType(
        true,
        isParameter: isParameter,
        isAsynchronous: isAsynchronous,
      );
      if (subType == null) {
        return 'JObject?';
      }
      return isParameter && isAsynchronous && !subType.endsWith('?') ? '$subType?' : subType;
    } else if (type.baseName == 'Map') {
      final String? subType1 = subTypeOne?.getJniCallReturnType(
        true,
        isParameter: isParameter,
        isAsynchronous: isAsynchronous,
      );
      final String? subType2 = subTypeTwo?.getJniCallReturnType(
        true,
        isParameter: isParameter,
        isAsynchronous: isAsynchronous,
      );
      final String res1 = subType1 ?? 'JObject';
      final String res2 = subType2 ?? 'JObject?';
      return isParameter && isAsynchronous
          ? '${res1.endsWith('?') ? res1 : '$res1?'}, ${res2.endsWith('?') ? res2 : '$res2?'}'
          : '$res1, $res2';
    }
    return '';
  }

  /// Returns comma-separated JNI component types for `JList` or `Map` collections with default options.
  String get jniCollectionTypes => getJniCollectionTypes();
}

String _wrapInNullCheckIfNullable({
  required bool nullable,
  required String varName,
  required String code,
  String ifNull = 'null',
}) => nullable ? '$varName == null ? $ifNull : $code' : code;

/// Converts the Dart value [name] of a type that the hybrid transport passes
/// directly, other than enums and non-null primitives, to its JNI type.
String _dartToJniDirect(String name, TypeDeclaration type) {
  final nullCheck = type.isNullable ? '$name == null ? null : ' : '';
  return switch (type.baseName) {
    'String' => type.isNullable ? '$name?.toJString()' : '$name.toJString()',
    'bool' => '${nullCheck}JBoolean($name)',
    'int' => '${nullCheck}JLong($name)',
    'double' => '${nullCheck}JDouble($name)',
    'Uint8List' => '${nullCheck}_uint8ListToJni($name)',
    'Int32List' => '${nullCheck}_int32ListToJni($name)',
    'Int64List' => '${nullCheck}_int64ListToJni($name)',
    'Float32List' => '${nullCheck}_float32ListToJni($name)',
    'Float64List' => '${nullCheck}_float64ListToJni($name)',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// The Dart type of a parameter of [type] that the FFI hybrid transport
/// passes directly, as FFIgen binds it.
String _ffiHybridParameterType(TypeDeclaration type) {
  final nullable = type.isNullable ? '?' : '';
  if (type.isEnum) {
    return 'int';
  }
  return switch (type.baseName) {
    'bool' || 'int' || 'double' => type.isNullable ? 'NSNumber?' : type.baseName,
    'String' => 'NSString$nullable',
    'Uint8List' ||
    'Int32List' ||
    'Int64List' ||
    'Float32List' ||
    'Float64List' => 'NSData$nullable',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// The Dart type of a return value of [type] from an FFI hybrid transport
/// entry point, as FFIgen binds it.
String _ffiHybridReturnType(TypeDeclaration type) {
  if (type.isVoid) {
    return 'void';
  }
  if (nativeInteropReturnsBuffer(type)) {
    return 'NSData?';
  }
  if (type.isEnum || isPrimitiveType(type)) {
    return 'NSNumber?';
  }
  return switch (type.baseName) {
    'String' => 'NSString?',
    'Uint8List' || 'Int32List' || 'Int64List' || 'Float32List' || 'Float64List' => 'NSData?',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts the Dart value [name] of a type that the FFI hybrid transport
/// passes directly to its Objective-C parameter type.
String _dartToFfiDirect(String name, TypeDeclaration type) {
  if (type.isEnum) {
    return type.isNullable ? '$name?.index ?? $nativeInteropNullEnumIndex' : '$name.index';
  }
  final nullCheck = type.isNullable ? '$name == null ? null : ' : '';
  return switch (type.baseName) {
    'bool' ||
    'int' ||
    'double' => type.isNullable ? '_PigeonFfiCodec.writeValue<NSNumber?>($name)' : name,
    'String' => '${nullCheck}NSString($name)',
    'Uint8List' ||
    'Int32List' ||
    'Int64List' ||
    'Float32List' ||
    'Float64List' => '${nullCheck}_typedDataToNSData($name)',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts the Dart value [name] of a type that the FFI hybrid transport
/// passes directly to its Objective-C return type.
String _dartToFfiDirectReturn(String name, TypeDeclaration type) {
  final nullCheck = type.isNullable ? '$name == null ? null : ' : '';
  if (type.isEnum) {
    return '${nullCheck}NSNumber.alloc().initWithLong($name.index)';
  }
  return switch (type.baseName) {
    'bool' || 'int' || 'double' => '_PigeonFfiCodec.writeValue<NSNumber?>($name)',
    'String' => '${nullCheck}NSString($name)',
    'Uint8List' ||
    'Int32List' ||
    'Int64List' ||
    'Float32List' ||
    'Float64List' => '${nullCheck}_typedDataToNSData($name)',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts [value], a parameter of [type] that the FFI hybrid transport
/// passes directly, to its Dart value.
String _ffiDirectParameterToDart(String value, TypeDeclaration type) {
  if (type.isEnum) {
    return _enumFromIndex(value, type);
  }
  final nullAware = type.isNullable ? '?' : '';
  return switch (type.baseName) {
    'bool' => type.isNullable ? '$value?.boolValue' : value,
    'int' => type.isNullable ? '$value?.longValue' : value,
    'double' => type.isNullable ? '$value?.doubleValue' : value,
    'String' => '$value$nullAware.toDartString()',
    'Uint8List' ||
    'Int32List' ||
    'Int64List' ||
    'Float32List' ||
    'Float64List' => _nsDataToTypedData(value, type),
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts [value], a return value of [type] from an FFI hybrid transport
/// entry point, to its Dart value.
String _ffiDirectReturnToDart(String value, TypeDeclaration type) {
  final unwrap = type.isNullable ? '?' : '!';
  if (type.isEnum) {
    return type.isNullable
        ? '$value == null ? null : ${type.baseName}.values[$value.longValue]'
        : '${type.baseName}.values[$value!.longValue]';
  }
  return switch (type.baseName) {
    'bool' => '$value$unwrap.boolValue',
    'int' => '$value$unwrap.longValue',
    'double' => '$value$unwrap.doubleValue',
    'String' => '$value$unwrap.toDartString()',
    'Uint8List' ||
    'Int32List' ||
    'Int64List' ||
    'Float32List' ||
    'Float64List' => _nsDataToTypedData(value, type),
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Copies the `NSData?` [value] into Dart typed data of [type].
String _nsDataToTypedData(String value, TypeDeclaration type) {
  final bytes = '_PigeonFfiBuffers.toUint8List($value)${type.isNullable ? '?' : '!'}';
  return switch (type.baseName) {
    'Uint8List' => '_PigeonFfiBuffers.toUint8List($value)${type.isNullable ? '' : '!'}',
    'Int32List' => '$bytes.buffer.asInt32List()',
    'Int64List' => '$bytes.buffer.asInt64List()',
    'Float32List' => '$bytes.buffer.asFloat32List()',
    'Float64List' => '$bytes.buffer.asFloat64List()',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts the raw index [index] that the hybrid transport passes for an
/// enum of [type] to the enum value.
String _enumFromIndex(String index, TypeDeclaration type) {
  final value = '${type.baseName}.values[$index]';
  return type.isNullable ? '$index == $nativeInteropNullEnumIndex ? null : $value' : value;
}

/// The generated helper that copies a JNI primitive array into a Dart typed
/// data list of type [typedDataName].
String _jniTypedDataToDartFunction(String typedDataName) => switch (typedDataName) {
  'Uint8List' => '_jByteArrayToDart',
  'Int32List' => '_jIntArrayToDart',
  'Int64List' => '_jLongArrayToDart',
  'Float32List' => '_jFloatArrayToDart',
  'Float64List' => '_jDoubleArrayToDart',
  _ => throw ArgumentError.value(typedDataName),
};

/// Options that control how Dart code will be generated.
class InternalDartOptions extends InternalOptions {
  /// Constructor for InternalDartOptions.
  const InternalDartOptions({
    this.copyrightHeader,
    this.dartOut,
    this.testOut,
    this.fileSpecificClassNameComponent,
    this.jniFileSpecificClassNameComponent,
    this.useJni = false,
    this.useFfi = false,
    this.ffiErrorClassName,
    this.jniErrorClassName,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
    required this._ignoreLints,
  });

  /// Creates InternalDartOptions from DartOptions.
  InternalDartOptions.fromDartOptions(
    DartOptions options, {
    Iterable<String>? copyrightHeader,
    String? dartOut,
    String? testOut,
    required this.useJni,
    required this.useFfi,
    this.ffiErrorClassName,
    this.jniErrorClassName,
    this.fileSpecificClassNameComponent,
    this.jniFileSpecificClassNameComponent,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
  }) : copyrightHeader = copyrightHeader ?? options.copyrightHeader,
       dartOut = (dartOut ?? options.sourceOutPath)!,
       testOut = testOut ?? options.testOutPath,
       _ignoreLints = options._ignoreLints;

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// A String to augment class names to avoid cross file collisions.
  final String? fileSpecificClassNameComponent;

  /// A String to augment JNI class names when Kotlin and Swift output names differ.
  final String? jniFileSpecificClassNameComponent;

  /// Path to output generated Dart file.
  final String? dartOut;

  /// Path to output generated Test file for tests.
  final String? testOut;

  /// Whether to use JNI for generating Kotlin interop code.
  final bool useJni;

  /// Whether to use FFI for generating Swift interop code.
  final bool useFfi;

  /// The error class name used for FFI methods.
  final String? ffiErrorClassName;

  /// The error class name used for JNI methods.
  final String? jniErrorClassName;

  /// How native interop moves values between Dart and the host platform.
  final NativeInteropTransport nativeInteropTransport;

  /// Whether JNI calls use the hybrid transport.
  bool get useJniHybrid => useJni && nativeInteropTransport == NativeInteropTransport.hybrid;

  /// Whether FFI calls use the hybrid transport.
  bool get useFfiHybrid => useFfi && nativeInteropTransport == NativeInteropTransport.hybrid;

  /// Whether to ignore lint violations in generated Dart code.
  final bool _ignoreLints;
}

// Prefix used mapping prefixed class names for language outputs.
String _classNamePrefix = '';

/// Class that manages all Dart code generation.
class DartGenerator extends StructuredGenerator<InternalDartOptions> {
  /// Instantiates a Dart Generator.
  const DartGenerator();

  // Formatter used to format code from `code_builder`.
  DartFormatter get _formatter {
    return DartFormatter(languageVersion: Version(3, 6, 0));
  }

  @override
  void writeFilePrologue(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    // TODO(tarrinneal): Add file constant initialization method in all generators
    _classNamePrefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    if (generatorOptions.copyrightHeader != null) {
      addLines(indent, generatorOptions.copyrightHeader!, linePrefix: '// ');
    }
    indent.writeln('// ${getGeneratedCodeWarning()}');
    indent.writeln('// $seeAlsoWarning');
    indent.writeln('// ignore_for_file: unused_import, unused_shown_name');
    if (generatorOptions._ignoreLints) {
      indent.writeln('// ignore_for_file: type=lint');
    } else {
      // Just ignore the lint rules we know we violate and which we care about
      // in our own checked-in generated files.
      indent.writeln(
        '// ignore_for_file: public_member_api_docs, '
        'non_constant_identifier_names, avoid_as, omit_local_variable_types, '
        'omit_obvious_local_variable_types',
      );
    }
    indent.newln();
  }

  @override
  void writeFileImports(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.writeln("import 'dart:async';");
    if (root.containsProxyApi) {
      indent.writeln("import 'dart:io' show Platform;");
    }

    final typedDataClasses = <String>['Float32List', 'Float64List', 'Int32List', 'Int64List'];
    indent.writeln("import 'dart:typed_data' show ${typedDataClasses.join(', ')};");
    indent.newln();
    if (usesNativeInterop(generatorOptions)) {
      indent.writeln("import 'package:flutter/foundation.dart' show kIsWeb;");
    }
    indent.writeln("import 'package:flutter/services.dart';");
    if (root.containsProxyApi) {
      indent.writeln("import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;");
    }
    indent.writeln(
      "import 'package:meta/meta.dart' show immutable, ${usesNativeInterop(generatorOptions) ? 'internal, ' : ''}protected, visibleForTesting;",
    );
    if (usesNativeInterop(generatorOptions)) {
      final String dartOut = generatorOptions.dartOut ?? '$dartPackageName.g.dart';
      final String baseName = path.basename(dartOut);
      final String nativeInteropBaseName = path.basename(getNativeInteropDartPath(dartOut));
      indent.writeln(
        "import './$baseName'\n"
        "    if (dart.library.ffi) './$nativeInteropBaseName'\n"
        '    as pigeon_native;',
      );
    }
  }

  void _writeNativeInteropFileImports(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.writeln("import 'dart:async';");
    if (generatorOptions.useFfi) {
      indent.writeln("import 'dart:ffi';");
    }
    indent.writeln("import 'dart:io' show Platform;");

    final typedDataClasses = <String>[
      'Float32List',
      'Float64List',
      'Int32List',
      'Int64List',
      if (generatorOptions.useJni) 'Int8List',
      'TypedData',
    ];
    indent.writeln("import 'dart:typed_data' show ${typedDataClasses.join(', ')};");
    if (_hasNativeInteropEngineKeyedApis(root)) {
      indent.writeln("import 'dart:ui' show PlatformDispatcher;");
    }
    indent.newln();
    if (generatorOptions.useFfi) {
      indent.writeln("import 'package:ffi/ffi.dart';");
    }
    indent.writeln("import 'package:flutter/services.dart';");
    if (generatorOptions.useJni) {
      indent.writeln("import 'package:jni/jni.dart';");
    }
    if (generatorOptions.useFfi) {
      indent.writeln("import 'package:objective_c/objective_c.dart';");
    }
    final String dartOut = generatorOptions.dartOut ?? '$dartPackageName.g.dart';
    final String baseName = path.basename(dartOut);
    indent.writeln("import './$baseName';");
    if (generatorOptions.useFfi) {
      indent.writeln(
        "import './${path.withoutExtension(baseName)}.ffi.dart' as $_ffiBridgePrefix;",
      );
    }
    if (generatorOptions.useJni) {
      indent.writeln(
        "import './${path.withoutExtension(baseName)}.jni.dart' as $_jniBridgePrefix;",
      );
    }
  }

  @override
  void writeConstants(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (root.constants.isEmpty) {
      return;
    }
    indent.newln();
    for (final Constant constant in root.constants) {
      addDocumentationComments(indent, constant.documentationComments, docCommentSpec);
      final String formattedValue = _formatValue(constant.type.baseName, constant.value);
      indent.writeln('const ${constant.type.baseName} ${constant.name} = $formattedValue;');
    }
  }

  String _formatValue(String type, Object value) =>
      type == 'String' ? _makeDartStringLiteral(value.toString()) : value.toString();

  String _makeDartStringLiteral(String valStr) {
    final bool hasSpecial =
        valStr.contains(r'\') ||
        valStr.contains(r'$') ||
        valStr.contains('\n') ||
        valStr.contains('\r');

    if (!hasSpecial) {
      if (!valStr.contains("'")) {
        return "'$valStr'";
      }
      if (!valStr.contains('"')) {
        return '"$valStr"';
      }
      return "'${escapeStringSingleQuotes(valStr)}'";
    }

    if (!valStr.contains('\n') && !valStr.contains('\r')) {
      if (!valStr.contains("'")) {
        return "r'$valStr'";
      }
      if (!valStr.contains('"')) {
        return 'r"$valStr"';
      }
      return "'${escapeStringSingleQuotes(valStr)}'";
    }

    if (!valStr.contains("'''")) {
      return "r'''$valStr'''";
    }
    if (!valStr.contains('"""')) {
      return 'r"""$valStr"""';
    }

    final String escaped = escapeStringSingleQuotes(valStr);
    return "'$escaped'";
  }

  @override
  void writeEnum(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    Enum anEnum, {
    required String dartPackageName,
  }) {
    indent.newln();
    addDocumentationComments(indent, anEnum.documentationComments, docCommentSpec);
    indent.addScoped('enum ${anEnum.name} {', '}', () {
      for (final EnumMember member in anEnum.members) {
        final separatorSymbol = member == anEnum.members.last ? ';' : ',';
        addDocumentationComments(indent, member.documentationComments, docCommentSpec);
        indent.writeln('${member.name}$separatorSymbol');
      }
    });
  }

  void _writeNativeInteropEnum(InternalDartOptions generatorOptions, Indent indent, Enum anEnum) {
    indent.newln();
    indent.writeScoped(
      'extension ${_nativeInteropExtensionName(anEnum.name)} on ${anEnum.name} {',
      '}',
      () {
        if (generatorOptions.useJni) {
          final _JniType jniType = _JniType.fromEnum(anEnum);
          indent.writeScoped('${jniType.jniName} toJni() {', '}', () {
            indent.writeln('return ${jniType.jniName}.Companion.ofRaw(index)!;');
          });

          indent.newln();
          indent.writeScoped(
            'static ${anEnum.name}? fromJni(${jniType.jniName}? jniEnum) {',
            '}',
            () {
              indent.writeln('return jniEnum == null ? null : ${anEnum.name}.values[jniEnum.raw];');
            },
          );
        }
        if (generatorOptions.useFfi) {
          if (generatorOptions.useJni) {
            indent.newln();
          }
          indent.writeScoped('NSNumber toNSNumber() {', '}', () {
            indent.writeln('return NSNumber.alloc().initWithLong(index);');
          });

          indent.newln();
          indent.writeScoped('static ${anEnum.name}? fromNSNumber(NSNumber? ffiEnum) {', '}', () {
            indent.writeln(
              'return ffiEnum == null ? null : ${anEnum.name}.values[ffiEnum.intValue];',
            );
          });
        }
      },
    );
  }

  @override
  void writeDataClass(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.newln();
    addDocumentationComments(indent, classDefinition.documentationComments, docCommentSpec);
    final sealed = classDefinition.isSealed ? 'sealed ' : '';
    final implements = classDefinition.superClassName != null
        ? 'extends ${classDefinition.superClassName} '
        : '';

    indent.write('${sealed}class ${classDefinition.name} $implements');
    indent.addScoped('{', '}', () {
      if (classDefinition.isSealed) {
        return;
      }
      _writeConstructor(indent, classDefinition);
      indent.newln();
      if (classDefinition.fields.isNotEmpty) {
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          addDocumentationComments(indent, field.documentationComments, docCommentSpec);

          final String datatype = addGenericTypes(field.type);
          indent.writeln('$datatype ${field.name};');
          indent.newln();
        }
      }
      _writeToList(indent, classDefinition);
      indent.newln();
      writeClassEncode(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
      indent.newln();
      writeClassDecode(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
      indent.newln();
      writeClassEquality(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
    });
  }

  void _writeNativeInteropDataClass(
    InternalDartOptions generatorOptions,
    Indent indent,
    Class classDefinition,
  ) {
    indent.newln();
    indent.writeScoped(
      'extension ${_nativeInteropExtensionName(classDefinition.name)} on ${classDefinition.name} {',
      '}',
      () {
        if (classDefinition.isSealed) {
          _writeSealedClassNativeInteropConversions(generatorOptions, indent, classDefinition);
          return;
        }
        if (generatorOptions.useJni) {
          _writeToJni(indent, classDefinition);
          indent.newln();
          _writeFromJni(indent, classDefinition);
        }
        if (generatorOptions.useFfi) {
          if (generatorOptions.useJni) {
            indent.newln();
          }
          _writeToFfi(indent, classDefinition);
          indent.newln();
          _writeFromFfi(indent, classDefinition);
        }
      },
    );
  }

  void _writeConstructor(Indent indent, Class classDefinition) {
    indent.write(classDefinition.name);
    if (classDefinition.fields.isEmpty) {
      indent.addln('();');
      return;
    }
    indent.addScoped('({', '});', () {
      for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
        final required = !field.type.isNullable && field.defaultValue == null ? 'required ' : '';
        final defaultValueString = field.defaultValue == null ? '' : ' = ${field.defaultValue}';
        indent.writeln('${required}this.${field.name}$defaultValueString,');
      }
    });
  }

  @override
  void writeClassEncode(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.write('Object encode() ');
    indent.addScoped('{', '}', () {
      indent.write('return _toList();');
    });
  }

  void _writeToList(Indent indent, Class classDefinition) {
    indent.writeScoped('List<Object?> _toList() {', '}', () {
      indent.writeScoped('return <Object?>[', '];', () {
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          indent.writeln('${field.name},');
        }
      });
    });
  }

  /// Writes the native interop conversions of a sealed class.
  ///
  /// A sealed class has no native object of its own. Its subclasses implement
  /// `toJni` and `toFfi`, and `fromJni` and `fromFfi` pick the subclass from
  /// the runtime type of the native object.
  void _writeSealedClassNativeInteropConversions(
    InternalDartOptions generatorOptions,
    Indent indent,
    Class classDefinition,
  ) {
    if (generatorOptions.useJni) {
      final String jniName = _JniType.fromClass(classDefinition).jniName;
      indent.writeScoped('$jniName toJni() {', '}', () {
        indent.writeScoped('return switch (this) {', '};', () {
          for (final Class child in classDefinition.children) {
            indent.writeln('final ${child.name} child => child.toJni(),');
          }
        });
      });
      indent.newln();
      indent.writeScoped('static ${classDefinition.name}? fromJni($jniName? jniClass) {', '}', () {
        indent.writeScoped('if (jniClass == null) {', '}', () {
          indent.writeln('return null;');
        });
        for (final Class child in classDefinition.children) {
          final String childJniName = _JniType.fromClass(child).jniName;
          indent.writeScoped('if (jniClass.isA<$childJniName>($childJniName.type)) {', '}', () {
            indent.writeln(
              'return ${_nativeInteropExtensionName(child.name)}.fromJni(jniClass.as($childJniName.type));',
            );
          });
        }
        indent.writeln('throw ArgumentError.value(jniClass);');
      });
    }
    if (generatorOptions.useFfi) {
      if (generatorOptions.useJni) {
        indent.newln();
      }
      final String ffiName = _FfiType.fromClass(classDefinition).getFfiName();
      indent.writeScoped('$ffiName toFfi() {', '}', () {
        indent.writeScoped('return switch (this) {', '};', () {
          for (final Class child in classDefinition.children) {
            indent.writeln('final ${child.name} child => child.toFfi(),');
          }
        });
      });
      indent.newln();
      indent.writeScoped('static ${classDefinition.name}? fromFfi($ffiName? ffiClass) {', '}', () {
        indent.writeScoped('if (ffiClass == null) {', '}', () {
          indent.writeln('return null;');
        });
        for (final Class child in classDefinition.children) {
          final String childFfiName = _FfiType.fromClass(child).getFfiName();
          indent.writeScoped('if ($childFfiName.isA(ffiClass)) {', '}', () {
            indent.writeln(
              'return ${_nativeInteropExtensionName(child.name)}.fromFfi($childFfiName.as(ffiClass));',
            );
          });
        }
        indent.writeln('throw ArgumentError.value(ffiClass);');
      });
    }
  }

  void _writeToJni(Indent indent, Class classDefinition) {
    indent.writeScoped('$_jniBridgePrefix.${classDefinition.name} toJni() {', '}', () {
      indent.writeScoped('return $_jniBridgePrefix.${classDefinition.name} (', ');', () {
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          final _JniType jniType = _JniType.fromTypeDeclaration(field.type);
          indent.writeln('${jniType.getToJniCall(field.type, field.name, jniType)},');
        }
      });
    });
  }

  void _writeToFfi(Indent indent, Class classDefinition) {
    final _FfiType ffiClass = _FfiType.fromClass(classDefinition);
    indent.writeScoped('${ffiClass.getFfiName()} toFfi() {', '}', () {
      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
      if (fields.isEmpty) {
        indent.writeln('return ${ffiClass.getFfiName()}.alloc().init();');
        return;
      }
      indent.writeScoped(
        'return ${ffiClass.getFfiName()}.alloc().${_swiftObjcSelectorFirstPiece('init', fields.first.name)}(',
        ');',
        () {
          var needsName = false;
          for (final field in fields) {
            final _FfiType ffiType = _FfiType.fromTypeDeclaration(field.type);
            indent.writeln(
              '${needsName ? '${field.name}: ' : ''}${ffiType.getToFfiCall(field.type, '${field.name}${ffiType.type.isEnum ? '${getNullabilitySymbol(ffiType.type.isNullable)}.index' : ''}', ffiType, classField: true)},',
            );
            needsName = true;
          }
        },
      );
    });
  }

  void _writeFromJni(Indent indent, Class classDefinition) {
    final _JniType jniClass = _JniType.fromClass(classDefinition);
    indent.writeScoped(
      'static ${jniClass.type.baseName}? fromJni(${jniClass.jniName}? jniClass) {',
      '}',
      () {
        final namer = _JniBindingNamer(isInterface: false);
        indent.writeScoped('return jniClass == null ? null : ${jniClass.type.baseName}(', ');', () {
          for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
            final _JniType jniType = _JniType.fromTypeDeclaration(field.type);
            final String jniField = namer
                .nextKotlinGetter(field.name, type: field.type)
                .access('jniClass');
            indent.writeln(
              '${field.name}: ${jniType.getToDartCall(field.type, varName: jniField)},',
            );
          }
        });
      },
    );
  }

  void _writeFromFfi(Indent indent, Class classDefinition) {
    final _FfiType ffiClass = _FfiType.fromClass(classDefinition);
    indent.writeScoped(
      'static ${ffiClass.type.baseName}? fromFfi(${ffiClass.getFfiName()}? ffiClass) {',
      '}',
      () {
        indent.writeScoped('return ffiClass == null ? null : ${ffiClass.type.baseName}(', ');', () {
          for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
            final _FfiType ffiType = _FfiType.fromTypeDeclaration(field.type);
            indent.writeln(
              '${field.name}: ${ffiType.getToDartCall(field.type, varName: 'ffiClass.${field.name}', classField: true)},',
            );
          }
        });
      },
    );
  }

  @override
  void writeClassDecode(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.writeScoped('static ${classDefinition.name} decode(Object result) {', '}', () {
      indent.writeln('result as List<Object?>;');
      indent.write('return ${classDefinition.name}');
      indent.addScoped('(', ');', () {
        enumerate(getFieldsInSerializationOrder(classDefinition), (int index, NamedType field) {
          indent.write('${field.name}: ');
          indent.add(_castValue('result[$index]', field.type));
          indent.addln(',');
        });
      });
    });
  }

  @override
  void writeClassEquality(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
    indent.writeln('@override');
    indent.writeln('// ignore: avoid_equals_and_hash_code_on_mutable_classes');
    indent.writeScoped('bool operator ==(Object other) {', '}', () {
      indent.writeScoped(
        'if (other is! ${classDefinition.name} || other.runtimeType != runtimeType) {',
        '}',
        () {
          indent.writeln('return false;');
        },
      );
      if (fields.isEmpty) {
        indent.writeln('return true;');
      } else {
        indent.writeScoped('if (identical(this, other)) {', '}', () {
          indent.writeln('return true;');
        });
        final String comparisons = fields
            .map((NamedType field) => '_deepEquals(${field.name}, other.${field.name})')
            .join(' && ');
        indent.writeln('return $comparisons;');
      }
    });

    indent.newln();
    indent.writeln('@override');
    indent.writeln('// ignore: avoid_equals_and_hash_code_on_mutable_classes');
    indent.writeln('int get hashCode => _deepHash(<Object?>[runtimeType, ..._toList()]);');

    indent.newln();
    indent.writeln('@override');
    indent.writeScoped('String toString() {', '}', () {
      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
      final Iterable<String> fieldStrings = fields.map((NamedType field) {
        return '${field.name}: \$${field.name}';
      });
      indent.writeln("return '${classDefinition.name}(${fieldStrings.join(', ')})';");
    });
  }

  @override
  void writeGeneralCodec(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    void writeEncodeLogic(EnumeratedType customType, int nonSerializedClassCount) {
      indent.writeScoped('else if (value is ${customType.name}) {', '}', () {
        if (customType.offset(nonSerializedClassCount) < maximumCodecFieldKey) {
          indent.writeln('buffer.putUint8(${customType.offset(nonSerializedClassCount)});');
          if (customType.type == CustomTypes.customClass) {
            indent.writeln('writeValue(buffer, value.encode());');
          } else if (customType.type == CustomTypes.customEnum) {
            indent.writeln('writeValue(buffer, value.index);');
          }
        } else {
          final encodeString = customType.type == CustomTypes.customClass ? '.encode()' : '.index';
          indent.writeln(
            'final $_overflowClassName wrap = $_overflowClassName(type: ${customType.offset(nonSerializedClassCount) - maximumCodecFieldKey}, wrapped: value$encodeString);',
          );
          indent.writeln('buffer.putUint8($maximumCodecFieldKey);');
          indent.writeln('writeValue(buffer, wrap.encode());');
        }
      }, addTrailingNewline: false);
    }

    void writeDecodeLogic(EnumeratedType customType, int nonSerializedClassCount) {
      indent.writeln('case ${customType.offset(nonSerializedClassCount)}:');
      indent.nest(1, () {
        if (customType.type == CustomTypes.customClass) {
          if (customType.offset(nonSerializedClassCount) == maximumCodecFieldKey) {
            indent.writeln(
              'final ${customType.name} wrapper = ${customType.name}.decode(readValue(buffer)!);',
            );
            indent.writeln('return wrapper.unwrap();');
          } else {
            indent.writeln('return ${customType.name}.decode(readValue(buffer)!);');
          }
        } else if (customType.type == CustomTypes.customEnum) {
          indent.writeln('final value = readValue(buffer) as int?;');
          indent.writeln('return value == null ? null : ${customType.name}.values[value];');
        }
      });
    }

    final overflowClass = EnumeratedType(
      _overflowClassName,
      maximumCodecFieldKey,
      CustomTypes.customClass,
    );

    indent.newln();
    final List<EnumeratedType> enumeratedTypes = getEnumeratedTypes(
      root,
      excludeSealedClasses: true,
    ).toList();
    if (root.requiresOverflowClass) {
      _writeCodecOverflowUtilities(indent, enumeratedTypes);
    }
    indent.newln();
    indent.write('class $_pigeonMessageCodec extends StandardMessageCodec');
    indent.addScoped(' {', '}', () {
      indent.writeln('const $_pigeonMessageCodec();');
      indent.writeln('@override');
      indent.write('void writeValue(WriteBuffer buffer, Object? value) ');
      indent.addScoped('{', '}', () {
        indent.writeScoped('if (value is int) {', '}', () {
          indent.writeln('buffer.putUint8(4);');
          indent.writeln('buffer.putInt64(value);');
        }, addTrailingNewline: false);
        var nonSerializedClassCount = 0;
        enumerate(enumeratedTypes, (int index, EnumeratedType customType) {
          if (customType.associatedClass?.isSealed ?? false) {
            nonSerializedClassCount += 1;
            return;
          }
          writeEncodeLogic(customType, nonSerializedClassCount);
        });
        indent.addScoped(' else {', '}', () {
          indent.writeln('super.writeValue(buffer, value);');
        });
      });
      indent.newln();
      indent.writeln('@override');
      indent.write('Object? readValueOfType(int type, ReadBuffer buffer) ');
      indent.addScoped('{', '}', () {
        indent.write('switch (type) ');
        indent.addScoped('{', '}', () {
          var nonSerializedClassCount = 0;
          for (final customType in enumeratedTypes) {
            if (customType.associatedClass?.isSealed ?? false) {
              nonSerializedClassCount++;
            } else if (customType.offset(nonSerializedClassCount) < maximumCodecFieldKey) {
              writeDecodeLogic(customType, nonSerializedClassCount);
            }
          }
          if (root.requiresOverflowClass) {
            writeDecodeLogic(overflowClass, 0);
          }
          indent.writeln('default:');
          indent.nest(1, () {
            indent.writeln('return super.readValueOfType(type, buffer);');
          });
        });
      });
    });
    if (usesNativeInterop(generatorOptions)) {
      indent.newln();
      indent.writeln('@internal');
      indent.writeln(
        'const StandardMessageCodec $classMemberNamePrefix${_classNamePrefix}messageCodec = $_pigeonMessageCodec();',
      );
    }
  }

  void _writeNativeInteropFlutterApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    required String dartPackageName,
  }) {
    final String jniInterfaceName = generatorOptions.useJniHybrid ? '${api.name}Bridge' : api.name;
    final mixin = generatorOptions.useJni ? ' with $_jniBridgePrefix.\$$jniInterfaceName' : '';
    // `<Api>Registrar` in Kotlin declares `registerInstance(api, engineId,
    // affinityKey, name)`, `unregisterInstance(api, name)`, and two
    // `getInstance(..., name)` overloads, in that order.
    final jniRegistrarNamer = _JniBindingNamer(isInterface: false);
    final _JniMember jniRegister = jniRegistrarNamer.next(
      'registerInstance',
      parameterCount: 4,
      returnsVoid: true,
    );
    final _JniMember jniUnregister = jniRegistrarNamer.next(
      'unregisterInstance',
      parameterCount: 2,
      returnsVoid: true,
    );
    jniRegistrarNamer.next('getInstance', parameterCount: 2);
    jniRegistrarNamer.next('getInstance', parameterCount: 2);
    indent.writeScoped('final class _${api.name}Registrar$mixin {', '}', () {
      indent.writeln('_${api.name}Registrar(this.${varNamePrefix}dartApi);');
      indent.newln();
      indent.writeln(
        'static final Map<String, List<(${api.name}, Object)>> ${varNamePrefix}registeredHandles = <String, List<(${api.name}, Object)>>{};',
      );
      indent.writeln(
        'static final Map<String, ${api.name}> ${varNamePrefix}setUpInstances = <String, ${api.name}>{};',
      );
      indent.newln();
      indent.writeln('final ${api.name} ${varNamePrefix}dartApi;');
      indent.newln();
      indent.writeScoped(
        'static void ${varNamePrefix}setUp(${api.name}? api, {String name = defaultInstanceName}) {',
        '}',
        () {
          indent.writeln(
            'final ${api.name}? previous = ${varNamePrefix}setUpInstances.remove(name);',
          );
          indent.writeScoped('if (previous != null && !identical(previous, api)) {', '}', () {
            indent.writeln('${varNamePrefix}unregister(previous, name: name);');
          });
          indent.writeScoped('if (api != null) {', '}', () {
            indent.writeln('_${api.name}Registrar(api).${varNamePrefix}register(name: name);');
            indent.writeln('${varNamePrefix}setUpInstances[name] = api;');
          });
        },
      );
      indent.newln();
      indent.writeScoped(
        'static void ${varNamePrefix}unregister(${api.name} api, {String name = defaultInstanceName}) {',
        '}',
        () {
          indent.writeScoped(
            'if (identical(${varNamePrefix}setUpInstances[name], api)) {',
            '}',
            () {
              indent.writeln('${varNamePrefix}setUpInstances.remove(name);');
            },
          );
          indent.writeln('${varNamePrefix}removeHandle(api, name: name);');
        },
      );
      indent.newln();
      // Unlike `unregister`, this leaves `setUpInstances` alone, so that
      // re-registering an instance installed with `setUp` keeps it tracked as
      // the `setUp` instance.
      indent.writeScoped(
        'static void ${varNamePrefix}removeHandle(${api.name} api, {String name = defaultInstanceName}) {',
        '}',
        () {
          indent.writeln(
            'final List<(${api.name}, Object)>? handles = ${varNamePrefix}registeredHandles[name];',
          );
          indent.writeScoped('if (handles == null || handles.isEmpty) {', '}', () {
            indent.writeln('return;');
          });
          indent.writeln('Object? removedHandle;');
          indent.writeScoped('for (int i = handles.length - 1; i >= 0; i--) {', '}', () {
            indent.writeScoped(r'if (identical(handles[i].$1, api)) {', '}', () {
              indent.writeln(r'removedHandle = handles.removeAt(i).$2;');
              indent.writeln('break;');
            });
          });
          indent.writeScoped('if (removedHandle == null) {', '}', () {
            indent.writeln('return;');
          });
          indent.writeScoped('if (handles.isEmpty) {', '}', () {
            indent.writeln('${varNamePrefix}registeredHandles.remove(name);');
          });
          if (generatorOptions.useJni) {
            indent.writeScoped('if (Platform.isAndroid) {', '}', () {
              indent.writeln('final JString jName = name.toJString();');
              indent.writeln(
                'final $_jniBridgePrefix.${api.name}Registrar registrar = $_jniBridgePrefix.${api.name}Registrar();',
              );
              indent.writeScoped('try {', '}', () {
                indent.writeScoped('registrar.${jniUnregister.name}(', ');', () {
                  indent.writeln('removedHandle as $_jniBridgePrefix.$jniInterfaceName,');
                  indent.writeln('jName,');
                });
              }, addTrailingNewline: false);
              indent.addScoped(' finally {', '}', () {
                indent.writeln('registrar.release();');
                indent.writeln('jName.release();');
                indent.writeln('(removedHandle as JObject).release();');
              });
            });
          }
          if (generatorOptions.useFfi) {
            indent.writeScoped('if (Platform.isIOS || Platform.isMacOS) {', '}', () {
              indent.writeScoped('try {', '}', () {
                indent.writeScoped(
                  '$_ffiBridgePrefix.${api.name}Registrar.unregisterInstanceWithApi(',
                  ');',
                  () {
                    indent.writeln('removedHandle as $_ffiBridgePrefix.${api.name}Bridge,');
                    indent.writeln('name: NSString(name),');
                  },
                );
              }, addTrailingNewline: false);
              indent.addScoped(' finally {', '}', () {
                indent.writeln('(removedHandle as ObjCObject).ref.release();');
              });
            });
          }
        },
      );
      final bool hasHostApi = root.apis.any((Api api) => api is AstHostApi);
      indent.newln();
      indent.writeScoped('${api.name} ${varNamePrefix}register({String name = defaultInstanceName}) {', '}', () {
        indent.writeln('${varNamePrefix}removeHandle(${varNamePrefix}dartApi, name: name);');
        indent.writeln(
          'final int engineId = PlatformDispatcher.instance.engineId ?? _pigeonNoEngineKey;',
        );
        indent.writeln(
          hasHostApi
              ? 'final int affinityKey = _pigeonEngineAffinity ?? _pigeonNoEngineKey;'
              : 'const int affinityKey = _pigeonNoEngineKey;',
        );
        if (generatorOptions.useJni) {
          indent.writeScoped('if (Platform.isAndroid) {', '}', () {
            indent.writeln(
              'final $_jniBridgePrefix.$jniInterfaceName impl = $_jniBridgePrefix.$jniInterfaceName.implement(this);',
            );
            indent.writeln('final JString jName = name.toJString();');
            indent.writeln(
              'final $_jniBridgePrefix.${api.name}Registrar registrar = $_jniBridgePrefix.${api.name}Registrar();',
            );
            indent.writeScoped('try {', '}', () {
              indent.writeln('registrar.${jniRegister.name}(impl, engineId, affinityKey, jName);');
            }, addTrailingNewline: false);
            // `impl` is only tracked (and later released) once registration
            // succeeds.
            indent.addScoped(' catch (_) {', '}', () {
              indent.writeln('impl.release();');
              indent.writeln('rethrow;');
            }, addTrailingNewline: false);
            indent.addScoped(' finally {', '}', () {
              indent.writeln('registrar.release();');
              indent.writeln('jName.release();');
            });
            indent.writeln(
              '(${varNamePrefix}registeredHandles[name] ??= <(${api.name}, Object)>[]).add((${varNamePrefix}dartApi, impl));',
            );
          });
        }
        if (generatorOptions.useFfi) {
          indent.writeScoped('if (Platform.isIOS || Platform.isMacOS) {', '}', () {
            indent.newln();
            indent.writeln(
              "final ObjCProtocolBuilder builder = ObjCProtocolBuilder(debugName: '${api.name}Bridge');",
            );
            for (final Method method in api.methods) {
              if (generatorOptions.useFfiHybrid) {
                _writeFfiHybridFlutterCallback(indent, api, method, generatorOptions);
                continue;
              }
              final registrationMethod = method.isAsynchronous
                  ? 'implementAsListener'
                  : 'implement';
              indent.writeScoped(
                '$_ffiBridgePrefix.${api.name}Bridge\$Builder.${_getFfiCallbackName(method)}.$registrationMethod(builder, (${_getFfiCallbackArgSignature(method, generatorOptions)}) {',
                '});',
                () {
                  indent.writeScoped('try {', '}', () {
                    final methodCall =
                        '${varNamePrefix}dartApi.${method.name}(${indexMap(method.parameters, (int index, Parameter p) {
                          final _FfiType ffiType = _FfiType.fromTypeDeclaration(p.type);
                          return ffiType.getToDartCall(p.type, varName: _getSafeArgumentName(index, p), forceNullable: true);
                        }).join(', ')})';
                    if (method.isAsynchronous) {
                      indent.writeScoped('$methodCall.then((response) {', '},', () {
                        if (method.returnType.isVoid) {
                          indent.writeln(
                            '$_ffiBridgePrefix.${_getFfiBlockCallExtensionName(method.returnType)}(completionHandler).call();',
                          );
                        } else {
                          final _FfiType ffiReturnType = _FfiType.fromTypeDeclaration(
                            method.returnType,
                          );
                          String toFfiCall;
                          if (!method.returnType.isNullable &&
                              (isPrimitiveType(method.returnType) || method.returnType.isEnum)) {
                            toFfiCall =
                                '_PigeonFfiCodec.writeValue<${ffiReturnType.getFfiName()}>(response)';
                          } else {
                            toFfiCall = ffiReturnType.getToFfiCall(
                              method.returnType,
                              'response',
                              ffiReturnType,
                            );
                          }
                          indent.writeln(
                            '$_ffiBridgePrefix.${_getFfiBlockCallExtensionName(method.returnType)}(completionHandler).call($toFfiCall);',
                          );
                        }
                      });
                      indent.writeScoped('onError: (Object e) {', '});', () {
                        indent.writeln('_reportFfiError(errorOut, e);');
                        if (method.returnType.isVoid) {
                          indent.writeln(
                            '$_ffiBridgePrefix.${_getFfiBlockCallExtensionName(method.returnType)}(completionHandler).call();',
                          );
                        } else {
                          indent.writeln(
                            '$_ffiBridgePrefix.${_getFfiBlockCallExtensionName(method.returnType)}(completionHandler).call(null);',
                          );
                        }
                      });
                      indent.writeln('return;');
                    } else {
                      if (method.returnType.isVoid) {
                        indent.writeln('$methodCall;');
                        indent.writeln('return;');
                      } else {
                        final _FfiType ffiReturnType = _FfiType.fromTypeDeclaration(
                          method.returnType,
                        );
                        indent.writeln(
                          'final ${addGenericTypes(method.returnType)} response = $methodCall;',
                        );
                        String toFfiCall;
                        if (!method.returnType.isNullable &&
                            (isPrimitiveType(method.returnType) || method.returnType.isEnum)) {
                          toFfiCall =
                              '_PigeonFfiCodec.writeValue<${ffiReturnType.getFfiName()}>(response)';
                        } else {
                          toFfiCall = ffiReturnType.getToFfiCall(
                            method.returnType,
                            'response',
                            ffiReturnType,
                          );
                        }
                        indent.writeln('return $toFfiCall;');
                      }
                    }
                  }, addTrailingNewline: false);
                  indent.addScoped(' catch (e) {', '}', () {
                    indent.writeln('_reportFfiError(errorOut, e);');
                    if (method.isAsynchronous) {
                      indent.writeln(
                        '$_ffiBridgePrefix.${_getFfiBlockCallExtensionName(method.returnType)}(completionHandler).call(${method.returnType.isVoid ? '' : 'null'});',
                      );
                    }
                    indent.writeln(
                      'return${(method.isAsynchronous || method.returnType.isVoid) ? '' : ' null'};',
                    );
                  });
                },
              );
            }
            indent.writeln(
              'builder.addProtocol($_ffiBridgePrefix.${api.name}Bridge\$Builder.\$protocol);',
            );
            indent.writeln(
              'final $_ffiBridgePrefix.${api.name}Bridge impl = $_ffiBridgePrefix.${api.name}Bridge.as(builder.build());',
            );
            indent.writeScoped(
              '$_ffiBridgePrefix.${api.name}Registrar.registerInstanceWithApi(',
              ');',
              () {
                indent.writeln('impl,');
                indent.writeln('engineId: engineId,');
                indent.writeln('affinityKey: affinityKey,');
                indent.writeln('name: NSString(name),');
              },
            );
            indent.writeln(
              '(${varNamePrefix}registeredHandles[name] ??= <(${api.name}, Object)>[]).add((${varNamePrefix}dartApi, impl));',
            );
          });
        }
        indent.writeln('return ${varNamePrefix}dartApi;');
      });
      if (hasHostApi) {
        indent.newln();
        indent.writeln("/// Re-sends this isolate's registrations to native code with the current");
        indent.writeln(
          '/// engine affinity, which may have been learned after they were registered.',
        );
        indent.writeln('///');
        indent.writeln('/// Native code updates existing registrations in place.');
        indent.writeScoped('static void ${varNamePrefix}updateEngineAffinity() {', '}', () {
          indent.writeln(
            'final int engineId = PlatformDispatcher.instance.engineId ?? _pigeonNoEngineKey;',
          );
          indent.writeln('final int affinityKey = _pigeonEngineAffinity ?? _pigeonNoEngineKey;');
          indent.writeScoped(
            'for (final MapEntry<String, List<(${api.name}, Object)>> entry in ${varNamePrefix}registeredHandles.entries) {',
            '}',
            () {
              indent.writeScoped(
                'for (final (${api.name} _, Object handle) in entry.value) {',
                '}',
                () {
                  if (generatorOptions.useJni) {
                    indent.writeScoped('if (Platform.isAndroid) {', '}', () {
                      indent.writeln('final JString jName = entry.key.toJString();');
                      indent.writeln(
                        'final $_jniBridgePrefix.${api.name}Registrar registrar = $_jniBridgePrefix.${api.name}Registrar();',
                      );
                      indent.writeScoped('try {', '}', () {
                        indent.writeln(
                          'registrar.${jniRegister.name}(handle as $_jniBridgePrefix.$jniInterfaceName, engineId, affinityKey, jName);',
                        );
                      }, addTrailingNewline: false);
                      indent.addScoped(' finally {', '}', () {
                        indent.writeln('registrar.release();');
                        indent.writeln('jName.release();');
                      });
                    });
                  }
                  if (generatorOptions.useFfi) {
                    indent.writeScoped('if (Platform.isIOS || Platform.isMacOS) {', '}', () {
                      indent.writeScoped(
                        '$_ffiBridgePrefix.${api.name}Registrar.registerInstanceWithApi(',
                        ');',
                        () {
                          indent.writeln('handle as $_ffiBridgePrefix.${api.name}Bridge,');
                          indent.writeln('engineId: engineId,');
                          indent.writeln('affinityKey: affinityKey,');
                          indent.writeln('name: NSString(entry.key),');
                        },
                      );
                    });
                  }
                },
              );
            },
          );
        });
      }

      if (generatorOptions.useJni) {
        final jniNamer = _JniBindingNamer(isInterface: true);
        if (generatorOptions.useJniHybrid) {
          for (final Method method in api.methods) {
            _writeJniHybridFlutterMethod(
              indent,
              method,
              jniNamer.nextApiMethod(method, hybrid: true).name,
            );
          }
        } else {
          for (final Method method
              in root.apis
                  .whereType<AstFlutterApi>()
                  .expand((a) => a.methods)
                  .where((m) => api.methods.contains(m))) {
            indent.newln();
            indent.writeln('@override');
            final _JniType jniReturnType = _JniType.fromTypeDeclaration(method.returnType);
            final String returnType = method.isAsynchronous
                ? 'Future<${method.returnType.isVoid ? 'JObject' : jniReturnType.getJniCallReturnType(true)}>'
                : jniReturnType.getJniCallReturnType(false);
            final String params = _getMethodParameterSignature(
              method.parameters,
              useJni: true,
              isAsynchronous: method.isAsynchronous,
            );
            final String jniMethodName = jniNamer.nextApiMethod(method).name;
            indent.writeScoped('$returnType $jniMethodName($params) {', '}', () {
              final methodCall =
                  '${varNamePrefix}dartApi.${method.name}(${indexMap(method.parameters, (int index, Parameter p) {
                    final _JniType jniType = _JniType.fromTypeDeclaration(p.type);
                    return jniType.getToDartCall(p.type, varName: _getSafeArgumentName(index, p));
                  }).join(', ')})';

              if (method.isAsynchronous) {
                indent.writeScoped('return $methodCall.then((response) {', '});', () {
                  if (method.returnType.isVoid) {
                    indent.writeln('return _PigeonJniCodec._kotlinUnit;');
                  } else {
                    String toJniCall;
                    if (!method.returnType.isNullable && isPrimitiveType(method.returnType)) {
                      toJniCall = '_PigeonJniCodec.writeValue<${jniReturnType.jniName}>(response)';
                    } else {
                      toJniCall = jniReturnType.getToJniCall(
                        method.returnType,
                        'response',
                        jniReturnType,
                      );
                    }
                    indent.writeln('return $toJniCall;');
                  }
                });
              } else if (method.returnType.isVoid) {
                indent.writeln('$methodCall;');
                indent.writeln('return;');
              } else {
                indent.writeln(
                  'final ${addGenericTypes(method.returnType)} response = $methodCall;',
                );
                final String toJniCall = jniReturnType.getToJniCall(
                  method.returnType,
                  'response',
                  jniReturnType,
                );
                indent.writeln('return $toJniCall;');
              }
            });
          }
        }
      }
    });
    indent.newln();
    indent.format('''
${api.name} ${classMemberNamePrefix}register_${api.name}(
\t${api.name} api, {
\tString name = defaultInstanceName,
}) => _${api.name}Registrar(api).${varNamePrefix}register(name: name);

void ${classMemberNamePrefix}unregister_${api.name}(
\t${api.name} api, {
\tString name = defaultInstanceName,
}) => _${api.name}Registrar.${varNamePrefix}unregister(api, name: name);

void ${classMemberNamePrefix}set_up_${api.name}(
\t${api.name}? api, {
\tString name = defaultInstanceName,
}) => _${api.name}Registrar.${varNamePrefix}setUp(api, name: name);
''');
  }

  /// Writes the code for host [Api], [api].
  /// Example:
  /// ```dart
  /// class FooCodec extends StandardMessageCodec {...}
  ///
  /// abstract class Foo {
  ///   static const MessageCodec<Object?> codec = FooCodec();
  ///   int add(int x, int y);
  ///   static void setUp(Foo api, {BinaryMessenger? binaryMessenger}) {...}
  /// }
  /// ```
  @override
  void writeFlutterApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    String Function(Method)? channelNameFunc,
    bool isMockHandler = false,
    required String dartPackageName,
  }) {
    indent.newln();
    if (usesNativeInterop(generatorOptions)) {
      indent.format('''
@internal
${api.name} ${classMemberNamePrefix}register_${api.name}(
\t${api.name} api, {
\tString name = defaultInstanceName,
}) {
\tthrow UnsupportedError(
\t\t'Native Interop is not supported on this platform. Use ${api.name}.setUp instead.',
\t);
}

@internal
void ${classMemberNamePrefix}unregister_${api.name}(
\t${api.name} api, {
\tString name = defaultInstanceName,
}) {
\tthrow UnsupportedError(
\t\t'Native Interop is not supported on this platform. Use ${api.name}.setUp instead.',
\t);
}

@internal
void ${classMemberNamePrefix}set_up_${api.name}(
\t${api.name}? api, {
\tString name = defaultInstanceName,
}) {
\tthrow UnsupportedError(
\t\t'Native Interop is not supported on this platform. Use ${api.name}.setUp instead.',
\t);
}

/// Registers [${api.name}] implementations for Native Interop callers.
final class ${api.name}Registrar {
\t/// Registers [api] under [name] (or the default instance when [name] is
\t/// omitted) and returns [api].
\t///
\t/// The registration is tied to this isolate's engine, so native code looking
\t/// up the instance for that engine receives [api]. Unlike [${api.name}.setUp],
\t/// this does not replace earlier registrations from this isolate.
\t${api.name} register(
\t\t${api.name} api, {
\t\tString name = defaultInstanceName,
\t}) => pigeon_native.${classMemberNamePrefix}register_${api.name}(
\t\tapi,
\t\tname: name,
\t);

\t/// Removes [api], registered from this isolate under [name] (or the default
\t/// instance when [name] is omitted), leaving other registrations in place.
\t///
\t/// Instances are matched by identity. Does nothing if [api] is not registered.
\tvoid unregister(
\t\t${api.name} api, {
\t\tString name = defaultInstanceName,
\t}) => pigeon_native.${classMemberNamePrefix}unregister_${api.name}(
\t\tapi,
\t\tname: name,
\t);
}
''');
      indent.newln();
    }
    addDocumentationComments(indent, api.documentationComments, docCommentSpec);

    indent.write('abstract class ${api.name} ');
    indent.addScoped('{', '}', () {
      if (isMockHandler && api.methods.isNotEmpty) {
        indent.writeln(
          'static TestDefaultBinaryMessengerBinding? get _testBinaryMessengerBinding => TestDefaultBinaryMessengerBinding.instance;',
        );
      }
      indent.writeln(
        'static const MessageCodec<Object?> $pigeonChannelCodec = $_pigeonMessageCodec();',
      );
      indent.newln();
      for (final Method func in api.methods) {
        addDocumentationComments(indent, func.documentationComments, docCommentSpec);

        final bool isAsync = func.isAsynchronous;
        final String returnType = isAsync
            ? 'Future<${addGenericTypes(func.returnType)}>'
            : addGenericTypes(func.returnType);
        final String argSignature = _getMethodParameterSignature(func.parameters);
        indent.writeln('$returnType ${func.name}($argSignature);');
        indent.newln();
      }
      indent.format('''
static void setUp(${api.name}? api, {
\tBinaryMessenger? binaryMessenger,
\tString messageChannelSuffix = '',
}) ''');

      indent.addScoped('{', '}', () {
        if (usesNativeInterop(generatorOptions)) {
          indent.writeScoped('if (!kIsWeb) {', '}', () {
            indent.writeScoped(
              'pigeon_native.${classMemberNamePrefix}set_up_${api.name}(',
              ');',
              () {
                indent.writeln('api,');
                indent.writeln(
                  'name: messageChannelSuffix.isEmpty ? defaultInstanceName : messageChannelSuffix,',
                );
              },
            );
          });
        }
        indent.writeln(
          r"messageChannelSuffix = messageChannelSuffix.isNotEmpty ? '.$messageChannelSuffix' : '';",
        );

        for (final Method func in api.methods) {
          writeFlutterMethodMessageHandler(
            indent,
            name: func.name,
            parameters: func.parameters,
            returnType: func.returnType,
            addSuffixVariable: true,
            channelName: channelNameFunc == null
                ? makeChannelName(api, func, dartPackageName)
                : channelNameFunc(func),
            isMockHandler: isMockHandler,
            isAsynchronous: func.isAsynchronous,
          );
        }
      });
      if (usesNativeInterop(generatorOptions)) {
        indent.newln();
        indent.format('''
/// Registers [api] for Native Interop callers under [name], or the default
/// instance when [name] is omitted or empty, and returns [api].
static ${api.name} implement(${api.name} api, {
\tString name = defaultInstanceName,
}) {
\treturn ${api.name}Registrar().register(
\t\tapi,
\t\tname: name.isEmpty ? defaultInstanceName : name,
\t);
}''');
      }
    });
  }

  @override
  void writeApis(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (usesNativeInterop(generatorOptions)) {
      indent.writeln("const String defaultInstanceName = '$defaultNativeInteropInstanceName';");
    }
    super.writeApis(generatorOptions, root, indent, dartPackageName: dartPackageName);
  }

  void _writeNativeInteropHostApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    final dartApiName = '${api.name}ForNativeInterop';
    final implClassName = '_$dartApiName';
    final jniApiRegistrarName = '$_jniBridgePrefix.${api.name}Registrar';
    final ffiApiRegistrarName = '$_ffiBridgePrefix.${api.name}Setup';
    indent.newln();
    indent.format('''
$dartApiName? ${classMemberNamePrefix}getInstance_${api.name}({
\tString channelName = defaultInstanceName,
}) => $implClassName.getInstance(channelName: channelName);
''');
    indent.newln();
    indent.writeScoped('class $implClassName implements $dartApiName {', '}', () {
      // In Kotlin bytecode for `<Api>Registrar`, `Companion` is a static field
      // renamed first by JNIgen. The instance methods follow in declaration
      // order: `register(api, binding, name)`, `register(api, engine, name)`,
      // the matching `unregister` overloads, and the overridden API methods.
      // The `@JvmStatic` bridge methods of the companion come last.
      final jniNamer = _JniBindingNamer(
        isInterface: false,
        declaredFirst: const <String>['Companion'],
      );
      jniNamer.next('register', parameterCount: 3, returnsVoid: true);
      jniNamer.next('register', parameterCount: 3, returnsVoid: true);
      jniNamer.next('unregister', parameterCount: 3, returnsVoid: true);
      jniNamer.next('unregister', parameterCount: 3, returnsVoid: true);
      final jniApiMembers = <Method, _JniMember>{
        for (final Method method in api.methods)
          method: jniNamer.nextApiMethod(method, hybrid: generatorOptions.useJniHybrid),
      };
      final _JniMember jniResolveInstance = jniNamer.next(
        'pigeonResolveInstance',
        parameterCount: 3,
      );
      final _JniMember jniEngineKeyOf = jniNamer.next('pigeonEngineKeyOf', parameterCount: 1);
      final String ffiResolveInstance = _swiftObjcSelectorFirstPiece(
        'pigeonResolveInstance',
        'engineId',
      );
      final String ffiEngineKeyOf = _swiftObjcSelectorFirstPiece('pigeonEngineKey', 'of');

      final List<String> constructorParams = [];
      final List<String> constructorInitializers = [];
      final List<String> fields = [];
      if (generatorOptions.useJni) {
        constructorParams.add('$jniApiRegistrarName? jniApi');
        constructorInitializers.add('_jniApi = jniApi');
        fields.add('late final $jniApiRegistrarName? _jniApi;');
      }
      if (generatorOptions.useFfi) {
        constructorParams.add('$ffiApiRegistrarName? ffiApi');
        constructorInitializers.add('_ffiApi = ffiApi');
        fields.add('late final $ffiApiRegistrarName? _ffiApi;');
      }

      final constructorSignature = constructorParams.isEmpty
          ? ''
          : '{${constructorParams.join(', ')}}';
      final constructorInitializerList = constructorInitializers.isEmpty
          ? ''
          : ' : ${constructorInitializers.join(', ')}';
      indent.writeln(
        '$implClassName._withRegistrar($constructorSignature)$constructorInitializerList;',
      );

      indent.newln();

      void writeEngineKeys() {
        indent.writeln('final int? engineId = PlatformDispatcher.instance.engineId;');
      }

      // Native registrations are matched to this isolate's engine. When an
      // exact engine key match isn't available (either in a background isolate
      // or because native code registered with a synthetic messenger key), the
      // engine of the first resolved instance is remembered so later lookups
      // stay on the same engine, and Flutter API registrations made before it
      // was known are updated with it. Root isolates ignore another engine's
      // positive exact key on fallback so a miss doesn't hijack their affinity.
      void writeRecordAffinity(String engineKeyOfCall) {
        indent.writeScoped('if (link != null && _pigeonEngineAffinity == null) {', '}', () {
          indent.writeln('final int linkEngineKey = $engineKeyOfCall;');
          indent.writeScoped(
            'if (linkEngineKey != _pigeonNoEngineKey && (engineId == null || linkEngineKey < 0)) {',
            '}',
            () {
              indent.writeln('_pigeonEngineAffinity = linkEngineKey;');
              if (root.apis.any((Api api) => api is AstFlutterApi)) {
                indent.writeln('_pigeonUpdateFlutterApiEngineAffinity();');
              }
            },
          );
        });
      }

      indent.writeln(
        '/// Returns instance of $dartApiName with specified [channelName] if one has been registered.',
      );
      indent.writeln('///');
      indent.writeln(
        "/// Returns the instance registered by this isolate's engine when it is known,",
      );
      indent.writeln('/// and otherwise the most recent registration.');
      indent.writeScoped(
        'static $dartApiName? getInstance({String channelName = defaultInstanceName}) {',
        '}',
        () {
          var isFirst = true;
          if (generatorOptions.useJni) {
            indent.writeScoped('if (Platform.isAndroid) {', '}', () {
              writeEngineKeys();
              indent.writeln('final JString jName = channelName.toJString();');
              indent.writeln('final $jniApiRegistrarName? link;');
              indent.writeScoped('try {', '}', () {
                indent.writeScoped(
                  'link = $jniApiRegistrarName.${jniResolveInstance.name}(',
                  ');',
                  () {
                    indent.writeln('engineId ?? _pigeonNoEngineKey,');
                    indent.writeln('_pigeonEngineAffinity ?? _pigeonNoEngineKey,');
                    indent.writeln('jName,');
                  },
                );
              }, addTrailingNewline: false);
              indent.addScoped(' finally {', '}', () {
                indent.writeln('jName.release();');
              });
              indent.writeScoped('if (link == null) {', '}', () {
                indent.writeln('_throwNoInstanceError(channelName);');
              });
              writeRecordAffinity('$jniApiRegistrarName.${jniEngineKeyOf.name}(link)');
              indent.writeln('return $implClassName._withRegistrar(jniApi: link);');
            }, addTrailingNewline: false);
            isFirst = false;
          }
          if (generatorOptions.useFfi) {
            final elseStr = isFirst ? '' : ' else';
            indent.addScoped('$elseStr if (Platform.isIOS || Platform.isMacOS) {', '}', () {
              writeEngineKeys();
              indent.writeScoped(
                'final $ffiApiRegistrarName? link = $ffiApiRegistrarName.$ffiResolveInstance(',
                ');',
                () {
                  indent.writeln('engineId ?? _pigeonNoEngineKey,');
                  indent.writeln('affinityKey: _pigeonEngineAffinity ?? _pigeonNoEngineKey,');
                  indent.writeln('name: NSString(channelName),');
                },
              );
              indent.writeScoped('if (link == null) {', '}', () {
                indent.writeln('_throwNoInstanceError(channelName);');
              });
              writeRecordAffinity('$ffiApiRegistrarName.$ffiEngineKeyOf(link)');
              indent.writeln('return $implClassName._withRegistrar(ffiApi: link);');
            }, addTrailingNewline: false);
            isFirst = false;
          }
          if (!isFirst) {
            indent.addScoped(' else {', '}', () {
              indent.writeln(
                "throw UnsupportedError('Native Interop is not supported on this platform. Use ${api.name} instead.');",
              );
            });
          } else {
            indent.writeln(
              "throw UnsupportedError('Native Interop is not supported on this platform. Use ${api.name} instead.');",
            );
          }
        },
      );
      indent.newln();

      fields.forEach(indent.writeln);

      indent.newln();

      for (final Method method in api.methods) {
        final _JniMember jniMember = jniApiMembers[method]!;
        if (method.isStream) {
          _writeNativeInteropHostStreamMethod(generatorOptions, indent, method, jniMember);
          continue;
        }
        indent.writeln('@override');
        indent.writeScoped(
          '${method.isAsynchronous ? 'Future<' : ''}${addGenericTypes(method.returnType)}${method.isAsynchronous ? '>' : ''} ${method.name}(${_getMethodParameterSignature(method.parameters)}) ${method.isAsynchronous ? 'async ' : ''}{',
          '}',
          () {
            void writeBody() {
              var isFirstBranch = true;
              if (generatorOptions.useJni) {
                indent.writeScoped('if (_jniApi != null) {', '}', () {
                  if (generatorOptions.useJniHybrid) {
                    _writeJniHybridHostCall(indent, method, jniMember);
                    return;
                  }
                  final _JniType returnType = _JniType.fromTypeDeclaration(method.returnType);
                  const resultVar = '${varNamePrefix}res';
                  const dartResultVar = '${varNamePrefix}dartTypeRes';
                  final String methodCallReturnString = switch (jniMember.kind) {
                    _JniMemberKind.setter => '',
                    _JniMemberKind.getter =>
                      (!returnType.nonNullableNeedsUnwrapping && !method.returnType.isNullable)
                          ? 'return '
                          : 'final ${returnType.getJniCallReturnType(false)} $resultVar = ',
                    _JniMemberKind.method =>
                      returnType.type.baseName == 'void' && method.isAsynchronous
                          ? ''
                          : (!returnType.nonNullableNeedsUnwrapping &&
                                !method.returnType.isNullable &&
                                !method.isAsynchronous)
                          ? 'return '
                          : 'final ${returnType.getJniCallReturnType(method.isAsynchronous)} $resultVar = ',
                  };
                  final String jniAccess = jniMember.access(
                    '_jniApi',
                    _getJniMethodCallArguments(method.parameters),
                  );

                  indent.writeln(
                    '$methodCallReturnString${method.isAsynchronous ? 'await ' : ''}$jniAccess;',
                  );
                  if ((method.returnType.isNullable ||
                          method.isAsynchronous ||
                          returnType.nonNullableNeedsUnwrapping) &&
                      returnType.type.baseName != 'void') {
                    indent.writeln(
                      'final ${returnType.getDartReturnType(method.isAsynchronous)} $dartResultVar = ${returnType.getToDartCall(method.returnType, varName: resultVar, forceConversion: method.isAsynchronous)};',
                    );
                    indent.writeln('return $dartResultVar;');
                  }
                }, addTrailingNewline: false);
                isFirstBranch = false;
              }
              if (generatorOptions.useFfi) {
                final elseStr = isFirstBranch ? '' : ' else';
                indent.addScoped('$elseStr if (_ffiApi != null) {', '}', () {
                  if (generatorOptions.useFfiHybrid) {
                    _writeFfiHybridHostCall(indent, method, generatorOptions);
                    return;
                  }
                  const errorVar = '${varNamePrefix}error';
                  const resultVar = '${varNamePrefix}res';
                  const dartResultVar = '${varNamePrefix}dartTypeRes';
                  const completerVar = '${varNamePrefix}completer';
                  final _FfiType returnType = _FfiType.fromTypeDeclaration(method.returnType);
                  final methodCallReturnString = returnType.type.isVoid || method.isAsynchronous
                      ? ''
                      : 'final ${returnType.getFfiCallReturnType(forceNullable: true)} $resultVar = ';
                  indent.writeln(
                    'final $errorVar = $_ffiBridgePrefix.${generatorOptions.ffiErrorClassName}();',
                  );
                  final forceRes =
                      !returnType.type.isNullable &&
                          (isPrimitiveType(returnType.type) || returnType.type.baseName == 'String')
                      ? '!'
                      : '';
                  if (method.isAsynchronous) {
                    indent.format('''
final Completer<${method.returnType.getFullName()}> $completerVar = Completer<${method.returnType.getFullName()}>();
_ffiApi.${_getFfiMethodCallName(method)}(
  ${method.parameters.isEmpty ? '' : '${_getFfiMethodCallArguments(method.parameters)},\nwrappedError: '}$errorVar,
  completionHandler: $_ffiBridgePrefix.ObjCBlock_ffiVoid${method.returnType.isVoid ? '' : '_${returnType.getFfiCallReturnType(withPrefix: false, asyncBlockMethod: true).replaceAll('?', '')}'}.listener(
    (${method.returnType.isVoid ? '' : '${returnType.getFfiCallReturnType(forceNullable: true)} $resultVar'}) {
      if ($errorVar.code != null) {
        $completerVar.completeError(_wrapFfiError($errorVar));
      } else {
        $completerVar.complete(${method.returnType.isVoid ? '' : returnType.getToDartCall(method.returnType, varName: '$resultVar$forceRes', forceConversion: true)});
      }
    },
  ),
);
return ${generatorOptions.useJni ? 'await ' : ''}$completerVar.future;
''');
                  } else {
                    indent.writeln(
                      '$methodCallReturnString _ffiApi.${_getFfiMethodCallName(method)}(${_getFfiMethodCallArguments(method.parameters)}${method.parameters.isEmpty ? '' : ', wrappedError: '}$errorVar);',
                    );
                    indent.writeln('_throwIfFfiError($errorVar);');
                    if (!returnType.type.isVoid) {
                      indent.writeln(
                        'final ${returnType.getDartReturnType(method.isAsynchronous)} $dartResultVar = ${returnType.getToDartCall(method.returnType, varName: '$resultVar$forceRes')};',
                      );
                      indent.writeln('return $dartResultVar;');
                    } else {
                      indent.writeln('return;');
                    }
                  }
                }, addTrailingNewline: false);
                isFirstBranch = false;
              }
              indent.addScoped(' else {', '}', () {
                indent.writeln("throw Exception('No JNI or FFI api available');");
              });
            }

            if (generatorOptions.useJni) {
              indent.writeScoped('try {', '}', writeBody, addTrailingNewline: false);
              indent.addScoped(' on JThrowable catch (e) {', '}', () {
                indent.writeln('throw _wrapJniException(e);');
              });
            } else {
              writeBody();
            }
          },
        );
        indent.newln();
      }
    });
  }

  /// Writes the native interop implementation of a streaming host API [method].
  void _writeNativeInteropHostStreamMethod(
    InternalDartOptions generatorOptions,
    Indent indent,
    Method method,
    _JniMember jniMember,
  ) {
    final String returnTypeString = addGenericTypes(method.returnType);
    final String eventCast = _castValue('event', method.returnType);
    final String jniPrefix = generatorOptions.jniFileSpecificClassNameComponent ?? _classNamePrefix;
    final NativeInteropStreamPayloadKind payloadKind = nativeInteropStreamPayloadKind(
      method.returnType,
    );
    final bool isNullable = method.returnType.isNullable;
    indent.writeln('@override');
    indent.writeScoped(
      'Stream<$returnTypeString> ${method.name}(${_getMethodParameterSignature(method.parameters)}) {',
      '}',
      () {
        var isFirstBranch = true;
        if (generatorOptions.useJni) {
          final jniCallbackInterface =
              '$_jniBridgePrefix.$jniPrefix${payloadKind.jniCallbackInterfaceSuffix}';
          final String jniCallbackClass = payloadKind.dartCallbackClassName;
          final String jniWireType = payloadKind.dartJniWireType;
          final String jniDecodeExpr = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 ||
            NativeInteropStreamPayloadKind.float64 ||
            NativeInteropStreamPayloadKind.boolean => '($jniWireType value) => value',
            NativeInteropStreamPayloadKind.string =>
              '(JString? value) => value${isNullable ? '?' : '!'}.toDartString(releaseOriginal: true)',
            NativeInteropStreamPayloadKind.bytes =>
              '(JByteArray? value) => _jByteArrayToDart(value, release: true)${isNullable ? '' : '!'}',
            NativeInteropStreamPayloadKind.encoded =>
              '(JByteArray value) { final Object? event = _PigeonJniBuffers.decode(value); return $eventCast; }',
          };
          final String? jniReleaseDropped = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 ||
            NativeInteropStreamPayloadKind.float64 ||
            NativeInteropStreamPayloadKind.boolean => null,
            NativeInteropStreamPayloadKind.string => '(JString? value) => value?.release()',
            NativeInteropStreamPayloadKind.bytes => '(JByteArray? value) => value?.release()',
            NativeInteropStreamPayloadKind.encoded => '(JByteArray value) => value.release()',
          };
          indent.writeScoped('if (_jniApi != null) {', '}', () {
            indent.writeScoped(
              'return _pigeonJniStream<$returnTypeString, $jniCallbackInterface, $jniWireType>(',
              ');',
              () {
                indent.writeScoped('createCallback: (onData, onError, onDone) {', '},', () {
                  indent.writeScoped('return $jniCallbackInterface.implement(', ');', () {
                    indent.writeScoped('$jniCallbackClass(', '),', () {
                      indent.writeln('onDataCallback: onData,');
                      indent.writeln('onErrorCallback: onError,');
                      indent.writeln('onDoneCallback: onDone,');
                    });
                  });
                });
                indent.writeScoped(
                  'start: ($jniCallbackInterface ${varNamePrefix}callback) {',
                  '},',
                  () {
                    if (generatorOptions.useJniHybrid) {
                      final (:List<String> callArguments, :List<(String, bool)> temporaries) =
                          _writeJniHybridHostArguments(indent, method.parameters);
                      callArguments.add('${varNamePrefix}callback');
                      final String call = jniMember.access('_jniApi', callArguments.join(', '));
                      _writeWithJniTemporaries(indent, temporaries, () {
                        indent.writeln('return $call;');
                      });
                    } else {
                      final String baseArgs = _getJniMethodCallArguments(method.parameters);
                      final allArgs = baseArgs.isEmpty
                          ? '${varNamePrefix}callback'
                          : '$baseArgs, ${varNamePrefix}callback';
                      indent.writeln('return ${jniMember.access('_jniApi', allArgs)};');
                    }
                  },
                );
                indent.writeln('decodeEvent: $jniDecodeExpr,');
                if (jniReleaseDropped != null) {
                  indent.writeln('releaseDropped: $jniReleaseDropped,');
                }
              },
            );
          }, addTrailingNewline: false);
          isFirstBranch = false;
        }
        if (generatorOptions.useFfi) {
          final String ffiNativeFnType = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 => 'Void Function(Int64)',
            NativeInteropStreamPayloadKind.float64 => 'Void Function(Double)',
            NativeInteropStreamPayloadKind.boolean => 'Void Function(Bool)',
            NativeInteropStreamPayloadKind.string => 'Void Function(NSString?)',
            NativeInteropStreamPayloadKind.bytes ||
            NativeInteropStreamPayloadKind.encoded => 'Void Function(NSData?)',
          };
          final String ffiWireType = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 => 'int',
            NativeInteropStreamPayloadKind.float64 => 'double',
            NativeInteropStreamPayloadKind.boolean => 'bool',
            NativeInteropStreamPayloadKind.string => 'NSString?',
            NativeInteropStreamPayloadKind.bytes ||
            NativeInteropStreamPayloadKind.encoded => 'NSData?',
          };
          final String ffiBlockClass = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 => 'ObjCBlock_ffiVoid_Int64',
            NativeInteropStreamPayloadKind.float64 => 'ObjCBlock_ffiVoid_ffiDouble',
            NativeInteropStreamPayloadKind.boolean => 'ObjCBlock_ffiVoid_bool',
            NativeInteropStreamPayloadKind.string => 'ObjCBlock_ffiVoid_NSString',
            NativeInteropStreamPayloadKind.bytes ||
            NativeInteropStreamPayloadKind.encoded => 'ObjCBlock_ffiVoid_NSData',
          };
          final String ffiDecodeExpr = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 ||
            NativeInteropStreamPayloadKind.float64 ||
            NativeInteropStreamPayloadKind.boolean => '($ffiWireType value) => value',
            NativeInteropStreamPayloadKind.string =>
              '(NSString? value) => value${isNullable ? '?' : '!'}.toDartString()',
            NativeInteropStreamPayloadKind.bytes =>
              '(NSData? value) => _PigeonFfiBuffers.toUint8List(value)${isNullable ? '' : '!'}',
            NativeInteropStreamPayloadKind.encoded =>
              '(NSData? value) { final Object? event = _PigeonFfiBuffers.decode(value); return $eventCast; }',
          };
          void writeFfiBody() {
            const errorVar = '${varNamePrefix}error';
            const onDataVar = '${varNamePrefix}onData';
            const onErrorVar = '${varNamePrefix}onError';
            const onDoneVar = '${varNamePrefix}onDone';
            indent.writeScoped(
              'return _pigeonFfiStream<$returnTypeString, $ffiNativeFnType, $ffiWireType>(',
              ');',
              () {
                indent.writeln('createOnData: $_ffiBridgePrefix.$ffiBlockClass.listener,');
                indent.writeScoped(
                  'start: ($onDataVar, $onErrorVar, $onDoneVar, $errorVar) {',
                  '},',
                  () {
                    final List<(String, String)> arguments;
                    if (generatorOptions.useFfiHybrid) {
                      arguments = _writeFfiHybridHostArguments(indent, method.parameters);
                    } else {
                      arguments = <(String, String)>[];
                      for (final Parameter parameter in method.parameters) {
                        final _FfiType ffiType = _FfiType.fromTypeDeclaration(parameter.type);
                        final paramExpr =
                            '${parameter.name}${(parameter.type.isEnum && !parameter.type.isNullable) ? '.index' : ''}';
                        arguments.add((
                          parameter.name,
                          ffiType.getToFfiCall(parameter.type, paramExpr, ffiType),
                        ));
                      }
                    }
                    arguments.addAll(const <(String, String)>[
                      ('pigeonOnData', onDataVar),
                      ('pigeonOnError', onErrorVar),
                      ('pigeonOnDone', onDoneVar),
                      ('wrappedError', errorVar),
                    ]);
                    final String methodCallName = _swiftObjcSelectorFirstPiece(
                      method.name,
                      arguments.first.$1,
                    );
                    final values = <String>[
                      for (final (int index, (String label, String value)) in arguments.indexed)
                        if (index == 0) value else '$label: $value',
                    ];
                    indent.writeln('return _ffiApi.$methodCallName(${values.join(', ')});');
                  },
                );
                indent.writeln('decodeEvent: $ffiDecodeExpr,');
              },
            );
          }

          if (isFirstBranch) {
            indent.writeScoped(
              'if (_ffiApi != null) {',
              '}',
              writeFfiBody,
              addTrailingNewline: false,
            );
          } else {
            indent.addScoped(
              ' else if (_ffiApi != null) {',
              '}',
              writeFfiBody,
              addTrailingNewline: false,
            );
          }
          isFirstBranch = false;
        }
        indent.addScoped('${isFirstBranch ? '' : ' else '}{', '}', () {
          indent.writeln("throw UnsupportedError('Platform not supported for Native Interop.');");
        });
      },
    );
  }

  /// Emits hybrid JNI argument locals for [parameters] and returns the
  /// argument expressions and JNI temporaries to release after the call.
  ({List<String> callArguments, List<(String, bool)> temporaries}) _writeJniHybridHostArguments(
    Indent indent,
    List<Parameter> parameters,
  ) {
    const String argsVar = nativeInteropArgsParameterName;
    final temporaries = <(String, bool)>[];
    final callArguments = <String>[];
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(parameters);
    if (encodedParameters.isNotEmpty) {
      indent.writeln(
        'final JByteArray $argsVar = _PigeonJniBuffers.encode(<Object?>[${encodedParameters.map((Parameter p) => p.name).join(', ')}]);',
      );
      temporaries.add((argsVar, false));
    }
    for (final parameter in parameters) {
      final TypeDeclaration type = parameter.type;
      if (!isNativeInteropDirectType(type)) {
        continue;
      }
      if (type.isEnum) {
        callArguments.add(
          type.isNullable
              ? '${parameter.name}?.index ?? $nativeInteropNullEnumIndex'
              : '${parameter.name}.index',
        );
      } else if (isPrimitiveType(type) && !type.isNullable) {
        callArguments.add(parameter.name);
      } else {
        final _JniType jniType = _JniType.fromTypeDeclaration(type);
        final local = '${varNamePrefix}arg_${parameter.name}';
        indent.writeln(
          'final ${jniType.getJniCallReturnType(true)} $local = ${_dartToJniDirect(parameter.name, type)};',
        );
        temporaries.add((local, type.isNullable));
        callArguments.add(local);
      }
    }
    if (encodedParameters.isNotEmpty) {
      callArguments.add(argsVar);
    }
    return (callArguments: callArguments, temporaries: temporaries);
  }

  /// Emits [writeBody], wrapping it in `try`/`finally` to release [temporaries]
  /// if any were allocated.
  void _writeWithJniTemporaries(
    Indent indent,
    List<(String, bool)> temporaries,
    void Function() writeBody,
  ) {
    if (temporaries.isEmpty) {
      writeBody();
      return;
    }
    indent.writeScoped('try {', '}', writeBody, addTrailingNewline: false);
    indent.addScoped(' finally {', '}', () {
      for (final (String name, bool isNullable) in temporaries) {
        indent.writeln('$name${isNullable ? '?' : ''}.release();');
      }
    });
  }

  /// Emits hybrid FFI argument encoding for [parameters] and returns the
  /// `(label, expr)` pairs for the Objective-C call.
  List<(String, String)> _writeFfiHybridHostArguments(Indent indent, List<Parameter> parameters) {
    const String argsVar = nativeInteropArgsParameterName;
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(parameters);
    if (encodedParameters.isNotEmpty) {
      indent.writeln(
        'final NSData $argsVar = _PigeonFfiBuffers.encode(<Object?>[${encodedParameters.map((Parameter p) => p.name).join(', ')}]);',
      );
    }
    return <(String, String)>[
      for (final Parameter parameter in parameters)
        if (isNativeInteropDirectType(parameter.type))
          (parameter.name, _dartToFfiDirect(parameter.name, parameter.type)),
      if (encodedParameters.isNotEmpty) (argsVar, argsVar),
    ];
  }

  /// Writes the body of the JNI branch of a host API [method] for the hybrid
  /// transport.
  void _writeJniHybridHostCall(Indent indent, Method method, _JniMember jniMember) {
    const resultVar = '${varNamePrefix}res';
    final (:List<String> callArguments, :List<(String, bool)> temporaries) =
        _writeJniHybridHostArguments(indent, method.parameters);
    final await = method.isAsynchronous ? 'await ' : '';
    final call = '$await${jniMember.access('_jniApi', callArguments.join(', '))}';

    void writeCallAndReturn() {
      final TypeDeclaration returnType = method.returnType;
      if (returnType.isVoid) {
        indent.writeln('$call;');
        indent.writeln('return;');
      } else if (nativeInteropReturnsBuffer(returnType)) {
        indent.writeln('final JByteArray? $resultVar = $call;');
        indent.writeln('return ${_castValue('_PigeonJniBuffers.decode($resultVar)', returnType)};');
      } else if (returnType.isEnum) {
        final index = method.isAsynchronous ? '($call).toDartInt(releaseOriginal: true)' : call;
        indent.writeln('final int $resultVar = $index;');
        indent.writeln('return ${_enumFromIndex(resultVar, returnType)};');
      } else {
        final _JniType jniReturnType = _JniType.fromTypeDeclaration(returnType);
        if (!method.isAsynchronous && isPrimitiveType(returnType) && !returnType.isNullable) {
          indent.writeln('return $call;');
        } else {
          indent.writeln(
            'final ${jniReturnType.getJniCallReturnType(method.isAsynchronous)} $resultVar = $call;',
          );
          indent.writeln(
            'return ${jniReturnType.getToDartCall(returnType, varName: resultVar, forceConversion: method.isAsynchronous)};',
          );
        }
      }
    }

    _writeWithJniTemporaries(indent, temporaries, writeCallAndReturn);
  }

  /// Writes the Dart implementation of the hybrid transport bridge method
  /// for the Flutter API [method], which Kotlin calls through JNI.
  void _writeJniHybridFlutterMethod(Indent indent, Method method, String jniMethodName) {
    const decodedArgsVar = '${varNamePrefix}decodedArgs';
    final TypeDeclaration returnType = method.returnType;
    final String entryReturnType;
    if (method.isAsynchronous) {
      if (returnType.isVoid) {
        entryReturnType = 'Future<JObject>';
      } else if (nativeInteropReturnsBuffer(returnType)) {
        entryReturnType = 'Future<JByteArray?>';
      } else if (returnType.isEnum) {
        entryReturnType = 'Future<JLong>';
      } else {
        entryReturnType =
            'Future<${_JniType.fromTypeDeclaration(returnType).getJniCallReturnType(true)}>';
      }
    } else {
      if (returnType.isVoid) {
        entryReturnType = 'void';
      } else if (nativeInteropReturnsBuffer(returnType)) {
        entryReturnType = 'JByteArray?';
      } else if (returnType.isEnum) {
        entryReturnType = 'int';
      } else {
        entryReturnType = _JniType.fromTypeDeclaration(returnType).getJniCallReturnType(false);
      }
    }
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(method.parameters);
    final parameters = <String>[
      for (final (int index, Parameter parameter) in method.parameters.indexed)
        if (isNativeInteropDirectType(parameter.type))
          '${parameter.type.isEnum ? 'int' : _JniType.fromTypeDeclaration(parameter.type).getJniCallReturnType(false, isParameter: true, isAsynchronous: method.isAsynchronous)} ${_getSafeArgumentName(index, parameter)}',
      if (encodedParameters.isNotEmpty) 'JByteArray $nativeInteropArgsParameterName',
    ];
    indent.newln();
    indent.writeln('@override');
    indent.writeScoped('$entryReturnType $jniMethodName(${parameters.join(', ')}) {', '}', () {
      var encodedIndex = 0;
      final arguments = <String>[];
      for (final (int index, Parameter parameter) in method.parameters.indexed) {
        final String argName = _getSafeArgumentName(index, parameter);
        if (!isNativeInteropDirectType(parameter.type)) {
          arguments.add(_castValue('$decodedArgsVar[${encodedIndex++}]', parameter.type));
        } else if (parameter.type.isEnum) {
          arguments.add(_enumFromIndex(argName, parameter.type));
        } else if (encodedParameters.isNotEmpty &&
            (parameter.type.isNullable || !isPrimitiveType(parameter.type))) {
          final convertedVar = '${varNamePrefix}arg_${parameter.name}';
          final String toDart = _JniType.fromTypeDeclaration(
            parameter.type,
          ).getToDartCall(parameter.type, varName: argName);
          indent.writeln('final ${addGenericTypes(parameter.type)} $convertedVar = $toDart;');
          arguments.add(convertedVar);
        } else {
          arguments.add(
            _JniType.fromTypeDeclaration(
              parameter.type,
            ).getToDartCall(parameter.type, varName: argName),
          );
        }
      }
      if (encodedParameters.isNotEmpty) {
        indent.writeln(
          'final List<Object?> $decodedArgsVar = _PigeonJniBuffers.decode($nativeInteropArgsParameterName)! as List<Object?>;',
        );
      }
      final methodCall = '${varNamePrefix}dartApi.${method.name}(${arguments.join(', ')})';

      String toEntryReturn(String value) {
        if (nativeInteropReturnsBuffer(returnType)) {
          return '_PigeonJniBuffers.encodeOrNull($value)';
        }
        if (returnType.isEnum) {
          final index = returnType.isNullable
              ? '$value?.index ?? $nativeInteropNullEnumIndex'
              : '$value.index';
          return method.isAsynchronous ? 'JLong($index)' : index;
        }
        final _JniType jniReturnType = _JniType.fromTypeDeclaration(returnType);
        if (isPrimitiveType(returnType) && !returnType.isNullable) {
          return method.isAsynchronous
              ? '_PigeonJniCodec.writeValue<${jniReturnType.jniName}>($value)'
              : value;
        }
        return jniReturnType.getToJniCall(returnType, value, jniReturnType);
      }

      if (method.isAsynchronous) {
        indent.writeScoped('return $methodCall.then((response) {', '});', () {
          if (returnType.isVoid) {
            indent.writeln('return _PigeonJniCodec._kotlinUnit;');
          } else {
            indent.writeln('return ${toEntryReturn('response')};');
          }
        });
      } else if (returnType.isVoid) {
        indent.writeln('$methodCall;');
      } else {
        indent.writeln('final ${addGenericTypes(returnType)} response = $methodCall;');
        indent.writeln('return ${toEntryReturn('response')};');
      }
    });
  }

  /// Writes the body of the FFI branch of a host API [method] for the hybrid
  /// transport.
  void _writeFfiHybridHostCall(Indent indent, Method method, InternalDartOptions generatorOptions) {
    const errorVar = '${varNamePrefix}error';
    const resultVar = '${varNamePrefix}res';
    const completerVar = '${varNamePrefix}completer';
    indent.writeln('final $errorVar = $_ffiBridgePrefix.${generatorOptions.ffiErrorClassName}();');
    final arguments = <(String, String)>[
      ..._writeFfiHybridHostArguments(indent, method.parameters),
      ('wrappedError', errorVar),
    ];
    final String methodCallName = _swiftObjcSelectorFirstPiece(method.name, arguments.first.$1);
    final String returnObjCType = _ffiHybridReturnType(method.returnType);
    String callWith({String? completionHandler, bool close = true}) {
      final values = <String>[
        for (final (int index, (String label, String value)) in arguments.indexed)
          if (index == 0) value else '$label: $value',
        if (completionHandler != null) 'completionHandler: $completionHandler',
      ];
      return '_ffiApi.$methodCallName(${values.join(', ')}${close ? ')' : ''}';
    }

    String toDart(String value) => nativeInteropReturnsBuffer(method.returnType)
        ? _castValue('_PigeonFfiBuffers.decode($value)', method.returnType)
        : _ffiDirectReturnToDart(value, method.returnType);

    if (method.isAsynchronous) {
      final blockName = method.returnType.isVoid
          ? 'ObjCBlock_ffiVoid'
          : 'ObjCBlock_ffiVoid_${returnObjCType.replaceAll('?', '')}';
      final resultParameter = method.returnType.isVoid ? '' : '$returnObjCType $resultVar';
      final String completion = method.returnType.isVoid ? '' : toDart(resultVar);
      indent.writeln(
        'final Completer<${addGenericTypes(method.returnType)}> $completerVar = Completer<${addGenericTypes(method.returnType)}>();',
      );
      indent.writeScoped(
        callWith(
          completionHandler: '$_ffiBridgePrefix.$blockName.listener(($resultParameter) {',
          close: false,
        ),
        '}));',
        () {
          indent.writeScoped('if ($errorVar.code != null) {', '}', () {
            indent.writeln('$completerVar.completeError(_wrapFfiError($errorVar));');
          }, addTrailingNewline: false);
          indent.addScoped(' else {', '}', () {
            indent.writeln('$completerVar.complete($completion);');
          });
        },
      );
      indent.writeln('return ${generatorOptions.useJni ? 'await ' : ''}$completerVar.future;');
      return;
    }
    if (method.returnType.isVoid) {
      indent.writeln('${callWith()};');
      indent.writeln('_throwIfFfiError($errorVar);');
      indent.writeln('return;');
      return;
    }
    indent.writeln('final $returnObjCType $resultVar = ${callWith()};');
    indent.writeln('_throwIfFfiError($errorVar);');
    indent.writeln('return ${toDart(resultVar)};');
  }

  /// Writes the Dart implementation of the hybrid transport bridge method for
  /// the Flutter API [method], which Swift calls through FFI.
  void _writeFfiHybridFlutterCallback(
    Indent indent,
    AstFlutterApi api,
    Method method,
    InternalDartOptions generatorOptions,
  ) {
    const decodedArgsVar = '${varNamePrefix}decodedArgs';
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(method.parameters);
    final labels = <String>[
      for (final Parameter parameter in method.parameters)
        if (isNativeInteropDirectType(parameter.type)) parameter.name,
      if (encodedParameters.isNotEmpty) nativeInteropArgsParameterName,
      'error',
      if (method.isAsynchronous) 'completionHandler',
    ];
    final builderMember =
        '${_swiftObjcSelectorFirstPiece(method.name, labels.first)}_${labels.skip(1).map((String label) => '${label}_').join()}';
    final String returnObjCType = _ffiHybridReturnType(method.returnType);
    final parameters = <String>[
      for (final (int index, Parameter parameter) in method.parameters.indexed)
        if (isNativeInteropDirectType(parameter.type))
          '${_ffiHybridParameterType(parameter.type)} ${_getSafeArgumentName(index, parameter)}',
      if (encodedParameters.isNotEmpty) 'NSData $nativeInteropArgsParameterName',
      '$_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} errorOut',
      if (method.isAsynchronous)
        'ObjCBlock<Void Function(${method.returnType.isVoid ? '' : returnObjCType})> completionHandler',
    ];
    final completionExtension = method.returnType.isVoid
        ? r'ObjCBlock_ffiVoid$CallExtension'
        : 'ObjCBlock_ffiVoid_${returnObjCType.replaceAll('?', '')}\$CallExtension';
    String complete(String value) =>
        '$_ffiBridgePrefix.$completionExtension(completionHandler).call($value);';
    final registrationMethod = method.isAsynchronous ? 'implementAsListener' : 'implement';
    final failureReturn = method.isAsynchronous || method.returnType.isVoid
        ? 'return;'
        : 'return null;';

    indent.writeScoped(
      '$_ffiBridgePrefix.${api.name}Bridge\$Builder.$builderMember.$registrationMethod(builder, (${parameters.join(', ')}) {',
      '});',
      () {
        indent.writeScoped('try {', '}', () {
          if (encodedParameters.isNotEmpty) {
            indent.writeln(
              'final List<Object?> $decodedArgsVar = _PigeonFfiBuffers.decode($nativeInteropArgsParameterName)! as List<Object?>;',
            );
          }
          var encodedIndex = 0;
          final arguments = <String>[
            for (final (int index, Parameter parameter) in method.parameters.indexed)
              if (isNativeInteropDirectType(parameter.type))
                _ffiDirectParameterToDart(_getSafeArgumentName(index, parameter), parameter.type)
              else
                _castValue('$decodedArgsVar[${encodedIndex++}]', parameter.type),
          ];
          final methodCall = '${varNamePrefix}dartApi.${method.name}(${arguments.join(', ')})';
          String toObjC(String value) => nativeInteropReturnsBuffer(method.returnType)
              ? '_PigeonFfiBuffers.encodeOrNull($value)'
              : _dartToFfiDirectReturn(value, method.returnType);
          if (method.isAsynchronous) {
            indent.writeScoped('$methodCall.then((response) {', '},', () {
              indent.writeln(complete(method.returnType.isVoid ? '' : toObjC('response')));
            });
            indent.writeScoped('onError: (Object e) {', '});', () {
              indent.writeln('_reportFfiError(errorOut, e);');
              indent.writeln(complete(method.returnType.isVoid ? '' : 'null'));
            });
            indent.writeln('return;');
          } else if (method.returnType.isVoid) {
            indent.writeln('$methodCall;');
            indent.writeln('return;');
          } else {
            indent.writeln('final ${addGenericTypes(method.returnType)} response = $methodCall;');
            indent.writeln('return ${toObjC('response')};');
          }
        }, addTrailingNewline: false);
        indent.addScoped(' catch (e) {', '}', () {
          indent.writeln('_reportFfiError(errorOut, e);');
          if (method.isAsynchronous) {
            indent.writeln(complete(method.returnType.isVoid ? '' : 'null'));
          }
          indent.writeln(failureReturn);
        });
      },
    );
  }

  String _getFfiMethodCallName(Method method) {
    return _swiftObjcSelectorFirstPiece(
      method.name,
      method.parameters.isNotEmpty ? method.parameters.first.name : 'wrappedError',
    );
  }

  String _getJniMethodCallArguments(Iterable<Parameter> parameters) {
    return parameters
        .map((Parameter parameter) {
          final _JniType jniType = _JniType.fromTypeDeclaration(parameter.type);
          return jniType.getToJniCall(parameter.type, parameter.name, jniType);
        })
        .join(', ');
  }

  String _getFfiCallbackName(Method method) {
    if (method.parameters.isEmpty) {
      return '${_swiftObjcSelectorFirstPiece(method.name, 'error')}_${method.isAsynchronous ? 'completionHandler_' : ''}';
    }
    String name = _swiftObjcSelectorFirstPiece(method.name, method.parameters.first.name);
    for (final Parameter parameter in method.parameters.skip(1)) {
      name += '_${parameter.name}';
    }
    final errorSuffix = method.isAsynchronous ? '_error_completionHandler_' : '_error_';
    return '$name$errorSuffix';
  }

  String _getFfiCallbackArgSignature(Method method, InternalDartOptions generatorOptions) {
    final List<String> args = [];
    for (final (int index, Parameter parameter) in method.parameters.indexed) {
      final _FfiType ffiType = _FfiType.fromTypeDeclaration(parameter.type);
      final String type = ffiType.getFfiCallReturnType(forceNullable: true);
      args.add('$type ${_getSafeArgumentName(index, parameter)}');
    }
    args.add('$_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} errorOut');
    if (method.isAsynchronous) {
      final _FfiType ffiReturnType = _FfiType.fromTypeDeclaration(method.returnType);
      final String returnType = ffiReturnType.getFfiCallReturnType(forceNullable: true);
      args.add(
        'ObjCBlock<Void Function(${method.returnType.isVoid ? '' : returnType})> completionHandler',
      );
    }
    return args.join(', ');
  }

  void _writeErrorHelpers(Indent indent, InternalDartOptions generatorOptions) {
    if (generatorOptions.useFfi) {
      indent.format('''
  void _throwIfFfiError($_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} error) {
    if (error.code != null) {
      throw _wrapFfiError(error);
    }
  }

  PlatformException _wrapFfiError($_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} error) =>
      PlatformException(
        code: error.code!.toDartString(),
        message: error.message?.toDartString(),
        details: NSString.isA(error.details)
            ? error.details!.toDartString()
            : error.details,
      );

  void _reportFfiError($_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} errorOut, Object e) {
    if (e is PlatformException) {
      errorOut.code = NSString(e.code);
      errorOut.message = NSString(e.message ?? '');
      errorOut.details = NSString((e.details ?? '').toString());
    } else {
      errorOut.code = NSString('error');
      errorOut.message = NSString(e.toString());
      errorOut.details = null;
    }
  }
''');
    }
    if (generatorOptions.useJni) {
      // The hybrid transport's entry points encode error details with the
      // codec before they cross.
      final details = generatorOptions.useJniHybrid
          ? '_PigeonJniBuffers.decode(pigeonError.details as JByteArray?)'
          : 'pigeonError.details?.isA<JString>(JString.type) ?? false\n'
                '            ? pigeonError.details!.as(JString.type).toDartString()\n'
                '            : pigeonError.details';
      indent.format('''
  PlatformException _wrapJniException(JThrowable e) {
    if (e.isA<$_jniBridgePrefix.${generatorOptions.jniErrorClassName}>($_jniBridgePrefix.${generatorOptions.jniErrorClassName}.type)) {
      final $_jniBridgePrefix.${generatorOptions.jniErrorClassName} pigeonError = e.as($_jniBridgePrefix.${generatorOptions.jniErrorClassName}.type);
      return PlatformException(
        code: pigeonError.code.toDartString(),
        message: pigeonError.message?.toDartString(),
        details: $details,
        stacktrace: e.javaStackTrace,
      );
    }
    return PlatformException(
      code: 'PlatformException',
      message: e.message,
      details: e,
      stacktrace: e.javaStackTrace,
    );
  }
''');
    }
  }

  String _getFfiBlockCallExtensionName(TypeDeclaration type) {
    if (type.isVoid) {
      return r'ObjCBlock_ffiVoid$CallExtension';
    }
    final _FfiType ffiType = _FfiType.fromTypeDeclaration(type);
    final String returnType = ffiType.getFfiCallReturnType(forceNullable: true, withPrefix: false);
    return 'ObjCBlock_ffiVoid_${returnType.replaceAll('?', '')}\$CallExtension';
  }

  String _getFfiMethodCallArguments(Iterable<Parameter> parameters) {
    var needsName = false;
    return parameters
        .map((Parameter parameter) {
          final _FfiType ffiType = _FfiType.fromTypeDeclaration(parameter.type);
          final String argument =
              (needsName ? '${parameter.name}: ' : '') +
              ffiType.getToFfiCall(
                parameter.type,
                '${parameter.name}${(parameter.type.isEnum && !parameter.type.isNullable) ? '.index' : ''}',
                ffiType,
              );
          needsName = true;
          return argument;
        })
        .join(', ');
  }

  void _writeHostApiNativeInteropInterface(Indent indent, AstHostApi api) {
    final dartApiName = '${api.name}ForNativeInterop';
    indent.newln();
    indent.format('''
@internal
$dartApiName? ${classMemberNamePrefix}getInstance_${api.name}({
\tString channelName = defaultInstanceName,
}) {
\tthrow UnsupportedError(
\t\t'Native Interop is not supported on this platform. Use ${api.name} instead.',
\t);
}
''');
    indent.newln();
    indent.writeScoped('abstract class $dartApiName {', '}', () {
      indent.writeln(
        '/// Returns instance of $dartApiName with specified [channelName] if one has been registered.',
      );
      indent.writeScoped(
        'static $dartApiName? getInstance({String channelName = defaultInstanceName}) =>',
        null,
        nestCount: 2,
        () {
          indent.writeln(
            'pigeon_native.${classMemberNamePrefix}getInstance_${api.name}(channelName: channelName);',
          );
        },
      );
      for (final Method method in api.methods) {
        indent.newln();
        final String returnType = method.isStream
            ? 'Stream<${addGenericTypes(method.returnType)}>'
            : method.isAsynchronous
            ? 'Future<${addGenericTypes(method.returnType)}>'
            : addGenericTypes(method.returnType);
        indent.writeln(
          '$returnType ${method.name}(${_getMethodParameterSignature(method.parameters)});',
        );
      }
    });
  }

  /// Writes the code for host [Api], [api].
  /// Example:
  /// ```dart
  /// class FooCodec extends StandardMessageCodec {...}
  ///
  /// class Foo {
  ///   Foo(BinaryMessenger? binaryMessenger) {}
  ///   static const MessageCodec<Object?> codec = FooCodec();
  ///   Future<int> add(int x, int y) async {...}
  /// }
  /// ```
  ///
  /// Messages will be sent and received in a list.
  ///
  /// If the message received was successful,
  /// the result will be contained at the 0'th index.
  ///
  /// If the message was a failure, the list will contain 3 items:
  /// a code, a message, and details in that order.
  @override
  void writeHostApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    if (usesNativeInterop(generatorOptions)) {
      _writeHostApiNativeInteropInterface(indent, api);
    }
    indent.newln();
    addDocumentationComments(indent, api.documentationComments, docCommentSpec);
    indent.write('class ${api.name} ');
    indent.addScoped('{', '}', () {
      indent.format('''
/// Constructor for [${api.name}]. The [binaryMessenger] named argument is
/// available for dependency injection. If it is left null, the default
/// BinaryMessenger will be used which routes to the host platform.
${api.name}({
    BinaryMessenger? binaryMessenger, 
    String messageChannelSuffix = '', 
    ${usesNativeInterop(generatorOptions) ? '${api.name}ForNativeInterop? nativeInteropApi,\n' : ''}})
    : ${varNamePrefix}binaryMessenger = binaryMessenger,
      ${varNamePrefix}messageChannelSuffix = messageChannelSuffix.isNotEmpty ? '.\$messageChannelSuffix' : ''${usesNativeInterop(generatorOptions) ? ',\n_nativeInteropApi = nativeInteropApi;\n' : ';'}
''');

      if (usesNativeInterop(generatorOptions)) {
        indent.format('''
\t/// Creates an instance of [${api.name}] that requests an instance of
\t/// [${api.name}ForNativeInterop] from the host platform with a matching instance name
\t/// to [messageChannelSuffix] or the default instance.
\t///
\t/// Throws [ArgumentError] if no matching instance can be found.
\tfactory ${api.name}.createWithNativeInteropApi({
\t\tBinaryMessenger? binaryMessenger,
\t\tString messageChannelSuffix = '',
\t}) {
\t\tif (kIsWeb) {
\t\t\tthrow UnsupportedError(
\t\t\t\t'Native Interop is not supported on this platform. Use the default constructor of ${api.name} instead.',
\t\t\t);
\t\t}
\t\tfinal ${api.name}ForNativeInterop? nativeInteropApi =
\t\t\t\t${api.name}ForNativeInterop.getInstance(
\t\t\tchannelName: messageChannelSuffix.isEmpty ? defaultInstanceName : messageChannelSuffix,
\t\t);
\t\tif (nativeInteropApi == null) {
\t\t\tthrow ArgumentError(
\t\t\t\t'No ${api.name} instance with \${messageChannelSuffix.isEmpty ? 'no ' : ''}instance name \${messageChannelSuffix.isNotEmpty ? '"\$messageChannelSuffix" ' : ''}found.',
\t\t\t);
\t\t}
\t\treturn ${api.name}(
\t\t\tbinaryMessenger: binaryMessenger,
\t\t\tmessageChannelSuffix: messageChannelSuffix,
\t\t\tnativeInteropApi: nativeInteropApi,
\t\t);
\t}
''');
      }

      indent.writeln('final BinaryMessenger? ${varNamePrefix}binaryMessenger;');
      indent.writeln(
        'static const MessageCodec<Object?> $pigeonChannelCodec = $_pigeonMessageCodec();',
      );
      indent.newln();
      indent.writeln('final String $_suffixVarName;');
      indent.newln();
      if (usesNativeInterop(generatorOptions)) {
        indent.writeln('final ${api.name}ForNativeInterop? _nativeInteropApi;');
      }
      for (final Method func in api.methods) {
        indent.newln();

        if (func.isStream) {
          _writeHostStreamMethod(
            indent,
            name: func.name,
            parameters: func.parameters,
            returnType: func.returnType,
            documentationComments: func.documentationComments,
            channelName: makeChannelName(api, func, dartPackageName),
            useNativeInterop: usesNativeInterop(generatorOptions),
          );
        } else {
          _writeHostMethod(
            indent,
            name: func.name,
            parameters: func.parameters,
            returnType: func.returnType,
            documentationComments: func.documentationComments,
            channelName: makeChannelName(api, func, dartPackageName),
            addSuffixVariable: true,
            useJni: generatorOptions.useJni,
            useFfi: generatorOptions.useFfi,
          );
        }
      }
    });
  }

  @override
  void writeInstanceManager(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.format(proxyApiBaseClass);

    indent.format(
      instanceManagerTemplate(
        allProxyApiNames: root.apis.whereType<AstProxyApi>().map((AstProxyApi api) => api.name),
      ),
    );
  }

  @override
  void writeInstanceManagerApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    final binaryMessengerParameter = cb.Parameter(
      (cb.ParameterBuilder builder) => builder
        ..name = 'binaryMessenger'
        ..type = cb.refer('BinaryMessenger?')
        ..named = true,
    );

    final binaryMessengerField = cb.Field(
      (cb.FieldBuilder builder) => builder
        ..name = '${varNamePrefix}binaryMessenger'
        ..type = cb.refer('BinaryMessenger?')
        ..modifier = cb.FieldModifier.final$,
    );

    final instanceManagerApi = cb.Class(
      (cb.ClassBuilder builder) => builder
        ..name = dartInstanceManagerApiClassName
        ..docs.add(
          '/// Generated API for managing the Dart and native `$dartInstanceManagerClassName`s.',
        )
        ..constructors.add(
          cb.Constructor((cb.ConstructorBuilder builder) {
            builder
              ..docs.add('/// Constructor for [$dartInstanceManagerApiClassName].')
              ..optionalParameters.add(binaryMessengerParameter)
              ..initializers.add(
                cb.Code('${binaryMessengerField.name} = ${binaryMessengerParameter.name}'),
              );
          }),
        )
        ..fields.addAll(<cb.Field>[
          binaryMessengerField,
          cb.Field((cb.FieldBuilder builder) {
            builder
              ..name = pigeonChannelCodec
              ..type = cb.refer('MessageCodec<Object?>')
              ..static = true
              ..modifier = cb.FieldModifier.constant
              ..assignment = const cb.Code('$_pigeonMessageCodec()');
          }),
        ])
        ..methods.add(
          cb.Method((cb.MethodBuilder builder) {
            builder
              ..name = 'setUpMessageHandlers'
              ..static = true
              ..returns = cb.refer('void')
              ..optionalParameters.addAll(<cb.Parameter>[
                cb.Parameter(
                  (cb.ParameterBuilder builder) => builder
                    ..name = '${classMemberNamePrefix}clearHandlers'
                    ..type = cb.refer('bool')
                    ..named = true
                    ..defaultTo = const cb.Code('false'),
                ),
                binaryMessengerParameter,
                cb.Parameter(
                  (cb.ParameterBuilder builder) => builder
                    ..name = 'instanceManager'
                    ..named = true
                    ..type = cb.refer('$dartInstanceManagerClassName?'),
                ),
              ])
              ..body = cb.Block.of(
                cb.Block((cb.BlockBuilder builder) {
                  final messageHandlerIndent = Indent();
                  writeFlutterMethodMessageHandler(
                    messageHandlerIndent,
                    name: 'removeStrongReferenceName',
                    parameters: <Parameter>[
                      Parameter(
                        name: 'identifier',
                        type: const TypeDeclaration(baseName: 'int', isNullable: false),
                      ),
                    ],
                    returnType: const TypeDeclaration.voidDeclaration(),
                    channelName: makeRemoveStrongReferenceChannelName(dartPackageName),
                    isMockHandler: false,
                    isAsynchronous: false,
                    nullHandlerExpression: '${classMemberNamePrefix}clearHandlers',
                    onCreateApiCall:
                        (
                          String methodName,
                          Iterable<Parameter> parameters,
                          Iterable<String> safeArgumentNames,
                        ) {
                          return '(instanceManager ?? $dartInstanceManagerClassName.instance).remove(${safeArgumentNames.single})';
                        },
                  );
                  builder.statements.add(cb.Code(messageHandlerIndent.toString()));
                }).statements,
              );
          }),
        )
        ..methods.addAll(<cb.Method>[
          cb.Method((cb.MethodBuilder builder) {
            builder
              ..name = 'removeStrongReference'
              ..returns = cb.refer('Future<void>')
              ..modifier = cb.MethodModifier.async
              ..requiredParameters.add(
                cb.Parameter(
                  (cb.ParameterBuilder builder) => builder
                    ..name = 'identifier'
                    ..type = cb.refer('int'),
                ),
              )
              ..body = cb.Block((cb.BlockBuilder builder) {
                final messageCallIndent = Indent();
                writeHostMethodMessageCall(
                  messageCallIndent,
                  addSuffixVariable: false,
                  channelName: makeRemoveStrongReferenceChannelName(dartPackageName),
                  parameters: <Parameter>[
                    Parameter(
                      name: 'identifier',
                      type: const TypeDeclaration(baseName: 'int', isNullable: false),
                    ),
                  ],
                  returnType: const TypeDeclaration.voidDeclaration(),
                );
                builder.statements.addAll(<cb.Code>[cb.Code(messageCallIndent.toString())]);
              });
          }),
          cb.Method((cb.MethodBuilder builder) {
            builder
              ..name = 'clear'
              ..returns = cb.refer('Future<void>')
              ..modifier = cb.MethodModifier.async
              ..docs.addAll(<String>[
                '/// Clear the native `$dartInstanceManagerClassName`.',
                '///',
                '/// This is typically called after a hot restart.',
              ])
              ..body = cb.Block((cb.BlockBuilder builder) {
                final messageCallIndent = Indent();
                writeHostMethodMessageCall(
                  messageCallIndent,
                  addSuffixVariable: false,
                  channelName: makeClearChannelName(dartPackageName),
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration.voidDeclaration(),
                );
                builder.statements.addAll(<cb.Code>[cb.Code(messageCallIndent.toString())]);
              });
          }),
        ]),
    );

    final emitter = cb.DartEmitter(useNullSafetySyntax: true);
    indent.format(
      DartFormatter(
        languageVersion: Version(3, 6, 0),
      ).format('${instanceManagerApi.accept(emitter)}'),
    );
  }

  @override
  void writeProxyApiBaseCodec(InternalDartOptions generatorOptions, Root root, Indent indent) {
    indent.format(proxyApiBaseCodec);
  }

  @override
  void writeProxyApi(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
    AstProxyApi api, {
    required String dartPackageName,
  }) {
    const codecName = '_${classNamePrefix}ProxyApiBaseCodec';

    // Each API has a private codec instance used by every host method,
    // constructor, or non-static field.
    final codecInstanceName = '_${varNamePrefix}codec${api.name}';

    // AST class used by code_builder to generate the code.
    final proxyApi = cb.Class(
      (cb.ClassBuilder builder) => builder
        ..name = api.name
        ..extend = api.superClass != null
            ? cb.refer(api.superClass!.baseName)
            : cb.refer(proxyApiBaseClassName)
        ..implements.addAll(api.interfaces.map((TypeDeclaration type) => cb.refer(type.baseName)))
        ..docs.addAll(asDocumentationComments(api.documentationComments, docCommentSpec))
        ..constructors.addAll(
          proxy_api_helper.constructors(
            api.constructors,
            apiName: api.name,
            dartPackageName: dartPackageName,
            codecName: codecName,
            codecInstanceName: codecInstanceName,
            superClassApi: api.superClass?.associatedProxyApi,
            unattachedFields: api.unattachedFields,
            flutterMethodsFromSuperClasses: api.flutterMethodsFromSuperClassesWithApis(),
            flutterMethodsFromInterfaces: api.flutterMethodsFromInterfacesWithApis(),
            declaredFlutterMethods: api.flutterMethods,
          ),
        )
        ..constructors.add(
          proxy_api_helper.detachedConstructor(
            apiName: api.name,
            superClassApi: api.superClass?.associatedProxyApi,
            unattachedFields: api.unattachedFields,
            flutterMethodsFromSuperClasses: api.flutterMethodsFromSuperClassesWithApis(),
            flutterMethodsFromInterfaces: api.flutterMethodsFromInterfacesWithApis(),
            declaredFlutterMethods: api.flutterMethods,
          ),
        )
        ..fields.addAll(<cb.Field>[
          if (api.constructors.isNotEmpty ||
              api.attachedFields.any((ApiField field) => !field.isStatic) ||
              api.hostMethods.any((Method method) => !method.isStatic))
            proxy_api_helper.codecInstanceField(
              codecInstanceName: codecInstanceName,
              codecName: codecName,
            ),
        ])
        ..fields.addAll(proxy_api_helper.unattachedFields(api.unattachedFields))
        ..fields.addAll(proxy_api_helper.flutterMethodFields(api.flutterMethods, apiName: api.name))
        ..fields.addAll(proxy_api_helper.interfaceApiFields(api.apisOfInterfaces()))
        ..fields.addAll(proxy_api_helper.attachedFields(api.attachedFields))
        ..methods.addAll(
          proxy_api_helper.staticAttachedFieldsGetters(
            api.attachedFields.where((ApiField field) => field.isStatic),
            apiName: api.name,
          ),
        )
        ..methods.add(
          proxy_api_helper.setUpMessageHandlerMethod(
            flutterMethods: api.flutterMethods,
            apiName: api.name,
            dartPackageName: dartPackageName,
            codecName: codecName,
            unattachedFields: api.unattachedFields,
            hasCallbackConstructor: api.hasCallbackConstructor(),
          ),
        )
        ..methods.addAll(
          proxy_api_helper.attachedFieldMethods(
            api.attachedFields,
            apiName: api.name,
            dartPackageName: dartPackageName,
            codecInstanceName: codecInstanceName,
            codecName: codecName,
          ),
        )
        ..methods.addAll(
          proxy_api_helper.hostMethods(
            api.hostMethods,
            apiName: api.name,
            dartPackageName: dartPackageName,
            codecInstanceName: codecInstanceName,
            codecName: codecName,
          ),
        )
        ..methods.add(
          proxy_api_helper.copyMethod(
            apiName: api.name,
            unattachedFields: api.unattachedFields,
            flutterMethodsFromSuperClasses: api.flutterMethodsFromSuperClassesWithApis(),
            flutterMethodsFromInterfaces: api.flutterMethodsFromInterfacesWithApis(),
            declaredFlutterMethods: api.flutterMethods,
          ),
        ),
    );

    final emitter = cb.DartEmitter(useNullSafetySyntax: true);
    indent.format(_formatter.format('${proxyApi.accept(emitter)}'));
  }

  /// Generates Dart source code for the native interop companion file (`*.native_interop.g.dart`)
  /// based on the given AST represented by [root], outputting the code to [sink].
  void generateNativeInterop(
    InternalDartOptions generatorOptions,
    Root root,
    StringSink sink, {
    required String dartPackageName,
  }) {
    final indent = Indent();
    writeFilePrologue(generatorOptions, root, indent, dartPackageName: dartPackageName);
    _writeNativeInteropFileImports(
      generatorOptions,
      root,
      indent,
      dartPackageName: dartPackageName,
    );
    _writeNativeInteropGeneralUtilities(generatorOptions, root, indent);
    for (final Enum anEnum in root.enums) {
      _writeNativeInteropEnum(generatorOptions, indent, anEnum);
    }
    for (final Class classDefinition in root.classes) {
      _writeNativeInteropDataClass(generatorOptions, indent, classDefinition);
    }
    for (final Api api in root.apis) {
      if (api is AstHostApi) {
        _writeNativeInteropHostApi(
          generatorOptions,
          root,
          indent,
          api,
          dartPackageName: dartPackageName,
        );
      } else if (api is AstFlutterApi) {
        indent.newln();
        _writeNativeInteropFlutterApi(
          generatorOptions,
          root,
          indent,
          api,
          dartPackageName: dartPackageName,
        );
      }
    }
    sink.write(indent.toString());
  }

  /// Generates Dart source code for test support libraries based on the given AST
  /// represented by [root], outputting the code to [sink]. [sourceOutPath] is the
  /// path of the generated Dart code to be tested. [testOutPath] is where the
  /// test code will be generated.
  void generateTest(
    InternalDartOptions generatorOptions,
    Root root,
    StringSink sink, {
    required String dartPackageName,
    required String dartOutputPackageName,
  }) {
    // Mock handlers intercept method channel messages, so the test file has no
    // use for the native interop code, which also references bindings and
    // private codecs that only the main file can see.
    final methodChannelOptions = InternalDartOptions(
      copyrightHeader: generatorOptions.copyrightHeader,
      dartOut: generatorOptions.dartOut,
      testOut: generatorOptions.testOut,
      fileSpecificClassNameComponent: generatorOptions.fileSpecificClassNameComponent,
      ignoreLints: generatorOptions._ignoreLints,
    );
    final indent = Indent();
    final String sourceOutPath = methodChannelOptions.dartOut ?? '';
    final String testOutPath = methodChannelOptions.testOut ?? '';
    _writeTestPrologue(methodChannelOptions, root, indent);
    _writeTestImports(methodChannelOptions, root, indent);
    final String relativeDartPath = path.Context(
      style: path.Style.posix,
    ).relative(_posixify(sourceOutPath), from: _posixify(path.dirname(testOutPath)));
    if (!relativeDartPath.contains('/lib/')) {
      // If we can't figure out the package name or the relative path doesn't
      // include a 'lib' directory, try relative path import which only works in
      // certain (older) versions of Dart.
      // TODO(gaaclarke): We should add a command-line parameter to override this import.
      indent.writeln("import '${_escapeForDartSingleQuotedString(relativeDartPath)}';");
    } else {
      final String path = relativeDartPath.replaceFirst(RegExp(r'^.*/lib/'), '');
      indent.writeln("import 'package:$dartOutputPackageName/$path';");
    }
    writeGeneralCodec(methodChannelOptions, root, indent, dartPackageName: dartPackageName);
    for (final AstHostApi api in root.apis.whereType<AstHostApi>()) {
      if (api.dartHostTestHandler != null) {
        final mockApi = AstFlutterApi(
          name: api.dartHostTestHandler!,
          methods: api.methods.where((Method m) => !m.isStream).toList(),
          documentationComments: api.documentationComments,
        );
        writeFlutterApi(
          methodChannelOptions,
          root,
          indent,
          mockApi,
          channelNameFunc: (Method func) => makeChannelName(api, func, dartPackageName),
          isMockHandler: true,
          dartPackageName: dartPackageName,
        );
      }
    }
    sink.write('${indent.toString().trimRight()}\n');
  }

  /// Writes file header to sink.
  void _writeTestPrologue(InternalDartOptions opt, Root root, Indent indent) {
    if (opt.copyrightHeader != null) {
      addLines(indent, opt.copyrightHeader!, linePrefix: '// ');
    }
    indent.writeln('// ${getGeneratedCodeWarning()}');
    indent.writeln('// $seeAlsoWarning');
    indent.writeln(
      '// ignore_for_file: public_member_api_docs, non_constant_identifier_names, avoid_as, unused_import, unnecessary_parenthesis, unnecessary_import, no_leading_underscores_for_local_identifiers, omit_obvious_local_variable_types',
    );
    indent.writeln('// ignore_for_file: avoid_relative_lib_imports');
  }

  /// Writes file imports to sink.
  void _writeTestImports(InternalDartOptions opt, Root root, Indent indent) {
    indent.writeln("import 'dart:async';");
    indent.writeln(
      "import 'dart:typed_data' show Float32List, Float64List, Int32List, Int64List, Uint8List;",
    );
    indent.writeln("import 'package:flutter/foundation.dart' show ReadBuffer, WriteBuffer;");
    indent.writeln("import 'package:flutter/services.dart';");
    indent.writeln("import 'package:flutter_test/flutter_test.dart';");
    indent.newln();
  }

  @override
  void writeGeneralUtilities(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (root.containsHostApi || root.containsProxyApi || root.containsHostStream) {
      _writeExtractReplyValueOrThrow(indent);
    }
    if (root.containsHostStream) {
      _writeChannelStreamHelpers(indent);
    }
    if (root.containsFlutterApi || root.containsProxyApi || generatorOptions.testOut != null) {
      _writeWrapResponse(generatorOptions, root, indent);
    }
    if (root.classes.isNotEmpty) {
      _writeDeepEquals(indent);
      _writeDeepHash(indent);
    }
    if (root.containsProxyApi) {
      proxy_api_helper.writeProxyApiPigeonOverrides(
        indent,
        formatter: _formatter,
        proxyApis: root.apis.whereType(),
      );
    }
  }

  void _writeNativeInteropGeneralUtilities(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
  ) {
    if (generatorOptions.useJni) {
      _writeJniCodec(indent, root);
      if (generatorOptions.useJniHybrid || root.containsHostStream) {
        _writeJniBufferHelpers(indent);
      }
    }
    if (generatorOptions.useFfi) {
      _writeFfiCodec(indent, root);
      if (generatorOptions.useFfiHybrid || root.containsHostStream) {
        _writeFfiBufferHelpers(indent);
      }
      _writeConvertNumberWrapper(indent, root);
    }
    if (root.containsHostStream) {
      _writeNativeInteropStreamHelpers(generatorOptions, root, indent);
    }

    indent.writeln('bool _isType<T>(Type t) => T == t;');

    indent.writeln('bool _isTypeOrNullableType<T>(Type t) => _isType<T>(t) || _isType<T?>(t);');
    indent.newln();
    indent.format('''
void _throwNoInstanceError(String channelName) {
\tString nameString = 'named \$channelName';
\tif (channelName == defaultInstanceName) {
\t\tnameString = 'with no name';
\t}
\tfinal String error = 'No instance \$nameString has been registered.';
\tthrow ArgumentError(error);
}''');
    if (_hasNativeInteropEngineKeyedApis(root)) {
      indent.newln();
      indent.format('''
/// Native engine key meaning "no engine", matching `Long.MIN_VALUE` in Kotlin
/// and `Int64.min` in Swift.
const int _pigeonNoEngineKey = -9223372036854775808;''');
      if (root.apis.any((Api api) => api is AstHostApi)) {
        indent.newln();
        indent.format('''
/// The native engine key this isolate has been associated with, learned from
/// the first native instance it resolves.
///
/// Used to route lookups when [PlatformDispatcher.instance.engineId] is
/// unavailable or native code registered with a synthetic key.
int? _pigeonEngineAffinity;''');
        final Iterable<AstFlutterApi> flutterApis = root.apis.whereType<AstFlutterApi>();
        if (flutterApis.isNotEmpty) {
          indent.newln();
          indent.writeln(
            '/// Updates Flutter API registrations made before [_pigeonEngineAffinity]',
          );
          indent.writeln('/// was known.');
          indent.writeScoped('void _pigeonUpdateFlutterApiEngineAffinity() {', '}', () {
            for (final api in flutterApis) {
              indent.writeln('_${api.name}Registrar.${varNamePrefix}updateEngineAffinity();');
            }
          });
        }
      }
    }
    _writeErrorHelpers(indent, generatorOptions);
    indent.newln();
  }

  void _writeJniCodec(Indent indent, Root root) {
    // Sealed classes have no native object of their own, and the branches for
    // their subclasses already match every value they can hold.
    final Iterable<Class> concreteClasses = root.classes.where((Class c) => !c.isSealed);
    indent.newln();
    // Each `JObject.isA` call looks up the class through the class loader and
    // `as` does it again, which dominates the cost of reading values. The
    // classes are looked up once per isolate instead, and values are cast to
    // the extension types directly, which doesn't create a new reference.
    //
    // Arrays are copied into Dart memory, because the native memory that
    // `getRange` returns is freed when the isolate that read it exits.
    indent.format(r'''
Uint8List? _jByteArrayToDart(JByteArray? array, {bool release = false}) {
  if (array == null) {
    return null;
  }
  try {
    final Int8List range = array.getRange(0, array.length);
    return Uint8List.fromList(range.buffer.asUint8List(range.offsetInBytes, range.length));
  } finally {
    if (release) {
      array.release();
    }
  }
}

Int32List? _jIntArrayToDart(JIntArray? array, {bool release = false}) {
  if (array == null) {
    return null;
  }
  try {
    return Int32List.fromList(array.getRange(0, array.length));
  } finally {
    if (release) {
      array.release();
    }
  }
}

Int64List? _jLongArrayToDart(JLongArray? array, {bool release = false}) {
  if (array == null) {
    return null;
  }
  try {
    return Int64List.fromList(array.getRange(0, array.length));
  } finally {
    if (release) {
      array.release();
    }
  }
}

Float32List? _jFloatArrayToDart(JFloatArray? array, {bool release = false}) {
  if (array == null) {
    return null;
  }
  try {
    return Float32List.fromList(array.getRange(0, array.length));
  } finally {
    if (release) {
      array.release();
    }
  }
}

Float64List? _jDoubleArrayToDart(JDoubleArray? array, {bool release = false}) {
  if (array == null) {
    return null;
  }
  try {
    return Float64List.fromList(array.getRange(0, array.length));
  } finally {
    if (release) {
      array.release();
    }
  }
}

JByteArray _uint8ListToJni(Uint8List value) {
  final JByteArray array = JByteArray(value.length);
  array.setRange(0, value.length, Int8List.view(value.buffer, value.offsetInBytes, value.length));
  return array;
}

JIntArray _int32ListToJni(Int32List value) {
  final JIntArray array = JIntArray(value.length);
  array.setRange(0, value.length, value);
  return array;
}

JLongArray _int64ListToJni(Int64List value) {
  final JLongArray array = JLongArray(value.length);
  array.setRange(0, value.length, value);
  return array;
}

JFloatArray _float32ListToJni(Float32List value) {
  final JFloatArray array = JFloatArray(value.length);
  array.setRange(0, value.length, value);
  return array;
}

JDoubleArray _float64ListToJni(Float64List value) {
  final JDoubleArray array = JDoubleArray(value.length);
  array.setRange(0, value.length, value);
  return array;
}
''');
    indent.writeln('// ignore: unused_element');
    indent.writeScoped('class _PigeonJniCodec {', '}', () {
      indent.format('''
  static JObject get _kotlinUnit {
    final JClass unitClass = JClass.forName('kotlin/Unit');
    try {
      return unitClass
          .staticFieldId('INSTANCE', 'Lkotlin/Unit;')
          .get(unitClass, JObject.type);
    } finally {
      unitClass.release();
    }
  }

  static final JClass _longClass = JLong.type.jClass;
  static final JClass _doubleClass = JDouble.type.jClass;
  static final JClass _stringClass = JString.type.jClass;
  static final JClass _booleanClass = JBoolean.type.jClass;
  static final JClass _byteArrayClass = JByteArray.type.jClass;
  static final JClass _intArrayClass = JIntArray.type.jClass;
  static final JClass _longArrayClass = JLongArray.type.jClass;
  static final JClass _floatArrayClass = JFloatArray.type.jClass;
  static final JClass _doubleArrayClass = JDoubleArray.type.jClass;
  static final JClass _listClass = JList.type.jClass;
  static final JClass _mapClass = JMap.type.jClass;
''');
      for (final dataClass in concreteClasses) {
        indent.writeln(
          'static final JClass _class${dataClass.name} = ${_JniType.fromClass(dataClass).jniName}.type.jClass;',
        );
      }
      for (final Enum anEnum in root.enums) {
        indent.writeln(
          'static final JClass _class${anEnum.name} = ${_JniType.fromEnum(anEnum).jniName}.type.jClass;',
        );
      }
      indent.format('''
  static Object? readValue(JObject? value) {
    if (value == null) {
      return null;
    }
    if (value.isInstanceOf(_longClass)) {
      return (value as JLong).longValue();
    } else if (value.isInstanceOf(_doubleClass)) {
      return (value as JDouble).doubleValue();
    } else if (value.isInstanceOf(_stringClass)) {
      return (value as JString).toDartString();
    } else if (value.isInstanceOf(_booleanClass)) {
      return (value as JBoolean).booleanValue();
    } else if (value.isInstanceOf(_byteArrayClass)) {
      return _jByteArrayToDart(value as JByteArray);
    } else if (value.isInstanceOf(_intArrayClass)) {
      return _jIntArrayToDart(value as JIntArray);
    } else if (value.isInstanceOf(_longArrayClass)) {
      return _jLongArrayToDart(value as JLongArray);
    } else if (value.isInstanceOf(_floatArrayClass)) {
      return _jFloatArrayToDart(value as JFloatArray);
    } else if (value.isInstanceOf(_doubleArrayClass)) {
      return _jDoubleArrayToDart(value as JDoubleArray);
    } else if (value.isInstanceOf(_listClass)) {
      final List<JObject?> list = (value as JList<JObject?>).asDart();
      final res = <Object?>[];
      // Cache the length before iterating to avoid a JNI hop per iteration.
      final int len = list.length;
      for (int i = 0; i < len; i++) {
        final JObject? element = list[i];
        res.add(readValue(element));
        element?.release();
      }
      return res;
    } else if (value.isInstanceOf(_mapClass)) {
      final Map<JObject?, JObject?> map = (value as JMap<JObject?, JObject?>).asDart();
      final res = <Object?, Object?>{};
      for (final MapEntry<JObject?, JObject?> entry in map.entries) {
        final JObject? key = entry.key;
        final JObject? entryValue = entry.value;
        res[readValue(key)] = readValue(entryValue);
        key?.release();
        entryValue?.release();
      }
      return res;
    ${concreteClasses.map((Class dataClass) {
        final _JniType jniType = _JniType.fromClass(dataClass);
        return '''
      } else if (value.isInstanceOf(_class${dataClass.name})) {
      return ${_nativeInteropExtensionName(jniType.type.baseName)}.fromJni(value as ${jniType.jniName});
        ''';
      }).join()}
    ${root.enums.map((Enum enumDefinition) {
        final _JniType jniType = _JniType.fromEnum(enumDefinition);
        return '''
      } else if (value.isInstanceOf(_class${enumDefinition.name})) {
      return ${_nativeInteropExtensionName(jniType.type.baseName)}.fromJni(value as ${jniType.jniName});
        ''';
      }).join()}
    } else {
    throw ArgumentError.value(value);
    }
  }

  static T writeValue<T extends JObject?>(Object? value) {
    if (value == null) {
      return null as T;
    }
    if (value is bool) {
      return JBoolean(value) as T;
    } else if (value is double) {
      return JDouble(value) as T;
      // ignore: avoid_double_and_int_checks
    } else if (value is int) {
      return JLong(value) as T;
    } else if (value is String) {
      return value.toJString() as T;
    } else if (value is Uint8List) {
      return _uint8ListToJni(value) as T;
    } else if (value is Int32List) {
      return _int32ListToJni(value) as T;
    } else if (value is Int64List) {
      return _int64ListToJni(value) as T;
    } else if (value is Float32List) {
      return _float32ListToJni(value) as T;
    } else if (value is Float64List) {
      return _float64ListToJni(value) as T;
    ${root.lists.values.sorted(sortByObjectCount).map((TypeDeclaration list) {
        if (list.typeArguments.isEmpty || list.typeArguments.first.baseName == 'Object' || _containsProxyApi(list)) {
          return '';
        }
        final _JniType jniType = _JniType.fromTypeDeclaration(list);
        return '''
    } else if (value is ${jniType.type.getFullName(withNullable: false)}) {
      return value
          .map<${jniType.subTypeOne?.fullJniName ?? 'JObject'}${jniType.subTypeOne?.type.isNullable ?? true ? '?' : ''}>((e) => writeValue<${jniType.subTypeOne?.fullJniName ?? 'JObject'}${jniType.subTypeOne?.type.isNullable ?? true ? '?' : ''}>(e))
          .toJList() as T;
        ''';
      }).join()}
    } else if (value is List<Object>) {
      return value.map<JObject>((e) => writeValue<JObject>(e)).toJList() as T;
    } else if (value is List) {
      return value.map<JObject?>((e) => writeValue<JObject?>(e)).toJList() as T;
    ${root.maps.entries.sorted((MapEntry<String, TypeDeclaration> a, MapEntry<String, TypeDeclaration> b) => sortByObjectCount(a.value, b.value)).map((MapEntry<String, TypeDeclaration> mapType) {
        if (mapType.value.typeArguments.isEmpty || (mapType.value.typeArguments.first.baseName == 'Object' && mapType.value.typeArguments.last.baseName == 'Object') || _containsProxyApi(mapType.value)) {
          return '';
        }
        final _JniType jniType = _JniType.fromTypeDeclaration(mapType.value);
        return '''
    } else if (value is ${jniType.type.getFullName(withNullable: false)}) {
      return value
          .map<${jniType.subTypeOne?.fullJniName ?? 'JObject'}${jniType.subTypeOne?.type.isNullable ?? true ? '?' : ''}, ${jniType.subTypeTwo?.fullJniName ?? 'JObject'}${jniType.subTypeTwo?.type.isNullable ?? true ? '?' : ''}>(
              (k, v) => MapEntry(writeValue<${jniType.subTypeOne?.fullJniName ?? 'JObject'}${jniType.subTypeOne?.type.isNullable ?? true ? '?' : ''}>(k), writeValue<${jniType.subTypeTwo?.fullJniName ?? 'JObject'}${jniType.subTypeTwo?.type.isNullable ?? true ? '?' : ''}>(v)))
          .toJMap() as T;
        ''';
      }).join()}
    } else if (value is Map<Object, Object>) {
      return value
          .map<JObject, JObject>((k, v) =>
              MapEntry(writeValue<JObject>(k), writeValue<JObject>(v)))
          .toJMap() as T;
    } else if (value is Map<Object, Object?>) {
      return value
          .map<JObject, JObject?>((k, v) =>
              MapEntry(writeValue<JObject>(k), writeValue<JObject?>(v)))
          .toJMap() as T;
    } else if (value is Map) {
      return value
          .map<JObject?, JObject?>((k, v) =>
              MapEntry(writeValue<JObject?>(k), writeValue<JObject?>(v)))
          .toJMap() as T;
    ${concreteClasses.map((Class dataClass) {
        final _JniType jniType = _JniType.fromClass(dataClass);
        return '''
      } else if (value is ${jniType.type.baseName}) {
        return value.toJni() as T;
        ''';
      }).join()}
    ${root.enums.map((Enum enumDefinition) {
        final _JniType jniType = _JniType.fromEnum(enumDefinition);
        return '''
      } else if (value is ${jniType.type.baseName}) {
        return value.toJni() as T;
        ''';
      }).join()}
    } else {
    throw ArgumentError.value(value);
    }
  }
    ''');
    });
  }

  /// Writes the helpers that move the buffers of the hybrid transport between
  /// Dart and JNI.
  void _writeJniBufferHelpers(Indent indent) {
    indent.newln();
    // Decoding returns typed data as views into the buffer it decodes, so the
    // buffer must be Dart memory. `_jByteArrayToDart` copies it out of the
    // JNI array once.
    indent.format('''
// ignore: unused_element
class _PigeonJniBuffers {
  static JByteArray encode(Object? value) {
    final ByteData data = $classMemberNamePrefix${_classNamePrefix}messageCodec.encodeMessage(value)!;
    final JByteArray array = JByteArray(data.lengthInBytes);
    array.setRange(0, data.lengthInBytes, data.buffer.asInt8List(data.offsetInBytes, data.lengthInBytes));
    return array;
  }

  static JByteArray? encodeOrNull(Object? value) {
    return value == null ? null : encode(value);
  }

  static Object? decode(JByteArray? array) {
    final Uint8List? bytes = _jByteArrayToDart(array, release: true);
    return bytes == null ? null : $classMemberNamePrefix${_classNamePrefix}messageCodec.decodeMessage(ByteData.sublistView(bytes));
  }
}
''');
  }

  /// Writes the helpers that move the buffers of the hybrid transport between
  /// Dart and Objective-C.
  void _writeFfiBufferHelpers(Indent indent) {
    indent.newln();
    // Decoding returns typed data as views into the buffer it decodes, so the
    // buffer must be Dart memory. `_PigeonFfiBuffers.toUint8List` copies it out of the
    // `NSData` once. `NSData` isn't `Finalizable`, so holding its
    // `ObjCObjectRef` and releasing it in `finally` keeps `bytes` alive until
    // the copy is complete.
    indent.format('''
// ignore: unused_element
class _PigeonFfiBuffers {
  static Uint8List? toUint8List(NSData? data) {
    if (data == null) {
      return null;
    }
    final ObjCObjectRef dataRef = data.object\$.ref;
    try {
      final int length = data.length;
      if (length == 0) {
        return Uint8List(0);
      }
      return Uint8List.fromList(data.bytes.cast<Uint8>().asTypedList(length));
    } finally {
      dataRef.release();
    }
  }

  static NSData encode(Object? value) {
    final ByteData data = $classMemberNamePrefix${_classNamePrefix}messageCodec.encodeMessage(value)!;
    return _typedDataToNSData(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }

  static NSData? encodeOrNull(Object? value) {
    return value == null ? null : encode(value);
  }

  static Object? decode(NSData? data) {
    final Uint8List? bytes = toUint8List(data);
    return bytes == null ? null : $classMemberNamePrefix${_classNamePrefix}messageCodec.decodeMessage(ByteData.sublistView(bytes));
  }
}
''');
  }

  /// Writes the native interop stream helpers used by JNI and/or FFI host
  /// `Stream<T>` methods.
  void _writeNativeInteropStreamHelpers(
    InternalDartOptions generatorOptions,
    Root root,
    Indent indent,
  ) {
    if (generatorOptions.useJni) {
      final String jniPrefix =
          generatorOptions.jniFileSpecificClassNameComponent ?? _classNamePrefix;
      for (final NativeInteropStreamPayloadKind kind in nativeInteropStreamPayloadKinds(root)) {
        final String callbackClass = kind.dartCallbackClassName;
        final String wireType = kind.dartJniWireType;
        final paramName = kind == NativeInteropStreamPayloadKind.encoded ? 'encodedValue' : 'value';
        indent.newln();
        indent.format('''
final class $callbackClass with $_jniBridgePrefix.\$$jniPrefix${kind.jniCallbackInterfaceSuffix} {
  $callbackClass({
    required this.onDataCallback,
    required this.onErrorCallback,
    required this.onDoneCallback,
  });

  final void Function($wireType $paramName) onDataCallback;
  final void Function(JString code, JString? message, JByteArray? encodedDetails) onErrorCallback;
  final void Function() onDoneCallback;

  @override
  bool get onData\$async => true;

  @override
  bool get onError\$async => true;

  @override
  bool get onDone\$async => true;

  @override
  void onData($wireType $paramName) => onDataCallback($paramName);

  @override
  void onError(JString code, JString? message, JByteArray? encodedDetails) =>
      onErrorCallback(code, message, encodedDetails);

  @override
  void onDone() => onDoneCallback();
}''');
      }
      indent.newln();
      indent.format('''
Stream<T> _pigeonJniStream<T, C, W>({
  required C Function(
    void Function(W value) onData,
    void Function(JString code, JString? message, JByteArray? encodedDetails) onError,
    void Function() onDone,
  ) createCallback,
  required $_jniBridgePrefix.${jniPrefix}PigeonStreamCancelHandle Function(C callback) start,
  required T Function(W value) decodeEvent,
  void Function(W value)? releaseDropped,
}) {
  late final StreamController<T> controller;
  C? callbackImpl;
  $_jniBridgePrefix.${jniPrefix}PigeonStreamCancelHandle? cancelHandle;
  var terminatedFromHost = false;
  var cancelled = false;

  void releaseHandles() {
    final $_jniBridgePrefix.${jniPrefix}PigeonStreamCancelHandle? handle = cancelHandle;
    cancelHandle = null;
    handle?.release();
    final C? impl = callbackImpl;
    callbackImpl = null;
    (impl as JObject?)?.release();
  }

  controller = StreamController<T>(
    onListen: () {
      final C impl = createCallback(
        (W rawValue) {
          if (cancelled || controller.isClosed) {
            releaseDropped?.call(rawValue);
            return;
          }
          try {
            final T decoded = decodeEvent(rawValue);
            if (!cancelled && !controller.isClosed) {
              controller.add(decoded);
            }
          } catch (e, st) {
            if (!cancelled && !controller.isClosed) {
              controller.addError(e, st);
            }
          }
        },
        (JString code, JString? message, JByteArray? encodedDetails) {
          if (cancelled || controller.isClosed) {
            code.release();
            message?.release();
            encodedDetails?.release();
            return;
          }
          var detailsDecoded = false;
          try {
            final String codeStr = code.toDartString();
            final String? messageStr = message?.toDartString();
            detailsDecoded = true;
            final Object? details = _PigeonJniBuffers.decode(encodedDetails);
            if (!cancelled && !controller.isClosed) {
              controller.addError(
                PlatformException(code: codeStr, message: messageStr, details: details),
              );
            }
          } catch (e, st) {
            if (!cancelled && !controller.isClosed) {
              controller.addError(e, st);
            }
          } finally {
            code.release();
            message?.release();
            if (!detailsDecoded) {
              encodedDetails?.release();
            }
            terminatedFromHost = true;
            releaseHandles();
            if (!controller.isClosed) {
              unawaited(controller.close());
            }
          }
        },
        () {
          terminatedFromHost = true;
          releaseHandles();
          if (!cancelled && !controller.isClosed) {
            unawaited(controller.close());
          }
        },
      );
      callbackImpl = impl;
      try {
        try {
          cancelHandle = start(impl);
        } on JThrowable catch (e) {
          throw _wrapJniException(e);
        }
      } catch (e, st) {
        terminatedFromHost = true;
        releaseHandles();
        if (!cancelled && !controller.isClosed) {
          controller.addError(e, st);
          unawaited(controller.close());
        }
      }
    },
    onCancel: () {
      cancelled = true;
      try {
        if (!terminatedFromHost) {
          cancelHandle?.cancel();
        }
      } on JThrowable catch (e) {
        throw _wrapJniException(e);
      } finally {
        releaseHandles();
      }
    },
  );
  return controller.stream;
}
''');
    }
    if (generatorOptions.useFfi) {
      indent.newln();
      indent.format('''
Stream<T> _pigeonFfiStream<T, F extends Function, W>({
  required ObjCBlock<F> Function(void Function(W value) onData) createOnData,
  required $_ffiBridgePrefix.${_classNamePrefix}PigeonStreamCancelHandle? Function(
    ObjCBlock<F> onData,
    ObjCBlock<Void Function(NSString, NSString?, NSData?)> onError,
    ObjCBlock<Void Function()> onDone,
    $_ffiBridgePrefix.${generatorOptions.ffiErrorClassName} error,
  ) start,
  required T Function(W value) decodeEvent,
}) {
  late final StreamController<T> controller;
  $_ffiBridgePrefix.${_classNamePrefix}PigeonStreamCancelHandle? cancelHandle;
  var terminatedFromHost = false;
  var cancelled = false;

  void releaseHandle() {
    final $_ffiBridgePrefix.${_classNamePrefix}PigeonStreamCancelHandle? handle = cancelHandle;
    cancelHandle = null;
    handle?.ref.release();
  }

  controller = StreamController<T>(
    onListen: () {
      final error = $_ffiBridgePrefix.${generatorOptions.ffiErrorClassName}();
      final ObjCBlock<F> onData = createOnData((W rawValue) {
        if (cancelled || controller.isClosed) {
          return;
        }
        try {
          final T decoded = decodeEvent(rawValue);
          if (!cancelled && !controller.isClosed) {
            controller.add(decoded);
          }
        } catch (e, st) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(e, st);
          }
        }
      });
      final ObjCBlock<Void Function(NSString, NSString?, NSData?)> onError =
          $_ffiBridgePrefix.ObjCBlock_ffiVoid_NSString_NSString_NSData.listener((
        NSString code,
        NSString? message,
        NSData? encodedDetails,
      ) {
        if (cancelled || controller.isClosed) {
          return;
        }
        try {
          final String codeStr = code.toDartString();
          final String? messageStr = message?.toDartString();
          final Object? details = _PigeonFfiBuffers.decode(encodedDetails);
          if (!cancelled && !controller.isClosed) {
            controller.addError(
              PlatformException(code: codeStr, message: messageStr, details: details),
            );
          }
        } catch (e, st) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(e, st);
          }
        } finally {
          terminatedFromHost = true;
          releaseHandle();
          if (!controller.isClosed) {
            unawaited(controller.close());
          }
        }
      });
      final ObjCBlock<Void Function()> onDone =
          $_ffiBridgePrefix.ObjCBlock_ffiVoid.listener(() {
        terminatedFromHost = true;
        releaseHandle();
        if (!cancelled && !controller.isClosed) {
          unawaited(controller.close());
        }
      });
      try {
        try {
          cancelHandle = start(onData, onError, onDone, error);
        } finally {
          onData.ref.release();
          onError.ref.release();
          onDone.ref.release();
        }
        if (error.code != null) {
          terminatedFromHost = true;
          releaseHandle();
          if (!cancelled && !controller.isClosed) {
            controller.addError(_wrapFfiError(error));
            unawaited(controller.close());
          }
        }
      } catch (e, st) {
        terminatedFromHost = true;
        releaseHandle();
        if (!cancelled && !controller.isClosed) {
          controller.addError(e, st);
          unawaited(controller.close());
        }
      } finally {
        error.ref.release();
      }
    },
    onCancel: () {
      cancelled = true;
      try {
        if (!terminatedFromHost) {
          cancelHandle?.cancel();
        }
      } finally {
        releaseHandle();
      }
    },
  );
  return controller.stream;
}
''');
    }
  }

  void _writeConvertNumberWrapper(Indent indent, Root root) {
    indent.newln();
    var typeNum = 4;
    indent.writeScoped(
      'Object? _convertNumberWrapperToDart($_ffiBridgePrefix.${_classNamePrefix}NumberWrapper value) {',
      '}',
      () {
        indent.writeScoped('switch (value.type) {', '}', () {
          indent.format('''
case 1:
  return value.number.longValue;
case 2:
  return value.number.doubleValue;
case 3:
  return value.number.boolValue;''');
          for (final Enum anEnum in root.enums) {
            indent.writeScoped('case ${typeNum++}:', null, () {
              indent.writeln(
                'return ${_nativeInteropExtensionName(anEnum.name)}.fromNSNumber(value.number);',
              );
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln('throw ArgumentError.value(value);');
          });
        });
      },
    );
    typeNum = 4;
    indent.writeScoped(
      '$_ffiBridgePrefix.${_classNamePrefix}NumberWrapper _convertToFfiNumberWrapper(Object value) {',
      '}',
      () {
        indent.writeScoped('switch (value) {', '}', () {
          indent.format(
            '''
case int _:
  return $_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.alloc().initWithNumber(NSNumber.alloc().initWithLong(value), type: 1);
case double _:
  return $_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.alloc().initWithNumber(NSNumber.alloc().initWithDouble(value), type: 2);
case bool _:
  return $_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.alloc().initWithNumber(NSNumber.alloc().initWithLong(value ? 1 : 0), type: 3);''',
          );
          for (final Enum anEnum in root.enums) {
            indent.writeScoped('case ${anEnum.name} _:', null, () {
              indent.writeln(
                'return $_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.alloc().initWithNumber(value.toNSNumber(), type: ${typeNum++});',
              );
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln('throw ArgumentError.value(value);');
          });
        });
      },
    );
  }

  void _writeFfiCodec(Indent indent, Root root) {
    // Sealed classes have no native object of their own, and the branches for
    // their subclasses already match every value they can hold.
    final Iterable<Class> concreteClasses = root.classes.where((Class c) => !c.isSealed);
    indent.newln();
    indent.format('''
// ignore: unused_element
class _PigeonFfiCodec {
  static Object? readTypedData($_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData? value) {
    return value == null ? null : _getValueFromPigeonTypedData(value);
  }

  static Object? readValue(ObjCObject? value, [Type? type, Type? type2]) {
    if (value == null || $_ffiBridgePrefix.${_classNamePrefix}PigeonInternalNull.isA(value)) {
      return null;
    } else if (NSNumber.isA(value)) {
      final NSNumber numValue = NSNumber.as(value);
      if (type == double) {
        return numValue.doubleValue;
      } else if (type == bool) {
        return numValue.boolValue;
      }
      ${root.enums.map((Enum enumDefinition) => '''
      else if (type == ${enumDefinition.name}) {
        return ${_nativeInteropExtensionName(enumDefinition.name)}.fromNSNumber(numValue);
      }''').join('\n')}

      return numValue.longValue;
    } else if (NSString.isA(value)) {
      return NSString.as(value).toDartString();
    } else if ($_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData.isA(value)) {
      return _getValueFromPigeonTypedData(value as $_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData);
    } else if (NSArray.isA(value)) {
      final NSArray array = NSArray.as(value);
      final List<Object?> res = <Object?>[];
      for (int i = 0; i < array.count; i++) {
        res.add(readValue(array.objectAtIndex(i), type));
      }
      return res;
    } else if (NSDictionary.isA(value)) {
      final NSDictionary dict = NSDictionary.as(value);
      final NSArray keys = dict.allKeys;
      final Map<Object?, Object?> res = <Object?, Object?>{};
      for (int i = 0; i < keys.count; i++) {
        final ObjCObject key = keys.objectAtIndex(i);
        res[readValue(key, type, type2)] = readValue(dict.objectForKey(key), type, type2);
      }
      return res;
    } else if ($_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.isA(value)) {
      return _convertNumberWrapperToDart($_ffiBridgePrefix.${_classNamePrefix}NumberWrapper.as(value));
    ${concreteClasses.map((Class dataClass) {
      final _FfiType ffiType = _FfiType.fromClass(dataClass);
      return '''
      } else if (${ffiType.getFfiName()}.isA(value)) {
        return ${_nativeInteropExtensionName(ffiType.type.baseName)}.fromFfi(${ffiType.getFfiName()}.as(value));
        ''';
    }).join()}
    } else {
    throw ArgumentError.value(value);
    }
  }

  static T writeValue<T extends ObjCObject?>(
    Object? value, {
    bool generic = false,
  }) {
    if (value == null) {
      if (_isTypeOrNullableType<T>(ObjCObject) || _isTypeOrNullableType<T>(NSObject)) {
        return $_ffiBridgePrefix.${_classNamePrefix}PigeonInternalNull() as T;
      }
      return null as T;
    }
    if (value is bool) {
      return (generic
          ? _convertToFfiNumberWrapper(value)
          : NSNumber.alloc().initWithLong(value ? 1 : 0)) as T;
    } else if (value is double) {
      return (generic
          ? _convertToFfiNumberWrapper(value)
          : NSNumber.alloc().initWithDouble(value)) as T;
      // ignore: avoid_double_and_int_checks
    } else if (value is int) {
      return (generic
          ? _convertToFfiNumberWrapper(value)
          : NSNumber.alloc().initWithLong(value)) as T;
    } else if (value is Enum) {
      return (generic
          ? _convertToFfiNumberWrapper(value)
          : NSNumber.alloc().initWithLong(value.index)) as T;
    } else if (value is String) {
      return NSString(value) as T;
    } else if (value is TypedData) {
      return _toPigeonTypedData(value) as T;
    ${root.lists.values.sorted(sortByObjectCount).map((TypeDeclaration list) {
      if (list.typeArguments.isEmpty || list.typeArguments.first.baseName == 'Object' || _containsProxyApi(list)) {
        return '';
      }
      final _FfiType ffiType = _FfiType.fromTypeDeclaration(list);
      return '''
    } else if (value is ${ffiType.type.getFullName(withNullable: false)} && _isTypeOrNullableType<${ffiType.getFfiName()}>(T)) {
      final NSMutableArray res = NSMutableArray();
      for (final ${ffiType.dartCollectionTypes} entry in value) {
        res.addObject(${ffiType.subTypeOne!.type.isNullable ? 'entry == null ? $_ffiBridgePrefix.${_classNamePrefix}PigeonInternalNull() : ' : ''}writeValue<${ffiType.subTypeOne?.getFfiCallReturnType(forceNonNullable: true) ?? 'ObjCObject'}>(entry, generic: true));
      }
      return res as T;
        ''';
    }).join()}
    } else if (value is List) {
      final NSMutableArray res = NSMutableArray();
      for (final Object? entry in value) {
        res.addObject(entry == null
            ? $_ffiBridgePrefix.${_classNamePrefix}PigeonInternalNull()
            : writeValue(entry, generic: true));
      }
      return res as T;
    ${root.maps.entries.sorted((MapEntry<String, TypeDeclaration> a, MapEntry<String, TypeDeclaration> b) => sortByObjectCount(a.value, b.value)).map((MapEntry<String, TypeDeclaration> mapType) {
      if (mapType.value.typeArguments.isEmpty || (mapType.value.typeArguments.first.baseName == 'Object' && mapType.value.typeArguments.last.baseName == 'Object') || _containsProxyApi(mapType.value)) {
        return '';
      }
      final _FfiType ffiType = _FfiType.fromTypeDeclaration(mapType.value);
      return '''
    } else if (value is ${ffiType.type.getFullName(withNullable: false)} && _isTypeOrNullableType<${ffiType.getFfiName()}>(T)) {
      final NSMutableDictionary res = NSMutableDictionary();
      for (final MapEntry${ffiType.dartCollectionTypeAnnotations} entry in value.entries) {
        res.setObject(writeValue(entry.value, generic: true), forKey: NSCopying.as(writeValue(entry.key, generic: true)));
      }
      return res as T;
        ''';
    }).join()}
    } else if (value is Map) {
      final NSMutableDictionary res = NSMutableDictionary();
      for (final MapEntry<Object?, Object?> entry in value.entries) {
        res.setObject(writeValue(entry.value, generic: true), forKey: NSCopying.as(writeValue(entry.key, generic: true)));
      }
      return res as T;
    ${concreteClasses.map((Class dataClass) {
      final _FfiType ffiType = _FfiType.fromClass(dataClass);
      return '''
      } else if (value is ${ffiType.type.baseName}) {
        return value.toFfi() as T;
        ''';
    }).join()}
    } else {
    throw ArgumentError.value(value);
    }
  }
}

/// Copies [value] into a buffer that the returned [NSData] owns and frees.
NSData _typedDataToNSData(TypedData value) {
  final int lengthInBytes = value.lengthInBytes;
  // `malloc(0)` may return null, which `NSData` can't own.
  final Pointer<Uint8> bytes = malloc<Uint8>(lengthInBytes == 0 ? 1 : lengthInBytes);
  bytes
      .asTypedList(lengthInBytes)
      .setAll(0, value.buffer.asUint8List(value.offsetInBytes, lengthInBytes));
  return NSData.dataWithBytesNoCopy\$1(
    bytes.cast<Void>(),
    length: lengthInBytes,
    freeWhenDone: true,
  );
}

$_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData _toPigeonTypedData(TypedData value) {
  final int type = switch (value) {
    Uint8List() => 0,
    Int32List() => 1,
    Int64List() => 2,
    Float32List() => 3,
    Float64List() => 4,
    _ => throw ArgumentError.value(value),
  };
  return $_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData.alloc().initWithData(
    _typedDataToNSData(value),
    type: type,
  );
}


''');
    // `bytes` is owned by `data`, so `data` must stay alive until the copy is
    // complete. `NSData` itself isn't `Finalizable`, so holding the local isn't
    // enough; holding its `ObjCObjectRef` and releasing it explicitly in
    // `finally` guarantees liveness, and frees it immediately rather than
    // waiting for its finalizer.
    indent.format('''
Object? _getValueFromPigeonTypedData($_ffiBridgePrefix.${_classNamePrefix}PigeonTypedData value) {
  final NSData data = value.data;
  final ObjCObjectRef dataRef = data.object\$.ref;
  try {
    final int lengthInBytes = data.length;
    if (lengthInBytes == 0) {
      return switch (value.type) {
        0 => Uint8List(0),
        1 => Int32List(0),
        2 => Int64List(0),
        3 => Float32List(0),
        4 => Float64List(0),
        _ => throw ArgumentError.value(value),
      };
    }
    final Pointer<Void> bytes = data.bytes;
    return switch (value.type) {
      0 => Uint8List.fromList(bytes.cast<Uint8>().asTypedList(lengthInBytes)),
      1 => Int32List.fromList(
        bytes.cast<Int32>().asTypedList(lengthInBytes ~/ 4),
      ),
      2 => Int64List.fromList(
        bytes.cast<Int64>().asTypedList(lengthInBytes ~/ 8),
      ),
      3 => Float32List.fromList(
        bytes.cast<Float>().asTypedList(lengthInBytes ~/ 4),
      ),
      4 => Float64List.fromList(
        bytes.cast<Double>().asTypedList(lengthInBytes ~/ 8),
      ),
      _ => throw ArgumentError.value(value),
    };
  } finally {
    dataRef.release();
  }
}
    ''');
  }

  /// Writes the `wrapResponse` method.
  void _writeWrapResponse(InternalDartOptions opt, Root root, Indent indent) {
    indent.newln();
    indent.writeScoped(
      'List<Object?> wrapResponse({Object? result, PlatformException? error, bool empty = false}) {',
      '}',
      () {
        indent.writeScoped('if (empty) {', '}', () {
          indent.writeln('return <Object?>[];');
        });
        indent.writeScoped('if (error == null) {', '}', () {
          indent.writeln('return <Object?>[result];');
        });
        indent.writeln('return <Object?>[error.code, error.message, error.details];');
      },
    );
  }

  void _writeDeepEquals(Indent indent) {
    indent.format(r'''
bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a is double && b is double) {
    if (a.isNaN && b.isNaN) {
      return true;
    }
    return a == b;
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        a.indexed
            .every(((int, dynamic) item) => _deepEquals(item.$2, b[item.$1]));
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) {
      return false;
    }
    for (final MapEntry<Object?, Object?> entryA in a.entries) {
      bool found = false;
      for (final MapEntry<Object?, Object?> entryB in b.entries) {
        if (_deepEquals(entryA.key, entryB.key)) {
          if (_deepEquals(entryA.value, entryB.value)) {
            found = true;
            break;
          } else {
            return false;
          }
        }
      }
      if (!found) {
        return false;
      }
    }
    return true;
  }
  return a == b;
}
''');
  }

  void _writeDeepHash(Indent indent) {
    indent.format(r'''
int _deepHash(Object? value) {
  if (value is List) {
    return Object.hashAll(value.map(_deepHash));
  }
  if (value is Map) {
    int result = 0;
    for (final MapEntry<Object?, Object?> entry in value.entries) {
      result += (_deepHash(entry.key) * 31) ^ _deepHash(entry.value);
    }
    return result;
  }
  if (value is double && value.isNaN) {
    // Normalize NaN to a consistent hash.
    return 0x7FF8000000000000.hashCode;
  }
  if (value is double && value == 0.0) {
    // Normalize -0.0 to 0.0 so they have the same hash code.
    return 0.0.hashCode;
  }
  return value.hashCode;
}
''');
  }

  static void _writeExtractReplyValueOrThrow(Indent indent) {
    indent.newln();
    indent.format('''
Object? _extractReplyValueOrThrow(
\t\tList<Object?>? replyList,
\t\tString channelName, {
\t\trequired bool isNullValid,
}) {
\tif (replyList == null) {
\t\tthrow PlatformException(
\t\t\tcode: 'channel-error',
\t\t\tmessage: 'Unable to establish connection on channel: "\$channelName".',
\t\t);
\t} else if (replyList.length > 1) {
\t\tthrow PlatformException(
\t\t\tcode: replyList[0]! as String,
\t\t\tmessage: replyList[1] as String?,
\t\t\tdetails: replyList[2],
\t\t);''');
    // On iOS we can return nil from functions to accommodate error
    // handling. Returning a nil value and not returning an error is an
    // exception.
    indent.format('''
\t} else if (!isNullValid && (replyList.isNotEmpty && replyList[0] == null)) {
\t\tthrow PlatformException(
\t\t\tcode: 'null-error',
\t\t\tmessage: 'Host platform returned null value for non-null return value.',
\t\t);
\t}
\treturn replyList.firstOrNull;
}
''');
  }

  void _writeCodecOverflowUtilities(Indent indent, List<EnumeratedType> types) {
    indent.newln();
    indent.writeln('// ignore: camel_case_types');
    indent.writeScoped('class $_overflowClassName {', '}', () {
      indent.format('''
$_overflowClassName({required this.type, required this.wrapped});

int type;
Object? wrapped;

Object encode() {
  return <Object?>[type, wrapped];
}

static $_overflowClassName decode(Object result) {
  result as List<Object?>;
  return $_overflowClassName(
    type: result[0]! as int,
    wrapped: result[1],
  );
}
''');
      indent.writeScoped('Object? unwrap() {', '}', () {
        indent.format('''
if (wrapped == null) {
  return null;
}
''');
        indent.writeScoped('switch (type) {', '}', () {
          var nonSerializedClassCount = 0;
          for (int i = totalCustomCodecKeysAllowed; i < types.length; i++) {
            if (types[i].associatedClass?.isSealed ?? false) {
              nonSerializedClassCount++;
            } else {
              indent.writeScoped(
                'case ${i - nonSerializedClassCount - totalCustomCodecKeysAllowed}:',
                '',
                () {
                  if (types[i].type == CustomTypes.customClass) {
                    indent.writeln('return ${types[i].name}.decode(wrapped!);');
                  } else if (types[i].type == CustomTypes.customEnum) {
                    indent.writeln('return ${types[i].name}.values[wrapped! as int];');
                  }
                },
              );
            }
          }
        });
        indent.writeln('return null;');
      });
    });
  }

  void _writeHostStreamMethod(
    Indent indent, {
    required String name,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required List<String> documentationComments,
    required String channelName,
    bool useNativeInterop = false,
  }) {
    addDocumentationComments(indent, documentationComments, docCommentSpec);
    final String argSignature = _getMethodParameterSignature(parameters);
    final String returnTypeString = addGenericTypes(returnType);
    final String? arguments = _getArgumentsForMethodCall(parameters);
    final listArgs = arguments == null ? 'const <Object?>[]' : '<Object?>[$arguments]';
    final String eventCast = _castValue('${varNamePrefix}event', returnType);
    indent.writeScoped('Stream<$returnTypeString> $name($argSignature) {', '}', () {
      if (useNativeInterop) {
        indent.writeScoped('if (_nativeInteropApi != null) {', '}', () {
          indent.writeln(
            'return _nativeInteropApi.$name(${parameters.map((Parameter e) => '${e.isNamed ? '${e.name}: ' : ''}${e.name}').join(', ')});',
          );
        });
      }
      indent.writeln("final ${varNamePrefix}channelName = '$channelName\$$_suffixVarName';");
      indent.writeScoped('return _pigeonChannelStream<$returnTypeString>(', ');', () {
        indent.writeln('controlChannelName: ${varNamePrefix}channelName,');
        indent.writeln('codec: $pigeonChannelCodec,');
        indent.writeln('binaryMessenger: ${varNamePrefix}binaryMessenger,');
        indent.writeln('arguments: $listArgs,');
        indent.writeln('decodeEvent: (Object? ${varNamePrefix}event) => $eventCast,');
      });
    });
  }

  static void _writeChannelStreamHelpers(Indent indent) {
    indent.newln();
    indent.format('''
class _PigeonStreamSubscriptionHandler {
  _PigeonStreamSubscriptionHandler({
    required this.onData,
    required this.onError,
    required this.onDone,
  });

  final void Function(Object? event) onData;
  final void Function(String code, String? message, Object? details) onError;
  final void Function() onDone;
}

class _PigeonChannelStreamRouter {
  _PigeonChannelStreamRouter(this.channel);

  static const int _dataFrameKind = $streamDataFrameKind;
  static const int _errorFrameKind = $streamErrorFrameKind;
  static const int _doneFrameKind = $streamDoneFrameKind;

  static int _nextSubscriptionId = 0;
  static final Map<(BinaryMessenger, String), _PigeonChannelStreamRouter> _routers =
      <(BinaryMessenger, String), _PigeonChannelStreamRouter>{};

  final BasicMessageChannel<Object?> channel;
  final Map<int, _PigeonStreamSubscriptionHandler> _subscriptions =
      <int, _PigeonStreamSubscriptionHandler>{};

  static int register({
    required String eventsChannelName,
    required MessageCodec<Object?> codec,
    required BinaryMessenger binaryMessenger,
    required _PigeonStreamSubscriptionHandler handler,
  }) {
    final (BinaryMessenger, String) key = (binaryMessenger, eventsChannelName);
    final _PigeonChannelStreamRouter router = _routers.putIfAbsent(key, () {
      final _PigeonChannelStreamRouter created = _PigeonChannelStreamRouter(
        BasicMessageChannel<Object?>(
          eventsChannelName,
          codec,
          binaryMessenger: binaryMessenger,
        ),
      );
      created._attach(key);
      return created;
    });
    final int subscriptionId = _nextSubscriptionId++;
    router._subscriptions[subscriptionId] = handler;
    return subscriptionId;
  }

  static bool unregister({
    required String eventsChannelName,
    required BinaryMessenger binaryMessenger,
    required int subscriptionId,
  }) {
    final (BinaryMessenger, String) key = (binaryMessenger, eventsChannelName);
    final _PigeonChannelStreamRouter? router = _routers[key];
    return router?._removeSubscription(key, subscriptionId) != null;
  }

  _PigeonStreamSubscriptionHandler? _removeSubscription(
    (BinaryMessenger, String) key,
    int subscriptionId,
  ) {
    final _PigeonStreamSubscriptionHandler? handler = _subscriptions.remove(subscriptionId);
    if (_subscriptions.isEmpty) {
      _routers.remove(key);
      channel.setMessageHandler(null);
    }
    return handler;
  }

  void _attach((BinaryMessenger, String) key) {
    channel.setMessageHandler((Object? message) async {
      final List<Object?> frame = message! as List<Object?>;
      final int subscriptionId = frame[0]! as int;
      final int kind = frame[1]! as int;
      switch (kind) {
        case _dataFrameKind:
          final _PigeonStreamSubscriptionHandler? handler = _subscriptions[subscriptionId];
          handler?.onData(frame[2]);
        case _errorFrameKind:
          final _PigeonStreamSubscriptionHandler? handler = _removeSubscription(
            key,
            subscriptionId,
          );
          handler?.onError(
            frame[2]! as String,
            frame[3] as String?,
            frame[4],
          );
        case _doneFrameKind:
          final _PigeonStreamSubscriptionHandler? handler = _removeSubscription(
            key,
            subscriptionId,
          );
          handler?.onDone();
      }
      return null;
    });
  }
}

Stream<T> _pigeonChannelStream<T>({
  required String controlChannelName,
  required MessageCodec<Object?> codec,
  required BinaryMessenger? binaryMessenger,
  required List<Object?> arguments,
  required T Function(Object? event) decodeEvent,
}) {
  final String eventsChannelName = '\$controlChannelName.events';
  final BasicMessageChannel<Object?> controlChannel = BasicMessageChannel<Object?>(
    controlChannelName,
    codec,
    binaryMessenger: binaryMessenger,
  );
  late final StreamController<T> controller;
  int? subscriptionId;
  bool terminatedFromHost = false;
  controller = StreamController<T>(
    onListen: () async {
      int? id;
      try {
        final int registeredId = _PigeonChannelStreamRouter.register(
          eventsChannelName: eventsChannelName,
          codec: codec,
          binaryMessenger: controlChannel.binaryMessenger,
          handler: _PigeonStreamSubscriptionHandler(
            onData: (Object? event) {
              if (controller.isClosed) {
                return;
              }
              try {
                controller.add(decodeEvent(event));
              } catch (e, st) {
                controller.addError(e, st);
              }
            },
            onError: (String code, String? message, Object? details) {
              terminatedFromHost = true;
              if (!controller.isClosed) {
                controller.addError(
                  PlatformException(code: code, message: message, details: details),
                );
                unawaited(controller.close());
              }
            },
            onDone: () {
              terminatedFromHost = true;
              if (!controller.isClosed) {
                unawaited(controller.close());
              }
            },
          ),
        );
        id = registeredId;
        subscriptionId = registeredId;
        final List<Object?>? replyList =
            await controlChannel.send(<Object?>['listen', registeredId, ...arguments])
                as List<Object?>?;
        _extractReplyValueOrThrow(
          replyList,
          controlChannelName,
          isNullValid: true,
        );
      } catch (e, st) {
        final bool wasActive = id == null ||
            _PigeonChannelStreamRouter.unregister(
              eventsChannelName: eventsChannelName,
              binaryMessenger: controlChannel.binaryMessenger,
              subscriptionId: id,
            );
        if (wasActive && !controller.isClosed) {
          terminatedFromHost = true;
          controller.addError(e, st);
          unawaited(controller.close());
        }
      }
    },
    onCancel: () async {
      final int? id = subscriptionId;
      subscriptionId = null;
      if (id == null || terminatedFromHost) {
        return;
      }
      _PigeonChannelStreamRouter.unregister(
        eventsChannelName: eventsChannelName,
        binaryMessenger: controlChannel.binaryMessenger,
        subscriptionId: id,
      );
      final List<Object?>? replyList =
          await controlChannel.send(<Object?>['cancel', id]) as List<Object?>?;
      if (replyList != null && replyList.length > 1) {
        throw PlatformException(
          code: replyList[0]! as String,
          message: replyList[1] as String?,
          details: replyList[2],
        );
      }
    },
  );
  return controller.stream;
}
''');
  }

  void _writeHostMethod(
    Indent indent, {
    required String name,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required List<String> documentationComments,
    required String channelName,
    required bool addSuffixVariable,
    bool useJni = false,
    bool useFfi = false,
  }) {
    addDocumentationComments(indent, documentationComments, docCommentSpec);
    final String argSignature = _getMethodParameterSignature(parameters);
    indent.write('Future<${addGenericTypes(returnType)}> $name($argSignature) async ');
    indent.addScoped('{', '}', () {
      if (useJni || useFfi) {
        indent.writeScoped('if (_nativeInteropApi != null) {', '}', () {
          indent.writeln(
            'return _nativeInteropApi.$name(${parameters.map((Parameter e) => '${e.isNamed ? '${e.name}: ' : ''}${e.name}').join(', ')});',
          );
        });
      }
      writeHostMethodMessageCall(
        indent,
        channelName: channelName,
        parameters: parameters,
        returnType: returnType,
        addSuffixVariable: addSuffixVariable,
      );
    });
  }

  /// Writes the message call to a host method to [indent].
  static void writeHostMethodMessageCall(
    Indent indent, {
    required String channelName,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required bool addSuffixVariable,
    bool insideAsyncMethod = true,
  }) {
    final String? arguments = _getArgumentsForMethodCall(parameters);
    final sendArgument = arguments == null ? 'null' : '<Object?>[$arguments]';

    final channelSuffix = addSuffixVariable ? '\$$_suffixVarName' : '';
    final constOrFinal = addSuffixVariable ? 'final' : 'const';
    indent.writeln("$constOrFinal ${varNamePrefix}channelName = '$channelName$channelSuffix';");
    indent.writeScoped('final ${varNamePrefix}channel = BasicMessageChannel<Object?>(', ');', () {
      indent.writeln('${varNamePrefix}channelName,');
      indent.writeln('$pigeonChannelCodec,');
      indent.writeln('binaryMessenger: ${varNamePrefix}binaryMessenger,');
    });

    const sendFutureVar = '${varNamePrefix}sendFuture';
    indent.writeln(
      'final Future<Object?> $sendFutureVar = ${varNamePrefix}channel.send($sendArgument);',
    );

    void writeReplyHandling() {
      indent.writeln('final ${varNamePrefix}replyList = await $sendFutureVar as List<Object?>?;');
      final extractCall =
          '''
_extractReplyValueOrThrow(
\t\t${varNamePrefix}replyList,
\t\t${varNamePrefix}channelName,
\t\tisNullValid: ${returnType.isNullable || returnType.isVoid},
)
''';
      if (returnType.isVoid) {
        indent.format('$extractCall;');
      } else {
        const accessor = '${varNamePrefix}replyValue';
        indent.format('final Object? $accessor = $extractCall;');
        indent.writeln('return ${_castValue(accessor, returnType)};');
      }
    }

    // If the message call is not made inside of an async method, this creates
    // an anonymous function to handle the send future.
    if (!insideAsyncMethod) {
      indent.writeScoped('() async {', '}();', writeReplyHandling);
    } else {
      writeReplyHandling();
    }
  }

  /// Writes the message call handler for a Flutter method to [indent].
  static void writeFlutterMethodMessageHandler(
    Indent indent, {
    required String name,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required String channelName,
    required bool isMockHandler,
    required bool isAsynchronous,
    bool addSuffixVariable = false,
    String nullHandlerExpression = 'api == null',
    String Function(
          String methodName,
          Iterable<Parameter> parameters,
          Iterable<String> safeArgumentNames,
        )
        onCreateApiCall =
        _createFlutterApiMethodCall,
  }) {
    indent.write('');
    indent.addScoped('{', '}', () {
      indent.writeln('final ${varNamePrefix}channel = BasicMessageChannel<Object?>(');
      indent.nest(2, () {
        final channelSuffix = addSuffixVariable ? r'$messageChannelSuffix' : '';
        indent.writeln("'$channelName$channelSuffix', $pigeonChannelCodec,");
        indent.writeln('binaryMessenger: binaryMessenger);');
      });
      final messageHandlerSetterWithOpeningParentheses = isMockHandler
          ? '_testBinaryMessengerBinding!.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(${varNamePrefix}channel, '
          : '${varNamePrefix}channel.setMessageHandler(';
      indent.write('if ($nullHandlerExpression) ');
      indent.addScoped('{', '}', () {
        indent.writeln('${messageHandlerSetterWithOpeningParentheses}null);');
      }, addTrailingNewline: false);
      indent.add(' else ');
      indent.addScoped('{', '}', () {
        indent.write('$messageHandlerSetterWithOpeningParentheses(Object? message) async ');
        indent.addScoped('{', '});', () {
          final String returnTypeString = addGenericTypes(returnType);
          const emptyReturnStatement = 'return wrapResponse(empty: true);';
          String call;
          if (parameters.isEmpty) {
            call = 'api.$name()';
          } else {
            const argsArray = 'args';
            indent.writeln('final List<Object?> $argsArray = message! as List<Object?>;');
            enumerate(parameters, (int count, NamedType arg) {
              final String argType = addGenericTypes(arg.type);
              final String argName = _getSafeArgumentName(count, arg);
              final argValue = '$argsArray[$count]';
              indent.writeln('final $argType $argName = ${_castValue(argValue, arg.type)};');
            });
            final Iterable<String> argNames = indexMap(parameters, (int index, Parameter field) {
              final String name = _getSafeArgumentName(index, field);
              return '${field.isNamed ? '${field.name}: ' : ''}$name';
            });
            call = onCreateApiCall(name, parameters, argNames);
          }
          indent.writeScoped('try {', '} ', () {
            if (returnType.isVoid) {
              if (isAsynchronous) {
                indent.writeln('await $call;');
              } else {
                indent.writeln('$call;');
              }
              indent.writeln(emptyReturnStatement);
            } else {
              if (isAsynchronous) {
                indent.writeln('final $returnTypeString output = await $call;');
              } else {
                indent.writeln('final $returnTypeString output = $call;');
              }

              const returnExpression = 'output';
              final returnStatement = isMockHandler
                  ? 'return <Object?>[$returnExpression];'
                  : 'return wrapResponse(result: $returnExpression);';
              indent.writeln(returnStatement);
            }
          }, addTrailingNewline: false);
          indent.addScoped('on PlatformException catch (e) {', '}', () {
            indent.writeln('return wrapResponse(error: e);');
          }, addTrailingNewline: false);

          indent.writeScoped('catch (e) {', '}', () {
            indent.writeln(
              "return wrapResponse(error: PlatformException(code: 'error', message: e.toString()));",
            );
          });
        });
      });
    });
  }

  static String _createFlutterApiMethodCall(
    String methodName,
    Iterable<Parameter> parameters,
    Iterable<String> safeArgumentNames,
  ) {
    return 'api.$methodName(${safeArgumentNames.join(', ')})';
  }
}

/// Converts a [TypeDeclaration] to a `code_builder` Reference.
cb.Reference refer(TypeDeclaration type, {bool asFuture = false}) {
  final String symbol = addGenericTypes(type);
  return cb.refer(asFuture ? 'Future<$symbol>' : symbol);
}

String _escapeForDartSingleQuotedString(String raw) {
  return raw.replaceAll(r'\', r'\\').replaceAll(r'$', r'\$').replaceAll(r"'", r"\'");
}

/// Creates a Dart type where all type arguments are [Object]s.
String _makeGenericTypeArguments(TypeDeclaration type) {
  if (type.typeArguments.isEmpty) {
    return addGenericTypes(type);
  }

  final withTypeArguments =
      '${type.baseName}<${type.typeArguments.map<String>((TypeDeclaration e) => 'Object?').join(', ')}>';
  return '$withTypeArguments${type.isNullable ? '?' : ''}';
}

/// Casts a value to the expected type, considering nullability, and generic
/// types.
String _castValue(String value, TypeDeclaration type) {
  final String typeWithTypeArgs = _makeGenericTypeArguments(type);
  final nullAssert = type.isNullable ? '' : '!';
  value = '$value$nullAssert';
  if (type.typeArguments.isEmpty && type.baseName == 'Object') {
    return value;
  }

  final valueWithTypeCast = '$value as $typeWithTypeArgs';

  final List<TypeDeclaration> typeArguments = type.typeArguments;
  if (typeArguments.isEmpty) {
    return valueWithTypeCast;
  }
  if (typeArguments.every((e) => e.baseName == 'Object' && e.isNullable)) {
    return valueWithTypeCast;
  }

  final nullAwareOperator = type.isNullable ? '?' : '';
  final castCall = '$nullAwareOperator.cast<${_flattenTypeArguments(typeArguments)}>()';
  return '($valueWithTypeCast)$castCall';
}

/// Whether [type] is, or has a type argument that is, a ProxyApi.
///
/// ProxyApis are only sent over method channels, so the native interop codecs
/// have no conversion for them.
bool _containsProxyApi(TypeDeclaration type) =>
    type.isProxyApi || type.typeArguments.any(_containsProxyApi);

/// Members that every JNIgen binding already has, so JNIgen renames any Java
/// member with one of these names.
const Set<String> _jniObjectMemberNames = <String>{
  'as',
  'fromReference',
  'toString',
  'hashCode',
  'runtimeType',
  'noSuchMethod',
  'reference',
  'isA',
  'isInstanceOf',
  'isReleased',
  'isNull',
  'use',
  'release',
  'releasedBy',
  'jClass',
  'type',
};

/// Dart reserved words that JNIgen can't use as method names.
const Set<String> _jniReservedMethodNames = <String>{
  'assert',
  'await',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'default',
  'do',
  'else',
  'enum',
  'extends',
  'false',
  'final',
  'finally',
  'for',
  'if',
  'in',
  'is',
  'new',
  'null',
  'rethrow',
  'return',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'var',
  'void',
  'while',
  'with',
  'yield',
};

enum _JniMemberKind { method, getter, setter }

/// A Dart member that JNIgen generates for a Java method.
class _JniMember {
  const _JniMember(this.name, this.kind);

  final String name;
  final _JniMemberKind kind;

  /// Dart code that uses this member on [receiver], passing [arguments] to a
  /// method or assigning them to a setter.
  String access(String receiver, [String arguments = '']) {
    return switch (kind) {
      _JniMemberKind.method => '$receiver.$name($arguments)',
      _JniMemberKind.getter => '$receiver.$name',
      _JniMemberKind.setter => '$receiver.$name = $arguments',
    };
  }
}

/// Whether the native interop file for [root] routes registrations by engine,
/// which is the case whenever it has a HostApi or FlutterApi.
bool _hasNativeInteropEngineKeyedApis(Root root) =>
    root.apis.any((Api api) => api is AstHostApi || api is AstFlutterApi);

/// Predicts the names JNIgen gives the Dart members of one binding class.
///
/// This mirrors JNIgen 1.0.1's renamer
/// (https://github.com/dart-lang/native/blob/jnigen-v1.0.1/pkgs/jnigen/lib/src/bindings/renamer.dart):
/// members are named in declaration order, Java getters and setters on classes
/// (but not interfaces) become Dart properties, names that are already taken
/// get a `$<count>` suffix, and Dart reserved words get a `$` suffix.
class _JniBindingNamer {
  /// [declaredFirst] are the names of methods that the Kotlin class declares
  /// before the ones Pigeon will ask about.
  _JniBindingNamer({required this.isInterface, Iterable<String> declaredFirst = const <String>[]}) {
    for (final name in <String>[
      ..._jniObjectMemberNames,
      if (isInterface) ...<String>['implement', 'implementIn'],
    ]) {
      _counts[name] = 1;
    }
    declaredFirst.forEach(_claim);
  }

  final bool isInterface;
  final Map<String, int> _counts = <String, int>{};
  final Map<String, String> _propertyNames = <String, String>{};

  /// Names the next Java method of the class.
  ///
  /// [propertyType] identifies the type a getter returns or a setter takes,
  /// because JNIgen only gives a getter and setter the same name when their
  /// types match.
  _JniMember next(
    String javaName, {
    int parameterCount = 0,
    bool returnsVoid = false,
    bool returnsPrimitiveBool = false,
    bool isSuspend = false,
    String propertyType = '',
  }) {
    _JniMemberKind kind = _JniMemberKind.method;
    var rawName = javaName;
    if (!isInterface && !isSuspend) {
      if (RegExp(r'^get[A-Z]').hasMatch(javaName) && parameterCount == 0 && !returnsVoid) {
        kind = _JniMemberKind.getter;
        rawName = _jniPropertyName(javaName);
      } else if (RegExp(r'^is[A-Z]').hasMatch(javaName) &&
          parameterCount == 0 &&
          returnsPrimitiveBool) {
        kind = _JniMemberKind.getter;
      } else if (RegExp(r'^set[A-Z]').hasMatch(javaName) && parameterCount == 1 && returnsVoid) {
        kind = _JniMemberKind.setter;
        rawName = _jniPropertyName(javaName);
      }
    }
    if (kind == _JniMemberKind.method) {
      return _JniMember(_claim(rawName), kind);
    }
    final propertySignature = '$propertyType $rawName';
    final String name = _propertyNames[propertySignature] ??= _claim(rawName);
    return _JniMember(name, kind);
  }

  /// Names the getter Kotlin generates for the property [propertyName].
  _JniMember nextKotlinGetter(String propertyName, {required TypeDeclaration type}) {
    return next(
      _kotlinGetterName(propertyName),
      returnsPrimitiveBool: _isJvmPrimitiveBool(type),
      propertyType: _jvmTypeKey(type),
    );
  }

  /// Names a method of a Pigeon API.
  _JniMember nextApiMethod(Method method, {bool hybrid = false}) {
    final int parameterCount = hybrid
        ? method.parameters.where((Parameter p) => isNativeInteropDirectType(p.type)).length +
              (nativeInteropEncodedParameters(method.parameters).isNotEmpty ? 1 : 0)
        : method.parameters.length;
    if (method.isStream) {
      return next(method.name, parameterCount: parameterCount + 1);
    }
    final String propertyType;
    if (hybrid) {
      if (method.returnType.isVoid) {
        if (nativeInteropEncodedParameters(method.parameters).isNotEmpty) {
          propertyType = 'Uint8List';
        } else {
          final TypeDeclaration? firstType = method.parameters.firstOrNull?.type;
          propertyType = firstType == null ? '' : _hybridJvmTypeKey(firstType);
        }
      } else {
        propertyType = _hybridJvmTypeKey(method.returnType);
      }
    } else {
      final TypeDeclaration? type = method.returnType.isVoid
          ? method.parameters.firstOrNull?.type
          : method.returnType;
      propertyType = type == null ? '' : _jvmTypeKey(type);
    }
    return next(
      method.name,
      parameterCount: parameterCount,
      returnsVoid: method.returnType.isVoid,
      returnsPrimitiveBool: _isJvmPrimitiveBool(method.returnType),
      isSuspend: method.isAsynchronous,
      propertyType: propertyType,
    );
  }

  String _claim(String name) {
    final int? count = _counts[name];
    if (count != null) {
      _counts[name] = count + 1;
      return '$name\$$count';
    }
    _counts[name] = 1;
    return _jniReservedMethodNames.contains(name) ? '$name\$' : name;
  }

  static String _jniPropertyName(String accessorName) {
    final String property = accessorName.substring(3);
    return '${property[0].toLowerCase()}${property.substring(1)}';
  }

  /// Kotlin keeps the name of an `is` property, regardless of its type, as
  /// the name of its getter.
  static String _kotlinGetterName(String propertyName) {
    if (RegExp(r'^is[^a-z]').hasMatch(propertyName)) {
      return propertyName;
    }
    return 'get${propertyName[0].toUpperCase()}${propertyName.substring(1)}';
  }

  /// Only non-null Kotlin `Boolean`s compile to the JVM `boolean` that JNIgen
  /// requires for an `is` getter.
  static bool _isJvmPrimitiveBool(TypeDeclaration type) =>
      type.baseName == 'bool' && !type.isNullable;

  static String _jvmTypeKey(TypeDeclaration type) {
    const primitives = <String>{'bool', 'int', 'double'};
    final boxed = type.isNullable && primitives.contains(type.baseName) ? '?' : '';
    return '${type.getFullName(withNullable: false)}$boxed';
  }

  static String _hybridJvmTypeKey(TypeDeclaration type) {
    if (nativeInteropReturnsBuffer(type)) {
      return 'Uint8List';
    }
    if (type.isEnum) {
      return 'int';
    }
    return _jvmTypeKey(type);
  }
}

/// The words that stop Swift from adding `With` when it infers an
/// Objective-C selector.
///
/// From https://github.com/swiftlang/swift/blob/main/lib/Basic/PartsOfSpeech.def.
const Set<String> _swiftPrepositions = <String>{
  'above',
  'after',
  'along',
  'alongside',
  'as',
  'at',
  'before',
  'below',
  'by',
  'following',
  'for',
  'from',
  'given',
  'in',
  'including',
  'inside',
  'into',
  'matching',
  'of',
  'on',
  'passing',
  'preceding',
  'since',
  'to',
  'until',
  'using',
  'via',
  'when',
  'with',
  'within',
};

/// Returns the first piece of the Objective-C selector that Swift infers for
/// an `@objc` method or initializer named [baseName] whose first argument
/// label is [label], which FFIgen uses as the name of the Dart binding.
///
/// Swift joins them with `With`, unless the last word of [baseName] or the
/// first word of [label] is a preposition. For example, `signIn(value:)`
/// becomes `signInValue:`, but `signOut(value:)` becomes `signOutWithValue:`.
String _swiftObjcSelectorFirstPiece(String baseName, String label) {
  if (label.isEmpty) {
    return baseName;
  }
  final bool addWith =
      !_swiftPrepositions.contains(_swiftLastWord(baseName).toLowerCase()) &&
      !_swiftPrepositions.contains(_swiftFirstWord(label).toLowerCase());
  return '$baseName${addWith ? 'With' : ''}${label[0].toUpperCase()}${label.substring(1)}';
}

bool _isAsciiUppercase(String text, int index) {
  final int codeUnit = text.codeUnitAt(index);
  return codeUnit >= 0x41 && codeUnit <= 0x5A;
}

bool _isAsciiLowercase(String text, int index) {
  final int codeUnit = text.codeUnitAt(index);
  return codeUnit >= 0x61 && codeUnit <= 0x7A;
}

/// Returns the first word of [name], split like Swift's
/// `camel_case::getFirstWord`.
String _swiftFirstWord(String name) {
  if (name.isEmpty || name.startsWith('_')) {
    return name.isEmpty ? '' : '_';
  }
  var end = 0;
  while (end < name.length && _isAsciiUppercase(name, end)) {
    end++;
  }
  if (end > 1) {
    // An acronym ends before its last capital letter when that letter starts
    // the next word, like `URL` in `URLFor`.
    return name.substring(0, end < name.length && _isAsciiLowercase(name, end) ? end - 1 : end);
  }
  while (end < name.length && !_isAsciiUppercase(name, end) && name[end] != '_') {
    end++;
  }
  return name.substring(0, end);
}

/// Returns the last word of [name], split like Swift's
/// `camel_case::getLastWord`.
String _swiftLastWord(String name) {
  int start = name.length;
  while (start > 0 && !_isAsciiUppercase(name, start - 1) && name[start - 1] != '_') {
    start--;
  }
  if (start == 0) {
    return name;
  }
  if (name[start - 1] == '_') {
    return start == name.length ? '_' : name.substring(start);
  }
  if (start < name.length) {
    return name.substring(start - 1);
  }
  // The name ends with an acronym, like `ID` in `lookUpID`.
  while (start > 0 && _isAsciiUppercase(name, start - 1)) {
    start--;
  }
  return name.substring(start);
}

/// Returns an argument name that can be used in a context where it is possible to collide.
String _getSafeArgumentName(int count, NamedType field) =>
    field.name.isEmpty ? 'arg$count' : 'arg_${field.name}';

/// Generates a parameter name if one isn't defined.
String getParameterName(int count, NamedType field) =>
    field.name.isEmpty ? 'arg$count' : field.name;

/// Uses [_getSafeArgumentName]s, so callers must refer to the parameters by
/// those names.
String _getJniMethodParameterSignature(
  Iterable<Parameter> parameters, {
  bool addTrailingComma = false,
  bool isAsynchronous = false,
}) {
  if (parameters.isEmpty) {
    return '';
  }
  final comma = addTrailingComma || parameters.length > 1 ? ',' : '';
  return indexMap(parameters, (int index, Parameter parameter) {
    final _JniType jniType = _JniType.fromTypeDeclaration(parameter.type);
    final String type = jniType.getJniCallReturnType(
      false,
      isParameter: true,
      isAsynchronous: isAsynchronous,
    );
    return '$type ${_getSafeArgumentName(index, parameter)}$comma';
  }).join();
}

String _getFfiMethodParameterSignature(
  Iterable<Parameter> parameters, {
  bool addTrailingComma = false,
  bool isAsynchronous = false,
}) {
  if (parameters.isEmpty) {
    return '';
  }
  final comma = addTrailingComma || parameters.length > 1 ? ',' : '';
  return parameters.map((Parameter parameter) {
    final _FfiType ffiType = _FfiType.fromTypeDeclaration(parameter.type);
    final String type = ffiType.getFfiCallReturnType();
    return '$type ${parameter.name}$comma';
  }).join();
}

/// Generates the parameters code for [func]
/// Example: (func, getParameterName) -> 'String? foo, int bar'
String _getMethodParameterSignature(
  Iterable<Parameter> parameters, {
  bool addTrailingComma = false,
  bool useJni = false,
  bool useFfi = false,
  bool isAsynchronous = false,
}) {
  var signature = '';
  if (parameters.isEmpty) {
    return signature;
  }
  if (useJni) {
    return _getJniMethodParameterSignature(
      parameters,
      addTrailingComma: addTrailingComma,
      isAsynchronous: isAsynchronous,
    );
  }
  if (useFfi) {
    return _getFfiMethodParameterSignature(
      parameters,
      addTrailingComma: addTrailingComma,
      isAsynchronous: isAsynchronous,
    );
  }

  final List<Parameter> requiredPositionalParams = parameters
      .where((Parameter p) => p.isPositional && !p.isOptional)
      .toList();
  final List<Parameter> optionalPositionalParams = parameters
      .where((Parameter p) => p.isPositional && p.isOptional)
      .toList();
  final List<Parameter> namedParams = parameters.where((Parameter p) => !p.isPositional).toList();

  String getParameterString(Parameter p) {
    final required = p.isRequired && !p.isPositional ? 'required ' : '';

    final String type = addGenericTypes(p.type);

    final defaultValue = p.defaultValue == null ? '' : ' = ${p.defaultValue}';
    return '$required$type ${p.name}$defaultValue';
  }

  final String baseParameterString = requiredPositionalParams
      .map((Parameter p) => getParameterString(p))
      .join(', ');
  final String optionalParameterString = optionalPositionalParams
      .map((Parameter p) => getParameterString(p))
      .join(', ');
  final String namedParameterString = namedParams
      .map((Parameter p) => getParameterString(p))
      .join(', ');

  // Parameter lists can end with either named or optional positional parameters, but not both.
  if (requiredPositionalParams.isNotEmpty) {
    signature = baseParameterString;
  }
  final trailingComma = optionalPositionalParams.isNotEmpty || namedParams.isNotEmpty ? ',' : '';
  final baseParams = signature.isNotEmpty ? '$signature$trailingComma ' : '';
  if (optionalPositionalParams.isNotEmpty) {
    final trailingComma = requiredPositionalParams.length + optionalPositionalParams.length > 2
        ? ','
        : '';
    return '$baseParams[$optionalParameterString$trailingComma]';
  }
  if (namedParams.isNotEmpty) {
    final trailingComma =
        addTrailingComma || requiredPositionalParams.length + namedParams.length > 2 ? ', ' : '';
    return '$baseParams{$namedParameterString$trailingComma}';
  }
  return signature;
}

/// Converts a [List] of [TypeDeclaration]s to a comma separated [String] to be
/// used in Dart code.
String _flattenTypeArguments(List<TypeDeclaration> args) {
  return args
      .map<String>(
        (TypeDeclaration arg) => arg.typeArguments.isEmpty
            ? '${arg.baseName}${arg.isNullable ? '?' : ''}'
            : '${arg.baseName}<${_flattenTypeArguments(arg.typeArguments)}>${arg.isNullable ? '?' : ''}',
      )
      .join(', ');
}

/// Returns the string representation of a [TypeDeclaration], including type
/// arguments and a nullability suffix, if the type is nullable.
String addGenericTypes(TypeDeclaration type, {bool useJni = false, bool useFfi = false}) {
  final List<TypeDeclaration> typeArguments = type.typeArguments;
  final String genericType = switch (type.baseName) {
    'List' =>
      typeArguments.isEmpty ? 'List<Object?>' : 'List<${_flattenTypeArguments(typeArguments)}>',
    'Map' =>
      typeArguments.isEmpty
          ? 'Map<Object?, Object?>'
          : 'Map<${_flattenTypeArguments(typeArguments)}>',
    _ =>
      useJni
          ? _JniType.fromTypeDeclaration(type).jniName
          : useFfi
          ? _FfiType.fromTypeDeclaration(type).getFfiName()
          : type.baseName,
  };
  return type.isNullable ? '$genericType?' : genericType;
}

/// Converts [inputPath] to a posix absolute path.
String _posixify(String inputPath) {
  final context = path.Context(style: path.Style.posix);
  return context.fromUri(path.toUri(path.absolute(inputPath)));
}

String? _getArgumentsForMethodCall(Iterable<Parameter> parameters) {
  if (parameters.isNotEmpty) {
    return indexMap(parameters, (int index, NamedType type) {
      final String name = getParameterName(index, type);
      return name;
    }).join(', ');
  }
  return null;
}

/// Returns true if the generated code should use native interop (FFI or JNI).
bool usesNativeInterop(InternalDartOptions options) {
  return options.useFfi || options.useJni;
}

/// Returns the path of the generated native interop Dart file corresponding to
/// [dartOutPath].
String getNativeInteropDartPath(String dartOutPath) {
  if (dartOutPath.endsWith('.g.dart')) {
    return '${dartOutPath.substring(0, dartOutPath.length - '.g.dart'.length)}.native_interop.g.dart';
  }
  if (dartOutPath.endsWith('.gen.dart')) {
    return '${dartOutPath.substring(0, dartOutPath.length - '.gen.dart'.length)}.native_interop.gen.dart';
  }
  if (dartOutPath.endsWith('.dart')) {
    return '${dartOutPath.substring(0, dartOutPath.length - '.dart'.length)}.native_interop.dart';
  }
  return '$dartOutPath.native_interop.dart';
}

String _nativeInteropExtensionName(String typeName) => '$classNamePrefix${typeName}NativeInterop';

extension _DartJniStreamPayloadKind on NativeInteropStreamPayloadKind {
  String get dartCallbackClassName => switch (this) {
    NativeInteropStreamPayloadKind.int64 => '_PigeonJniIntStreamCallback',
    NativeInteropStreamPayloadKind.float64 => '_PigeonJniDoubleStreamCallback',
    NativeInteropStreamPayloadKind.boolean => '_PigeonJniBoolStreamCallback',
    NativeInteropStreamPayloadKind.string => '_PigeonJniStringStreamCallback',
    NativeInteropStreamPayloadKind.bytes => '_PigeonJniBytesStreamCallback',
    NativeInteropStreamPayloadKind.encoded => '_PigeonJniStreamCallback',
  };

  String get dartJniWireType => switch (this) {
    NativeInteropStreamPayloadKind.int64 => 'int',
    NativeInteropStreamPayloadKind.float64 => 'double',
    NativeInteropStreamPayloadKind.boolean => 'bool',
    NativeInteropStreamPayloadKind.string => 'JString?',
    NativeInteropStreamPayloadKind.bytes => 'JByteArray?',
    NativeInteropStreamPayloadKind.encoded => 'JByteArray',
  };
}
