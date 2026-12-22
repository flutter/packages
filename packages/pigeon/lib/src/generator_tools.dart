// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart' as yaml;

import 'ast.dart';
import 'generator.dart';

/// The current version of pigeon.
///
/// This must match the version in pubspec.yaml.
const String pigeonVersion = '31.2.0';

/// Default plugin package name.
const String defaultPluginPackageName = 'dev.flutter.pigeon';

/// The default instance name string for native interop generated APIs.
const String defaultNativeInteropInstanceName =
    'PigeonDefaultClassName32uh4ui3lh445uh4h3l2l455g4y34u';

/// Wire-format frame kind tag for a data event on a multiplexed `@HostApi` stream.
const int streamDataFrameKind = 0;

/// Wire-format frame kind tag for a terminal error on a multiplexed `@HostApi` stream.
const int streamErrorFrameKind = 1;

/// Wire-format frame kind tag for end-of-stream on a multiplexed `@HostApi` stream.
const int streamDoneFrameKind = 2;

/// Wire payload representation for a Native Interop `@HostApi` `Stream<T>`
/// method's `onData` callback.
///
/// Non-nullable primitives (`int`, `double`, `bool`), strings (`String`,
/// `String?`), and byte buffers (`Uint8List`, `Uint8List?`) bypass
/// `PigeonInteropCodec` and pass values directly across JNI/FFI.
/// All other element types (nullable primitives, enums, classes, lists, maps,
/// etc.) are serialized through `PigeonInteropCodec`.
enum NativeInteropStreamPayloadKind {
  /// Non-nullable `int` (Kotlin `Long`, Swift `Int64`, Dart `int`).
  int64,

  /// Non-nullable `double` (Kotlin `Double`, Swift `Double`, Dart `double`).
  float64,

  /// Non-nullable `bool` (Kotlin `Boolean`, Swift `Bool`, Dart `bool`).
  boolean,

  /// `String` or `String?` (Kotlin `String?`, Swift `String?`, Dart `JString?` / `NSString?`).
  string,

  /// `Uint8List` or `Uint8List?` (Kotlin `ByteArray?`, Swift `NSData?`, Dart `JByteArray?` / `NSData?`).
  bytes,

  /// Any other type serialized via `PigeonInteropCodec` (`ByteArray` / `NSData?`).
  encoded;

  /// The Kotlin/JNI callback interface suffix for this payload kind.
  String get jniCallbackInterfaceSuffix => switch (this) {
    NativeInteropStreamPayloadKind.int64 => 'PigeonIntStreamCallback',
    NativeInteropStreamPayloadKind.float64 => 'PigeonDoubleStreamCallback',
    NativeInteropStreamPayloadKind.boolean => 'PigeonBoolStreamCallback',
    NativeInteropStreamPayloadKind.string => 'PigeonStringStreamCallback',
    NativeInteropStreamPayloadKind.bytes => 'PigeonBytesStreamCallback',
    NativeInteropStreamPayloadKind.encoded => 'PigeonStreamCallback',
  };
}

/// Returns the [NativeInteropStreamPayloadKind] for a streaming `@HostApi`
/// method's element [returnType].
NativeInteropStreamPayloadKind nativeInteropStreamPayloadKind(TypeDeclaration returnType) {
  if (returnType.isEnum) {
    return NativeInteropStreamPayloadKind.encoded;
  }
  return switch (returnType.baseName) {
    'int' when !returnType.isNullable => NativeInteropStreamPayloadKind.int64,
    'double' when !returnType.isNullable => NativeInteropStreamPayloadKind.float64,
    'bool' when !returnType.isNullable => NativeInteropStreamPayloadKind.boolean,
    'String' => NativeInteropStreamPayloadKind.string,
    'Uint8List' => NativeInteropStreamPayloadKind.bytes,
    _ => NativeInteropStreamPayloadKind.encoded,
  };
}

/// Returns the set of [NativeInteropStreamPayloadKind]s used by streaming
/// `@HostApi` methods in [root], in declaration order.
Set<NativeInteropStreamPayloadKind> nativeInteropStreamPayloadKinds(Root root) {
  return <NativeInteropStreamPayloadKind>{
    for (final AstHostApi api in root.apis.whereType<AstHostApi>())
      for (final Method method in api.methods)
        if (method.isStream) nativeInteropStreamPayloadKind(method.returnType),
  };
}

/// How native interop (`KotlinOptions.useJni` and `SwiftOptions.useFfi`) moves
/// values between Dart and the host platform.
///
/// This option is temporary. It exists so that the [hybrid] transport can be
/// adopted and benchmarked before it becomes the only transport.
@internal
enum NativeInteropTransport {
  /// Converts every value to a graph of native objects.
  ///
  /// Each non-scalar field and each collection element costs at least one
  /// call across the language boundary, so large data classes and collections
  /// are slow.
  objects,

  /// Passes scalars, strings, enums and typed data directly, and encodes all
  /// data class, `List`, `Map` and `Object` arguments of a call into one
  /// buffer.
  ///
  /// Each API call makes exactly one call across the language boundary,
  /// however large its arguments are.
  hybrid;

  /// Returns the transport named [name], or `null` if [name] is `null`.
  static NativeInteropTransport? fromName(String? name) {
    if (name == null) {
      return null;
    }
    return NativeInteropTransport.values.firstWhere(
      (NativeInteropTransport transport) => transport.name == name,
      orElse: () => throw ArgumentError.value(
        name,
        'nativeInteropTransport',
        'Must be one of ${NativeInteropTransport.values.map((NativeInteropTransport t) => t.name).join(', ')}',
      ),
    );
  }
}

/// Converts any path containing Windows backslashes into a POSIX-style path.
String posixPath(String inputPath) => inputPath.replaceAll(r'\', '/');

/// Returns the filename for generated FFIgen config files based on [inputPath].
String getFfigenConfigFileName([String? inputPath]) {
  if (inputPath == null || inputPath.isEmpty) {
    return 'ffigen_config.dart';
  }
  final String baseName = path.posix.basenameWithoutExtension(posixPath(inputPath));
  return '${baseName}_ffigen_config.dart';
}

/// Returns the filename for generated JNIgen config files based on [inputPath].
String getJnigenConfigFileName([String? inputPath]) {
  if (inputPath == null || inputPath.isEmpty) {
    return 'jnigen_config.dart';
  }
  final String baseName = path.posix.basenameWithoutExtension(posixPath(inputPath));
  return '${baseName}_jnigen_config.dart';
}

/// Default relative path for generated FFIgen config files.
final String ffigenConfigPath = path.posix.join('tool', 'pigeon', getFfigenConfigFileName());

/// Default relative path for generated JNIgen config files.
final String jnigenConfigPath = path.posix.join('tool', 'pigeon', getJnigenConfigFileName());

/// Returns the path to the FFIgen config file in [appDirectory] and optional [inputPath].
String getFfigenConfigPath(String appDirectory, [String? inputPath]) {
  return path.posix.join(
    posixPath(appDirectory),
    'tool',
    'pigeon',
    getFfigenConfigFileName(inputPath),
  );
}

/// Returns the path to the JNIgen config file in [appDirectory] and optional [inputPath].
String getJnigenConfigPath(String appDirectory, [String? inputPath]) {
  return path.posix.join(
    posixPath(appDirectory),
    'tool',
    'pigeon',
    getJnigenConfigFileName(inputPath),
  );
}

/// Computes a posix relative path from [fromPath] to [targetPath], safely
/// handling empty strings, unnormalized paths, and cross-directory steps.
String makeRelative(String targetPath, String fromPath) {
  final String absTarget = path.isAbsolute(targetPath)
      ? posixPath(path.normalize(targetPath))
      : posixPath(path.normalize(path.absolute(targetPath)));
  final String absFrom = path.isAbsolute(fromPath)
      ? posixPath(path.normalize(fromPath))
      : posixPath(path.normalize(path.absolute(fromPath)));
  return path.posix.relative(absTarget, from: absFrom);
}

/// Returns true if [child] is the same path as or inside [parent].
bool isWithinOrEquals(String parent, String child) {
  final String normalizedParent = posixPath(parent);
  final String normalizedChild = posixPath(child);
  return path.posix.equals(normalizedParent, normalizedChild) ||
      path.posix.isWithin(normalizedParent, normalizedChild);
}

/// Read all the content from [stdin] to a String.
String readStdin() {
  final bytes = <int>[];
  int byte = stdin.readByteSync();
  while (byte >= 0) {
    bytes.add(byte);
    byte = stdin.readByteSync();
  }
  return utf8.decode(bytes);
}

/// True if the generator line number should be printed out at the end of newlines.
bool debugGenerators = false;

/// A helper class for managing indentation, wrapping a [StringBuffer].
class Indent {
  int _count = 0;
  final StringBuffer _buffer = StringBuffer();

  @override
  String toString() => _buffer.toString();

  /// String used for newlines (ex "\n").
  String get newline {
    if (debugGenerators) {
      final List<String> frames = StackTrace.current.toString().split('\n');
      return ' //${frames.firstWhere((String x) => x.contains('_generator.dart'))}\n';
    } else {
      return '\n';
    }
  }

  /// String used to represent a tab.
  final String tab = '  ';

  /// Increase the indentation level.
  void inc([int level = 1]) {
    _count += level;
  }

  /// Decrement the indentation level.
  void dec([int level = 1]) {
    _count -= level;
  }

  /// Returns the String representing the current indentation.
  String str() {
    var result = '';
    for (var i = 0; i < _count; i++) {
      result += tab;
    }
    return result;
  }

  /// Replaces the newlines and tabs of [input] and adds the result to the
  /// stream.
  ///
  /// If the [trimIndentation] parameter is true, this function also finds the
  /// smallest leading space count and trims the beginning of all lines by this
  /// number.
  void format(
    String input, {
    bool leadingSpace = true,
    bool trailingNewline = true,
    bool trimIndentation = true,
  }) {
    final List<String> lines = input.split('\n');

    final int indentationToRemove = !trimIndentation
        ? 0
        : lines
              .where((String line) => line.trim().isNotEmpty)
              .map((String line) => line.length - line.trimLeft().length)
              .reduce(min);

    for (var i = 0; i < lines.length; ++i) {
      final String line = lines[i].length >= indentationToRemove
          ? lines[i].substring(indentationToRemove)
          : lines[i];

      if (i == 0 && !leadingSpace) {
        add(line.replaceAll('\t', tab));
      } else if (line.isNotEmpty) {
        write(line.replaceAll('\t', tab));
      }
      if (trailingNewline || i < lines.length - 1) {
        addln('');
      }
    }
  }

  /// Scoped increase of the indent level.
  ///
  /// For the execution of [func] the indentation will be incremented.
  void addScoped(
    String? begin,
    String? end,
    void Function() func, {
    bool addTrailingNewline = true,
    int nestCount = 1,
  }) {
    if (begin != null) {
      _buffer.write(begin + newline);
    }
    nest(nestCount, func);
    if (end != null && end.isNotEmpty) {
      _buffer.write(str() + end);
      if (addTrailingNewline) {
        _buffer.write(newline);
      }
    }
  }

  /// Like [addScoped] but writes the current indentation.
  void writeScoped(
    String? begin,
    String? end,
    void Function() func, {
    int nestCount = 1,
    bool addTrailingNewline = true,
  }) {
    addScoped(
      str() + (begin ?? ''),
      end,
      func,
      nestCount: nestCount,
      addTrailingNewline: addTrailingNewline,
    );
  }

  /// Starts a chainable scope that writes [begin], indents [func] by
  /// [nestCount], and closes with the delimiter passed to [ScopeBuilder.end].
  ///
  /// Passing `null` for [begin] omits the opening line while still indenting
  /// [func] and emitting the closing delimiter.
  ///
  /// Use [mode] to control whether this branch is emitted as a normal scope
  /// ([ScopeMode.scoped]), emits only [func] without delimiters or extra
  /// indentation ([ScopeMode.bodyOnly]), is skipped ([ScopeMode.skip]), or
  /// stops the entire chain ([ScopeMode.stopChain]).
  ///
  /// Set [addLeadingIndentation] to `false` to continue a line already started
  /// with [write] or [add] (equivalent to [addScoped]).
  @useResult
  ScopeBuilder scoped(
    String? begin,
    void Function() func, {
    ScopeMode mode = ScopeMode.scoped,
    int nestCount = 1,
    bool addLeadingIndentation = true,
  }) {
    return ScopeBuilder._(this, begin, func, mode, nestCount, addLeadingIndentation);
  }

  /// Scoped increase of the indent level.
  ///
  /// For the execution of [func] the indentation will be incremented by the given amount.
  void nest(int count, void Function() func) {
    inc(count);
    func();
    dec(count);
  }

  /// Add [text] with indentation and a newline.
  void writeln(String text) {
    if (text.isEmpty) {
      _buffer.write(newline);
    } else {
      _buffer.write(str() + text + newline);
    }
  }

  /// Add [text] with indentation.
  void write(String text) {
    _buffer.write(str() + text);
  }

  /// Add [text] with a newline.
  void addln(String text) {
    _buffer.write(text + newline);
  }

  /// Just adds [text].
  void add(String text) {
    _buffer.write(text);
  }

  /// Adds [lines] number of newlines.
  void newln([int lines = 1]) {
    for (; lines > 0; lines--) {
      _buffer.write(newline);
    }
  }
}

/// Controls how an individual branch in a [ScopeBuilder] is emitted.
enum ScopeMode {
  /// Emits the branch's `begin` line, indents its body, and contributes to the
  /// closing `end` delimiter.
  scoped,

  /// Executes the branch's body directly at the current indentation level
  /// without emitting `begin`, extra indentation, or `end`.
  bodyOnly,

  /// Omits this branch completely and continues evaluating subsequent chained
  /// branches.
  skip,

  /// Omits this branch and stops evaluating any subsequent chained branches.
  /// If an earlier branch was emitted with [scoped], the closing `end`
  /// delimiter is still emitted.
  stopChain,
}

/// A fluent builder returned by [Indent.scoped] for emitting single or chained
/// scopes (such as `MainActor.assumeIsolated { ... }`, `#if` / `#else` /
/// `#endif`, `if` / `} else if` / `} else` / `}`, or `try` / `} catch` /
/// `} finally` / `}`).
///
/// Branches are emitted eagerly as [Indent.scoped] and [chained] are called;
/// call [end] to emit the closing delimiter.
class ScopeBuilder {
  ScopeBuilder._(
    this._indent,
    String? begin,
    void Function() func,
    ScopeMode mode,
    this._defaultNestCount,
    this._addLeadingIndentation,
  ) {
    _emitBranch(begin, func, mode, _defaultNestCount);
  }

  final Indent _indent;
  final int _defaultNestCount;
  final bool _addLeadingIndentation;
  bool _hasEmittedBranch = false;
  bool _hasScopedBranch = false;
  bool _stopped = false;

  void _emitBranch(String? begin, void Function() func, ScopeMode mode, int nestCount) {
    if (_stopped) {
      return;
    }
    switch (mode) {
      case ScopeMode.stopChain:
        _stopped = true;
      case ScopeMode.skip:
        break;
      case ScopeMode.bodyOnly:
        func();
        _hasEmittedBranch = true;
      case ScopeMode.scoped:
        final bool useLeadingIndent = _hasEmittedBranch || _addLeadingIndentation;
        final String? openingLine = begin == null
            ? null
            : (useLeadingIndent && begin.isNotEmpty ? _indent.str() + begin : begin);
        _indent.addScoped(openingLine, null, func, nestCount: nestCount);
        _hasEmittedBranch = true;
        _hasScopedBranch = true;
    }
  }

  /// Appends a chained branch (such as `#else`, `#elseif ...`,
  /// `} else if (...) {`, `} else {`, or `} catch (e) {`) to this scope.
  ///
  /// Passing `null` for [begin] omits the opening line while still indenting
  /// [func]. When [nestCount] is omitted (`null`), this branch inherits the
  /// `nestCount` passed to [Indent.scoped].
  ///
  /// Use [mode] to control whether this branch is emitted as a normal scope
  /// ([ScopeMode.scoped]), emits only [func] unwrapped ([ScopeMode.bodyOnly]),
  /// is skipped ([ScopeMode.skip]), or stops the chain ([ScopeMode.stopChain]).
  @useResult
  ScopeBuilder chained(
    String? begin,
    void Function() func, {
    ScopeMode mode = ScopeMode.scoped,
    int? nestCount,
  }) {
    _emitBranch(begin, func, mode, nestCount ?? _defaultNestCount);
    return this;
  }

  /// Emits the closing [end] delimiter to the underlying [Indent].
  ///
  /// The closing [end] delimiter is emitted if and only if at least one branch
  /// was emitted with [ScopeMode.scoped].
  void end(String? end, {bool addTrailingNewline = true}) {
    if (_hasScopedBranch && end != null && end.isNotEmpty) {
      _indent.write(end);
      if (addTrailingNewline) {
        _indent.newln();
      }
    }
  }
}

/// Create the generated channel name for a [method] on an [api].
String makeChannelName(Api api, Method method, String dartPackageName) {
  return makeChannelNameWithStrings(
    apiName: api.name,
    methodName: method.name,
    dartPackageName: dartPackageName,
  );
}

/// Create the generated channel name for a method on an api.
String makeChannelNameWithStrings({
  required String apiName,
  required String methodName,
  required String dartPackageName,
}) {
  return 'dev.flutter.pigeon.$dartPackageName.$apiName.$methodName';
}

// TODO(tarrinneal): Determine whether HostDataType is needed.

/// Represents the mapping of a Dart datatype to a Host datatype.
class HostDatatype {
  /// Parametric constructor for HostDatatype.
  HostDatatype({
    required this.datatype,
    required this.isBuiltin,
    required this.isNullable,
    required this.isEnum,
  });

  /// The [String] that can be printed into host code to represent the type.
  final String datatype;

  /// `true` if the host datatype is something builtin.
  final bool isBuiltin;

  /// `true` if the type corresponds to a nullable Dart datatype.
  final bool isNullable;

  /// `true if the type is a custom enum.
  final bool isEnum;
}

/// Calculates the [HostDatatype] for the provided [NamedType].
///
/// It will check the field against [classes], the list of custom classes, to
/// check if it is a builtin type. [builtinResolver] will return the host
/// datatype for the Dart datatype for builtin types.
///
/// [customResolver] can modify the datatype of custom types.
HostDatatype getFieldHostDatatype(
  NamedType field,
  String? Function(TypeDeclaration) builtinResolver, {
  String Function(String)? customResolver,
}) {
  return _getHostDatatype(
    field.type,
    builtinResolver,
    customResolver: customResolver,
    fieldName: field.name,
  );
}

/// Calculates the [HostDatatype] for the provided [TypeDeclaration].
///
/// It will check the field against [classes], the list of custom classes, to
/// check if it is a builtin type. [builtinResolver] will return the host
/// datatype for the Dart datatype for builtin types.
///
/// [customResolver] can modify the datatype of custom types.
HostDatatype getHostDatatype(
  TypeDeclaration type,
  String? Function(TypeDeclaration) builtinResolver, {
  String Function(String)? customResolver,
}) {
  return _getHostDatatype(type, builtinResolver, customResolver: customResolver);
}

HostDatatype _getHostDatatype(
  TypeDeclaration type,
  String? Function(TypeDeclaration) builtinResolver, {
  String Function(String)? customResolver,
  String? fieldName,
}) {
  final String? datatype = builtinResolver(type);
  if (datatype == null) {
    if (type.isClass) {
      final String customName = customResolver != null
          ? customResolver(type.baseName)
          : type.baseName;
      return HostDatatype(
        datatype: customName,
        isBuiltin: false,
        isNullable: type.isNullable,
        isEnum: false,
      );
    } else if (type.isEnum) {
      final String customName = customResolver != null
          ? customResolver(type.baseName)
          : type.baseName;
      return HostDatatype(
        datatype: customName,
        isBuiltin: false,
        isNullable: type.isNullable,
        isEnum: true,
      );
    } else {
      throw Exception(
        'unrecognized datatype ${fieldName == null ? '' : 'for field:"$fieldName" '}of type:"${type.baseName}"',
      );
    }
  } else {
    return HostDatatype(
      datatype: datatype,
      isBuiltin: true,
      isNullable: type.isNullable,
      isEnum: false,
    );
  }
}

/// Whether or not to include the version in the generated warning.
///
/// This is a global rather than an option because it's only intended to be
/// used internally, to avoid churn in Pigeon test files.
bool includeVersionInGeneratedWarning = true;

/// Warning printed at the top of all generated code.
@Deprecated('Use getGeneratedCodeWarning() instead')
const String generatedCodeWarning =
    'Autogenerated from Pigeon (v$pigeonVersion), do not edit directly.';

/// Warning printed at the top of all generated code.
String getGeneratedCodeWarning() {
  final versionString = includeVersionInGeneratedWarning ? ' (v$pigeonVersion)' : '';
  return 'Autogenerated from Pigeon$versionString, do not edit directly.';
}

/// String to be printed after `getGeneratedCodeWarning()'s warning`.
const String seeAlsoWarning = 'See also: https://pub.dev/packages/pigeon';

/// Prefix for generated internal classes.
///
/// This lowers the chances of variable name collisions with user defined
/// parameters.
const String classNamePrefix = 'PigeonInternal';

/// Prefix for utility classes generated to be used with ProxyAPIs.
///
/// This lowers the chances of variable name collisions with user defined
/// parameters.
const String proxyApiClassNamePrefix = 'Pigeon';

/// Prefix for the name of generated native type APIs of ProxyAPIs.
const String hostProxyApiPrefix = '${proxyApiClassNamePrefix}Api';

/// Prefix for class member names not defined by the user.
///
/// This lowers the chances of variable name collisions with user defined
/// parameters.
const String classMemberNamePrefix = 'pigeon_';

/// Prefix for variable names not defined by the user.
///
/// This lowers the chances of variable name collisions with user defined
/// parameters.
const String varNamePrefix = 'pigeonVar_';

/// Prefixes that are not allowed for any names of any types or methods.
const List<String> disallowedPrefixes = <String>[
  classNamePrefix,
  classMemberNamePrefix,
  hostProxyApiPrefix,
  proxyApiClassNamePrefix,
  varNamePrefix,
  'pigeonChannelCodec',
];

/// Whether a value of [type] crosses the language boundary directly, as its
/// own argument or return value, under [NativeInteropTransport.hybrid].
///
/// Values of every other type (data classes, `List`, `Map` and `Object`) are
/// encoded with the standard message codec, and all of them in one call share
/// one buffer.
bool isNativeInteropDirectType(TypeDeclaration type) {
  if (type.isEnum) {
    return true;
  }
  return const <String>{
    'bool',
    'int',
    'double',
    'String',
    'Uint8List',
    'Int32List',
    'Int64List',
    'Float32List',
    'Float64List',
  }.contains(type.baseName);
}

/// The parameters of a method that the hybrid transport encodes into the
/// method's argument buffer, in declaration order.
List<Parameter> nativeInteropEncodedParameters(Iterable<Parameter> parameters) {
  return parameters
      .where((Parameter parameter) => !isNativeInteropDirectType(parameter.type))
      .toList();
}

/// Whether the hybrid transport returns a value of [type] in a buffer.
bool nativeInteropReturnsBuffer(TypeDeclaration type) {
  return !type.isVoid && !isNativeInteropDirectType(type);
}

/// The name of the buffer parameter of hybrid transport entry points.
const String nativeInteropArgsParameterName = '${varNamePrefix}args';

/// The raw index that the hybrid transport passes for a null enum.
const int nativeInteropNullEnumIndex = -1;

/// Collection of keys used in dictionaries across generators.
class Keys {
  /// The key in the result hash for the 'result' value.
  static const String result = 'result';

  /// The key in the result hash for the 'error' value.
  static const String error = 'error';

  /// The key in an error hash for the 'code' value.
  static const String errorCode = 'code';

  /// The key in an error hash for the 'message' value.
  static const String errorMessage = 'message';

  /// The key in an error hash for the 'details' value.
  static const String errorDetails = 'details';
}

/// Adds the [lines] to [indent].
void addLines(Indent indent, Iterable<String> lines, {String? linePrefix}) {
  final String prefix = linePrefix ?? '';
  for (final line in lines) {
    indent.writeln(line.isNotEmpty ? '$prefix$line' : prefix.trimRight());
  }
}

/// Recursively merges [modification] into [base].
///
/// In other words, whenever there is a conflict over the value of a key path,
/// [modification]'s value for that key path is selected.
Map<String, Object> mergePigeonMaps(Map<String, Object> base, Map<String, Object> modification) {
  final result = <String, Object>{};
  for (final MapEntry<String, Object> entry in modification.entries) {
    if (base.containsKey(entry.key)) {
      final Object entryValue = entry.value;
      if (entryValue is Map<String, Object>) {
        assert(base[entry.key] is Map<String, Object>);
        result[entry.key] = mergePigeonMaps((base[entry.key] as Map<String, Object>?)!, entryValue);
      } else {
        result[entry.key] = entry.value;
      }
    } else {
      result[entry.key] = entry.value;
    }
  }
  for (final MapEntry<String, Object> entry in base.entries) {
    if (!result.containsKey(entry.key)) {
      result[entry.key] = entry.value;
    }
  }
  return result;
}

/// A type name that is enumerated.
class EnumeratedType {
  /// Constructor.
  EnumeratedType(
    this.name,
    this.enumeration,
    this.type, {
    this.associatedClass,
    this.associatedEnum,
  });

  /// The name of the type.
  final String name;

  /// The enumeration of the class.
  final int enumeration;

  /// The type of custom type of the enumerated type.
  final CustomTypes type;

  /// The associated Class that is represented by the [EnumeratedType].
  final Class? associatedClass;

  /// The associated Enum that is represented by the [EnumeratedType].
  final Enum? associatedEnum;

  /// Returns the offset of the enumeration.
  int offset(int offset) => enumeration - offset;
}

/// Supported basic datatypes.
const List<String> validTypes = <String>[
  'String',
  'bool',
  'int',
  'double',
  'Uint8List',
  'Int32List',
  'Int64List',
  'Float32List',
  'Float64List',
  'List',
  'Map',
  'Object',
];

/// The dedicated key for the base codecs used to access references in the
/// InstanceManager.
///
/// Generated codecs override the `StandardMessageCodec` which reserves the byte
/// keys of 0-127, so this value is chosen because it is the lowest available
/// key.
///
/// See https://api.flutter.dev/flutter/services/StandardMessageCodec/writeValue.html
/// for more information on keys in MessageCodecs.
const int proxyApiCodecInstanceManagerKey = 128;

/// Custom codecs' custom types are enumerations begin at this number to
/// avoid collisions with the StandardMessageCodec.
const int minimumCodecFieldKey = proxyApiCodecInstanceManagerKey + 1;

/// The maximum codec enumeration allowed.
const int maximumCodecFieldKey = 255;

/// The total number of keys allowed in the custom codec.
const int totalCustomCodecKeysAllowed = maximumCodecFieldKey - minimumCodecFieldKey;

Iterable<TypeDeclaration> _getTypeArguments(TypeDeclaration type) sync* {
  for (final TypeDeclaration typeArg in type.typeArguments) {
    yield* _getTypeArguments(typeArg);
  }
  yield type;
}

bool _isUnseenCustomType(TypeDeclaration type, Set<String> referencedTypeNames) {
  return !referencedTypeNames.contains(type.baseName) && !validTypes.contains(type.baseName);
}

class _Bag<Key, Value> {
  Map<Key, List<Value>> map = <Key, List<Value>>{};
  void add(Key key, Value? value) {
    if (!map.containsKey(key)) {
      map[key] = value == null ? <Value>[] : <Value>[value];
    } else {
      if (value != null) {
        map[key]!.add(value);
      }
    }
  }

  void addMany(Iterable<Key> keys, Value? value) {
    for (final key in keys) {
      add(key, value);
    }
  }
}

/// Recurses into a list of [Api]s and produces a list of all referenced types
/// and an associated [List] of the offsets where they are found.
Map<TypeDeclaration, List<int>> getReferencedTypes(List<Api> apis, List<Class> classes) {
  final references = _Bag<TypeDeclaration, int>();
  for (final api in apis) {
    for (final Method method in api.methods) {
      for (final NamedType field in method.parameters) {
        references.addMany(_getTypeArguments(field.type), field.offset);
      }
      references.addMany(_getTypeArguments(method.returnType), method.offset);
    }
    if (api is AstProxyApi) {
      for (final Constructor constructor in api.constructors) {
        for (final NamedType parameter in constructor.parameters) {
          references.addMany(_getTypeArguments(parameter.type), parameter.offset);
        }
      }
      for (final ApiField field in api.fields) {
        references.addMany(_getTypeArguments(field.type), field.offset);
      }
    }
  }

  final Set<String> referencedTypeNames = references.map.keys
      .map((TypeDeclaration e) => e.baseName)
      .toSet();
  final classesToCheck = Set<String>.from(referencedTypeNames);
  while (classesToCheck.isNotEmpty) {
    final String next = classesToCheck.last;
    final Class aClass = classes.firstWhere(
      (Class x) => x.name == next,
      orElse: () => Class(name: '', fields: <NamedType>[]),
    );
    for (final NamedType field in aClass.fields) {
      references.add(field.type, field.offset);
      if (_isUnseenCustomType(field.type, referencedTypeNames)) {
        classesToCheck.add(field.type.baseName);
      }
      for (final TypeDeclaration typeArg in field.type.typeArguments) {
        references.add(typeArg, field.offset);
        if (_isUnseenCustomType(typeArg, referencedTypeNames)) {
          classesToCheck.add(typeArg.baseName);
        }
      }
    }
    classesToCheck.remove(next);
  }
  return references.map;
}

/// Find the [TypeDeclaration] that has the highest API requirement and its
/// version, [T].
///
/// [T] depends on the language. For example, Android uses an int while iOS uses
/// semantic versioning.
({TypeDeclaration type, T version})? findHighestApiRequirement<T extends Object>(
  Iterable<TypeDeclaration> types, {
  required T? Function(TypeDeclaration) onGetApiRequirement,
  required Comparator<T> onCompare,
}) {
  Iterable<TypeDeclaration> addAllRecursive(TypeDeclaration type) sync* {
    yield type;
    if (type.typeArguments.isNotEmpty) {
      for (final TypeDeclaration typeArg in type.typeArguments) {
        yield* addAllRecursive(typeArg);
      }
    }
  }

  final Iterable<TypeDeclaration> allReferencedTypes = types
      .expand(addAllRecursive)
      .where((TypeDeclaration type) => onGetApiRequirement(type) != null);

  if (allReferencedTypes.isEmpty) {
    return null;
  }

  final TypeDeclaration typeWithHighestRequirement = allReferencedTypes.reduce((
    TypeDeclaration one,
    TypeDeclaration two,
  ) {
    return onCompare(onGetApiRequirement(one)!, onGetApiRequirement(two)!) > 0 ? one : two;
  });

  return (
    type: typeWithHighestRequirement,
    version: onGetApiRequirement(typeWithHighestRequirement)!,
  );
}

/// All custom definable data types.
enum CustomTypes {
  /// A custom Class.
  customClass,

  /// A custom Enum.
  customEnum,
}

/// Return the enumerated types that must exist in the codec
/// where the enumeration should be the key used in the buffer.
Iterable<EnumeratedType> getEnumeratedTypes(Root root, {bool excludeSealedClasses = false}) sync* {
  var index = 0;

  for (final Enum customEnum in root.enums) {
    yield EnumeratedType(
      customEnum.name,
      index + minimumCodecFieldKey,
      CustomTypes.customEnum,
      associatedEnum: customEnum,
    );
    index += 1;
  }

  for (final Class customClass in root.classes) {
    if (!excludeSealedClasses || !customClass.isSealed) {
      yield EnumeratedType(
        customClass.name,
        index + minimumCodecFieldKey,
        CustomTypes.customClass,
        associatedClass: customClass,
      );
      index += 1;
    }
  }
}

/// Checks if [root] contains enough custom types to require overflow codec tools.
bool customTypeOverflowCheck(Root root) {
  return root.classes.length + root.enums.length > maximumCodecFieldKey - minimumCodecFieldKey;
}

/// Describes how to format a document comment.
class DocumentCommentSpecification {
  /// Constructor for [DocumentationCommentSpecification]
  const DocumentCommentSpecification(
    this.openCommentToken, {
    this.closeCommentToken = '',
    this.blockContinuationToken = '',
  });

  /// Token that represents the open symbol for a documentation comment.
  final String openCommentToken;

  /// Token that represents the closing symbol for a documentation comment.
  final String closeCommentToken;

  /// Token that represents the continuation symbol for a block of documentation comments.
  final String blockContinuationToken;
}

/// Formats documentation comments and adds them to current Indent.
///
/// The [comments] list is meant for comments written in the input Dart file.
/// The [generatorComments] list is meant for comments added by the generators.
/// Include white space for all tokens when called, no assumptions are made.
void addDocumentationComments(
  Indent indent,
  List<String> comments,
  DocumentCommentSpecification commentSpec, {
  List<String> generatorComments = const <String>[],
}) {
  asDocumentationComments(
    comments,
    commentSpec,
    generatorComments: generatorComments,
  ).forEach(indent.writeln);
}

/// Formats documentation comments and adds them to current Indent.
///
/// The [comments] list is meant for comments written in the input Dart file.
/// The [generatorComments] list is meant for comments added by the generators.
/// Include white space for all tokens when called, no assumptions are made.
Iterable<String> asDocumentationComments(
  Iterable<String> comments,
  DocumentCommentSpecification commentSpec, {
  List<String> generatorComments = const <String>[],
}) sync* {
  final allComments = <String>[
    ...comments,
    if (comments.isNotEmpty && generatorComments.isNotEmpty) '',
    ...generatorComments,
  ];
  String currentLineOpenToken = commentSpec.openCommentToken;
  if (allComments.length > 1) {
    if (commentSpec.closeCommentToken != '') {
      yield commentSpec.openCommentToken;
      currentLineOpenToken = commentSpec.blockContinuationToken;
    }
    for (var line in allComments) {
      if (line.isNotEmpty && line[0] != ' ') {
        line = ' $line';
      }
      yield '$currentLineOpenToken$line';
    }
    if (commentSpec.closeCommentToken != '') {
      yield commentSpec.closeCommentToken;
    }
  } else if (allComments.length == 1) {
    yield '$currentLineOpenToken${allComments.first}${commentSpec.closeCommentToken}';
  }
}

/// Returns an ordered list of fields to provide consistent serialization order.
Iterable<NamedType> getFieldsInSerializationOrder(Class classDefinition) {
  // This returns the fields in the order they are declared in the pigeon file.
  return classDefinition.fields;
}

/// Crawls up the path starting from [startDirectory] until it finds a pubspec.yaml
/// in [startDirectory] or one of its parent directories, and returns its path.
String? findPubspecPath(Directory startDirectory) {
  try {
    var dir = startDirectory;
    while (true) {
      if (dir.existsSync()) {
        final pubspecFile = File(path.join(dir.path, 'pubspec.yaml'));
        if (pubspecFile.existsSync()) {
          return pubspecFile.path;
        }
      }
      if (dir.path == dir.parent.path) {
        break;
      }
      dir = dir.parent;
    }
    return null;
  } catch (ex) {
    return null;
  }
}

/// Given the path of a Dart file, [mainDartFile], the name of the package will
/// be deduced by locating and parsing its associated pubspec.yaml.
String? deducePackageName(String mainDartFile) {
  final String? pubspecPath = findPubspecPath(File(mainDartFile).parent);
  if (pubspecPath == null) {
    return null;
  }

  try {
    final String text = File(pubspecPath).readAsStringSync();
    return (yaml.loadYaml(text) as Map<dynamic, dynamic>)['name'] as String?;
  } catch (_) {
    return null;
  }
}

/// Extracts the base class name component from an output file path.
///
/// For example, extracts 'messages' from 'ios/Classes/messages.g.swift'.
String deduceClassNameComponent(String? filePath) {
  if (filePath == null || filePath.isEmpty) {
    return '';
  }
  return path.basename(filePath).split('.').first;
}

/// Enum to specify api type when generating code.
enum ApiType {
  /// Flutter api.
  flutter,

  /// Host api.
  host,
}

/// Enum to specify which file will be generated for multi-file generators
enum FileType {
  /// header file.
  header,

  /// source file.
  source,

  /// file type is not applicable.
  na,
}

/// Options for [Generator]s that have multiple output file types.
///
/// Specifies which file to write as well as wraps all language options.
class OutputFileOptions<T extends InternalOptions> extends InternalOptions {
  /// Constructor.
  OutputFileOptions({required this.fileType, required this.languageOptions});

  /// To specify which file type should be created.
  FileType fileType;

  /// Options for specified language across all file types.
  T languageOptions;
}

/// Converts strings to Upper Camel Case.
String toUpperCamelCase(String text) {
  final separatorPattern = RegExp(r'[ _-]');
  return text.split(separatorPattern).map((String word) {
    return word.isEmpty ? '' : word.substring(0, 1).toUpperCase() + word.substring(1);
  }).join();
}

/// Converts strings to Lower Camel Case.
String toLowerCamelCase(String text) {
  final separatorPattern = RegExp(r'[ _-]');
  var firstWord = true;
  return text.split(separatorPattern).map((String word) {
    if (word.isEmpty) {
      return '';
    }
    if (firstWord) {
      firstWord = false;
      return word.substring(0, 1).toLowerCase() + word.substring(1);
    }
    return word.substring(0, 1).toUpperCase() + word.substring(1);
  }).join();
}

/// Converts string to SCREAMING_SNAKE_CASE.
String toScreamingSnakeCase(String string) {
  return string
      .replaceAllMapped(RegExp(r'(?<=[a-z])[A-Z]'), (Match m) => '_${m.group(0)}')
      .toUpperCase();
}

/// The channel name for the `removeStrongReference` method of the
/// `InstanceManager` API.
///
/// This ensures the channel name is the same for all languages.
String makeRemoveStrongReferenceChannelName(String dartPackageName) {
  return makeChannelNameWithStrings(
    apiName: '${classNamePrefix}InstanceManager',
    methodName: 'removeStrongReference',
    dartPackageName: dartPackageName,
  );
}

/// The channel name for the `clear` method of the `InstanceManager` API.
///
/// This ensures the channel name is the same for all languages.
String makeClearChannelName(String dartPackageName) {
  return makeChannelNameWithStrings(
    apiName: '${classNamePrefix}InstanceManager',
    methodName: 'clear',
    dartPackageName: dartPackageName,
  );
}

/// Whether the type is a collection.
bool isCollectionType(TypeDeclaration type) {
  return !type.isClass &&
      !type.isEnum &&
      !type.isProxyApi &&
      (type.baseName.contains('List') || type.baseName == 'Map');
}

/// Whether the type is a primitive scalar type (bool, int, or double).
bool isPrimitiveType(TypeDeclaration type) {
  return type.baseName == 'bool' || type.baseName == 'int' || type.baseName == 'double';
}

/// Wraps provided [toWrap] with [start] and [end] if [wrap] is true.
String wrapConditionally(String toWrap, String start, String end, bool wrap) {
  return wrap ? '$start$toWrap$end' : toWrap;
}

/// Returns '?' if [nullable] is true, otherwise empty string.
String getNullabilitySymbol(bool nullable) => nullable ? '?' : '';

/// Returns '!' if [force] is true, otherwise empty string.
String getForceNonNullSymbol(bool force) => force ? '!' : '';

/// A comparator that orders [TypeDeclaration]s from most specific to most generic.
///
/// This is used when generating code where more specific types (e.g., `List<int>`)
/// need to be handled before broader fallback types (e.g., `List<Object?>`).
///
/// Generic-ness is calculated recursively by scoring type components based on depth,
/// where occurrences of `Object` are heavily weighted, nullability is lightly weighted,
/// and nested type arguments are scored with decreasing weight by depth.
///
/// For example:
/// * `int` is more specific (lower score) than `Object?` (higher score).
/// * `List<int>` is more specific than `List<Object?>`.
/// * `Map<String, int>` is more specific than `Map<Object?, Object?>`.
int compareTypeDeclarationGenericness(TypeDeclaration a, TypeDeclaration b) {
  return _calculateGenericScore(a, 0).compareTo(_calculateGenericScore(b, 0));
}

int _calculateGenericScore(TypeDeclaration type, int depth) {
  var score = 0;

  if (type.baseName == 'Object') {
    score += 10000 >> depth;
  }
  if (type.isNullable) {
    score += 1000 >> depth;
  }

  // Handle untyped collections by scoring their implicit 'Object?' arguments
  if (type.typeArguments.isEmpty) {
    if (type.baseName == 'List') {
      score += 11000 >> (depth + 1);
    }
    if (type.baseName == 'Map') {
      score += 22000 >> (depth + 1);
    }
  }

  for (final TypeDeclaration arg in type.typeArguments) {
    score += _calculateGenericScore(arg, depth + 1);
  }
  return score;
}

/// Alias for [compareTypeDeclarationGenericness] to maintain compatibility.
const int Function(TypeDeclaration, TypeDeclaration) sortByObjectCount =
    compareTypeDeclarationGenericness;

/// Escapes special characters in a string for use in double-quoted string literals.
String escapeStringDoubleQuotes(String value) {
  return value
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');
}

/// Escapes special characters in a string for use in single-quoted string literals.
String escapeStringSingleQuotes(String value) {
  return value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r')
      .replaceAll(r'$', r'\$');
}
