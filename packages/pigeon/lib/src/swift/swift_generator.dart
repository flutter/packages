// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:graphs/graphs.dart';
import 'package:pub_semver/pub_semver.dart';

import '../ast.dart';
import '../functional.dart';
import '../generator.dart';
import '../generator_tools.dart';
import '../types/task_queue.dart';
import 'templates.dart';

/// Documentation comment open symbol.
const String _docCommentPrefix = '///';

/// Documentation comment spec.
const DocumentCommentSpecification _docCommentSpec = DocumentCommentSpecification(
  _docCommentPrefix,
);

const String _overflowClassName = '${classNamePrefix}CodecOverflow';

const String _sendableReplyName = '${classNamePrefix}SendableReply';

const String _sendableBoxName = '${classNamePrefix}SendableBox';

extension on Root {
  /// Whether any ProxyApi has an asynchronous host method.
  bool get _hasAsyncProxyApiHostMethod => apis.whereType<AstProxyApi>().any(
    (AstProxyApi api) => api.hostMethods.any((Method method) => method.isAsynchronous),
  );

  /// Whether any HostApi has an asynchronous method.
  bool get _hasAsyncHostApiMethod {
    assert(_hasValidHostApiStreams, 'Stream methods cannot combine @async or @TaskQueue.');
    return apis.whereType<AstHostApi>().any(
      (AstHostApi api) => api.methods.any((Method method) => method.isAsynchronous),
    );
  }

  /// Whether any HostApi has a parameterized asynchronous (non-callback) method
  /// on a serial background thread.
  bool get _hasParameterizedBackgroundAsyncHostApiMethod {
    assert(_hasValidHostApiStreams, 'Stream methods cannot combine @async or @TaskQueue.');
    return apis.whereType<AstHostApi>().any(
      (AstHostApi api) => api.methods.any(
        (Method method) =>
            method.isAsynchronous &&
            !method.isAsynchronousCallback &&
            method.taskQueueType == TaskQueueType.serialBackgroundThread &&
            method.parameters.isNotEmpty,
      ),
    );
  }

  bool get _hasValidHostApiStreams => apis.whereType<AstHostApi>().every(
    (AstHostApi api) => api.methods.every(
      (Method m) => !m.isStream || (!m.isAsynchronous && m.taskQueueType == TaskQueueType.serial),
    ),
  );

  /// Whether any FlutterApi has a method.
  bool get _hasFlutterApiMethod =>
      apis.whereType<AstFlutterApi>().any((AstFlutterApi api) => api.methods.isNotEmpty);
}

/// Options that control how Swift code will be generated.
class SwiftOptions {
  /// Creates a [SwiftOptions] object
  const SwiftOptions({
    this.copyrightHeader,
    this.fileSpecificClassNameComponent,
    this.errorClassName,
    this.includeErrorClass = true,
    this.strictConcurrency = true,
    this.useFfi = false,
    this.ffiModuleName,
    this.appDirectory,
    this.configDirectory,
    this.appleSdkPath,
    this.appleSdkTriple,
  });

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// A String to augment class names to avoid cross file collisions.
  final String? fileSpecificClassNameComponent;

  /// The name of the error class used for passing custom error parameters.
  final String? errorClassName;

  /// Whether to include the error class in generation.
  ///
  /// This should only ever be set to false if you have another generated
  /// Swift file in the same directory.
  ///
  /// This can't be false with [useFfi], because the FFI bindings are generated
  /// from each Swift file alone. Use a different [errorClassName] in each file
  /// instead.
  final bool includeErrorClass;

  /// Whether the generated Swift code should include strict concurrency annotations.
  ///
  /// Defaults to `true`. When enabled, generated Swift code includes strict
  /// concurrency annotations (such as `@Sendable` or `@MainActor`) that allow
  /// the Swift compiler to catch data races in the client plugin's Swift code.
  ///
  /// Full concurrency annotations are not yet supported when [useFfi] is
  /// `true`, though internal registration state is still annotated with
  /// `nonisolated(unsafe)` for Swift 6 when this flag is enabled.
  ///
  /// Pigeon may still add concurrency annotations to generated Swift code when
  /// this is disabled, as some concurrency annotations predate this flag and are
  /// crucial to the execution semantics of the Swift code (`@MainActor` on async
  /// APIs for example); for backward compatibility, those annotations are always
  /// added regardless of this flag.
  ///
  /// To get the full benefit, consider enabling Swift strict concurrency checking
  /// in your plugin's Swift targets. For more details, see the
  /// [Swift Concurrency Migration Guide](https://www.swift.org/migration/documentation/swift-6-concurrency-migration-guide/).
  ///
  /// This flag does not instruct Pigeon to emit `Sendable` conformance on
  /// generated data classes or structs. The Swift compiler can automatically
  /// infer `Sendable` conformance for structs whose stored properties are all
  /// `Sendable`. In the case where the compiler cannot prove a generated struct
  /// or class is `Sendable` (for example, if it contains an `Object?` (`Any?`)
  /// field or uses `@SwiftClass`), you can use an extension to declare that the
  /// Pigeon-generated data class or struct is guaranteed `Sendable`:
  ///
  /// ```swift
  /// extension MyDataClass: @unchecked Sendable {}
  /// ```
  final bool strictConcurrency;

  /// Whether to use FFI when possible.
  final bool useFfi;

  /// The module name that the FFI classes will use. Required if useFfi is true.
  final String? ffiModuleName;

  /// The directory that the app exists in.
  ///
  /// Defaults to './' if not specified.
  final String? appDirectory;

  /// The directory where generated configuration files for FFIgen will be written.
  final String? configDirectory;

  /// The path to the Apple SDK to use for FFI generation.
  ///
  /// If not provided, Pigeon will attempt to find the iOS SDK path using
  /// `xcrun --sdk iphoneos --show-sdk-path`.
  final String? appleSdkPath;

  /// The Apple target triple to use for FFI generation.
  ///
  /// If not provided, the triple is automatically derived based on the
  /// `appleSdkPath` using `macOSX64TargetTripleLatest` or `iOSArm64TargetTripleLatest`,
  /// falling back to `arm64-apple-ios` (or `x86_64-apple-macosx` if `appleSdkPath`
  /// contains "macosx").
  final String? appleSdkTriple;

  /// Creates a [SwiftOptions] from a Map representation where:
  /// `x = SwiftOptions.fromList(x.toMap())`.
  static SwiftOptions fromList(Map<String, Object> map) {
    return SwiftOptions(
      copyrightHeader: map['copyrightHeader'] as Iterable<String>?,
      fileSpecificClassNameComponent: map['fileSpecificClassNameComponent'] as String?,
      errorClassName: map['errorClassName'] as String?,
      includeErrorClass: map['includeErrorClass'] as bool? ?? true,
      strictConcurrency: map['strictConcurrency'] as bool? ?? true,
      useFfi: map['useFfi'] as bool? ?? false,
      ffiModuleName: map['ffiModuleName'] as String?,
      appDirectory: map['appDirectory'] as String?,
      configDirectory: map['configDirectory'] as String?,
      appleSdkPath: map['appleSdkPath'] as String?,
      appleSdkTriple: map['appleSdkTriple'] as String?,
    );
  }

  /// Converts a [SwiftOptions] to a Map representation where:
  /// `x = SwiftOptions.fromList(x.toMap())`.
  Map<String, Object> toMap() {
    final result = <String, Object>{
      if (copyrightHeader != null) 'copyrightHeader': copyrightHeader!,
      if (fileSpecificClassNameComponent != null)
        'fileSpecificClassNameComponent': fileSpecificClassNameComponent!,
      if (errorClassName != null) 'errorClassName': errorClassName!,
      'includeErrorClass': includeErrorClass,
      'strictConcurrency': strictConcurrency,
      'useFfi': useFfi,
      if (ffiModuleName != null) 'ffiModuleName': ffiModuleName!,
      if (appDirectory != null) 'appDirectory': appDirectory!,
      if (configDirectory != null) 'configDirectory': configDirectory!,
      if (appleSdkPath != null) 'appleSdkPath': appleSdkPath!,
      if (appleSdkTriple != null) 'appleSdkTriple': appleSdkTriple!,
    };
    return result;
  }

  /// Overrides any non-null parameters from [options] into this to make a new
  /// [SwiftOptions].
  SwiftOptions merge(SwiftOptions options) {
    return SwiftOptions.fromList(mergePigeonMaps(toMap(), options.toMap()));
  }
}

/// Options that control how Swift code will be generated.
class InternalSwiftOptions extends InternalOptions {
  /// Creates a [InternalSwiftOptions] object
  const InternalSwiftOptions({
    this.copyrightHeader,
    required this.swiftOut,
    this.swiftOuts,
    this.fileSpecificClassNameComponent,
    this.errorClassName,
    this.includeErrorClass = true,
    this.strictConcurrency = true,
    this.useFfi = false,
    this.ffiModuleName,
    this.appDirectory,
    this.configDirectory,
    this.appleSdkPath,
    this.appleSdkTriple,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
  });

  /// Creates InternalSwiftOptions from SwiftOptions.
  InternalSwiftOptions.fromSwiftOptions(
    SwiftOptions options, {
    Iterable<String>? swiftOuts,
    String? swiftOut,
    Iterable<String>? copyrightHeader,
    String? fileSpecificClassNameComponent,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
  }) : copyrightHeader = options.copyrightHeader ?? copyrightHeader,
       fileSpecificClassNameComponent = toUpperCamelCase(
         (options.useFfi
                 ? fileSpecificClassNameComponent ?? options.fileSpecificClassNameComponent
                 : options.fileSpecificClassNameComponent ?? fileSpecificClassNameComponent) ??
             deduceClassNameComponent(swiftOuts?.firstOrNull ?? swiftOut),
       ),
       errorClassName = options.errorClassName,
       includeErrorClass = options.includeErrorClass,
       useFfi = options.useFfi,
       ffiModuleName = options.ffiModuleName,
       appDirectory = options.appDirectory,
       configDirectory = options.configDirectory,
       appleSdkPath = options.appleSdkPath,
       appleSdkTriple = options.appleSdkTriple,
       swiftOut = swiftOut ?? swiftOuts?.firstOrNull ?? '',
       swiftOuts = swiftOuts ?? (swiftOut != null ? <String>[swiftOut] : const <String>[]),
       strictConcurrency = options.strictConcurrency;

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// Path to the swift file that will be generated.
  ///
  /// If multiple output paths were specified, this contains the first path.
  final String swiftOut;

  /// Paths to all swift files that will be generated.
  final Iterable<String>? swiftOuts;

  /// Returns all output paths for Swift.
  Iterable<String> get allSwiftOuts =>
      swiftOuts ?? (swiftOut.isNotEmpty ? <String>[swiftOut] : const <String>[]);

  /// A String to augment class names to avoid cross file collisions.
  final String? fileSpecificClassNameComponent;

  /// The name of the error class used for passing custom error parameters.
  final String? errorClassName;

  /// Whether to include the error class in generation.
  ///
  /// This should only ever be set to false if you have another generated
  /// Swift file in the same directory.
  final bool includeErrorClass;

  /// Whether to emit Swift code with strict concurrency annotations.
  final bool strictConcurrency;

  /// Whether to use FFI when possible.
  final bool useFfi;

  /// Module to use for FFI.
  final String? ffiModuleName;

  /// The directory that the app exists in, this is required for FFI APIs.
  final String? appDirectory;

  /// The directory where generated configuration files for FFIgen will be written.
  final String? configDirectory;

  /// The path to the Apple SDK to use for FFI generation.
  ///
  /// If not provided, Pigeon will attempt to find the iOS SDK path using
  /// `xcrun --sdk iphoneos --show-sdk-path`.
  final String? appleSdkPath;

  /// The Apple target triple to use for FFI generation.
  ///
  /// If not provided, the triple is automatically derived based on the
  /// `appleSdkPath`, defaulting to `arm64-apple-ios` (or `x86_64-apple-macosx14.0`
  /// if `appleSdkPath` contains "macosx").
  final String? appleSdkTriple;

  /// How native interop moves values between Dart and Swift.
  final NativeInteropTransport nativeInteropTransport;

  /// Whether FFI calls use the hybrid transport.
  bool get useFfiHybrid => useFfi && nativeInteropTransport == NativeInteropTransport.hybrid;
}

/// Options that control how Swift code will be generated for a specific
/// ProxyApi.
class SwiftProxyApiOptions {
  /// Constructs a [SwiftProxyApiOptions].
  const SwiftProxyApiOptions({
    this.name,
    this.import,
    this.minIosApi,
    this.minMacosApi,
    this.supportsIos = true,
    this.supportsMacos = true,
  });

  /// The name of the Swift class.
  ///
  /// By default, generated code will use the same name as the class in the Dart
  /// pigeon file.
  final String? name;

  /// The name of the module that needs to be imported to access the class.
  final String? import;

  /// The API version requirement for iOS.
  ///
  /// This adds `@available` annotations on top of any constructor, field, or
  /// method that references this element.
  final String? minIosApi;

  /// The API version requirement for macOS.
  ///
  /// This adds `@available` annotations on top of any constructor, field, or
  /// method that references this element.
  final String? minMacosApi;

  /// Whether this ProxyApi class compiles on iOS.
  ///
  /// This adds `#` annotations on top of any constructor, field, or
  /// method that references this element.
  ///
  /// Defaults to true.
  final bool supportsIos;

  /// Whether this ProxyApi class compiles on macOS.
  ///
  /// Defaults to true.
  final bool supportsMacos;
}

// Prefix used mapping prefixed class names for language outputs.
String _classNamePrefix = '';

/// Class that manages all Swift code generation.
class SwiftGenerator extends StructuredGenerator<InternalSwiftOptions> {
  /// Instantiates a Swift Generator.
  const SwiftGenerator();

  @override
  void writeFilePrologue(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    _classNamePrefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    if (generatorOptions.copyrightHeader != null) {
      addLines(indent, generatorOptions.copyrightHeader!, linePrefix: '// ');
    }
    indent.writeln('// ${getGeneratedCodeWarning()}');
    indent.writeln('// $seeAlsoWarning');
    indent.newln();
  }

  @override
  void writeFileImports(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.writeln('import Foundation');

    _writeProxyApiImports(indent, root.apis.whereType<AstProxyApi>());
    indent.newln();
    if (!generatorOptions.useFfi) {
      final preconcurrency = generatorOptions.strictConcurrency ? '@preconcurrency ' : '';
      indent.format('''
#if os(iOS)
  ${preconcurrency}import Flutter
#elseif os(macOS)
  ${preconcurrency}import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif''');
    } else if (_needsEngineKeys(generatorOptions, root)) {
      // swiftgen compiles FFI output without the Flutter module, so the
      // import and every Flutter-typed member must be conditional.
      indent.format('''
#if canImport(Flutter)
  import Flutter
#elseif canImport(FlutterMacOS)
  import FlutterMacOS
#endif''');
    }
  }

  @override
  void writeConstants(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (root.constants.isEmpty) {
      return;
    }
    indent.newln();
    _writeCompilerGuardedNonisolatedTypeDeclaration(
      indent,
      strictConcurrency: generatorOptions.strictConcurrency && !generatorOptions.useFfi,
      writeDeclaration: ({required bool nonisolatedType}) {
        final nonisolated = nonisolatedType ? 'nonisolated ' : '';
        for (final Constant constant in root.constants) {
          addDocumentationComments(indent, constant.documentationComments, _docCommentSpec);
          final String swiftType = _swiftTypeForDartType(constant.type);
          final String formattedValue = _formatSwiftValue(constant.type.baseName, constant.value);
          indent.writeln('public ${nonisolated}let ${constant.name}: $swiftType = $formattedValue');
        }
      },
    );
  }

  String _formatSwiftValue(String type, Object value) {
    if (type == 'String') {
      final String escaped = escapeStringDoubleQuotes(value.toString());
      return '"$escaped"';
    } else {
      return value.toString();
    }
  }

  @override
  void writeEnum(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Enum anEnum, {
    required String dartPackageName,
  }) {
    indent.newln();
    addDocumentationComments(indent, anEnum.documentationComments, _docCommentSpec);

    indent.write(
      '${generatorOptions.useFfi ? '@objc ' : ''}enum ${anEnum.name}: Int, CaseIterable ',
    );
    indent.addScoped('{', '}', () {
      enumerate(anEnum.members, (int index, EnumMember member) {
        addDocumentationComments(indent, member.documentationComments, _docCommentSpec);
        indent.writeln('case ${_camelCase(member.name)} = $index');
      });
    });
  }

  void _writeFfiCodec(Indent indent, Root root) {
    // Sealed classes have no bridge object of their own, and the branches for
    // their subclasses already match every value they can hold.
    final Iterable<Class> concreteClasses = root.classes.where((Class c) => !c.isSealed);
    indent.newln();
    indent.format('''
@objc class ${_classNamePrefix}PigeonInternalNull: NSObject {}

private class _PigeonFfiCodec {
  static func readValue(value: NSObject?, type: String? = nil, type2: String? = nil) -> Any? {
    if (${_classNamePrefix}PigeonInternal.isNullish(value)) {
      return nil
    }
    if let typedData = value as? ${_classNamePrefix}PigeonTypedData {
      switch typedData.type {
      case ${_classNamePrefix}PigeonInternalNumberType.uint8.rawValue:
        return typedData.toUint8Array()
      case ${_classNamePrefix}PigeonInternalNumberType.int32.rawValue:
        return typedData.toInt32Array()
      case ${_classNamePrefix}PigeonInternalNumberType.int64.rawValue:
        return typedData.toInt64Array()
      case ${_classNamePrefix}PigeonInternalNumberType.float32.rawValue:
        return typedData.toFloat32Array()
      case ${_classNamePrefix}PigeonInternalNumberType.float64.rawValue:
        return typedData.toFloat64Array()
      default:
        return typedData
      }
    }
    if value is NSNumber {
      let number = value as! NSNumber
      if type == "int" || type == "int64" {
        return number.int64Value
      } else if type == "double" {
        return number.doubleValue
      } else if type == "bool" {
        return number.boolValue
      }
      ${root.enums.map((Enum enumDefinition) {
      return '''
       else if (type == "${enumDefinition.name}") {
        return ${enumDefinition.name}.init(rawValue: number.intValue)
      }''';
    }).join()}
      
      return number.int64Value
    }
    if (value is NSMutableArray || value is NSArray) {
      var res: Array<Any?> = []
      for item in (value as! NSArray) {
          res.append(readValue(value: item as? NSObject, type: type))
      }
      return res
    }
    if (value is NSDictionary) {
      var res: Dictionary<AnyHashable?, Any?> = Dictionary()
      for (key, value) in (value as! NSDictionary) {
          res[readValue(value: key as? NSObject, type: type) as? AnyHashable] = readValue(value: value as? NSObject, type: type2)
      }
      return res
    } 
    if (value is ${_classNamePrefix}NumberWrapper) {
      return unwrapNumber(wrappedNumber: value as! ${_classNamePrefix}NumberWrapper)
    }
    if (value is NSString) {
      return value as! NSString
    ${concreteClasses.map((Class dataClass) {
      return '''
      } else if (value is ${dataClass.name}Bridge) {
        return (value! as! ${dataClass.name}Bridge).toSwift();
        ''';
    }).join()}
    }
    return value
  }

  static func writeValue(value: Any?, isObject: Bool = false) -> Any? {
    if (${_classNamePrefix}PigeonInternal.isNullish(value)) {
      return ${_classNamePrefix}PigeonInternalNull()
    }
    if let uint8Array = value as? [UInt8] {
      return isObject ? ${_classNamePrefix}PigeonTypedData(uint8Array) : uint8Array as NSArray
    }
    if let int32Array = value as? [Int32] {
      return isObject ? ${_classNamePrefix}PigeonTypedData(int32Array) : int32Array as NSArray
    }
    if let int64Array = value as? [Int64] {
      return isObject ? ${_classNamePrefix}PigeonTypedData(int64Array) : int64Array as NSArray
    }
    if let float32Array = value as? [Float32] {
      return isObject ? ${_classNamePrefix}PigeonTypedData(float32Array) : float32Array as NSArray
    }
    if let float64Array = value as? [Double] {
      return isObject ? ${_classNamePrefix}PigeonTypedData(float64Array) : float64Array as NSArray
    }
    if (value is Bool || value is Double || value is Int || value is Int64${root.enums.map((Enum enumDefinition) {
      return ' || value is ${enumDefinition.name}';
    }).join()}) {
      if (isObject) {
        return wrapNumber(number: value!)
      }
      if (value is Bool) {
        return value
      } else if (value is Double) {
        return value
      } else if (value is Int || value is Int64) {
        return value
      }
      ${root.enums.map((Enum enumDefinition) {
      return '''
      else if (value is ${enumDefinition.name}) {
        return (value as! ${enumDefinition.name}).rawValue
      }''';
    }).join()}
    }
    if (value is [Any]) {
      let list = value as! [Any]
      let res: NSMutableArray = NSMutableArray(capacity: list.count)
      for item in list {
        res.add(${_classNamePrefix}PigeonInternal.isNullish(item) ? ${_classNamePrefix}PigeonInternalNull() : writeValue(value: item, isObject: true) as! NSObject)
      }
      return res
    }
    if (value is [AnyHashable: Any]) {
      let dict = value as! [AnyHashable: Any]
      let res: NSMutableDictionary = NSMutableDictionary(capacity: dict.count)
      for (key, value) in dict {
         res.setObject(${_classNamePrefix}PigeonInternal.isNullish(value) ? ${_classNamePrefix}PigeonInternalNull() : writeValue(value: value, isObject: true) as! NSObject, forKey: writeValue(value: key, isObject: true) as! NSCopying)
      }
      return res
    }
    if (value is String) {
      return value as! NSString
    ${concreteClasses.map((Class dataClass) {
      return '''
      } else if (value is ${dataClass.name}) {
        return ${dataClass.name}Bridge.fromSwift(value as? ${dataClass.name});
        ''';
    }).join()}
    }
    return value
  }
}
    ''');
  }

  /// Writes the codec that encodes and decodes the buffers of the hybrid
  /// native interop transport.
  ///
  /// It reads and writes the format of Flutter's standard message codec, but
  /// depends only on Foundation, because swiftgen compiles this file without
  /// Flutter. All of its types are `private`, so they add no Objective-C
  /// symbols.
  void _writeFfiInteropCodec(InternalSwiftOptions generatorOptions, Root root, Indent indent) {
    final String prefix = _classNamePrefix;
    final codec = '${prefix}PigeonInteropCodec';
    final List<EnumeratedType> enumeratedTypes = getEnumeratedTypes(
      root,
      excludeSealedClasses: true,
    ).toList();

    void writeCustomBody(EnumeratedType customType, String value) {
      final Class? dataClass = customType.associatedClass;
      final writePayload = dataClass != null
          ? 'write${customType.name}($value)'
          : 'writeValue(Int64($value.rawValue))';
      if (customType.enumeration < maximumCodecFieldKey) {
        indent.writeln('writeByte(${customType.enumeration})');
        indent.writeln(writePayload);
      } else {
        indent.writeln('writeByte($maximumCodecFieldKey)');
        indent.writeln('writeByte($codec.typeList)');
        indent.writeln('writeSize(2)');
        indent.writeln('writeValue(Int64(${customType.enumeration - maximumCodecFieldKey}))');
        indent.writeln(writePayload);
      }
      indent.writeln('return true');
    }

    void writeDecodeCustom(EnumeratedType customType, String value) {
      if (customType.associatedClass != null) {
        indent.writeln('return read${customType.name}()');
      } else {
        indent.writeln('guard let raw = $value as? Int64 else { return nil }');
        indent.writeln('return ${customType.name}(rawValue: Int(raw))');
      }
    }

    indent.newln();
    indent.writeln("/// Writes values in the format of Flutter's standard message codec.");
    indent.writeln('///');
    indent.writeln(
      '/// Implemented against Foundation rather than `FlutterStandardWriter` so that',
    );
    indent.writeln('/// swiftgen can compile this file without importing Flutter.');
    indent.writeScoped('private struct ${prefix}PigeonInteropWriter {', '}', () {
      indent.format('''
  private(set) var bytes: [UInt8] = []

  mutating func writeByte(_ byte: UInt8) {
    bytes.append(byte)
  }

  mutating func writeRaw<T: FixedWidthInteger>(_ value: T) {
    withUnsafeBytes(of: value.littleEndian) { bytes.append(contentsOf: \$0) }
  }

  mutating func writeSize(_ size: Int) {
    if size < Int($codec.sizeUInt16) {
      writeByte(UInt8(size))
    } else if size <= Int(UInt16.max) {
      writeByte($codec.sizeUInt16)
      writeRaw(UInt16(size))
    } else {
      writeByte($codec.sizeUInt32)
      writeRaw(UInt32(size))
    }
  }

  mutating func writeAlignment(_ alignment: Int) {
    let mod = bytes.count % alignment
    if mod != 0 {
      bytes.append(contentsOf: repeatElement(0, count: alignment - mod))
    }
  }

  mutating func writeTypedData<T>(_ type: UInt8, _ array: [T], alignment: Int) {
    writeByte(type)
    writeSize(array.count)
    writeAlignment(alignment)
    array.withUnsafeBytes { bytes.append(contentsOf: \$0) }
  }

  mutating func writeTypedData<T>(_ type: UInt8, _ array: [T]?, alignment: Int) {
    guard let array = array else {
      writeByte($codec.typeNull)
      return
    }
    writeTypedData(type, array, alignment: alignment)
  }

  mutating func writeString(_ string: String) {
    writeByte($codec.typeString)
    var string = string
    string.withUTF8 { utf8 in
      writeSize(utf8.count)
      bytes.append(contentsOf: utf8)
    }
  }

  mutating func writeData(_ data: Foundation.Data) {
    writeByte($codec.typeUint8List)
    writeSize(data.count)
    bytes.append(contentsOf: data)
  }

  mutating func writeValue(_ value: Any?) {
    guard let value = value else {
      writeByte($codec.typeNull)
      return
    }
    // The most common types are matched by exact type first, because
    // comparing metatypes is much cheaper than dynamic casts.
    let valueType = Swift.type(of: value)
    if valueType == String.self {
      writeString(value as! String)
      return
    }
    if valueType == Int64.self {
      writeByte($codec.typeInt64)
      writeRaw(value as! Int64)
      return
    }
    if valueType == Bool.self {
      writeByte((value as! Bool) ? $codec.typeTrue : $codec.typeFalse)
      return
    }
    if valueType == Double.self {
      writeByte($codec.typeFloat64)
      writeAlignment(8)
      writeRaw((value as! Double).bitPattern)
      return
    }
    if valueType == [Any?].self {
      writeList(value as! [Any?])
      return
    }
    if writeCustomValue(value, type: valueType) {
      return
    }
    // Typed data is matched by exact type, because casting an empty array of
    // any element type to an array of numbers succeeds.
    if valueType == [UInt8].self {
      writeTypedData($codec.typeUint8List, value as! [UInt8], alignment: 1)
      return
    }
    if valueType == [Int32].self {
      writeTypedData($codec.typeInt32List, value as! [Int32], alignment: 4)
      return
    }
    if valueType == [Int64].self {
      writeTypedData($codec.typeInt64List, value as! [Int64], alignment: 8)
      return
    }
    if valueType == [Float64].self {
      writeTypedData($codec.typeFloat64List, value as! [Float64], alignment: 8)
      return
    }
    if valueType == [Float32].self {
      writeTypedData($codec.typeFloat32List, value as! [Float32], alignment: 4)
      return
    }
    if valueType == AnyHashable.self {
      writeValue((value as! AnyHashable).base)
      return
    }
    if valueType == Foundation.Data.self {
      writeData(value as! Foundation.Data)
      return
    }
    // Collections are matched by protocol before any cast to a class, such as
    // `NSNumber`, because those casts can bridge a whole Swift collection to
    // Objective-C just to fail.
    if let list = value as? ${prefix}PigeonInteropList {
      list.pigeonWrite(to: &self)
      return
    }
    if let map = value as? ${prefix}PigeonInteropMap {
      map.pigeonWrite(to: &self)
      return
    }
    if let optional = value as? ${prefix}PigeonInteropOptional {
      writeValue(optional.pigeonWrapped)
      return
    }
    if ${prefix}PigeonInternal.isNullish(value) {
      writeByte($codec.typeNull)
      return
    }
    if let number = value as? NSNumber {
      if CFGetTypeID(number) == CFBooleanGetTypeID() {
        writeByte(number.boolValue ? $codec.typeTrue : $codec.typeFalse)
      } else if CFNumberIsFloatType(number) {
        writeByte($codec.typeFloat64)
        writeAlignment(8)
        writeRaw(number.doubleValue.bitPattern)
      } else {
        writeByte($codec.typeInt64)
        writeRaw(number.int64Value)
      }
      return
    }
    if let string = value as? String {
      writeString(string)
      return
    }
    if let data = value as? Foundation.Data {
      writeData(data)
      return
    }
    if let array = value as? NSArray {
      writeByte($codec.typeList)
      writeSize(array.count)
      for item in array {
        writeValue(item)
      }
      return
    }
    if let dictionary = value as? NSDictionary {
      writeByte($codec.typeMap)
      writeSize(dictionary.count)
      for (key, item) in dictionary {
        writeValue(key)
        writeValue(item)
      }
      return
    }
    if writeCustomValueFallback(value) {
      return
    }
    preconditionFailure("Unsupported value: \\(value) of type \\(valueType)")
  }

  mutating func writeList(_ list: [Any?]) {
    writeByte($codec.typeList)
    writeSize(list.count)
    for item in list {
      writeValue(item)
    }
  }

  mutating func writeList<T>(_ list: [T]?) {
    guard let list = list else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeList)
    writeSize(list.count)
    for item in list {
      writeValue(item)
    }
  }

  mutating func writeList<T>(_ list: [T?]?) {
    guard let list = list else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeList)
    writeSize(list.count)
    for item in list {
      writeOptional(item)
    }
  }

  mutating func writeList<T>(_ list: [T]?, _ writeElement: (inout Self, T) -> Void) {
    guard let list = list else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeList)
    writeSize(list.count)
    for item in list {
      writeElement(&self, item)
    }
  }

  mutating func writeOptional<T>(_ value: T?) {
    if let value = value {
      writeValue(value)
    } else {
      writeByte($codec.typeNull)
    }
  }

  mutating func writeMap<K, V>(_ map: [K: V]?) {
    guard let map = map else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeMap)
    writeSize(map.count)
    for (key, item) in map {
      writeValue(key)
      writeValue(item)
    }
  }

  mutating func writeMap<K, V>(_ map: [K?: V]?) {
    guard let map = map else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeMap)
    writeSize(map.count)
    for (key, item) in map {
      writeOptional(key)
      writeValue(item)
    }
  }

  mutating func writeMap<K, V>(_ map: [K: V?]?) {
    guard let map = map else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeMap)
    writeSize(map.count)
    for (key, item) in map {
      writeValue(key)
      writeOptional(item)
    }
  }

  mutating func writeMap<K, V>(_ map: [K?: V?]?) {
    guard let map = map else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeMap)
    writeSize(map.count)
    for (key, item) in map {
      writeOptional(key)
      writeOptional(item)
    }
  }

  mutating func writeMap<K, V>(_ map: [K: V]?, _ writeEntry: (inout Self, K, V) -> Void) {
    guard let map = map else {
      writeByte($codec.typeNull)
      return
    }
    writeByte($codec.typeMap)
    writeSize(map.count)
    for (key, item) in map {
      writeEntry(&self, key, item)
    }
  }
''');
      for (final customType in enumeratedTypes) {
        final Class? dataClass = customType.associatedClass;
        if (dataClass != null) {
          // Fields are written by their declared types, so that a `List<int>`
          // stays a list rather than becoming typed data, and optional fields
          // aren't boxed.
          final List<NamedType> fields = getFieldsInSerializationOrder(dataClass).toList();
          indent.newln();
          indent.writeScoped(
            'mutating func write${customType.name}(_ value: ${customType.name}) {',
            '}',
            () {
              indent.writeln('writeByte($codec.typeList)');
              indent.writeln('writeSize(${fields.length})');
              for (final field in fields) {
                indent.writeln(_swiftInteropWrite('value.${field.name}', field.type, codec));
              }
            },
          );
        }
      }
      indent.newln();
      // Exact type matches are checked first, because comparing metatypes is
      // much cheaper than a failed dynamic cast for every value.
      indent.writeScoped(
        'mutating func writeCustomValue(_ value: Any, type valueType: Any.Type) -> Bool {',
        '}',
        () {
          for (final customType in enumeratedTypes) {
            indent.writeScoped('if valueType == ${customType.name}.self {', '}', () {
              writeCustomBody(customType, '(value as! ${customType.name})');
            });
          }
          indent.writeln('return false');
        },
      );
      indent.newln();
      indent.writeScoped('mutating func writeCustomValueFallback(_ value: Any) -> Bool {', '}', () {
        for (final customType in enumeratedTypes) {
          indent.writeScoped('if let value = value as? ${customType.name} {', '}', () {
            writeCustomBody(customType, 'value');
          });
        }
        indent.writeln('return false');
      });
    });

    indent.newln();
    indent.format('''
/// Unwraps optionals that a generic context boxed into `Any`.
private protocol ${prefix}PigeonInteropOptional {
  var pigeonWrapped: Any? { get }
}

extension Optional: ${prefix}PigeonInteropOptional {
  fileprivate var pigeonWrapped: Any? {
    switch self {
    case .some(let wrapped):
      return wrapped
    case .none:
      return nil
    }
  }
}

/// Writes typed lists without converting them to `[Any?]` first.
private protocol ${prefix}PigeonInteropList {
  func pigeonWrite(to writer: inout ${prefix}PigeonInteropWriter)
}

extension Array: ${prefix}PigeonInteropList {
  fileprivate func pigeonWrite(to writer: inout ${prefix}PigeonInteropWriter) {
    writer.writeByte($codec.typeList)
    writer.writeSize(count)
    for item in self {
      writer.writeValue(item)
    }
  }
}

/// Writes typed maps without converting them to `[AnyHashable?: Any?]` first.
private protocol ${prefix}PigeonInteropMap {
  func pigeonWrite(to writer: inout ${prefix}PigeonInteropWriter)
}

extension Dictionary: ${prefix}PigeonInteropMap {
  fileprivate func pigeonWrite(to writer: inout ${prefix}PigeonInteropWriter) {
    writer.writeByte($codec.typeMap)
    writer.writeSize(count)
    for (key, item) in self {
      writer.writeValue(key)
      writer.writeValue(item)
    }
  }
}
''');

    indent.newln();
    indent.writeln("/// Reads values in the format of Flutter's standard message codec.");
    indent.writeScoped('private struct ${prefix}PigeonInteropReader {', '}', () {
      indent.format('''
  private let data: NSData
  private let bytes: UnsafeRawBufferPointer
  private var position = 0

  init(_ data: NSData) {
    self.data = data
    self.bytes = UnsafeRawBufferPointer(start: data.bytes, count: data.length)
  }

  var isAtEnd: Bool { position >= bytes.count }

  mutating func readByte() -> UInt8 {
    let byte = bytes[position]
    position += 1
    return byte
  }

  mutating func readRaw<T: FixedWidthInteger>(_ type: T.Type) -> T {
    let value = bytes.loadUnaligned(fromByteOffset: position, as: T.self)
    position += MemoryLayout<T>.size
    return T(littleEndian: value)
  }

  mutating func readSize() -> Int {
    let byte = readByte()
    if byte < $codec.sizeUInt16 {
      return Int(byte)
    } else if byte == $codec.sizeUInt16 {
      return Int(readRaw(UInt16.self))
    }
    return Int(readRaw(UInt32.self))
  }

  mutating func readAlignment(_ alignment: Int) {
    let mod = position % alignment
    if mod != 0 {
      position += alignment - mod
    }
  }

  mutating func readTypedData<T>(_ type: T.Type, alignment: Int) -> [T] {
    let count = readSize()
    readAlignment(alignment)
    let byteCount = count * MemoryLayout<T>.stride
    let result = [T](unsafeUninitializedCapacity: count) { buffer, initializedCount in
      if byteCount > 0 {
        UnsafeMutableRawBufferPointer(buffer).copyMemory(
          from: UnsafeRawBufferPointer(rebasing: bytes[position..<(position + byteCount)]))
      }
      initializedCount = count
    }
    position += byteCount
    return result
  }

  mutating func readValue() -> Any? {
    return readValue(ofType: readByte())
  }

  mutating func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case $codec.typeNull:
      return nil
    case $codec.typeTrue:
      return true
    case $codec.typeFalse:
      return false
    case $codec.typeInt32:
      return Int64(readRaw(Int32.self))
    case $codec.typeInt64:
      return readRaw(Int64.self)
    case $codec.typeLargeInt, $codec.typeString:
      let count = readSize()
      let string = String(
        decoding: UnsafeRawBufferPointer(rebasing: bytes[position..<(position + count)]),
        as: UTF8.self)
      position += count
      return string
    case $codec.typeFloat64:
      readAlignment(8)
      return Double(bitPattern: readRaw(UInt64.self))
    case $codec.typeUint8List:
      return readTypedData(UInt8.self, alignment: 1)
    case $codec.typeInt32List:
      return readTypedData(Int32.self, alignment: 4)
    case $codec.typeInt64List:
      return readTypedData(Int64.self, alignment: 8)
    case $codec.typeFloat64List:
      return readTypedData(Float64.self, alignment: 8)
    case $codec.typeList:
      let count = readSize()
      var list: [Any?] = []
      list.reserveCapacity(count)
      for _ in 0..<count {
        list.append(readValue())
      }
      return list
    case $codec.typeMap:
      let count = readSize()
      var map: [AnyHashable?: Any?] = [:]
      map.reserveCapacity(count)
      for _ in 0..<count {
        let key = readValue() as? AnyHashable
        map[key] = readValue()
      }
      return map
    case $codec.typeFloat32List:
      return readTypedData(Float32.self, alignment: 4)
    default:
      return readCustomValue(ofType: type)
    }
  }

  mutating func readListHeader() {
    _ = readByte()
    _ = readSize()
  }

  mutating func read<T>(_ type: T.Type) -> T {
    return readValue() as! T
  }

  mutating func read<E>(_ type: [E].Type) -> [E] {
    let tag = readByte()
    guard tag == $codec.typeList else {
      return readValue(ofType: tag) as! [E]
    }
    let count = readSize()
    var list: [E] = []
    list.reserveCapacity(count)
    for _ in 0..<count {
      list.append(readValue() as! E)
    }
    return list
  }

  mutating func read<E>(_ type: [E]?.Type) -> [E]? {
    if bytes[position] == $codec.typeNull {
      position += 1
      return nil
    }
    return read([E].self)
  }

  mutating func read<K: Hashable, V>(_ type: [K: V].Type) -> [K: V] {
    let tag = readByte()
    guard tag == $codec.typeMap else {
      return readValue(ofType: tag) as! [K: V]
    }
    let count = readSize()
    var map: [K: V] = [:]
    map.reserveCapacity(count)
    for _ in 0..<count {
      let key = readValue() as! K
      map[key] = (readValue() as! V)
    }
    return map
  }

  mutating func read<K: Hashable, V>(_ type: [K: V]?.Type) -> [K: V]? {
    if bytes[position] == $codec.typeNull {
      position += 1
      return nil
    }
    return read([K: V].self)
  }
''');
      for (final customType in enumeratedTypes) {
        final Class? dataClass = customType.associatedClass;
        if (dataClass != null) {
          // Fields are read by their declared types, which avoids converting
          // untyped collections afterwards.
          final List<NamedType> fields = getFieldsInSerializationOrder(dataClass).toList();
          indent.newln();
          indent.writeScoped(
            'mutating func read${customType.name}() -> ${customType.name} {',
            '}',
            () {
              indent.writeln('readListHeader()');
              if (fields.isEmpty) {
                indent.writeln('return ${customType.name}()');
              } else {
                indent.writeScoped('return ${customType.name}(', ')', () {
                  for (final (int index, NamedType field) in fields.indexed) {
                    final comma = index < fields.length - 1 ? ',' : '';
                    indent.writeln('${field.name}: ${_swiftInteropRead(field.type)}$comma');
                  }
                });
              }
            },
          );
        }
      }
      indent.newln();
      indent.writeScoped('mutating func readCustomValue(ofType type: UInt8) -> Any? {', '}', () {
        indent.writeScoped('switch type {', '}', nestCount: 0, () {
          for (final customType in enumeratedTypes) {
            if (customType.enumeration < maximumCodecFieldKey) {
              indent.writeScoped('case ${customType.enumeration}:', null, () {
                writeDecodeCustom(customType, 'readValue()');
              });
            }
          }
          if (root.requiresOverflowClass) {
            indent.writeScoped('case $maximumCodecFieldKey:', null, () {
              indent.writeln('readListHeader()');
              indent.writeScoped('switch read(Int64.self) {', '}', nestCount: 0, () {
                for (final customType in enumeratedTypes) {
                  if (customType.enumeration >= maximumCodecFieldKey) {
                    indent.writeScoped(
                      'case ${customType.enumeration - maximumCodecFieldKey}:',
                      null,
                      () {
                        writeDecodeCustom(customType, 'readValue()');
                      },
                    );
                  }
                }
                indent.writeScoped('default:', null, () {
                  indent.writeln('return nil');
                });
              });
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln(r'preconditionFailure("Unsupported type: \(type)")');
          });
        });
      });
    });

    indent.newln();
    indent.format('''
/// Encodes and decodes the buffers that native interop calls pass to and from
/// Dart, in the same format as the message codec.
private enum $codec {
  static let typeNull: UInt8 = 0
  static let typeTrue: UInt8 = 1
  static let typeFalse: UInt8 = 2
  static let typeInt32: UInt8 = 3
  static let typeInt64: UInt8 = 4
  static let typeLargeInt: UInt8 = 5
  static let typeFloat64: UInt8 = 6
  static let typeString: UInt8 = 7
  static let typeUint8List: UInt8 = 8
  static let typeInt32List: UInt8 = 9
  static let typeInt64List: UInt8 = 10
  static let typeFloat64List: UInt8 = 11
  static let typeList: UInt8 = 12
  static let typeMap: UInt8 = 13
  static let typeFloat32List: UInt8 = 14
  static let sizeUInt16: UInt8 = 254
  static let sizeUInt32: UInt8 = 255

  static func encode(_ value: Any?) -> NSData {
    var writer = ${prefix}PigeonInteropWriter()
    writer.writeValue(value)
    return writer.bytes.withUnsafeBytes { NSData(bytes: \$0.baseAddress, length: \$0.count) }
  }

  static func encodeOrNil(_ value: Any?) -> NSData? {
    return ${prefix}PigeonInternal.isNullish(value) ? nil : encode(value)
  }

  static func encode(_ write: (inout ${prefix}PigeonInteropWriter) -> Void) -> NSData {
    var writer = ${prefix}PigeonInteropWriter()
    write(&writer)
    return writer.bytes.withUnsafeBytes { NSData(bytes: \$0.baseAddress, length: \$0.count) }
  }

  static func decode(_ data: NSData?) -> Any? {
    guard let data = data else {
      return nil
    }
    var reader = ${prefix}PigeonInteropReader(data)
    return reader.readValue()
  }

  static func decodeArguments(_ data: NSData) -> [Any?] {
    return decode(data) as! [Any?]
  }

  static func typedData<T>(_ data: NSData, as type: T.Type) -> [T] {
    let count = data.length / MemoryLayout<T>.stride
    return [T](unsafeUninitializedCapacity: count) { buffer, initializedCount in
      if data.length > 0 {
        UnsafeMutableRawBufferPointer(buffer).copyMemory(
          from: UnsafeRawBufferPointer(start: data.bytes, count: count * MemoryLayout<T>.stride))
      }
      initializedCount = count
    }
  }

  static func data<T>(_ array: [T]) -> NSData {
    return array.withUnsafeBytes { NSData(bytes: \$0.baseAddress, length: \$0.count) }
  }
}
''');
  }

  @override
  void writeGeneralCodec(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (generatorOptions.useFfi && !root.containsProxyApi) {
      _writeFfiCodec(indent, root);
      if (generatorOptions.useFfiHybrid || root.containsHostStream) {
        _writeFfiInteropCodec(generatorOptions, root, indent);
      }
      return;
    }
    final String codecName = _getMessageCodecName(generatorOptions);
    final readerWriterName = '${codecName}ReaderWriter';
    final readerName = '${codecName}Reader';
    final writerName = '${codecName}Writer';

    final List<EnumeratedType> enumeratedTypes = getEnumeratedTypes(
      root,
      excludeSealedClasses: true,
    ).toList();

    void writeDecodeLogic(EnumeratedType customType) {
      indent.writeln('case ${customType.enumeration}:');
      indent.nest(1, () {
        if (customType.type == CustomTypes.customEnum) {
          indent.writeln('let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)');
          indent.writeScoped('if let enumResultAsInt = enumResultAsInt {', '}', () {
            indent.writeln('return ${customType.name}(rawValue: enumResultAsInt)');
          });
          indent.writeln('return nil');
        } else {
          indent.writeln('return ${customType.name}.fromList(self.readValue() as! [Any?])');
        }
      });
    }

    final overflowClass = EnumeratedType(
      _overflowClassName,
      maximumCodecFieldKey,
      CustomTypes.customClass,
    );

    if (root.requiresOverflowClass) {
      indent.newln();
      _writeCodecOverflowUtilities(
        generatorOptions,
        root,
        indent,
        enumeratedTypes,
        dartPackageName: dartPackageName,
      );
    }

    final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';

    void writeReaderBody() {
      indent.write('switch type ');
      indent.addScoped('{', '}', nestCount: 0, () {
        for (final customType in enumeratedTypes) {
          if (customType.enumeration < maximumCodecFieldKey) {
            writeDecodeLogic(customType);
          }
        }
        if (root.requiresOverflowClass) {
          writeDecodeLogic(overflowClass);
        }
        indent.writeln('default:');
        indent.nest(1, () {
          indent.writeln('return super.readValue(ofType: type)');
        });
      });
    }

    void writeWriterBody() {
      indent.write('');
      for (final customType in enumeratedTypes) {
        indent.add('if let value = value as? ${customType.name} ');
        indent.addScoped('{', '} else ', () {
          final encodeString = customType.type == CustomTypes.customClass ? 'toList()' : 'rawValue';
          final valueString = customType.enumeration < maximumCodecFieldKey
              ? 'value.$encodeString'
              : 'wrap.toList()';
          final int enumeration = customType.enumeration < maximumCodecFieldKey
              ? customType.enumeration
              : maximumCodecFieldKey;
          if (customType.enumeration >= maximumCodecFieldKey) {
            indent.writeln(
              'let wrap = $_overflowClassName(type: ${customType.enumeration - maximumCodecFieldKey}, wrapped: value.$encodeString)',
            );
          }
          indent.writeln('super.writeByte($enumeration)');
          indent.writeln('super.writeValue($valueString)');
        }, addTrailingNewline: false);
      }
      indent.addScoped('{', '}', () {
        indent.writeln('super.writeValue(value)');
      });
    }

    indent.newln();
    // Generate Reader
    if (generatorOptions.strictConcurrency) {
      _writeCompilerGuardedNonisolatedTypeDeclaration(
        indent,
        strictConcurrency: true,
        writeDeclaration: ({required bool nonisolatedType}) {
          final isolation = nonisolatedType ? 'nonisolated ' : '';
          indent.writeln('private ${isolation}class $readerName: FlutterStandardReader {}');
        },
      );
      if (enumeratedTypes.isNotEmpty) {
        indent.newln();
        indent.writeScoped('extension $readerName {', '}', () {
          indent.writeScoped(
            'nonisolated override func readValue(ofType type: UInt8) -> Any? {',
            '}',
            writeReaderBody,
          );
        });
      }
    } else {
      indent.write('private class $readerName: FlutterStandardReader ');
      indent.addScoped('{', '}', () {
        if (enumeratedTypes.isNotEmpty) {
          indent.write('override func readValue(ofType type: UInt8) -> Any? ');
          indent.addScoped('{', '}', writeReaderBody);
        }
      });
    }

    // Generate Writer
    indent.newln();
    if (generatorOptions.strictConcurrency) {
      _writeCompilerGuardedNonisolatedTypeDeclaration(
        indent,
        strictConcurrency: true,
        writeDeclaration: ({required bool nonisolatedType}) {
          final isolation = nonisolatedType ? 'nonisolated ' : '';
          indent.writeln('private ${isolation}class $writerName: FlutterStandardWriter {}');
        },
      );
      if (enumeratedTypes.isNotEmpty) {
        indent.newln();
        indent.writeScoped('extension $writerName {', '}', () {
          indent.writeScoped('nonisolated override func writeValue(_ value: Any) {', '}', () {
            writeWriterBody();
          });
        });
      }
    } else {
      indent.write('private class $writerName: FlutterStandardWriter ');
      indent.addScoped('{', '}', () {
        if (enumeratedTypes.isNotEmpty) {
          indent.write('override func writeValue(_ value: Any) ');
          indent.addScoped('{', '}', writeWriterBody);
        }
      });
    }
    indent.newln();

    // Generate ReaderWriter
    indent.write('private class $readerWriterName: FlutterStandardReaderWriter ');
    indent.addScoped('{', '}', () {
      if (generatorOptions.strictConcurrency) {
        indent.writeScoped('nonisolated override init() {', '}', () {
          indent.writeln('super.init()');
        });
        indent.newln();
      }
      indent.write('${nonisolated}override func reader(with data: Data) -> FlutterStandardReader ');
      indent.addScoped('{', '}', () {
        indent.writeln('return $readerName(data: data)');
      });
      indent.newln();
      indent.write(
        '${nonisolated}override func writer(with data: NSMutableData) -> FlutterStandardWriter ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('return $writerName(data: data)');
      });
    });
    indent.newln();

    // Generate Codec
    indent.write('class $codecName: FlutterStandardMessageCodec, @unchecked Sendable ');
    indent.addScoped('{', '}', () {
      indent.writeln(
        '${nonisolated}static let shared = $codecName(readerWriter: $readerWriterName())',
      );
      if (generatorOptions.strictConcurrency) {
        indent.newln();
        indent.writeScoped('nonisolated override init() {', '}', () {
          indent.writeln('super.init()');
        });
      }
    });
    indent.newln();
  }

  // Guards a declaration behind `#if compiler(>=6.2)` so Swift 6.2+ can apply
  // `nonisolated` (opting out of `-default-isolation MainActor`) while older
  // compilers still parse it.
  void _writeCompilerGuardedNonisolatedTypeDeclaration(
    Indent indent, {
    required bool strictConcurrency,
    required void Function({required bool nonisolatedType}) writeDeclaration,
  }) {
    indent
        .scoped(
          '#if compiler(>=6.2)',
          () => writeDeclaration(nonisolatedType: true),
          mode: strictConcurrency ? .scoped : .skip,
        )
        .chained(
          '#else',
          () => writeDeclaration(nonisolatedType: false),
          mode: strictConcurrency ? .scoped : .bodyOnly,
        )
        .end('#endif');
  }

  void _writeDataClassSignature(
    Indent indent,
    Class classDefinition, {
    bool private = false,
    bool useFfi = false,
    bool useFfiTypedData = false,
    bool hashable = true,
    bool customStringConvertible = true,
    bool nonisolatedType = false,
    void Function()? body,
  }) {
    final privateString = private ? 'private ' : '';
    final nonisolatedTypeString = nonisolatedType ? 'nonisolated ' : '';
    final objcString = useFfi ? '@objc ' : '';
    final bridge = useFfi ? 'Bridge' : '';
    final protocols = <String>[];
    if (useFfi) {
      // A subclass's bridge extends its sealed parent's bridge, so it can cross
      // wherever the sealed class can.
      protocols.add(
        classDefinition.superClass == null
            ? 'NSObject'
            : '${classDefinition.superClass!.name}Bridge',
      );
    } else {
      if (classDefinition.superClass != null) {
        protocols.add(classDefinition.superClass!.name);
      }
      if (hashable) {
        protocols.add('Hashable');
      }
      if (customStringConvertible) {
        protocols.add('CustomStringConvertible');
      }
    }
    final extendsString = protocols.isEmpty ? '' : ': ${protocols.join(', ')}';
    if (classDefinition.isSwiftClass || useFfi) {
      indent.write(
        '$privateString$nonisolatedTypeString${objcString}class ${classDefinition.name}$bridge$extendsString ',
      );
    } else if (classDefinition.isSealed) {
      indent.write('${nonisolatedTypeString}protocol ${classDefinition.name} ');
    } else {
      indent.write(
        '$privateString${nonisolatedTypeString}struct ${classDefinition.name}$extendsString ',
      );
    }

    indent.addScoped('{', '}', () {
      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);

      if (classDefinition.isSwiftClass || useFfi) {
        _writeClassInit(
          indent,
          fields.toList(),
          objcString,
          useFfi: useFfi,
          useFfiTypedData: useFfiTypedData,
        );
      }

      for (final field in fields) {
        addDocumentationComments(indent, field.documentationComments, _docCommentSpec);
        indent.write('${objcString}var ');
        _writeClassField(
          indent,
          field,
          addNil: !classDefinition.isSwiftClass,
          useFfi: useFfi,
          useFfiTypedData: useFfiTypedData,
        );
        indent.newln();
      }

      if (body != null) {
        indent.newln();
        body();
      }
    });
  }

  void _writeCodecOverflowUtilities(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    List<EnumeratedType> types, {
    required String dartPackageName,
  }) {
    final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';
    final overflowInt = NamedType(
      name: 'type',
      type: const TypeDeclaration(baseName: 'Int', isNullable: false),
    );
    final overflowObject = NamedType(
      name: 'wrapped',
      type: const TypeDeclaration(baseName: 'Object', isNullable: true),
    );
    final overflowFields = <NamedType>[overflowInt, overflowObject];
    final overflowClass = Class(name: _overflowClassName, fields: overflowFields);

    void writeOverflowMembers() {
      writeClassEncode(
        generatorOptions,
        root,
        indent,
        overflowClass,
        dartPackageName: dartPackageName,
      );

      indent.format('''
// swift-format-ignore: AlwaysUseLowerCamelCase
${nonisolated}static func fromList(_ ${varNamePrefix}list: [Any?]) -> Any? {
  let type = ${varNamePrefix}list[0] as! Int
  let wrapped: Any? = ${varNamePrefix}list[1]

  let wrapper = $_overflowClassName(
    type: type,
    wrapped: wrapped
  )

  return wrapper.unwrap()
}
''');

      indent.writeScoped('${nonisolated}func unwrap() -> Any? {', '}', () {
        indent.format('''
if (wrapped == nil) {
  return nil;
}
    ''');
        indent.writeScoped('switch type {', '}', () {
          for (int i = totalCustomCodecKeysAllowed; i < types.length; i++) {
            indent.writeScoped('case ${i - totalCustomCodecKeysAllowed}:', '', () {
              if (types[i].type == CustomTypes.customClass) {
                indent.writeln('return ${types[i].name}.fromList(wrapped as! [Any?]);');
              } else if (types[i].type == CustomTypes.customEnum) {
                indent.writeln('return ${types[i].name}(rawValue: wrapped as! Int);');
              }
            }, addTrailingNewline: false);
          }
          indent.writeScoped('default: ', '', () {
            indent.writeln('return nil');
          }, addTrailingNewline: false);
        });
      });
    }

    indent.newln();
    final bool needsCompilerGuardedNonisolatedType = generatorOptions.strictConcurrency;
    _writeCompilerGuardedNonisolatedTypeDeclaration(
      indent,
      strictConcurrency: needsCompilerGuardedNonisolatedType,
      writeDeclaration: ({required bool nonisolatedType}) {
        _writeDataClassSignature(
          indent,
          overflowClass,
          private: true,
          hashable: false,
          customStringConvertible: false,
          nonisolatedType: nonisolatedType,
          body: needsCompilerGuardedNonisolatedType ? null : writeOverflowMembers,
        );
      },
    );
    if (needsCompilerGuardedNonisolatedType) {
      indent.newln();
      indent.writeScoped('extension $_overflowClassName {', '}', writeOverflowMembers);
    }
  }

  @override
  void writeDataClass(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final generatedComments = <String>[
      ' Generated class from Pigeon that represents data sent in messages.',
    ];
    if (classDefinition.isSealed) {
      generatedComments.add(
        ' This protocol should not be extended by any user class outside of the generated file.',
      );
    }

    void writeDataClassMembers() {
      writeClassDecode(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
        useFfi: generatorOptions.useFfi,
      );
      writeClassEncode(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
      writeClassEquality(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
      indent.newln();
      writeClassToString(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
    }

    indent.newln();
    final bool needsCompilerGuardedNonisolatedType =
        generatorOptions.strictConcurrency && !generatorOptions.useFfi;
    _writeCompilerGuardedNonisolatedTypeDeclaration(
      indent,
      strictConcurrency: needsCompilerGuardedNonisolatedType,
      writeDeclaration: ({required bool nonisolatedType}) {
        addDocumentationComments(
          indent,
          classDefinition.documentationComments,
          _docCommentSpec,
          generatorComments: generatedComments,
        );
        _writeDataClassSignature(
          indent,
          classDefinition,
          useFfiTypedData: generatorOptions.useFfi,
          nonisolatedType: nonisolatedType,
          body: (needsCompilerGuardedNonisolatedType || classDefinition.isSealed)
              ? null
              : writeDataClassMembers,
        );
      },
    );
    if (needsCompilerGuardedNonisolatedType && !classDefinition.isSealed) {
      indent.newln();
      indent.writeScoped('extension ${classDefinition.name} {', '}', writeDataClassMembers);
    }
    if (generatorOptions.useFfi) {
      _writeFfiBridgeClass(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
    }
  }

  void _writeFfiBridgeClass(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final generatedComments = <String>[
      ' Generated bridge class from Pigeon that moves data from Swift to Objective-C.',
    ];
    indent.newln();
    addDocumentationComments(
      indent,
      classDefinition.documentationComments,
      _docCommentSpec,
      generatorComments: generatedComments,
    );
    _writeDataClassSignature(
      indent,
      classDefinition,
      useFfi: true,
      hashable: false,
      body: () {
        if (classDefinition.isSealed) {
          _writeSealedFfiBridgeConversions(indent, classDefinition);
          return;
        }
        indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
        indent.writeScoped(
          'static func fromSwift(_ ${varNamePrefix}Class: ${classDefinition.name}?) -> ${classDefinition.name}Bridge? {',
          '}',
          () {
            indent.writeScoped(
              'if (${_classNamePrefix}PigeonInternal.isNullish(${varNamePrefix}Class)) {',
              '}',
              () {
                indent.writeln('return nil');
              },
            );
            indent.writeScoped('return ${classDefinition.name}Bridge(', ')', () {
              for (final (int index, NamedType field) in classDefinition.fields.indexed) {
                final separator = index == classDefinition.fields.length - 1 ? '' : ',';
                indent.writeln(
                  '${field.name}: ${_varToObjc('${varNamePrefix}Class!.${field.name}', field.type)}$separator',
                );
              }
            });
          },
        );
        indent.writeScoped('func toSwift() -> ${classDefinition.name} {', '}', () {
          indent.writeScoped('return ${classDefinition.name} (', ')', () {
            for (final (int index, NamedType field) in classDefinition.fields.indexed) {
              final separator = index == classDefinition.fields.length - 1 ? '' : ',';
              indent.writeln('${field.name}: ${_varToSwift(field.name, field.type)}$separator');
            }
          });
        });
      },
    );
  }

  /// Writes the conversions of a sealed class's bridge.
  ///
  /// Both pick the subclass by its runtime type. `toSwift` is static because an
  /// instance method would make each subclass bridge's own `toSwift()`
  /// ambiguous wherever the expected type isn't that subclass.
  void _writeSealedFfiBridgeConversions(Indent indent, Class classDefinition) {
    final String name = classDefinition.name;
    indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
    indent.writeScoped(
      'static func fromSwift(_ ${varNamePrefix}Class: $name?) -> ${name}Bridge? {',
      '}',
      () {
        indent.writeScoped('switch ${varNamePrefix}Class {', '}', () {
          for (final Class child in classDefinition.children) {
            indent.writeScoped('case let ${varNamePrefix}value as ${child.name}:', null, () {
              indent.writeln('return ${child.name}Bridge.fromSwift(${varNamePrefix}value)');
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln('return nil');
          });
        });
      },
    );
    indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
    indent.writeScoped(
      'static func toSwift(_ ${varNamePrefix}bridge: ${name}Bridge?) -> $name? {',
      '}',
      () {
        indent.writeScoped('switch ${varNamePrefix}bridge {', '}', () {
          for (final Class child in classDefinition.children) {
            indent.writeScoped('case let ${varNamePrefix}value as ${child.name}Bridge:', null, () {
              indent.writeln('return ${varNamePrefix}value.toSwift()');
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln('return nil');
          });
        });
      },
    );
  }

  String _varToObjc(String varName, TypeDeclaration type, {bool forceNullable = false}) {
    final nullable = type.isNullable || forceNullable ? '?' : '';
    final getter = type.isNullable ? '!' : '';
    switch (type.baseName) {
      case 'int':
      case 'double':
      case 'bool':
        return type.isNullable || forceNullable
            ? _numberToObjc(varName, getter: getter, isNullable: type.isNullable)
            : varName;
      case 'Uint8List':
      case 'Int32List':
      case 'Int64List':
      case 'Float32List':
      case 'Float64List':
        return wrapConditionally(
          '${_classNamePrefix}PigeonTypedData($varName${type.isNullable ? '!' : ''})',
          '${_classNamePrefix}PigeonInternal.isNullish($varName) ? nil : ',
          '',
          type.isNullable || forceNullable,
        );
      case 'String':
        return '$varName as NSString$nullable';
      case 'List':
      case 'Map':
        return '_PigeonFfiCodec.writeValue(value: $varName) as${type.isNullable || forceNullable ? '?' : '!'} ${_swiftTypeForBuiltinDartType(type, useFfi: true)}';
      case 'Object':
        return '_PigeonFfiCodec.writeValue(value: $varName, isObject: true) as${type.isNullable || forceNullable ? '?' : '!'} NSObject';
      default:
        if (type.isEnum && (type.isNullable || forceNullable)) {
          return _numberToObjc(
            varName,
            getter: getter.isEmpty ? '.rawValue' : '!.rawValue',
            isNullable: type.isNullable,
          );
        }
        if (type.isClass) {
          return '${type.baseName}Bridge.fromSwift($varName)${type.isNullable ? '' : '!'}';
        }
        return varName;
    }
  }

  String _numberToObjc(String varName, {String getter = '', bool isNullable = true}) => isNullable
      ? '${_classNamePrefix}PigeonInternal.isNullish($varName) ? nil : NSNumber(value: $varName$getter)'
      : 'NSNumber(value: $varName$getter)';

  String _varToSwift(String varName, TypeDeclaration type, {bool forceNullable = false}) {
    final nullable = type.isNullable ? '?' : '';
    final checkNullish = type.isNullable || forceNullable
        ? '${_classNamePrefix}PigeonInternal.isNullish($varName) ? nil : '
        : '';
    switch (type.baseName) {
      case 'Object':
        return '_PigeonFfiCodec.readValue(value: $varName)${type.isNullable || forceNullable ? '' : '!'}';
      case 'int':
        return type.isNullable || forceNullable ? '$checkNullish$varName!.int64Value' : varName;
      case 'double':
        return type.isNullable || forceNullable ? '$checkNullish$varName!.doubleValue' : varName;
      case 'bool':
        return type.isNullable || forceNullable ? '$checkNullish$varName!.boolValue' : varName;
      case 'Uint8List':
        return '$checkNullish$varName${type.isNullable || forceNullable ? '!' : ''}.toUint8Array()${type.isNullable || forceNullable ? '' : '!'}';
      case 'Int32List':
        return '$checkNullish$varName${type.isNullable || forceNullable ? '!' : ''}.toInt32Array()${type.isNullable || forceNullable ? '' : '!'}';
      case 'Int64List':
        return '$checkNullish$varName${type.isNullable || forceNullable ? '!' : ''}.toInt64Array()${type.isNullable || forceNullable ? '' : '!'}';
      case 'Float32List':
        return '$checkNullish$varName${type.isNullable || forceNullable ? '!' : ''}.toFloat32Array()${type.isNullable || forceNullable ? '' : '!'}';
      case 'Float64List':
        return '$checkNullish$varName${type.isNullable || forceNullable ? '!' : ''}.toFloat64Array()${type.isNullable || forceNullable ? '' : '!'}';
      case 'String':
        return '$varName as String$nullable';
      case 'List':
      case 'Map':
        final typeArg =
            type.typeArguments.isNotEmpty &&
                type.typeArguments.first.baseName != 'List' &&
                type.typeArguments.first.baseName != 'Map'
            ? ', type: "${type.typeArguments.first.baseName}"'
            : '';
        final type2Arg =
            type.typeArguments.length > 1 &&
                type.typeArguments.last.baseName != 'List' &&
                type.typeArguments.last.baseName != 'Map'
            ? ', type2: "${type.typeArguments.last.baseName}"'
            : '';
        return '_PigeonFfiCodec.readValue(value: $varName as NSObject$nullable$typeArg$type2Arg) as${type.isNullable || forceNullable ? '?' : '!'} ${_swiftTypeForBuiltinDartType(type)}';
      default:
        if (type.isEnum) {
          return type.isNullable || forceNullable
              ? '$checkNullish${type.baseName}.init(rawValue: $varName!.intValue)'
              : varName;
        }
        if (type.isClass) {
          if (type.associatedClass!.isSealed) {
            return '${type.baseName}Bridge.toSwift($varName)${type.isNullable || forceNullable ? '' : '!'}';
          }
          return '$checkNullish$varName${nullable.isEmpty ? '' : '!'}.toSwift()';
        }
        return varName;
    }
  }

  //////////

  void _writeClassInit(
    Indent indent,
    List<NamedType> fields,
    String objc, {
    bool useFfi = false,
    bool useFfiTypedData = false,
  }) {
    final override = useFfi && fields.isEmpty ? 'override ' : '';
    indent.writeScoped('$objc${override}init(', ')', () {
      for (var i = 0; i < fields.length; i++) {
        indent.write('');
        _writeClassField(indent, fields[i], useFfi: useFfi, useFfiTypedData: useFfiTypedData);
        if (i == fields.length - 1) {
          indent.newln();
        } else {
          indent.addln(',');
        }
      }
    }, addTrailingNewline: false);
    indent.addScoped(' {', '}', () {
      for (final field in fields) {
        _writeClassFieldInit(indent, field, useFfiTypedData: useFfiTypedData);
      }
    });
  }

  void _writeClassField(
    Indent indent,
    NamedType field, {
    bool addNil = true,
    bool useFfi = false,
    bool useFfiTypedData = false,
  }) {
    final defaultNil = field.type.isNullable && addNil ? ' = nil' : '';
    indent.add(
      '${field.name}: ${_nullSafeSwiftTypeForDartType(field.type, useFfi: useFfi, ffiTypedData: useFfiTypedData)}$defaultNil',
    );
  }

  void _writeClassFieldInit(Indent indent, NamedType field, {bool useFfiTypedData = false}) {
    indent.writeln('self.${field.name} = ${field.name}');
  }

  @override
  void writeClassEncode(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.write('${nonisolated}func toList() -> [Any?] ');
    indent.addScoped('{', '}', () {
      indent.write('return ');
      indent.addScoped('[', ']', () {
        // Follow swift-format style, which is to use a trailing comma unless
        // there is only one element.
        final separator = classDefinition.fields.length > 1 ? ',' : '';
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          indent.writeln('${field.name}$separator');
        }
      });
    });
  }

  @override
  void writeClassEquality(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.writeScoped(
      '${nonisolated}static func == (lhs: ${classDefinition.name}, rhs: ${classDefinition.name}) -> Bool {',
      '}',
      () {
        indent.writeScoped('if Swift.type(of: lhs) != Swift.type(of: rhs) {', '}', () {
          indent.writeln('return false');
        });
        if (classDefinition.isSwiftClass) {
          indent.writeScoped('if (lhs === rhs) {', '}', () {
            indent.writeln('return true');
          });
        }
        final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
        if (fields.isEmpty) {
          indent.writeln('return true');
        } else {
          final String comparisons = fields
              .map(
                (NamedType field) =>
                    '${generatorOptions.fileSpecificClassNameComponent ?? ''}PigeonInternal.deepEquals(lhs.${field.name}, rhs.${field.name})',
              )
              .join(' && ');
          indent.writeln('return $comparisons');
        }
      },
    );

    indent.newln();
    indent.writeScoped('${nonisolated}func hash(into hasher: inout Hasher) {', '}', () {
      indent.writeln('hasher.combine("${classDefinition.name}")');
      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
      for (final field in fields) {
        indent.writeln(
          '${generatorOptions.fileSpecificClassNameComponent ?? ''}PigeonInternal.deepHash(value: ${field.name}, hasher: &hasher)',
        );
      }
    });
  }

  /// Writes the `CustomStringConvertible` conformance for a class.
  void writeClassToString(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final overrideString = (classDefinition.superClass != null && classDefinition.isSwiftClass)
        ? 'override '
        : '';
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.writeScoped('${overrideString}public ${nonisolated}var description: String {', '}', () {
      final Iterable<String> fieldStrings = classDefinition.fields.map((NamedType field) {
        return '${field.name}: \\(String(describing: ${field.name}))';
      });
      indent.writeln('return "${classDefinition.name}(${fieldStrings.join(', ')})"');
    });
  }

  @override
  void writeClassDecode(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
    bool useFfi = false,
  }) {
    final String className = classDefinition.name;
    final nonisolated = generatorOptions.strictConcurrency && !useFfi ? 'nonisolated ' : '';
    indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
    indent.write(
      '${nonisolated}static func fromList(_ ${varNamePrefix}list: [Any?]) -> $className? ',
    );

    indent.addScoped('{', '}', () {
      enumerate(getFieldsInSerializationOrder(classDefinition), (int index, NamedType field) {
        final listValue = '${varNamePrefix}list[$index]';

        _writeGenericCasting(
          indent: indent,
          value: listValue,
          variableName: field.name,
          fieldType: _swiftTypeForDartType(field.type, ffiTypedData: useFfi),
          type: field.type,
          ffiTypedData: useFfi,
        );
      });

      indent.newln();
      indent.write('return ');
      indent.addScoped('$className(', ')', () {
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          final comma = getFieldsInSerializationOrder(classDefinition).last == field ? '' : ',';
          // Force-casting nullable enums in maps doesn't work the same as other types.
          // It needs soft-casting followed by force unwrapping.
          final String forceUnwrapMapWithNullableEnums = _enumMapForceUnwrap(field.type);
          indent.writeln('${field.name}: ${field.name}$forceUnwrapMapWithNullableEnums$comma');
        }
      });
    });
  }

  @override
  void writeApis(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (root.apis.any(
      (Api api) => api is AstHostApi && api.methods.any((Method it) => it.isAsynchronous),
    )) {
      indent.newln();
    }
    super.writeApis(generatorOptions, root, indent, dartPackageName: dartPackageName);
  }

  /// Writes the code for a flutter [Api], [api].
  /// Example:
  /// class Foo {
  ///   private let binaryMessenger: FlutterBinaryMessenger
  ///   init(binaryMessenger: FlutterBinaryMessenger) {...}
  ///   func add(x: Int32, y: Int32, completion: @escaping (Int32?) -> Void) {...}
  /// }
  @override
  void writeFlutterApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    required String dartPackageName,
  }) {
    indent.newln();
    const generatedComments = <String>[
      ' Generated protocol from Pigeon that represents Flutter messages that can be called from Swift.',
    ];
    addDocumentationComments(
      indent,
      api.documentationComments,
      _docCommentSpec,
      generatorComments: generatedComments,
    );

    if (generatorOptions.useFfi) {
      _writeFfiFlutterApi(generatorOptions, root, indent, api, dartPackageName: dartPackageName);
      return;
    }

    indent.addScoped('protocol ${api.name}Protocol {', '}', () {
      for (final Method func in api.methods) {
        addDocumentationComments(indent, func.documentationComments, _docCommentSpec);
        indent.writeln(
          _getMethodSignature(
            name: func.name,
            parameters: func.parameters,
            returnType: func.returnType,
            errorTypeName: _getErrorClassName(generatorOptions),
            isAsynchronous: true,
            isAsynchronousCallback: func.isAsynchronousCallback,
            methodAnnotations: <String>[
              // Some @MainActor annotation predates the GeneratorOptions flag:
              // https://github.com/flutter/flutter/issues/192199
              if (generatorOptions.strictConcurrency || !func.isAsynchronousCallback) '@MainActor',
            ],
            completionClosureAnnotation: generatorOptions.strictConcurrency ? .mainActor : .none,
            swiftFunction: func.swiftFunction,
            getParameterName: _getSafeArgumentName,
          ),
        );
      }
    });

    // `binaryMessenger` and `messageChannelSuffix` are immutable `private let`
    // constants and `binaryMessenger` is only accessed on `@MainActor`, so the
    // generated class is safe to pass across isolation domains. `@unchecked Sendable`
    // is used on the concrete class instead of `@MainActor` (which would isolate
    // `init` and any client extensions under default `nonisolated` isolation) or
    // `: Sendable` on the protocol (which would force client test mocks to be
    // `Sendable`). Under `-default-isolation MainActor`, `init` and unannotated
    // extensions remain `@MainActor`-isolated, and Swift 6 warns if a subclass of
    // this non-`final` class omits `@unchecked Sendable`.
    final sendable = generatorOptions.strictConcurrency ? ', @unchecked Sendable' : '';
    indent.write('class ${api.name}: ${api.name}Protocol$sendable ');
    indent.addScoped('{', '}', () {
      indent.writeln('private let binaryMessenger: FlutterBinaryMessenger');
      indent.writeln('private let messageChannelSuffix: String');
      indent.write(
        'init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('self.binaryMessenger = binaryMessenger');
        indent.writeln(
          r'self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""',
        );
      });
      final String codecName = _getMessageCodecName(generatorOptions);
      indent.write('var codec: $codecName ');
      indent.addScoped('{', '}', () {
        indent.writeln('return $codecName.shared');
      });

      for (final Method func in api.methods) {
        addDocumentationComments(indent, func.documentationComments, _docCommentSpec);
        _writeFlutterMethod(
          indent,
          generatorOptions: generatorOptions,
          name: func.name,
          channelName: '${makeChannelName(api, func, dartPackageName)}\\(messageChannelSuffix)',
          parameters: func.parameters,
          returnType: func.returnType,
          isAsynchronousCallback: func.isAsynchronousCallback,
          swiftFunction: func.swiftFunction,
        );
      }
    });
  }

  void _writeFfiFlutterApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    required String dartPackageName,
  }) {
    final String errorClassName = _getErrorClassName(generatorOptions);
    final bool hybrid = generatorOptions.useFfiHybrid;
    final codec = '${_classNamePrefix}PigeonInteropCodec';
    indent.write('@objc protocol ${api.name}Bridge ');
    indent.addScoped('{', '}', () {
      for (final Method method in api.methods) {
        addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
        if (hybrid) {
          if (nativeInteropEncodedParameters(method.parameters).isNotEmpty) {
            indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
          }
          final String parameters = _hybridSwiftEntryPointParameters(
            method.parameters,
            errorLabel: 'error',
            errorType: errorClassName,
          );
          final async = method.isAsynchronous ? ' async' : '';
          indent.writeln(
            '@objc func ${method.name}($parameters)$async${_hybridSwiftEntryPointReturnType(method.returnType)}',
          );
          continue;
        }
        final List<String> parameters = indexMap(method.parameters, (int index, NamedType param) {
          return '${_getArgumentName(index, param)} ${_getSafeArgumentName(index, param)}: ${_nullSafeFfiTypeForDartType(param.type, forceNullable: true)}';
        }).toList();
        parameters.add('error: $errorClassName');

        if (method.isAsynchronous) {
          final returnType = method.returnType.isVoid
              ? ''
              : ' -> ${_nullSafeFfiTypeForDartType(method.returnType, forceNullable: true)}';
          indent.writeln('@objc func ${method.name}(${parameters.join(', ')}) async$returnType');
        } else {
          final returnType = method.returnType.isVoid
              ? ''
              : ' -> ${_nullSafeFfiTypeForDartType(method.returnType, forceNullable: true)}';
          indent.writeln('@objc func ${method.name}(${parameters.join(', ')})$returnType');
        }
      }
    });

    indent.newln();
    indent.write('@objc class ${api.name}Registrar: NSObject ');
    indent.addScoped('{', '}', () {
      final isolation = generatorOptions.strictConcurrency ? 'nonisolated(unsafe) ' : '';
      indent.writeln('${isolation}static var registered${api.name} = [String: [${api.name}]]()');
      _writeRegistrationLockDocs(indent);
      indent.writeln('static let lock = NSLock()');
      indent.newln();
      indent.writeln(
        '$_docCommentPrefix Registers the Dart implementation `api` under `name` (or the default instance',
      );
      indent.writeln('$_docCommentPrefix when `name` is omitted).');
      indent.writeln(_docCommentPrefix);
      indent.writeln(
        '$_docCommentPrefix Called by generated Dart code. `engineId` and `affinityKey` identify the engine',
      );
      indent.writeln('$_docCommentPrefix that registered `api`, or are `Int64.min` when unknown.');
      indent.writeln(
        '$_docCommentPrefix Registering an instance that is already registered under `name` updates its',
      );
      indent.writeln('$_docCommentPrefix keys and keeps its position.');
      indent.write(
        '@objc static func registerInstance(api: ${api.name}Bridge, engineId: Int64, affinityKey: Int64, name: String = ${_classNamePrefix}PigeonInternal.defaultInstanceName) ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('let apiObject = api as AnyObject');
        indent.writeln('${api.name}Registrar.lock.lock()');
        indent.writeln('defer { ${api.name}Registrar.lock.unlock() }');
        indent.writeln('var list = ${api.name}Registrar.registered${api.name}[name] ?? []');
        indent.writeln(
          'let registration = ${api.name}(api: api, engineId: engineId, affinityKey: affinityKey)',
        );
        indent.writeScoped(
          r'if let index = list.firstIndex(where: { ($0.api as AnyObject) === apiObject }) {',
          '}',
          () {
            indent.writeln('list[index] = registration');
          },
          addTrailingNewline: false,
        );
        indent.addScoped(' else {', '}', () {
          indent.writeln('list.append(registration)');
        });
        indent.writeln('${api.name}Registrar.registered${api.name}[name] = list');
      });
      indent.newln();
      _writeNativeInteropUnregisterDocs(indent);
      indent.write(
        '@objc static func unregisterInstance(api: ${api.name}Bridge, name: String = ${_classNamePrefix}PigeonInternal.defaultInstanceName) ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('let apiObject = api as AnyObject');
        _writeDisplacedLifetimeComment(indent);
        indent.writeln('var displaced: [${api.name}] = []');
        indent.writeScoped('do {', '}', () {
          indent.writeln('${api.name}Registrar.lock.lock()');
          indent.writeln('defer { ${api.name}Registrar.lock.unlock() }');
          indent.writeScoped(
            'guard var list = ${api.name}Registrar.registered${api.name}[name] else {',
            '}',
            () {
              indent.writeln('return');
            },
          );
          indent.writeScoped('list.removeAll { entry in', '}', () {
            indent.writeScoped('if (entry.api as AnyObject) === apiObject {', '}', () {
              indent.writeln('displaced.append(entry)');
              indent.writeln('return true');
            });
            indent.writeln('return false');
          });
          indent.writeScoped('if list.isEmpty {', '}', () {
            indent.writeln('${api.name}Registrar.registered${api.name}.removeValue(forKey: name)');
          }, addTrailingNewline: false);
          indent.addScoped(' else {', '}', () {
            indent.writeln('${api.name}Registrar.registered${api.name}[name] = list');
          });
        });
        indent.writeln('withExtendedLifetime(displaced) {}');
      });
      indent.newln();
      indent.writeln('#if canImport(Flutter) || canImport(FlutterMacOS)');
      indent.nest(1, () {
        indent.writeln(
          '$_docCommentPrefix Returns the instance for `name` (or the default instance when `name` is omitted)',
        );
        indent.writeln(
          '$_docCommentPrefix that was registered from the engine that owns `registrar`.',
        );
        indent.writeln(_docCommentPrefix);
        indent.writeln(
          '$_docCommentPrefix When no instance is known to belong to that engine, falls back to the most',
        );
        indent.writeln(
          '$_docCommentPrefix recent registration for `name`. Returns nil if none is registered.',
        );
        indent.writeScoped(
          'static func getInstance(registrar: FlutterPluginRegistrar, name: String = ${_classNamePrefix}PigeonInternal.defaultInstanceName) -> ${api.name}? {',
          '}',
          () {
            indent.writeln(
              'return getInstance(engineKey: PigeonEngineKeys.key(for: registrar), name: name)',
            );
          },
        );
      });
      indent.writeln('#endif');
      indent.newln();
      indent.write(
        'fileprivate static func getInstance(engineKey: Int64, name: String) -> ${api.name}? ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('${api.name}Registrar.lock.lock()');
        indent.writeln('defer { ${api.name}Registrar.lock.unlock() }');
        indent.writeScoped(
          'guard let list = ${api.name}Registrar.registered${api.name}[name] else {',
          '}',
          () {
            indent.writeln('return nil');
          },
        );
        // Prefer the isolate running on the engine over isolates that only
        // learned an affinity for it.
        indent.writeScoped(
          r'if engineKey != Int64.min, let match = list.last(where: { $0.engineId == engineKey }) ?? list.last(where: { $0.affinityKey == engineKey }) {',
          '}',
          () {
            indent.writeln('return match');
          },
        );
        indent.writeln('return list.last');
      });
    });

    indent.newln();
    indent.write('class ${api.name} ');
    indent.addScoped('{', '}', () {
      indent.writeln('fileprivate let api: ${api.name}Bridge');
      indent.writeln('fileprivate let engineId: Int64');
      indent.writeln('fileprivate let affinityKey: Int64');
      indent.newln();
      indent.write(
        'fileprivate init(api: ${api.name}Bridge, engineId: Int64, affinityKey: Int64) ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln('self.api = api');
        indent.writeln('self.engineId = engineId');
        indent.writeln('self.affinityKey = affinityKey');
      });

      for (final Method method in api.methods) {
        indent.newln();
        addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
        final returnTypeString = method.returnType.isVoid
            ? ''
            : ' -> ${_nullSafeSwiftTypeForDartType(method.returnType, ffiTypedData: true)}';
        final String parameters = indexMap(method.parameters, (int index, NamedType param) {
          return '${_getArgumentName(index, param)} ${_getSafeArgumentName(index, param)}: ${_nullSafeSwiftTypeForDartType(param.type, ffiTypedData: true)}';
        }).join(', ');
        final asyncString = method.isAsynchronous ? ' async' : '';
        indent.write('func ${method.name}($parameters)$asyncString throws$returnTypeString ');
        if (hybrid) {
          indent.addScoped('{', '}', () {
            _writeFfiHybridFlutterMethodBody(indent, method, errorClassName, codec);
          });
          continue;
        }
        indent.addScoped('{', '}', () {
          indent.writeln('let error = $errorClassName()');
          final List<String> params = indexMap(method.parameters, (int index, NamedType param) {
            return '${_getArgumentName(index, param)}: ${_varToObjc(_getSafeArgumentName(index, param), param.type, forceNullable: true)}';
          }).toList();
          params.add('error: error');

          if (method.isAsynchronous) {
            if (method.returnType.isVoid) {
              indent.writeln('await api.${method.name}(${params.join(', ')})');
            } else {
              indent.writeln('let res = await api.${method.name}(${params.join(', ')})');
            }
          } else {
            if (method.returnType.isVoid) {
              indent.writeln('api.${method.name}(${params.join(', ')})');
            } else {
              indent.writeln('let res = api.${method.name}(${params.join(', ')})');
            }
          }
          indent.writeScoped('if (error.code != nil) {', '}', () {
            indent.writeln('throw error');
          });
          if (!method.returnType.isVoid) {
            final String swiftType = _nullSafeSwiftTypeForDartType(
              method.returnType,
              ffiTypedData: true,
            );
            final valueCast =
                (method.returnType.baseName == 'List' || method.returnType.baseName == 'Map')
                ? ' as NSObject?'
                : '';
            final String cast;
            if (swiftType == 'Any') {
              cast = '!';
            } else if (swiftType == 'Any?') {
              cast = '';
            } else {
              cast = ' as! $swiftType';
            }
            indent.writeln(
              'return _PigeonFfiCodec.readValue(value: (res$valueCast), type: "${method.returnType.baseName}")$cast',
            );
          }
        });
      }
    });
  }

  void _writeNativeInteropRegisterDocs(Indent indent) {
    indent.writeln(
      '$_docCommentPrefix Registers `api` under `name` (or the default instance when `name` is omitted).',
    );
    indent.writeln(_docCommentPrefix);
    indent.writeln(
      '$_docCommentPrefix The registration is tied to its engine: unregistering it for one engine leaves',
    );
    indent.writeln(
      "$_docCommentPrefix other engines' registrations in place, and Dart code running on an engine uses",
    );
    indent.writeln('$_docCommentPrefix the instance registered for that engine when it is known.');
  }

  void _writeNativeInteropUnregisterDocs(Indent indent) {
    indent.writeln(
      '$_docCommentPrefix Removes `api` from the registrations under `name` (or the default instance',
    );
    indent.writeln(
      '$_docCommentPrefix when `name` is omitted), leaving other registrations in place.',
    );
    indent.writeln(_docCommentPrefix);
    indent.writeln(
      '$_docCommentPrefix Instances are matched by identity. Does nothing if `api` is not registered.',
    );
  }

  /// Emits the doc comment for a registration lock.
  void _writeRegistrationLockDocs(Indent indent) {
    indent.writeln(
      '$_docCommentPrefix Guards the registrations, which Native Interop calls can read from any thread.',
    );
  }

  /// Emits a comment explaining why removed registrations are collected in
  /// `displaced` instead of being released inline.
  void _writeDisplacedLifetimeComment(Indent indent) {
    indent.writeln(
      '// Removed entries are kept alive until after unlocking so their deinit cannot run while the',
    );
    indent.writeln('// non-recursive lock is held.');
  }

  /// Writes the engine-keyed registration statics of an FFI HostApi `Setup`
  /// class.
  ///
  /// The registrar-based entry points are Swift-only and wrapped in
  /// `canImport` guards because swiftgen compiles the file without Flutter.
  void _writeFfiHostApiRegistration(Indent indent, AstHostApi api) {
    final setupName = '${api.name}Setup';
    final tracker = '${api.name}InstanceTracker';
    final instances = '$tracker.instancesOf${api.name}';
    final defaultName = '${_classNamePrefix}PigeonInternal.defaultInstanceName';

    indent.writeln(
      '$_docCommentPrefix The engine key this wrapper was registered with. Set before the wrapper is published.',
    );
    indent.writeln('private var engineKey: Int64 = Int64.min');
    indent.newln();
    indent.writeln('#if canImport(Flutter) || canImport(FlutterMacOS)');
    indent.nest(1, () {
      _writeNativeInteropRegisterDocs(indent);
      indent.writeln(_docCommentPrefix);
      indent.writeln(
        '$_docCommentPrefix The registration is associated with the engine that owns `registrar`. The same',
      );
      indent.writeln(
        '$_docCommentPrefix `api` registered from different engines is tracked as separate registrations.',
      );
      indent.writeScoped(
        'static func register(api: ${api.name}, registrar: FlutterPluginRegistrar, name: String = $defaultName) {',
        '}',
        () {
          indent.writeln(
            'register(api: api, engineKey: PigeonEngineKeys.key(for: registrar), name: name)',
          );
        },
      );
      indent.newln();
      _writeNativeInteropUnregisterDocs(indent);
      indent.writeln(_docCommentPrefix);
      indent.writeln(
        '$_docCommentPrefix Prefers the registration made from the engine that owns `registrar`, and',
      );
      indent.writeln(
        '$_docCommentPrefix otherwise removes the registration of `api` under `name` if exactly one engine',
      );
      indent.writeln('$_docCommentPrefix holds it.');
      indent.writeScoped(
        'static func unregister(api: ${api.name}, registrar: FlutterPluginRegistrar, name: String = $defaultName) {',
        '}',
        () {
          indent.writeln(
            'unregister(api: api, engineKey: PigeonEngineKeys.key(for: registrar), name: name)',
          );
        },
      );
    });
    indent.writeln('#endif');
    indent.newln();
    indent.writeScoped(
      'fileprivate static func register(api: ${api.name}, engineKey: Int64, name: String) {',
      '}',
      () {
        indent.writeln('$tracker.lock.lock()');
        indent.writeln('defer { $tracker.lock.unlock() }');
        indent.writeln('var list = $instances[name] ?? []');
        // Reuse the existing wrapper so Dart handles that already resolved
        // it keep working after the instance moves back to the top.
        indent.writeScoped(
          r'if let index = list.firstIndex(where: { $0.api === api && $0.engineKey == engineKey }) {',
          '}',
          () {
            indent.writeln('list.append(list.remove(at: index))');
          },
          addTrailingNewline: false,
        );
        indent.addScoped(' else {', '}', () {
          indent.writeln('let wrapper = $setupName()');
          indent.writeln('wrapper.engineKey = engineKey');
          indent.writeln('wrapper.api = api');
          indent.writeln('list.append(wrapper)');
        });
        indent.writeln('$instances[name] = list');
      },
    );
    indent.newln();
    indent.writeScoped(
      'fileprivate static func unregister(api: ${api.name}, engineKey: Int64, name: String) {',
      '}',
      () {
        _writeDisplacedLifetimeComment(indent);
        final bool apiHasStream = api.methods.any((Method m) => m.isStream);
        indent.writeln('var displaced: [Any] = []');
        if (apiHasStream) {
          indent.writeln('var removedSetups: [$setupName] = []');
        }
        indent.writeScoped('do {', '}', () {
          indent.writeln('$tracker.lock.lock()');
          indent.writeln('defer { $tracker.lock.unlock() }');
          indent.writeScoped('guard var list = $instances[name] else {', '}', () {
            indent.writeln('return');
          });
          // Fall back to identity when no entry has this engine key, but only
          // when a single engine holds `api` so that other engines'
          // registrations of a shared instance are never removed.
          indent.writeln('let removeKey: Int64');
          indent.writeScoped(
            r'if list.contains(where: { $0.api === api && $0.engineKey == engineKey }) {',
            '}',
            () {
              indent.writeln('removeKey = engineKey');
            },
            addTrailingNewline: false,
          );
          indent.addScoped(' else {', '}', () {
            indent.writeln(r'let keys = Set(list.filter { $0.api === api }.map { $0.engineKey })');
            indent.writeScoped('guard keys.count == 1, let onlyKey = keys.first else {', '}', () {
              indent.writeln('return');
            });
            indent.writeln('removeKey = onlyKey');
          });
          indent.writeScoped('list.removeAll { entry in', '}', () {
            indent.writeScoped('guard let existing = entry.api else {', '}', () {
              indent.writeln('return false');
            });
            indent.writeScoped('if existing === api && entry.engineKey == removeKey {', '}', () {
              indent.writeln('displaced.append(existing)');
              indent.writeln('displaced.append(entry)');
              if (apiHasStream) {
                indent.writeln('entry.pigeonStreamTracker.markClosedLocked()');
                indent.writeln('removedSetups.append(entry)');
              }
              indent.writeln('entry.api = nil');
              indent.writeln('return true');
            });
            indent.writeln('return false');
          });
          indent.writeScoped('if list.isEmpty {', '}', () {
            indent.writeln('$instances.removeValue(forKey: name)');
          }, addTrailingNewline: false);
          indent.addScoped(' else {', '}', () {
            indent.writeln('$instances[name] = list');
          });
        });
        if (apiHasStream) {
          indent.writeScoped('for setup in removedSetups {', '}', () {
            indent.writeln('setup.pigeonStreamTracker.cancelAll()');
          });
        }
        indent.writeln('withExtendedLifetime(displaced) {}');
      },
    );
    indent.newln();
    indent.writeln(
      '$_docCommentPrefix Returns the instance generated Dart code should use for `name` (or the default',
    );
    indent.writeln('$_docCommentPrefix instance).');
    indent.writeln(_docCommentPrefix);
    indent.writeln(
      '$_docCommentPrefix Prefers the most recent registration whose engine key is `engineId`, then',
    );
    indent.writeln(
      '$_docCommentPrefix `affinityKey`, then the most recent registration. `Int64.min` means unknown.',
    );
    indent.writeScoped(
      '@objc static func pigeonResolveInstance(engineId: Int64, affinityKey: Int64, name: String = $defaultName) -> $setupName? {',
      '}',
      () {
        indent.writeln('$tracker.lock.lock()');
        indent.writeln('defer { $tracker.lock.unlock() }');
        indent.writeScoped('guard let list = $instances[name] else {', '}', () {
          indent.writeln('return nil');
        });
        indent.writeScoped(
          r'if engineId != Int64.min, let match = list.last(where: { $0.engineKey == engineId }) {',
          '}',
          () {
            indent.writeln('return match');
          },
        );
        indent.writeScoped(
          r'if affinityKey != Int64.min, let match = list.last(where: { $0.engineKey == affinityKey }) {',
          '}',
          () {
            indent.writeln('return match');
          },
        );
        indent.writeln('return list.last');
      },
    );
    indent.newln();
    indent.writeln(
      '$_docCommentPrefix Returns the engine key `instance` was registered with, or `Int64.min` if unknown.',
    );
    indent.writeScoped(
      '@objc static func pigeonEngineKey(of instance: $setupName) -> Int64 {',
      '}',
      () {
        indent.writeln('return instance.engineKey');
      },
    );
  }

  /// Writes the body of the user-facing method that calls the Flutter API
  /// [method] through the hybrid transport.
  void _writeFfiHybridFlutterMethodBody(
    Indent indent,
    Method method,
    String errorClassName,
    String codec,
  ) {
    indent.writeln('let error = $errorClassName()');
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(method.parameters);
    final String? encodedArgs = encodedParameters.isEmpty
        ? null
        : '$codec.encode { \$0.writeByte($codec.typeList); \$0.writeSize(${encodedParameters.length}); ${encodedParameters.map((Parameter p) => _swiftInteropWrite(_getSafeArgumentName(method.parameters.indexOf(p), p), p.type, codec, writer: r'$0')).join('; ')} }';
    final String arguments = _hybridSwiftEntryPointArguments(
      method.parameters,
      directValue: (int index, Parameter parameter) =>
          _swiftToHybridParameter(_getSafeArgumentName(index, parameter), parameter.type, codec),
      encodedArgs: encodedArgs,
      errorLabel: 'error',
      error: 'error',
    );
    final await = method.isAsynchronous ? 'await ' : '';
    final call = '${await}api.${method.name}($arguments)';
    if (method.returnType.isVoid) {
      indent.writeln(call);
    } else {
      indent.writeln('let res = $call');
    }
    indent.writeScoped('if (error.code != nil) {', '}', () {
      indent.writeln('throw error');
    });
    if (method.returnType.isVoid) {
      return;
    }
    if (nativeInteropReturnsBuffer(method.returnType)) {
      if (method.returnType.isNullable) {
        indent.writeScoped('guard let res = res else {', '}', () {
          indent.writeln('return nil');
        });
      }
      indent.writeln(
        'var reader = ${_classNamePrefix}PigeonInteropReader(res${method.returnType.isNullable ? '' : '!'})',
      );
      indent.writeln('return ${_swiftInteropRead(method.returnType, reader: 'reader')}');
    } else {
      indent.writeln('return ${_hybridSwiftReturnToSwift('res', method.returnType, codec)}');
    }
  }

  void _writeFfiHostApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    indent.newln();
    indent.writeln(
      '$_docCommentPrefix Generated setup class from Pigeon to register implemented ${api.name} classes.',
    );
    final bool apiHasStream = api.methods.any((Method m) => m.isStream);
    final String prefix = _classNamePrefix;
    final String errorClassName = _getErrorClassName(generatorOptions);
    indent.writeScoped('@objc class ${api.name}Setup: NSObject {', '}', () {
      if (generatorOptions.useFfi) {
        indent.writeln('private var api: ${api.name}?');
        if (apiHasStream) {
          indent.writeln(
            'fileprivate let pigeonStreamTracker = ${prefix}PigeonStreamTracker(lock: ${api.name}InstanceTracker.lock, apiName: "${api.name}")',
          );
        }
        indent.writeln('override init() {}');
        indent.writeScoped('private func resolveApi() throws -> ${api.name} {', '}', () {
          indent.writeln('${api.name}InstanceTracker.lock.lock()');
          indent.writeln('let registeredApi = api');
          indent.writeln('${api.name}InstanceTracker.lock.unlock()');
          indent.writeScoped('guard let currentApi = registeredApi else {', '}', () {
            indent.writeScoped('throw $errorClassName(', ')', () {
              indent.writeln('code: "unregistered-instance",');
              indent.writeln('message: "${api.name} has not been registered.",');
              indent.writeln('details: nil');
            });
          });
          indent.writeln('return currentApi');
        });
        _writeFfiHostApiRegistration(indent, api);
      }
      for (final Method method in api.methods) {
        if (method.isStream) {
          _writeFfiHostStreamEntryPoint(generatorOptions, indent, method);
          continue;
        }
        if (generatorOptions.useFfiHybrid) {
          _writeFfiHybridHostEntryPoint(generatorOptions, indent, method);
          continue;
        }
        addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
        final components = _SwiftFunctionComponents(
          name: method.name,
          parameters: method.parameters,
          returnType: method.returnType,
          swiftFunction: method.swiftFunction,
        );
        indent.write(
          _getMethodSignature(
            name: method.name,
            parameters: method.parameters,
            returnType: method.returnType,
            errorTypeName: _getErrorClassName(generatorOptions),
            ffiBridgeApi: generatorOptions.useFfi,
            isAsynchronous: method.isAsynchronous,
            swiftFunction: method.swiftFunction,
            components: components,
            getParameterName: _getSafeArgumentName,
          ),
        );
        indent.addScoped(' {', '}', () {
          final String arguments = indexMap(components.arguments, (
            int index,
            _SwiftFunctionArgument argument,
          ) {
            final label = argument.label == '_' ? '' : '${argument.label ?? argument.name}: ';
            return '$label${_varToSwift(_getSafeArgumentName(index, argument.namedType), argument.type)}';
          }).join(', ');
          final bool returnsValue = !method.returnType.isVoid;
          // The explicit type selects the right overload when `@SwiftFunction`
          // maps methods that differ only in nullability to the same name.
          final String swiftReturnType = returnsValue
              ? _nullSafeSwiftTypeForDartType(method.returnType, ffiTypedData: true)
              : 'Void';
          final resultDeclaration = returnsValue ? 'let res: $swiftReturnType = ' : '';
          indent.writeScoped('do {', '}', () {
            indent.writeln('let activeApi = try resolveApi()');
            if (method.isAsynchronousCallback) {
              final completion =
                  '${arguments.isEmpty ? '' : ', '}completion: { continuation.resume(with: \$0) }';
              indent.writeScoped(
                '${resultDeclaration}try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<$swiftReturnType, Error>) in',
                '}',
                () {
                  indent.writeln('activeApi.${components.name}($arguments$completion)');
                },
              );
            } else {
              indent.writeln(
                '${resultDeclaration}try ${method.isAsynchronous ? 'await ' : ''}activeApi.${components.name}($arguments)',
              );
            }
            if (!returnsValue) {
              indent.writeln('return');
            } else if ((method.returnType.isNullable && method.returnType.isEnum) ||
                method.returnType.baseName == 'Uint8List' ||
                method.returnType.baseName == 'Int32List' ||
                method.returnType.baseName == 'Int64List' ||
                method.returnType.baseName == 'Float32List' ||
                method.returnType.baseName == 'Float64List') {
              indent.writeln(
                'return ${_classNamePrefix}PigeonInternal.isNullish(res) ? nil : ${method.returnType.isEnum ? 'NSNumber(value: res!.rawValue)' : '${_classNamePrefix}PigeonTypedData(res${method.returnType.isNullable ? '!' : ''})'}',
              );
            } else {
              indent.writeln('return ${_varToObjc('res', method.returnType, forceNullable: true)}');
            }
          }, addTrailingNewline: false);
          indent.addScoped(
            ' catch let error as ${_getErrorClassName(generatorOptions)} {',
            '}',
            () {
              indent.writeln('wrappedError.code = error.code');
              indent.writeln('wrappedError.message = error.message');
              indent.writeln('wrappedError.details = error.details');
            },
            addTrailingNewline: false,
          );
          indent.addScoped(' catch let error {', '}', () {
            indent.writeln(r'wrappedError.code = "\(error)"');
            indent.writeln(r'wrappedError.message = "\(Swift.type(of: error))"');
            indent.writeln(r'wrappedError.details = "Stacktrace: \(Thread.callStackSymbols)"');
          });
          indent.writeln('return${method.returnType.isVoid ? '' : ' nil'}');
        });
      }
    });
  }

  /// Writes the FFI transport entry point for a streaming host API [method].
  void _writeFfiHostStreamEntryPoint(
    InternalSwiftOptions generatorOptions,
    Indent indent,
    Method method,
  ) {
    final bool hybrid = generatorOptions.useFfiHybrid;
    final String prefix = _classNamePrefix;
    final codec = '${prefix}PigeonInteropCodec';
    final String errorClassName = _getErrorClassName(generatorOptions);
    final components = _SwiftFunctionComponents(
      name: method.name,
      parameters: method.parameters,
      returnType: method.returnType,
      swiftFunction: method.swiftFunction,
    );
    final List<Parameter> encodedParameters = hybrid
        ? nativeInteropEncodedParameters(method.parameters)
        : const <Parameter>[];
    final paramParts = <String>[];
    if (hybrid) {
      for (final Parameter parameter in method.parameters) {
        if (isNativeInteropDirectType(parameter.type)) {
          paramParts.add(
            '${parameter.name} ${_hybridSwiftParameterName(parameter)}: ${_hybridSwiftDirectParameterType(parameter.type)}',
          );
        }
      }
      if (encodedParameters.isNotEmpty) {
        paramParts.add('$nativeInteropArgsParameterName: NSData');
      }
    } else {
      for (final (int index, Parameter parameter) in method.parameters.indexed) {
        final String safeName = _getSafeArgumentName(index, parameter);
        paramParts.add(
          '${parameter.name} $safeName: ${_nullSafeFfiTypeForDartType(parameter.type)}',
        );
      }
    }
    final NativeInteropStreamPayloadKind payloadKind = nativeInteropStreamPayloadKind(
      method.returnType,
    );
    final String onDataParamType = switch (payloadKind) {
      NativeInteropStreamPayloadKind.int64 => 'Int64',
      NativeInteropStreamPayloadKind.float64 => 'Double',
      NativeInteropStreamPayloadKind.boolean => 'Bool',
      NativeInteropStreamPayloadKind.string => 'String?',
      NativeInteropStreamPayloadKind.bytes || NativeInteropStreamPayloadKind.encoded => 'NSData?',
    };
    paramParts.addAll(<String>[
      'pigeonOnData: @escaping ($onDataParamType) -> Void',
      'pigeonOnError: @escaping (String, String?, NSData?) -> Void',
      'pigeonOnDone: @escaping () -> Void',
      'wrappedError: $errorClassName',
    ]);
    addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
    if (encodedParameters.isNotEmpty) {
      indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
    }
    indent.writeScoped(
      '@objc func ${method.name}(${paramParts.join(', ')}) -> ${prefix}PigeonStreamCancelHandle? {',
      '}',
      () {
        indent.writeScoped('do {', '}', () {
          indent.writeln('let activeApi = try resolveApi()');
          final String arguments;
          if (hybrid) {
            arguments = _writeFfiHybridDecodeArguments(
              indent,
              method.parameters,
              components,
              prefix,
              codec,
            );
          } else {
            final argumentValues = <String>[
              for (final (int index, Parameter parameter) in method.parameters.indexed)
                _varToSwift(_getSafeArgumentName(index, parameter), parameter.type),
            ];
            arguments = indexMap(components.arguments, (
              int index,
              _SwiftFunctionArgument argument,
            ) {
              final label = argument.label == '_' ? '' : '${argument.label ?? argument.name}: ';
              return '$label${argumentValues[index]}';
            }).join(', ');
          }
          final String elementType = _nullSafeSwiftTypeForDartType(
            method.returnType,
            ffiTypedData: true,
          );
          final String encodeEvent = switch (payloadKind) {
            NativeInteropStreamPayloadKind.int64 ||
            NativeInteropStreamPayloadKind.float64 ||
            NativeInteropStreamPayloadKind.boolean ||
            NativeInteropStreamPayloadKind.string => 'event',
            NativeInteropStreamPayloadKind.bytes =>
              method.returnType.isNullable
                  ? 'event.map { $codec.data(\$0) }'
                  : '$codec.data(event)',
            NativeInteropStreamPayloadKind.encoded => _swiftInteropEncode(
              'event',
              method.returnType,
              codec,
            ),
          };

          if (method.isAsynchronousCallback) {
            final callArgs = arguments.isEmpty ? 'sink: sink' : '$arguments, sink: sink';
            indent.writeScoped('return try pigeonStreamTracker.startCallbackStream(', ')', () {
              indent.writeln('onData: { (event: $elementType) in pigeonOnData($encodeEvent) },');
              indent.writeln('onError: pigeonOnError,');
              indent.writeln('onDone: pigeonOnDone,');
              indent.writeln('start: { sink in activeApi.${components.name}($callArgs) }');
            });
          } else {
            indent.writeScoped('return try pigeonStreamTracker.startAsyncStream(', ')', () {
              indent.writeln('{ activeApi.${components.name}($arguments) },');
              indent.writeln('onData: pigeonOnData,');
              indent.writeln('onError: pigeonOnError,');
              indent.writeln('onDone: pigeonOnDone,');
              indent.writeln('encode: { event in $encodeEvent }');
            });
          }
        }, addTrailingNewline: false);
        indent.addScoped(' catch let error as $errorClassName {', '}', () {
          indent.writeln('wrappedError.code = error.code');
          indent.writeln('wrappedError.message = error.message');
          indent.writeln('wrappedError.details = error.details');
        }, addTrailingNewline: false);
        indent.addScoped(' catch let error {', '}', () {
          indent.writeln(r'wrappedError.code = "\(error)"');
          indent.writeln(r'wrappedError.message = "\(Swift.type(of: error))"');
          indent.writeln(r'wrappedError.details = "Stacktrace: \(Thread.callStackSymbols)"');
        });
        indent.writeln('return nil');
      },
    );
  }

  /// Decodes hybrid FFI parameters into Swift local variables and returns the
  /// formatted Swift argument list for invoking the host API implementation.
  String _writeFfiHybridDecodeArguments(
    Indent indent,
    List<Parameter> parameters,
    _SwiftFunctionComponents components,
    String prefix,
    String codec,
  ) {
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(parameters);
    if (encodedParameters.isNotEmpty) {
      indent.writeln('var reader = ${prefix}PigeonInteropReader($nativeInteropArgsParameterName)');
      indent.writeln('reader.readListHeader()');
    }
    final argumentValues = <String>[];
    for (final (int index, Parameter parameter) in parameters.indexed) {
      if (isNativeInteropDirectType(parameter.type)) {
        argumentValues.add(
          _hybridSwiftParameterToSwift(_hybridSwiftParameterName(parameter), parameter.type, codec),
        );
      } else {
        final String argName = _getSafeArgumentName(index, parameter);
        indent.writeln('let $argName = ${_swiftInteropRead(parameter.type, reader: 'reader')}');
        argumentValues.add(argName);
      }
    }
    return indexMap(components.arguments, (int index, _SwiftFunctionArgument argument) {
      final label = argument.label == '_' ? '' : '${argument.label ?? argument.name}: ';
      return '$label${argumentValues[index]}';
    }).join(', ');
  }

  /// Writes the hybrid transport entry point for the host API [method].
  void _writeFfiHybridHostEntryPoint(
    InternalSwiftOptions generatorOptions,
    Indent indent,
    Method method,
  ) {
    final codec = '${_classNamePrefix}PigeonInteropCodec';
    final String errorClassName = _getErrorClassName(generatorOptions);
    final components = _SwiftFunctionComponents(
      name: method.name,
      parameters: method.parameters,
      returnType: method.returnType,
      swiftFunction: method.swiftFunction,
    );
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(method.parameters);
    final String parameters = _hybridSwiftEntryPointParameters(
      method.parameters,
      errorLabel: 'wrappedError',
      errorType: errorClassName,
    );
    final async = method.isAsynchronous ? ' async' : '';
    addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
    if (encodedParameters.isNotEmpty) {
      indent.writeln('// swift-format-ignore: AlwaysUseLowerCamelCase');
    }
    indent.writeScoped(
      '@objc func ${method.name}($parameters)$async${_hybridSwiftEntryPointReturnType(method.returnType)} {',
      '}',
      () {
        indent.writeScoped('do {', '}', () {
          indent.writeln('let activeApi = try resolveApi()');
          final String arguments = _writeFfiHybridDecodeArguments(
            indent,
            method.parameters,
            components,
            _classNamePrefix,
            codec,
          );
          final bool returnsValue = !method.returnType.isVoid;
          final String swiftReturnType = returnsValue
              ? _nullSafeSwiftTypeForDartType(method.returnType, ffiTypedData: true)
              : 'Void';
          final resultDeclaration = returnsValue ? 'let res: $swiftReturnType = ' : '';
          if (method.isAsynchronousCallback) {
            final completion =
                '${arguments.isEmpty ? '' : ', '}completion: { continuation.resume(with: \$0) }';
            indent.writeScoped(
              '${resultDeclaration}try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<$swiftReturnType, Error>) in',
              '}',
              () {
                indent.writeln('activeApi.${components.name}($arguments$completion)');
              },
            );
          } else {
            indent.writeln(
              '${resultDeclaration}try ${method.isAsynchronous ? 'await ' : ''}activeApi.${components.name}($arguments)',
            );
          }
          if (!returnsValue) {
            indent.writeln('return');
          } else if (nativeInteropReturnsBuffer(method.returnType)) {
            indent.writeln('return ${_swiftInteropEncode('res', method.returnType, codec)}');
          } else {
            indent.writeln('return ${_swiftToHybridReturn('res', method.returnType, codec)}');
          }
        }, addTrailingNewline: false);
        indent.addScoped(' catch let error as $errorClassName {', '}', () {
          indent.writeln('wrappedError.code = error.code');
          indent.writeln('wrappedError.message = error.message');
          indent.writeln('wrappedError.details = error.details');
        }, addTrailingNewline: false);
        indent.addScoped(' catch let error {', '}', () {
          indent.writeln(r'wrappedError.code = "\(error)"');
          indent.writeln(r'wrappedError.message = "\(Swift.type(of: error))"');
          indent.writeln(r'wrappedError.details = "Stacktrace: \(Thread.callStackSymbols)"');
        });
        indent.writeln('return${method.returnType.isVoid ? '' : ' nil'}');
      },
    );
  }

  /// Write the swift code that represents a host [Api], [api].
  /// Example:
  /// protocol Foo {
  ///   Int32 add(x: Int32, y: Int32)
  /// }
  @override
  void writeHostApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    final String apiName = api.name;
    if (generatorOptions.useFfi) {
      final isolation = generatorOptions.strictConcurrency ? 'nonisolated(unsafe) ' : '';
      indent.writeScoped('class ${apiName}InstanceTracker {', '}', () {
        indent.writeln(
          '${isolation}static var instancesOf$apiName = [String: [${apiName}Setup]]()',
        );
        _writeRegistrationLockDocs(indent);
        indent.writeln('static let lock = NSLock()');
      });
    }

    const generatedComments = <String>[
      ' Generated protocol from Pigeon that represents a handler of messages from Flutter.',
    ];
    addDocumentationComments(
      indent,
      api.documentationComments,
      _docCommentSpec,
      generatorComments: generatedComments,
    );

    assert(root._hasValidHostApiStreams, 'Stream methods cannot combine @async or @TaskQueue.');
    final protocolConstraints = <String>[
      if (generatorOptions.useFfi) 'AnyObject',
      if (generatorOptions.strictConcurrency &&
          api.methods.any((Method m) => m.taskQueueType == TaskQueueType.serialBackgroundThread))
        'Sendable',
    ];
    final inheritance = protocolConstraints.isEmpty ? ' ' : ': ${protocolConstraints.join(', ')} ';
    indent.write('protocol $apiName$inheritance');
    indent.addScoped('{', '}', () {
      for (final Method method in api.methods) {
        addDocumentationComments(indent, method.documentationComments, _docCommentSpec);
        indent.writeln(
          _getMethodSignature(
            name: method.name,
            parameters: method.parameters,
            returnType: method.returnType,
            errorTypeName: 'Error',
            isAsynchronous: method.isAsynchronous,
            isAsynchronousCallback: method.isAsynchronousCallback,
            isStream: method.isStream,
            classNamePrefix: _classNamePrefix,
            swiftFunction: method.swiftFunction,
            methodAnnotations: [
              if (generatorOptions.strictConcurrency && !generatorOptions.useFfi)
                _ActorIsolation.from(taskQueueType: method.taskQueueType).annotation,
            ],
            completionClosureAnnotation:
                generatorOptions.strictConcurrency && !generatorOptions.useFfi ? .sendable : .none,
            ffiUserApi: generatorOptions.useFfi,
          ),
        );
      }
    });

    final mainActor = generatorOptions.strictConcurrency ? '@MainActor ' : '';

    if (generatorOptions.useFfi) {
      _writeFfiHostApi(generatorOptions, root, indent, api, dartPackageName: dartPackageName);
      return;
    }
    indent.newln();
    indent.writeln(
      '$_docCommentPrefix Generated setup class from Pigeon to handle messages through the `binaryMessenger`.',
    );
    indent.writeScoped('class ${apiName}Setup {', '}', () {
      if (api.methods.any((Method m) => m.isStream)) {
        indent.writeln(
          'private static let streamRegistry = ${_classNamePrefix}PigeonStreamRegistry()',
        );
      }
      final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';
      indent.writeln(
        '${nonisolated}static var codec: FlutterStandardMessageCodec { ${_getMessageCodecName(generatorOptions)}.shared }',
      );
      indent.writeln(
        '$_docCommentPrefix Sets up an instance of `$apiName` to handle messages through the `binaryMessenger`.',
      );
      indent.write(
        '${mainActor}static func setUp(binaryMessenger: FlutterBinaryMessenger, api: $apiName?, messageChannelSuffix: String = "") ',
      );
      indent.addScoped('{', '}', () {
        indent.writeln(
          r'let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""',
        );
        String? serialBackgroundQueue;
        if (api.methods.any(
          (Method m) => !m.isStream && m.taskQueueType == TaskQueueType.serialBackgroundThread,
        )) {
          serialBackgroundQueue = 'taskQueue';
          // TODO(stuartmorgan): Remove the ? once macOS supports task queues
          // and this is no longer an optional protocol method.
          // See https://github.com/flutter/flutter/issues/162613 for why this
          // is an ifdef instead of just relying on the optionality check.
          indent.format('''
#if os(iOS)
  let $serialBackgroundQueue = binaryMessenger.makeBackgroundTaskQueue?()
#else
  let $serialBackgroundQueue: FlutterTaskQueue? = nil
#endif''');
        }
        for (final Method method in api.methods) {
          final channelName = '${makeChannelName(api, method, dartPackageName)}\\(channelSuffix)';
          if (method.isStream) {
            _writeHostStreamMessageHandler(
              indent,
              generatorOptions: generatorOptions,
              name: method.name,
              channelName: channelName,
              parameters: method.parameters,
              returnType: method.returnType,
              isAsynchronousCallback: method.isAsynchronousCallback,
              swiftFunction: method.swiftFunction,
              documentationComments: method.documentationComments,
            );
          } else {
            _writeHostMethodMessageHandler(
              indent,
              generatorOptions: generatorOptions,
              name: method.name,
              channelName: channelName,
              parameters: method.parameters,
              returnType: method.returnType,
              isAsynchronous: method.isAsynchronous,
              isAsynchronousCallback: method.isAsynchronousCallback,
              swiftFunction: method.swiftFunction,
              documentationComments: method.documentationComments,
              serialBackgroundQueue: method.taskQueueType == TaskQueueType.serialBackgroundThread
                  ? serialBackgroundQueue
                  : null,
            );
          }
        }
      });
    });
  }

  @override
  void writeInstanceManager(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.format(instanceManagerFinalizerDelegateTemplate(generatorOptions));
    indent.format(instanceManagerFinalizerTemplate(generatorOptions));
    indent.format(instanceManagerTemplate(generatorOptions));
  }

  @override
  void writeInstanceManagerApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    final instanceManagerApiName = '${swiftInstanceManagerClassName(generatorOptions)}Api';

    final String removeStrongReferenceName = makeRemoveStrongReferenceChannelName(dartPackageName);
    final mainActor = generatorOptions.strictConcurrency ? '@MainActor ' : '';

    indent.writeScoped('${mainActor}private class $instanceManagerApiName {', '}', () {
      addDocumentationComments(indent, <String>[
        ' The codec used for serializing messages.',
      ], _docCommentSpec);
      indent.writeln(
        'var codec: FlutterStandardMessageCodec { ${_getMessageCodecName(generatorOptions)}.shared }',
      );
      indent.newln();

      addDocumentationComments(indent, <String>[
        ' Handles sending and receiving messages with Dart.',
      ], _docCommentSpec);
      indent.writeln('unowned let binaryMessenger: FlutterBinaryMessenger');
      indent.newln();

      indent.writeScoped('init(binaryMessenger: FlutterBinaryMessenger) {', '}', () {
        indent.writeln('self.binaryMessenger = binaryMessenger');
      });
      indent.newln();

      addDocumentationComments(indent, <String>[
        ' Sets up an instance of `$instanceManagerApiName` to handle messages through the `binaryMessenger`.',
      ], _docCommentSpec);
      indent.writeScoped(
        'static func setUpMessageHandlers(binaryMessenger: FlutterBinaryMessenger, instanceManager: ${swiftInstanceManagerClassName(generatorOptions)}?) {',
        '}',
        () {
          indent.writeln('let codec = ${_getMessageCodecName(generatorOptions)}.shared');
          const setHandlerCondition = 'let instanceManager = instanceManager';
          _writeHostMethodMessageHandler(
            indent,
            generatorOptions: generatorOptions,
            name: 'removeStrongReference',
            channelName: removeStrongReferenceName,
            parameters: <Parameter>[
              Parameter(
                name: 'identifier',
                type: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
            ],
            returnType: const TypeDeclaration.voidDeclaration(),
            swiftFunction: 'method(withIdentifier:)',
            setHandlerCondition: setHandlerCondition,
            isAsynchronous: false,
            onCreateCall: (List<String> safeArgNames, {required String apiVarName}) {
              return 'let _: AnyObject? = try instanceManager.removeInstance(${safeArgNames.single})';
            },
          );
          _writeHostMethodMessageHandler(
            indent,
            generatorOptions: generatorOptions,
            name: 'clear',
            channelName: makeClearChannelName(dartPackageName),
            parameters: <Parameter>[],
            returnType: const TypeDeclaration.voidDeclaration(),
            setHandlerCondition: setHandlerCondition,
            swiftFunction: null,
            isAsynchronous: false,
            onCreateCall: (List<String> safeArgNames, {required String apiVarName}) {
              return 'try instanceManager.removeAllObjects()';
            },
          );
        },
      );
      indent.newln();

      addDocumentationComments(indent, <String>[
        ' Sends a message to the Dart `InstanceManager` to remove the strong reference of the instance associated with `identifier`.',
      ], _docCommentSpec);
      _writeFlutterMethod(
        indent,
        generatorOptions: generatorOptions,
        name: 'removeStrongReference',
        parameters: <Parameter>[
          Parameter(
            name: 'identifier',
            type: const TypeDeclaration(baseName: 'int', isNullable: false),
          ),
        ],
        returnType: const TypeDeclaration.voidDeclaration(),
        channelName: removeStrongReferenceName,
        isAsynchronousCallback: true,
        swiftFunction: null,
      );
    });
  }

  @override
  void writeProxyApiBaseCodec(InternalSwiftOptions generatorOptions, Root root, Indent indent) {
    final Iterable<AstProxyApi> allProxyApis = root.apis.whereType<AstProxyApi>();

    _writeProxyApiRegistrar(indent, generatorOptions: generatorOptions, allProxyApis: allProxyApis);

    final String filePrefix = generatorOptions.fileSpecificClassNameComponent ?? '';

    final String registrarName = proxyApiRegistrarName(generatorOptions);
    final String readerWriterName = proxyApiReaderWriterName(generatorOptions);
    final proxyApiReaderName = '$filePrefix${classNamePrefix}ProxyApiCodecReader';
    final proxyApiWriterName = '$filePrefix${classNamePrefix}ProxyApiCodecWriter';
    final String baseCodecName = _getMessageCodecName(generatorOptions);

    void writeProxyApiReaderBody() {
      indent.format('''
        switch type {
        case $proxyApiCodecInstanceManagerKey:
          let identifier = self.readValue()
          let instance: AnyObject? = pigeonRegistrar.instanceManager.instance(
            forIdentifier: identifier is Int64 ? identifier as! Int64 : Int64(identifier as! Int32))
          if instance == nil {
            print("Failed to find instance with identifier: \\(identifier!)")
          }
          return instance
        default:
          return super.readValue(ofType: type)
        }''');
    }

    void writeProxyApiWriterBody() {
      final nonProxyApiTypes = <String>[
        '[Any]',
        'Bool',
        'Data',
        '[AnyHashable: Any]',
        'Double',
        'FlutterStandardTypedData',
        'Int64',
        'String',
        ...root.enums.map((Enum anEnum) => anEnum.name),
      ];
      final String isBuiltinExpression = nonProxyApiTypes
          .map((String swiftType) => 'value is $swiftType')
          .join(' || ');
      // Non ProxyApi types are checked first to prevent the scenario
      // where a client wraps the `NSObject` class which all the
      // classes above extend.
      indent.writeScoped('if $isBuiltinExpression {', '}', () {
        indent.writeln('super.writeValue(value)');
        indent.writeln('return');
      });
      indent.newln();

      // Sort APIs where edges are an API's super class and interfaces.
      //
      // This sorts the APIs to have child classes be listed before their parent
      // classes. This prevents the scenario where a method might return the super
      // class of the actual class, so the incorrect Dart class gets created
      // because the 'value is <SuperClass>' was checked first in the codec. For
      // example:
      //
      // class Shape {}
      // class Circle extends Shape {}
      //
      // class SomeClass {
      //   Shape giveMeAShape() => Circle();
      // }
      final List<AstProxyApi> sortedApis = topologicalSort(allProxyApis, (AstProxyApi api) {
        return <AstProxyApi>[
          if (api.superClass?.associatedProxyApi != null) api.superClass!.associatedProxyApi!,
          ...api.interfaces.map((TypeDeclaration interface) => interface.associatedProxyApi!),
        ];
      });

      enumerate(sortedApis, (int index, AstProxyApi api) {
        final apiAsTypeDecl = TypeDeclaration(
          baseName: api.name,
          isNullable: false,
          associatedProxyApi: api,
        );
        final String? availability = _tryGetAvailabilityAnnotation(<TypeDeclaration>[
          apiAsTypeDecl,
        ]);
        final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(<TypeDeclaration>[
          apiAsTypeDecl,
        ]);
        final String className = api.swiftOptions?.name ?? api.name;
        if (generatorOptions.strictConcurrency) {
          indent.format('''
              ${unsupportedPlatforms != null ? '#if $unsupportedPlatforms' : ''}
              if ${availability != null ? '#$availability, ' : ''}let instance = value as? $className {
                let boxedInstance = $_sendableBoxName(instance)
                let boxedRegistrar = $_sendableBoxName(pigeonRegistrar)
                let identifier = MainActor.assumeIsolated {
                  let instance = boxedInstance.value
                  let pigeonRegistrar = boxedRegistrar.value
                  pigeonRegistrar.apiDelegate.pigeonApi${api.name}(pigeonRegistrar).pigeonNewInstance(
                    pigeonInstance: instance
                  ) { _ in }
                  return pigeonRegistrar.instanceManager.identifierWithStrongReference(forInstance: instance as AnyObject)!
                }
                super.writeByte($proxyApiCodecInstanceManagerKey)
                super.writeValue(identifier)
                return
              }
              ${unsupportedPlatforms != null ? '#endif' : ''}''');
        } else {
          indent.format('''
              ${unsupportedPlatforms != null ? '#if $unsupportedPlatforms' : ''}
              if ${availability != null ? '#$availability, ' : ''}let instance = value as? $className {
                pigeonRegistrar.apiDelegate.pigeonApi${api.name}(pigeonRegistrar).pigeonNewInstance(
                  pigeonInstance: instance
                ) { _ in }
                super.writeByte($proxyApiCodecInstanceManagerKey)
                super.writeValue(
                  pigeonRegistrar.instanceManager.identifierWithStrongReference(forInstance: instance as AnyObject)!)
                return
              }
              ${unsupportedPlatforms != null ? '#endif' : ''}''');
        }
      });
      indent.newln();

      indent.format('''
          if let instance = value as AnyObject?, pigeonRegistrar.instanceManager.containsInstance(instance)
          {
            super.writeByte($proxyApiCodecInstanceManagerKey)
            super.writeValue(
              pigeonRegistrar.instanceManager.identifierWithStrongReference(forInstance: instance)!)
          } else {
            print("Unsupported value: \\(value) of \\(type(of: value))")
            assert(false, "Unsupported value for $proxyApiWriterName")
          }
          ''');
    }

    if (generatorOptions.strictConcurrency) {
      indent.newln();
      void writeReaderDeclaration({required bool nonisolatedType}) {
        final typePrefix = nonisolatedType ? 'private nonisolated ' : 'private ';
        indent.writeScoped(
          '${typePrefix}class $proxyApiReaderName: ${baseCodecName}Reader {',
          '}',
          () {
            indent.writeln('unowned let pigeonRegistrar: $registrarName');
            indent.newln();
            indent.writeScoped('init(data: Data, pigeonRegistrar: $registrarName) {', '}', () {
              indent.writeln('self.pigeonRegistrar = pigeonRegistrar');
              indent.writeln('super.init(data: data)');
            });
          },
        );
      }

      _writeCompilerGuardedNonisolatedTypeDeclaration(
        indent,
        strictConcurrency: true,
        writeDeclaration: writeReaderDeclaration,
      );
      indent.newln();
      indent.writeScoped('extension $proxyApiReaderName {', '}', () {
        indent.writeScoped(
          'nonisolated override func readValue(ofType type: UInt8) -> Any? {',
          '}',
          writeProxyApiReaderBody,
        );
      });
      indent.newln();

      void writeWriterDeclaration({required bool nonisolatedType}) {
        final typePrefix = nonisolatedType ? 'private nonisolated ' : 'private ';
        indent.writeScoped(
          '${typePrefix}class $proxyApiWriterName: ${baseCodecName}Writer {',
          '}',
          () {
            indent.writeln('unowned let pigeonRegistrar: $registrarName');
            indent.newln();
            indent.writeScoped(
              'init(data: NSMutableData, pigeonRegistrar: $registrarName) {',
              '}',
              () {
                indent.writeln('self.pigeonRegistrar = pigeonRegistrar');
                indent.writeln('super.init(data: data)');
              },
            );
          },
        );
      }

      _writeCompilerGuardedNonisolatedTypeDeclaration(
        indent,
        strictConcurrency: true,
        writeDeclaration: writeWriterDeclaration,
      );
      indent.newln();
      indent.writeScoped('extension $proxyApiWriterName {', '}', () {
        indent.writeScoped(
          'nonisolated override func writeValue(_ value: Any) {',
          '}',
          writeProxyApiWriterBody,
        );
      });
      indent.newln();

      void writeReaderWriterDeclaration({required bool nonisolatedType}) {
        final typePrefix = nonisolatedType ? 'private nonisolated ' : 'private ';
        indent.writeScoped(
          '${typePrefix}class $readerWriterName: FlutterStandardReaderWriter {',
          '}',
          () {
            indent.writeln('unowned let pigeonRegistrar: $registrarName');
            indent.newln();
            indent.format('''
              init(pigeonRegistrar: $registrarName) {
                self.pigeonRegistrar = pigeonRegistrar
              }''');
          },
        );
      }

      _writeCompilerGuardedNonisolatedTypeDeclaration(
        indent,
        strictConcurrency: true,
        writeDeclaration: writeReaderWriterDeclaration,
      );
      indent.newln();
      indent.writeScoped('extension $readerWriterName {', '}', () {
        indent.format('''
          nonisolated override func reader(with data: Data) -> FlutterStandardReader {
            return $proxyApiReaderName(data: data, pigeonRegistrar: pigeonRegistrar)
          }''');
        indent.newln();
        indent.format('''
          nonisolated override func writer(with data: NSMutableData) -> FlutterStandardWriter {
            return $proxyApiWriterName(data: data, pigeonRegistrar: pigeonRegistrar)
          }''');
      });
      return;
    }

    indent.writeScoped('private class $readerWriterName: FlutterStandardReaderWriter {', '}', () {
      indent.writeln('unowned let pigeonRegistrar: $registrarName');
      indent.newln();

      indent.writeScoped('private class $proxyApiReaderName: ${baseCodecName}Reader {', '}', () {
        indent.writeln('unowned let pigeonRegistrar: $registrarName');
        indent.newln();

        indent.writeScoped('init(data: Data, pigeonRegistrar: $registrarName) {', '}', () {
          indent.writeln('self.pigeonRegistrar = pigeonRegistrar');
          indent.writeln('super.init(data: data)');
        });
        indent.newln();

        indent.writeScoped(
          'override func readValue(ofType type: UInt8) -> Any? {',
          '}',
          writeProxyApiReaderBody,
        );
      });
      indent.newln();

      indent.writeScoped('private class $proxyApiWriterName: ${baseCodecName}Writer {', '}', () {
        indent.writeln('unowned let pigeonRegistrar: $registrarName');
        indent.newln();

        indent.writeScoped('init(data: NSMutableData, pigeonRegistrar: $registrarName) {', '}', () {
          indent.writeln('self.pigeonRegistrar = pigeonRegistrar');
          indent.writeln('super.init(data: data)');
        });
        indent.newln();

        indent.writeScoped(
          'override func writeValue(_ value: Any) {',
          '}',
          writeProxyApiWriterBody,
        );
      });
      indent.newln();

      indent.format('''
          init(pigeonRegistrar: $registrarName) {
            self.pigeonRegistrar = pigeonRegistrar
          }''');
      indent.newln();

      indent.format('''
          override func reader(with data: Data) -> FlutterStandardReader {
            return $proxyApiReaderName(data: data, pigeonRegistrar: pigeonRegistrar)
          }''');
      indent.newln();

      indent.format('''
          override func writer(with data: NSMutableData) -> FlutterStandardWriter {
            return $proxyApiWriterName(data: data, pigeonRegistrar: pigeonRegistrar)
          }''');
    });
  }

  @override
  void writeProxyApi(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
    AstProxyApi api, {
    required String dartPackageName,
  }) {
    final apiAsTypeDeclaration = TypeDeclaration(
      baseName: api.name,
      isNullable: false,
      associatedProxyApi: api,
    );

    final bool hasMethodsRequiringImplementation = api.hasMethodsRequiringImplementation();
    final swiftApiDelegateName = '${hostProxyApiPrefix}Delegate${api.name}';
    final type = hasMethodsRequiringImplementation ? 'protocol' : 'open class';
    indent.writeScoped('$type $swiftApiDelegateName {', '}', () {
      if (!hasMethodsRequiringImplementation && generatorOptions.strictConcurrency) {
        indent.writeln('// Without an explicit initializer, `-default-isolation MainActor`');
        indent.writeln('// synthesizes a `nonisolated` `init()` on this base class that');
        indent.writeln('// clashes with the `@MainActor` `init()` synthesized on subclasses.');
        indent.writeln('init() {}');
      }
      _writeProxyApiConstructorDelegateMethods(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
      );
      _writeProxyApiAttachedFieldDelegateMethods(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
      );
      if (api.hasCallbackConstructor()) {
        _writeProxyApiUnattachedFieldDelegateMethods(
          indent,
          api,
          generatorOptions: generatorOptions,
          apiAsTypeDeclaration: apiAsTypeDeclaration,
        );
      }
      _writeProxyApiHostMethodDelegateMethods(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
      );
    });
    indent.newln();

    final swiftApiProtocolName = '${hostProxyApiPrefix}Protocol${api.name}';
    indent.writeScoped('protocol $swiftApiProtocolName {', '}', () {
      _writeProxyApiFlutterMethods(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
        dartPackageName: dartPackageName,
        writeBody: false,
      );
    });
    indent.newln();

    final swiftApiName = '$hostProxyApiPrefix${api.name}';
    final mainActor = generatorOptions.strictConcurrency ? '@MainActor ' : '';

    indent.writeScoped('${mainActor}final class $swiftApiName: $swiftApiProtocolName  {', '}', () {
      indent.writeln('unowned let pigeonRegistrar: ${proxyApiRegistrarName(generatorOptions)}');
      indent.writeln('let pigeonDelegate: $swiftApiDelegateName');

      _writeProxyApiInheritedApiMethods(indent, api);

      indent.writeScoped(
        'init(pigeonRegistrar: ${proxyApiRegistrarName(generatorOptions)}, delegate: $swiftApiDelegateName) {',
        '}',
        () {
          indent.writeln('self.pigeonRegistrar = pigeonRegistrar');
          indent.writeln('self.pigeonDelegate = delegate');
        },
      );

      if (api.hasAnyHostMessageCalls()) {
        _writeProxyApiMessageHandlerMethod(
          indent,
          api,
          generatorOptions: generatorOptions,
          apiAsTypeDeclaration: apiAsTypeDeclaration,
          swiftApiName: swiftApiName,
          dartPackageName: dartPackageName,
        );
        indent.newln();
      }

      _writeProxyApiNewInstanceMethod(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
        newInstanceMethodName: '${classMemberNamePrefix}newInstance',
        dartPackageName: dartPackageName,
      );

      _writeProxyApiFlutterMethods(
        indent,
        api,
        generatorOptions: generatorOptions,
        apiAsTypeDeclaration: apiAsTypeDeclaration,
        dartPackageName: dartPackageName,
      );
    });
  }

  String _castForceUnwrap(String value, TypeDeclaration type, {bool ffiTypedData = false}) {
    assert(!type.isVoid);
    if (type.baseName == 'Object') {
      return value + (type.isNullable ? '' : '!');
      // Force-casting nullable enums in maps doesn't work the same as other types.
      // It needs soft-casting followed by force unwrapping.
    } else if (type.baseName == 'Map' &&
        type.typeArguments.any((TypeDeclaration type) => type.isEnum)) {
      return '$value as? ${_swiftTypeForDartType(type, ffiTypedData: ffiTypedData)}';
    } else if (type.isNullable) {
      return 'nilOrValue($value)';
    } else {
      return '$value as! ${_swiftTypeForDartType(type, ffiTypedData: ffiTypedData)}';
    }
  }

  static String _enumMapForceUnwrap(TypeDeclaration type) {
    return type.baseName == 'Map' &&
            !type.isNullable &&
            type.typeArguments.any((TypeDeclaration t) => t.isEnum)
        ? '!'
        : '';
  }

  void _writeGenericCasting({
    required Indent indent,
    required String value,
    required String variableName,
    required String fieldType,
    required TypeDeclaration type,
    bool ffiTypedData = false,
  }) {
    if (type.isNullable) {
      indent.writeln(
        'let $variableName: $fieldType? = ${_castForceUnwrap(value, type, ffiTypedData: ffiTypedData)}',
      );
    } else {
      indent.writeln(
        'let $variableName = ${_castForceUnwrap(value, type, ffiTypedData: ffiTypedData)}',
      );
    }
  }

  void _writeIsNullish(InternalSwiftOptions generatorOptions, Indent indent) {
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.format('''
${nonisolated}static func isNullish(_ value: Any?) -> Bool {
  guard let innerValue = value else {
    return true
  }

  if case Optional<Any>.some(Optional<Any>.none) = value {
    return true
  }

  return innerValue is NSNull${generatorOptions.useFfi ? ' || innerValue is ${_classNamePrefix}PigeonInternalNull' : ''}
}''');
  }

  void _writeWrapResult(InternalSwiftOptions generatorOptions, Indent indent) {
    final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';
    indent.newln();
    indent.write('private ${nonisolated}func wrapResult(_ result: Any?) -> [Any?] ');
    indent.addScoped('{', '}', () {
      indent.writeln('return [result]');
    });
  }

  void _writeWrapError(InternalSwiftOptions generatorOptions, Indent indent) {
    final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';
    indent.newln();
    indent.write('private ${nonisolated}func wrapError(_ error: Any) -> [Any?] ');
    indent.addScoped('{', '}', () {
      indent.write('if let pigeonError = error as? ${_getErrorClassName(generatorOptions)} ');
      indent.addScoped('{', '}', () {
        indent.write('return ');
        indent.addScoped('[', ']', () {
          indent.writeln('pigeonError.code,');
          indent.writeln('pigeonError.message,');
          indent.writeln('pigeonError.details,');
        });
      });
      indent.write('if let flutterError = error as? FlutterError ');
      indent.addScoped('{', '}', () {
        indent.write('return ');
        indent.addScoped('[', ']', () {
          indent.writeln('flutterError.code,');
          indent.writeln('flutterError.message,');
          indent.writeln('flutterError.details,');
        });
      });
      indent.write('return ');
      indent.addScoped('[', ']', () {
        indent.writeln(r'"\(error)",');
        indent.writeln(r'"\(Swift.type(of: error))",');
        indent.writeln(r'"Stacktrace: \(Thread.callStackSymbols)",');
      });
    });
  }

  /// Whether generated code needs [_sendableBoxName] to carry values across a
  /// concurrency boundary.
  bool _needsSendableBox(InternalSwiftOptions generatorOptions, Root root) {
    return generatorOptions.strictConcurrency &&
        (root.apis.any((Api api) => api is AstProxyApi) ||
            (!generatorOptions.useFfi &&
                (root._hasParameterizedBackgroundAsyncHostApiMethod || root._hasFlutterApiMethod)));
  }

  /// Writes [_sendableBoxName].
  void _writeSendableBox(Indent indent) {
    indent.newln();
    indent.format('''
/// Wraps a value so it can cross a concurrency boundary without triggering
/// unnecessary `nonisolated(unsafe)` warnings or relying on marker-protocol
/// casts (for example, `ProxyApi` values and `sendMessage` replies entering
/// `MainActor.assumeIsolated`, or freshly decoded arguments entering a
/// background `Task`).
private struct $_sendableBoxName<Value>: @unchecked Sendable {
  nonisolated(unsafe) let value: Value

  nonisolated init(_ value: Value) {
    self.value = value
  }
}''');
  }

  /// Whether any generated message handler passes its `FlutterReply` to a
  /// `Task` or a `@Sendable` completion, which requires [_sendableReplyName].
  bool _needsSendableReply(InternalSwiftOptions generatorOptions, Root root) {
    return generatorOptions.strictConcurrency &&
        (root._hasAsyncProxyApiHostMethod ||
            (!generatorOptions.useFfi && root._hasAsyncHostApiMethod));
  }

  /// Writes [_sendableReplyName].
  ///
  /// [includeOnMainThread] adds `onMainThread(_:)`, used by asynchronous
  /// ProxyApi host methods whose completion may be called from any thread.
  void _writeSendableReply(Indent indent, {required bool includeOnMainThread}) {
    indent.newln();
    indent.format('''
/// Allows a `FlutterReply` to be captured by a `Task` or a `@Sendable` closure.
///
/// `FlutterReply` isn't annotated as `Sendable`, but Flutter documents that it
/// can be invoked from any thread.''');
    indent.writeScoped('private struct $_sendableReplyName: @unchecked Sendable {', '}', () {
      indent.format('''
nonisolated(unsafe) let reply: FlutterReply

nonisolated init(_ reply: @escaping FlutterReply) {
  self.reply = reply
}

nonisolated func callAsFunction(_ result: Any?) {
  reply(result)
}''');
      if (includeOnMainThread) {
        indent.newln();
        indent.format('''
/// Sends the reply from the main thread.
///
/// Encoding a ProxyApi instance that Dart doesn't know about yet first sends
/// it to Dart, which must happen on the platform thread and before the reply
/// that references it.
nonisolated func onMainThread(_ result: Any?) {
  guard !Thread.isMainThread else { return reply(result) }
  nonisolated(unsafe) let result = result
  DispatchQueue.main.async { self.reply(result) }
}''');
      }
    });
  }

  void _writeNilOrValue(InternalSwiftOptions generatorOptions, Indent indent) {
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.format('''

private ${nonisolated}func nilOrValue<T>(_ value: Any?) -> T? {
  if value is NSNull { return nil }
  return value as! T?
}
''');
  }

  void _writeCreateConnectionError(InternalSwiftOptions generatorOptions, Indent indent) {
    indent.newln();
    indent.writeScoped(
      'private func createConnectionError(withChannelName channelName: String) -> ${_getErrorClassName(generatorOptions)} {',
      '}',
      () {
        indent.writeln(
          'return ${_getErrorClassName(generatorOptions)}(code: "channel-error", message: "Unable to establish connection on channel: \'\\(channelName)\'.", details: "")',
        );
      },
    );
  }

  void _writeDeepEquals(InternalSwiftOptions generatorOptions, Indent indent) {
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.format('''
${nonisolated}static func doubleEquals(_ lhs: Double, _ rhs: Double) -> Bool {
  return (lhs.isNaN && rhs.isNaN) || lhs == rhs
}

${nonisolated}static func doubleHash(_ value: Double, _ hasher: inout Hasher) {
  if value.isNaN {
    hasher.combine(0x7FF8000000000000)
  } else {
    // Normalize -0.0 to 0.0
    hasher.combine(value == 0 ? 0 : value)
  }
}

${nonisolated}static func deepEquals(_ lhs: Any?, _ rhs: Any?) -> Bool {
  let cleanLhs = nilOrValue(lhs) as Any?
  let cleanRhs = nilOrValue(rhs) as Any?
  switch (cleanLhs, cleanRhs) {
  case (nil, nil):
    return true

  case (nil, _), (_, nil):
    return false

  case (let lhs as AnyObject, let rhs as AnyObject) where lhs === rhs:
    return true

  case is (Void, Void):
    return true

  case (let lhsArray, let rhsArray) as ([Double], [Double]):
    guard lhsArray.count == rhsArray.count else { return false }
    for (index, element) in lhsArray.enumerated() {
      if !doubleEquals(element, rhsArray[index]) {
        return false
      }
    }
    return true

  case (let lhsArray, let rhsArray) as ([Any?], [Any?]):
    guard lhsArray.count == rhsArray.count else { return false }
    for (index, element) in lhsArray.enumerated() {
      if !deepEquals(element, rhsArray[index]) {
        return false
      }
    }
    return true

  case (let lhsDictionary, let rhsDictionary) as ([AnyHashable: Any?], [AnyHashable: Any?]):
    guard lhsDictionary.count == rhsDictionary.count else { return false }
    for (lhsKey, lhsValue) in lhsDictionary {
      var found = false
      for (rhsKey, rhsValue) in rhsDictionary {
        if deepEquals(lhsKey, rhsKey) {
          if deepEquals(lhsValue, rhsValue) {
            found = true
            break
          } else {
            return false
          }
        }
      }
      if !found { return false }
    }
    return true

  case (let lhs as Double, let rhs as Double):
    return doubleEquals(lhs, rhs)

  case (let lhsHashable, let rhsHashable) as (AnyHashable, AnyHashable):
    return lhsHashable == rhsHashable

  default:
    return false
  }
}

${nonisolated}static func deepHash(value: Any?, hasher: inout Hasher) {
  let cleanValue = nilOrValue(value) as Any?
  if let cleanValue = cleanValue {
    if let doubleValue = cleanValue as? Double {
      doubleHash(doubleValue, &hasher)
    } else if let valueList = cleanValue as? [Any?] {
      for item in valueList {
        deepHash(value: item, hasher: &hasher)
      }
    } else if let valueList = cleanValue as? [Double] {
      for item in valueList {
        doubleHash(item, &hasher)
      }
    } else if let valueDict = cleanValue as? [AnyHashable: Any?] {
      var result = 0
      for (key, value) in valueDict {
        var entryKeyHasher = Hasher()
        deepHash(value: key, hasher: &entryKeyHasher)
        var entryValueHasher = Hasher()
        deepHash(value: value, hasher: &entryValueHasher)
        result = result &+ ((entryKeyHasher.finalize() &* 31) ^ entryValueHasher.finalize())
      }
      hasher.combine(result)
    } else if let hashableValue = cleanValue as? AnyHashable {
      hasher.combine(hashableValue)
    } else {
      hasher.combine(String(describing: cleanValue))
    }
  } else {
    hasher.combine(0)
  }
}
''');
  }

  /// Writes a custom number wrapper class (`${_classNamePrefix}NumberWrapper`).
  ///
  /// Objective-C's `NSNumber` erases specific primitive types (`Int`, `Double`, `Bool`)
  /// and enum types when boxed generically as `NSObject` or `Any`. This wrapper
  /// pairs an `NSNumber` with an explicit `type` integer discriminant (e.g. 1 = int,
  /// 2 = double, 3 = bool, 4+ = specific enums) so the FFI bridge between Swift and Dart
  /// can preserve and reconstruct the exact original primitive or enum type across untyped boundaries.
  void _writeNumberWrapper(Root root, Indent indent) {
    indent.newln();
    indent.writeln(
      '// A wrapper around NSNumber that preserves the original primitive/enum type across FFI.',
    );
    indent.writeScoped(
      '@objc class ${_classNamePrefix}NumberWrapper: NSObject, NSCopying {',
      '}',
      () {
        indent.writeScoped('@objc required init(', ')', () {
          indent.writeln('number: NSNumber,');
          indent.writeln('type: Int');
        }, addTrailingNewline: false);
        indent.writeScoped('{', '}', () {
          indent.writeln('self.number = number');
          indent.writeln('self.type = type');
        });
        indent.writeScoped('func copy(with zone: NSZone? = nil) -> Any {', '}', () {
          indent.writeln('return Self(number: number, type: type)');
        });

        indent.writeln('@objc var number: NSNumber');
        indent.writeln('@objc var type: Int');
        indent.format('''
          static func == (lhs: ${_classNamePrefix}NumberWrapper, rhs: ${_classNamePrefix}NumberWrapper) -> Bool {
            return lhs.number == rhs.number && lhs.type == rhs.type
          }
            
          override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? ${_classNamePrefix}NumberWrapper else {
              return false
            }
            return self == other
          }
          
          override var hash: Int {
            return number.hashValue ^ type.hashValue
          }
    ''');
      },
    );
    indent.newln();
    indent.writeScoped(
      'private func wrapNumber(number: Any) -> ${_classNamePrefix}NumberWrapper {',
      '}',
      () {
        indent.format('''
  if let nsNumber = number as? NSNumber {
    if CFGetTypeID(nsNumber as CFTypeRef) == CFBooleanGetTypeID() {
      return ${_classNamePrefix}NumberWrapper(number: nsNumber, type: 3)
    }
    if CFNumberIsFloatType(nsNumber) {
      return ${_classNamePrefix}NumberWrapper(number: nsNumber, type: 2)
    }
    return ${_classNamePrefix}NumberWrapper(number: nsNumber, type: 1)
  }
''');
        if (root.enums.isNotEmpty) {
          indent.writeScoped('switch number {', '}', () {
            var caseNum = 4;
            for (final Enum anEnum in root.enums) {
              indent.writeScoped('case let value as ${anEnum.name}:', null, () {
                indent.writeln(
                  'return ${_classNamePrefix}NumberWrapper(number: NSNumber(value: value.rawValue), type: ${caseNum++})',
                );
              });
            }
            indent.writeScoped('default:', null, () {
              indent.writeln(
                'return ${_classNamePrefix}NumberWrapper(number: NSNumber(value: 0), type: 0)',
              );
            });
          });
        } else {
          indent.writeln(
            'return ${_classNamePrefix}NumberWrapper(number: NSNumber(value: 0), type: 0)',
          );
        }
      },
    );
    indent.newln();
    indent.writeScoped(
      'private func unwrapNumber(wrappedNumber: ${_classNamePrefix}NumberWrapper) -> Any {',
      '}',
      () {
        indent.writeScoped('switch wrappedNumber.type {', '}', () {
          var caseNum = 4;
          indent.format('''
    case 1:
      return wrappedNumber.number.int64Value
    case 2:
      return wrappedNumber.number.doubleValue
    case 3:
      return wrappedNumber.number.boolValue''');
          for (final Enum anEnum in root.enums) {
            indent.writeScoped('case ${caseNum++}:', null, () {
              indent.writeln('return ${anEnum.name}(rawValue: wrappedNumber.number.intValue)!');
            });
          }
          indent.writeScoped('default:', null, () {
            indent.writeln('return wrappedNumber.number.int64Value');
          });
        });
      },
    );

    indent.format('''
// Enum to represent the Dart TypedData types
enum ${_classNamePrefix}PigeonInternalNumberType: Int {
  case uint8 = 0
  case int32 = 1
  case int64 = 2
  case float32 = 3
  case float64 = 4
}

@objc public class ${_classNamePrefix}PigeonTypedData: NSObject {
  @objc public let data: NSData
  @objc public let type: Int

  @objc public init(data: NSData, type: Int) {
    self.data = data
    self.type = type
  }

  public init(_ data: [UInt8]) {
    self.data = NSData(bytes: data, length: data.count)
    self.type = ${_classNamePrefix}PigeonInternalNumberType.uint8.rawValue
  }

  public init(_ data: [Int32]) {
    self.data = NSData(bytes: data, length: data.count * MemoryLayout<Int32>.size)
    self.type = ${_classNamePrefix}PigeonInternalNumberType.int32.rawValue
  }

  public init(_ data: [Int64]) {
    self.data = NSData(bytes: data, length: data.count * MemoryLayout<Int64>.size)
    self.type = ${_classNamePrefix}PigeonInternalNumberType.int64.rawValue
  }

  public init(_ data: [Float32]) {
    self.data = NSData(bytes: data, length: data.count * MemoryLayout<Float32>.size)
    self.type = ${_classNamePrefix}PigeonInternalNumberType.float32.rawValue
  }

  public init(_ data: [Float64]) {
    self.data = NSData(bytes: data, length: data.count * MemoryLayout<Float64>.size)
    self.type = ${_classNamePrefix}PigeonInternalNumberType.float64.rawValue
  }

  /// Returns the data as a [UInt8] array, if the type is .uint8
  public func toUint8Array() -> [UInt8]? {
    guard type == ${_classNamePrefix}PigeonInternalNumberType.uint8.rawValue else { return nil }
    return [UInt8](data as Data)
  }

  /// Returns the data as a [Int32] array, if the type is .int32
  public func toInt32Array() -> [Int32]? {
    guard type == ${_classNamePrefix}PigeonInternalNumberType.int32.rawValue else { return nil }
    guard data.length % MemoryLayout<Int32>.size == 0 else { return nil }
    let count = data.length / MemoryLayout<Int32>.size
    var array = [Int32](repeating: 0, count: count)
    data.getBytes(&array, length: data.length)
    return array
  }

  /// Returns the data as a [Int64] array, if the type is .int64
  public func toInt64Array() -> [Int64]? {
    guard type == ${_classNamePrefix}PigeonInternalNumberType.int64.rawValue else { return nil }
    guard data.length % MemoryLayout<Int64>.size == 0 else { return nil }
    let count = data.length / MemoryLayout<Int64>.size
    var array = [Int64](repeating: 0, count: count)
    data.getBytes(&array, length: data.length)
    return array
  }

  /// Returns the data as a [Float32] array, if the type is .float32
  public func toFloat32Array() -> [Float32]? {
    guard type == ${_classNamePrefix}PigeonInternalNumberType.float32.rawValue else { return nil }
    guard data.length % MemoryLayout<Float32>.size == 0 else { return nil }
    let count = data.length / MemoryLayout<Float32>.size
    var array = [Float32](repeating: 0, count: count)
    data.getBytes(&array, length: data.length)
    return array
  }

  /// Returns the data as a [Float64] array (Array<Double>), if the type is .float64
  public func toFloat64Array() -> [Double]? {
    guard type == ${_classNamePrefix}PigeonInternalNumberType.float64.rawValue else { return nil }
    guard data.length % MemoryLayout<Double>.size == 0 else { return nil }
    let count = data.length / MemoryLayout<Double>.size
    var array = [Double](repeating: 0, count: count)
    data.getBytes(&array, length: data.length)
    return array
  }
}
  ''');
  }

  void _writePigeonInternal(InternalSwiftOptions generatorOptions, Root root, Indent indent) {
    indent.newln();
    final String uniqueComponent = generatorOptions.fileSpecificClassNameComponent ?? '';
    indent.writeScoped('enum ${uniqueComponent}PigeonInternal {', '}', () {
      if (generatorOptions.useFfi) {
        indent.writeln('static let defaultInstanceName = "$defaultNativeInteropInstanceName"');
      }
      _writeIsNullish(generatorOptions, indent);
      if (root.classes.isNotEmpty) {
        _writeDeepEquals(generatorOptions, indent);
      }
    });
  }

  @override
  void writeGeneralUtilities(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (generatorOptions.includeErrorClass) {
      _writePigeonError(generatorOptions, indent);
    }

    if ((root.containsHostApi && !generatorOptions.useFfi) || root.containsProxyApi) {
      _writeWrapResult(generatorOptions, indent);
      _writeWrapError(generatorOptions, indent);
    }
    if (_needsSendableReply(generatorOptions, root)) {
      _writeSendableReply(indent, includeOnMainThread: root._hasAsyncProxyApiHostMethod);
    }
    if (_needsSendableBox(generatorOptions, root)) {
      _writeSendableBox(indent);
    }
    if (root.containsFlutterApi || root.containsProxyApi) {
      _writeCreateConnectionError(generatorOptions, indent);
    }
    if (generatorOptions.useFfi) {
      _writeNumberWrapper(root, indent);
    }

    _writePigeonInternal(generatorOptions, root, indent);
    _writeNilOrValue(generatorOptions, indent);
    if (!generatorOptions.useFfi && root.containsHostStream) {
      _writeChannelStreamUtilities(generatorOptions, root, indent);
    }
    if (generatorOptions.useFfi && root.containsHostStream) {
      _writeFfiStreamUtilities(generatorOptions, root, indent);
    }
    if (_needsEngineKeys(generatorOptions, root)) {
      _writePigeonEngineKeys(generatorOptions, indent);
    }
  }

  /// Whether the file needs the engine-key helper and the Flutter import used
  /// by the registrar-based Native Interop registration APIs.
  bool _needsEngineKeys(InternalSwiftOptions generatorOptions, Root root) {
    return generatorOptions.useFfi &&
        root.apis.any((Api api) => api is AstHostApi || api is AstFlutterApi);
  }

  /// Writes the file-private helper that maps a Flutter engine to the key
  /// used to route Native Interop registrations.
  ///
  /// Keys match Dart's `PlatformDispatcher.instance.engineId` when the
  /// embedder exposes `engineIdentifier`, and are otherwise synthetic negative
  /// values unique to each engine messenger.
  void _writePigeonEngineKeys(InternalSwiftOptions generatorOptions, Indent indent) {
    // TODO(tarrinneal): Read FlutterPluginRegistrar.engineIdentifier directly
    // instead of through `responds(to:)`/KVC, and drop the messenger-based
    // fallback, once it is available on stable Flutter.
    // https://github.com/flutter/flutter/issues/195877
    final isolation = generatorOptions.strictConcurrency ? 'nonisolated(unsafe) ' : '';
    indent.newln();
    indent.format('''
/// Computes the keys that associate Native Interop registrations with a Flutter engine.
///
/// `Int64.min` means "no key". Exact keys match Dart's `PlatformDispatcher.instance.engineId`.
/// When an exact key is unavailable, each engine messenger is assigned a negative synthetic key.
fileprivate enum PigeonEngineKeys {
  /// The sentinel for an unknown engine.
  static let noKey: Int64 = Int64.min
  /// Guards the key caches. Recursive because `key(for:)` calls `key(messenger:)`.
  private static let lock = NSRecursiveLock()
  private ${isolation}static let syntheticKeys = NSMapTable<AnyObject, NSNumber>.weakToStrongObjects()
  private ${isolation}static var nextSyntheticKey: Int64 = -1

  /// Returns the key previously assigned to `messenger`, or assigns and returns a new synthetic
  /// key for `messenger`.
  static func key(messenger: AnyObject) -> Int64 {
    lock.lock()
    defer { lock.unlock() }
    if let existing = syntheticKeys.object(forKey: messenger) {
      return existing.int64Value
    }
    let key = nextSyntheticKey
    nextSyntheticKey -= 1
    syntheticKeys.setObject(NSNumber(value: key), forKey: messenger)
    return key
  }

  #if canImport(Flutter) || canImport(FlutterMacOS)
    /// Keys already computed for each registrar, so `unregister` during engine teardown reuses the
    /// key from registration even after the registrar's engine and messenger are gone.
    private ${isolation}static let registrarKeys = NSMapTable<AnyObject, NSNumber>.weakToStrongObjects()

    /// Returns the key for the engine that owns `registrar`, or `noKey` if it can't be determined.
    static func key(for registrar: FlutterPluginRegistrar) -> Int64 {
      let registrarObject = registrar as AnyObject
      lock.lock()
      defer { lock.unlock() }
      if let cached = registrarKeys.object(forKey: registrarObject) {
        return cached.int64Value
      }
      var resolved = noKey
      if registrarObject.responds(to: NSSelectorFromString("engineIdentifier")),
        let identifier = registrarObject.value(forKey: "engineIdentifier") as? NSNumber,
        identifier.int64Value != 0
      {
        // Real engine identifiers are never 0. 0 comes from a registrar whose engine is already
        // deallocating, or from a test double, and must not be shared between engines.
        resolved = identifier.int64Value
      } else if let messenger = registrarObject.value(forKey: "messenger") as AnyObject? {
        // Read through KVC because the messenger can be nil while the engine is deallocating,
        // even though it is declared non-null.
        resolved = key(messenger: messenger)
      }
      if resolved != noKey {
        registrarKeys.setObject(NSNumber(value: resolved), forKey: registrarObject)
      }
      return resolved
    }
  #endif
}''');
  }

  void _writeFlutterMethod(
    Indent indent, {
    required InternalSwiftOptions generatorOptions,
    required String name,
    required String channelName,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    bool isAsynchronous = true,
    bool isAsynchronousCallback = false,
    required String? swiftFunction,
  }) {
    final String methodSignature = _getMethodSignature(
      name: name,
      parameters: parameters,
      returnType: returnType,
      errorTypeName: _getErrorClassName(generatorOptions),
      isAsynchronous: isAsynchronous,
      isAsynchronousCallback: isAsynchronousCallback,
      methodAnnotations: <String>[
        if (generatorOptions.strictConcurrency || (isAsynchronous && !isAsynchronousCallback))
          '@MainActor',
      ],
      completionClosureAnnotation: generatorOptions.strictConcurrency ? .mainActor : .none,
      swiftFunction: swiftFunction,
      getParameterName: _getSafeArgumentName,
    );

    indent.writeScoped('$methodSignature {', '}', () {
      _writeFlutterMethodMessageCall(
        indent,
        generatorOptions: generatorOptions,
        parameters: parameters,
        returnType: returnType,
        channelName: channelName,
        isAsynchronousCallback: isAsynchronousCallback,
      );
    });
  }

  void _writeFlutterMethodMessageCall(
    Indent indent, {
    required InternalSwiftOptions generatorOptions,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    required String channelName,
    bool isAsynchronousCallback = false,
  }) {
    /// Returns an argument name that can be used in a context where it is possible to collide.
    String getEnumSafeArgumentExpression(int count, NamedType argument) {
      return '${_getArgumentName(count, argument)}Arg';
    }

    final Iterable<String> enumSafeArgNames = parameters.asMap().entries.map(
      (MapEntry<int, NamedType> e) => getEnumSafeArgumentExpression(e.key, e.value),
    );
    final sendArgument = parameters.isEmpty ? 'nil' : '[${enumSafeArgNames.join(', ')}] as [Any?]';

    String resumeSuccess(String valStr) => isAsynchronousCallback
        ? 'completion(.success($valStr))'
        : (returnType.isVoid ? 'continuation.resume()' : 'continuation.resume(returning: $valStr)');

    String resumeError(String errorExpr) => isAsynchronousCallback
        ? 'completion(.failure($errorExpr))'
        : 'continuation.resume(throwing: $errorExpr)';

    indent
        .scoped('return try await withCheckedThrowingContinuation { continuation in', () {
          const channel = 'channel';
          indent.writeln('let channelName: String = "$channelName"');
          indent.writeln(
            'let $channel = FlutterBasicMessageChannel(name: channelName, binaryMessenger: binaryMessenger, codec: codec)',
          );
          indent.write('$channel.sendMessage($sendArgument) ');

          indent.addScoped('{ response in', '}', () {
            if (generatorOptions.strictConcurrency) {
              indent.writeln('let boxedResponse = $_sendableBoxName(response)');
            }
            // Without annotations from the library, Swift assumes completion blocks are @Sendable.
            // Use MainActor.assumeIsolated to workaround this until the Flutter runner API is
            // properly annotated.
            final responseExpr = generatorOptions.strictConcurrency
                ? 'boxedResponse.value'
                : 'response';
            indent
                .scoped('MainActor.assumeIsolated {', () {
                  indent.writeScoped(
                    'guard let listResponse = $responseExpr as? [Any?] else {',
                    '}',
                    () {
                      indent.writeln(
                        resumeError('createConnectionError(withChannelName: channelName)'),
                      );
                      indent.writeln('return');
                    },
                  );
                  indent.writeScoped('if listResponse.count > 1 {', '} ', () {
                    indent.writeln('let code: String = listResponse[0] as! String');
                    indent.writeln('let message: String? = nilOrValue(listResponse[1])');
                    indent.writeln('let details: String? = nilOrValue(listResponse[2])');
                    indent.writeln(
                      resumeError(
                        '${_getErrorClassName(generatorOptions)}(code: code, message: message, details: details)',
                      ),
                    );
                  }, addTrailingNewline: false);
                  if (!returnType.isNullable && !returnType.isVoid) {
                    indent.addScoped(
                      'else if ${_classNamePrefix}PigeonInternal.isNullish(listResponse[0]) {',
                      '} ',
                      () {
                        indent.writeln(
                          resumeError(
                            '${_getErrorClassName(generatorOptions)}(code: "null-error", message: "Flutter api returned null value for non-null return value.", details: "")',
                          ),
                        );
                      },
                      addTrailingNewline: false,
                    );
                  }
                  indent.addScoped('else {', '}', () {
                    if (returnType.isVoid) {
                      indent.writeln(resumeSuccess('()'));
                    } else {
                      final String fieldType = _swiftTypeForDartType(returnType);
                      _writeGenericCasting(
                        indent: indent,
                        value: 'listResponse[0]',
                        variableName: 'result',
                        fieldType: fieldType,
                        type: returnType,
                      );
                      // There is a swift bug with unwrapping maps of nullable Enums;
                      final String enumMapForceUnwrap = _enumMapForceUnwrap(returnType);
                      indent.writeln(resumeSuccess('result$enumMapForceUnwrap'));
                    }
                  });
                }, mode: generatorOptions.strictConcurrency ? .scoped : .bodyOnly)
                .end('}');
          });
        }, mode: isAsynchronousCallback ? .bodyOnly : .scoped)
        .end('}');
  }

  void _writeAsyncStreamHelpers(Indent indent, {required bool strictConcurrency}) {
    final String prefix = _classNamePrefix;
    final (String nonisolated, String unsafeNonisolated) = strictConcurrency
        ? ('nonisolated ', 'nonisolated(unsafe) ')
        : ('', '');
    final taskHandleInit = strictConcurrency ? '\n  nonisolated init() {}\n' : '';
    indent.newln();
    indent.format('''
private final class ${prefix}PigeonStreamBox<Element>: @unchecked Sendable {
  ${unsafeNonisolated}let stream: AsyncThrowingStream<Element, Error>
  ${nonisolated}init(_ stream: AsyncThrowingStream<Element, Error>) {
    self.stream = stream
  }
}

private final class ${prefix}PigeonStreamTaskHandle: @unchecked Sendable {
  private ${nonisolated}let lock = NSLock()
  private ${unsafeNonisolated}var task: Task<Void, Never>?
  private ${unsafeNonisolated}var cancelled = false
$taskHandleInit
  ${nonisolated}func attach(_ task: Task<Void, Never>) {
    let shouldCancel = lock.withLock { () -> Bool in
      if cancelled {
        return true
      }
      self.task = task
      return false
    }
    if shouldCancel {
      task.cancel()
    }
  }

  ${nonisolated}func cancel() {
    let currentTask = lock.withLock { () -> Task<Void, Never>? in
      cancelled = true
      let existing = task
      task = nil
      return existing
    }
    currentTask?.cancel()
    // Keep currentTask alive past lock.unlock() so deallocation never runs while holding lock.
    withExtendedLifetime(currentTask) {}
  }
}''');
  }

  void _writeFfiStreamUtilities(InternalSwiftOptions generatorOptions, Root root, Indent indent) {
    final String prefix = _classNamePrefix;
    final codec = '${prefix}PigeonInteropCodec';
    final bool hasAsyncStream = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && !method.isAsynchronousCallback),
    );
    final bool hasCallbackStream = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && method.isAsynchronousCallback),
    );
    indent.newln();
    indent.format('''
/// FFI handle returned to generated Dart code to cancel an active stream.
/// Not intended for direct use.
@objc public class ${prefix}PigeonStreamCancelHandle: NSObject, @unchecked Sendable {
  private let lock = NSLock()
  private var finished = false
  private var cancelled = false
  private var onCancel: (() -> Void)?
  private var onFinish: ((${prefix}PigeonStreamCancelHandle) -> Void)?

  internal init(
    onCancel: @escaping () -> Void,
    onFinish: @escaping (${prefix}PigeonStreamCancelHandle) -> Void
  ) {
    self.onCancel = onCancel
    self.onFinish = onFinish
  }

  fileprivate var isCancelled: Bool {
    lock.lock()
    defer { lock.unlock() }
    return cancelled
  }

  /// Cancels the stream associated with this handle. Safe to call more than once.
  @objc public func cancel() {
    guard let actions = finishLocked(markCancelled: true) else { return }
    actions.onFinish?(self)
    actions.onCancel?()
  }

  fileprivate func markFinished() {
    guard let actions = finishLocked(markCancelled: false) else { return }
    actions.onFinish?(self)
    // Keep displaced onCancel alive past lock.unlock() so deallocation cannot re-enter lock.
    withExtendedLifetime(actions.onCancel) {}
  }

  private func finishLocked(
    markCancelled: Bool
  ) -> (onCancel: (() -> Void)?, onFinish: ((${prefix}PigeonStreamCancelHandle) -> Void)?)? {
    lock.lock()
    defer { lock.unlock() }
    guard !finished else { return nil }
    finished = true
    if markCancelled {
      cancelled = true
    }
    let cancelAction = onCancel
    let finishAction = onFinish
    onCancel = nil
    onFinish = nil
    return (cancelAction, finishAction)
  }
}
''');
    if (hasAsyncStream) {
      _writeAsyncStreamHelpers(indent, strictConcurrency: false);
      indent.newln();
      indent.format('''
private final class ${prefix}PigeonFfiStreamCallbacks<Payload>: @unchecked Sendable {
  private let lock = NSLock()
  private var terminated = false
  private var onData: ((Payload) -> Void)?
  private var onError: ((String, String?, NSData?) -> Void)?
  private var onDone: (() -> Void)?

  init(
    onData: @escaping (Payload) -> Void,
    onError: @escaping (String, String?, NSData?) -> Void,
    onDone: @escaping () -> Void
  ) {
    self.onData = onData
    self.onError = onError
    self.onDone = onDone
  }

  func sendData(_ data: Payload) {
    let callback: ((Payload) -> Void)?
    do {
      lock.lock()
      defer { lock.unlock() }
      guard !terminated else { return }
      callback = onData
    }
    callback?(data)
  }

  func sendError(code: String, message: String?, details: NSData?) {
    terminate { _, onError, _ in onError?(code, message, details) }
  }

  func sendDone() {
    terminate { _, _, onDone in onDone?() }
  }

  func clear() {
    terminate { _, _, _ in }
  }

  private func terminate(
    _ deliver: (
      ((Payload) -> Void)?,
      ((String, String?, NSData?) -> Void)?,
      (() -> Void)?
    ) -> Void
  ) {
    let capturedData: ((Payload) -> Void)?
    let capturedError: ((String, String?, NSData?) -> Void)?
    let capturedDone: (() -> Void)?
    do {
      lock.lock()
      defer { lock.unlock() }
      guard !terminated else { return }
      terminated = true
      capturedData = onData
      capturedError = onError
      capturedDone = onDone
      onData = nil
      onError = nil
      onDone = nil
    }
    deliver(capturedData, capturedError, capturedDone)
    // Keep cleared closures alive past lock.unlock() so deallocation cannot re-enter lock.
    withExtendedLifetime((capturedData, capturedError, capturedDone)) {}
  }
}
''');
    }
    final String errorClassName = _getErrorClassName(generatorOptions);
    if (hasCallbackStream) {
      indent.newln();
      indent.format('''
/// Sink used by `@asyncCallback` streaming `@HostApi` methods to push values,
/// errors, or completion back to Dart over FFI.
final class ${prefix}PigeonEventSink<ReturnType>: @unchecked Sendable {
  private let lock = NSLock()
  private var onData: ((ReturnType) -> Void)?
  private var onError: ((String, String?, NSData?) -> Void)?
  private var onDone: (() -> Void)?
  private var onClosed: (() -> Void)?
  private var cancelCallback: (() -> Void)?
  private var terminated = false

  fileprivate init(
    onData: @escaping (ReturnType) -> Void,
    onError: @escaping (String, String?, NSData?) -> Void,
    onDone: @escaping () -> Void
  ) {
    self.onData = onData
    self.onError = onError
    self.onDone = onDone
  }

  fileprivate func attachOnClosed(_ onClosed: @escaping () -> Void) {
    lock.lock()
    defer { lock.unlock() }
    if !terminated {
      self.onClosed = onClosed
    }
  }

  fileprivate func attachCancel(_ cancel: (() -> Void)?) {
    guard let cancel = cancel else { return }
    let shouldCancel: Bool
    do {
      lock.lock()
      defer { lock.unlock() }
      if terminated {
        shouldCancel = true
      } else {
        cancelCallback = cancel
        shouldCancel = false
      }
    }
    if shouldCancel {
      cancel()
    }
  }

  func success(_ value: ReturnType) {
    let callback: ((ReturnType) -> Void)?
    do {
      lock.lock()
      defer { lock.unlock() }
      guard !terminated else { return }
      callback = onData
    }
    callback?(value)
  }

  func error(code: String, message: String? = nil, details: Any? = nil) {
    terminate { onError, _ in onError?(code, message, $codec.encodeOrNil(details)) }
  }

  func endOfStream() {
    terminate { _, onDone in onDone?() }
  }

  private struct ClearedState {
    let onData: ((ReturnType) -> Void)?
    let onError: ((String, String?, NSData?) -> Void)?
    let onDone: (() -> Void)?
    let onClosed: (() -> Void)?
    let cancelCallback: (() -> Void)?
  }

  private func clearState() -> ClearedState? {
    lock.lock()
    defer { lock.unlock() }
    guard !terminated else { return nil }
    terminated = true
    let state = ClearedState(
      onData: onData,
      onError: onError,
      onDone: onDone,
      onClosed: onClosed,
      cancelCallback: cancelCallback
    )
    onData = nil
    onError = nil
    onDone = nil
    onClosed = nil
    cancelCallback = nil
    return state
  }

  private func terminate(
    _ deliver: (((String, String?, NSData?) -> Void)?, (() -> Void)?) -> Void
  ) {
    guard let state = clearState() else { return }
    state.onClosed?()
    deliver(state.onError, state.onDone)
    state.cancelCallback?()
    // Keep cleared closures alive past lock.unlock() so deallocation cannot re-enter lock.
    withExtendedLifetime(state.onData) {}
  }

  fileprivate func close() {
    guard let state = clearState() else { return }
    state.cancelCallback?()
    // Keep cleared closures alive past lock.unlock() so deallocation cannot re-enter lock.
    withExtendedLifetime(state) {}
  }
}
''');
    }
    indent.newln();
    indent.writeScoped('private final class ${prefix}PigeonStreamTracker: @unchecked Sendable {', '}', () {
      indent.writeln('private let lock: NSLock');
      indent.writeln('private let apiName: String');
      indent.writeln(
        'private var activeStreams: [ObjectIdentifier: ${prefix}PigeonStreamCancelHandle] = [:]',
      );
      indent.writeln('private var closed = false');
      indent.newln();
      indent.writeScoped('init(lock: NSLock, apiName: String) {', '}', () {
        indent.writeln('self.lock = lock');
        indent.writeln('self.apiName = apiName');
      });
      indent.newln();
      indent.writeScoped('func markClosedLocked() {', '}', () {
        indent.writeln('closed = true');
      });
      indent.newln();
      indent.writeScoped(
        'private func track(_ handle: ${prefix}PigeonStreamCancelHandle) throws {',
        '}',
        () {
          indent.writeln('lock.lock()');
          indent.writeln('defer { lock.unlock() }');
          indent.writeScoped('if closed {', '}', () {
            indent.writeScoped('throw $errorClassName(', ')', () {
              indent.writeln('code: "unregistered-instance",');
              indent.writeln(r'message: "\(apiName) has not been registered.",');
              indent.writeln('details: nil');
            });
          });
          indent.writeln('activeStreams[ObjectIdentifier(handle)] = handle');
        },
      );
      indent.newln();
      indent.writeScoped(
        'private func untrack(_ handle: ${prefix}PigeonStreamCancelHandle) {',
        '}',
        () {
          indent.writeln('let displaced: ${prefix}PigeonStreamCancelHandle?');
          indent.writeScoped('do {', '}', () {
            indent.writeln('lock.lock()');
            indent.writeln('defer { lock.unlock() }');
            indent.writeln(
              'displaced = activeStreams.removeValue(forKey: ObjectIdentifier(handle))',
            );
          });
          _writeDisplacedLifetimeComment(indent);
          indent.writeln('withExtendedLifetime(displaced) {}');
        },
      );
      indent.newln();
      indent.writeScoped('func cancelAll() {', '}', () {
        indent.writeln('let handles: [${prefix}PigeonStreamCancelHandle]');
        indent.writeScoped('do {', '}', () {
          indent.writeln('lock.lock()');
          indent.writeln('defer { lock.unlock() }');
          indent.writeln('closed = true');
          indent.writeln('handles = Array(activeStreams.values)');
          indent.writeln('activeStreams.removeAll()');
        });
        indent.writeScoped('for handle in handles {', '}', () {
          indent.writeln('handle.cancel()');
        });
      });
      indent.newln();
      indent.writeScoped(
        'private func throwIfCancelled(_ handle: ${prefix}PigeonStreamCancelHandle) throws {',
        '}',
        () {
          indent.writeScoped('if handle.isCancelled {', '}', () {
            indent.writeScoped('throw $errorClassName(', ')', () {
              indent.writeln('code: "unregistered-instance",');
              indent.writeln(r'message: "\(apiName) has not been registered.",');
              indent.writeln('details: nil');
            });
          });
        },
      );
      if (hasAsyncStream) {
        indent.newln();
        indent.writeScoped(
          'func startAsyncStream<Element, Payload>(_ makeStream: () -> AsyncThrowingStream<Element, Error>, onData: @escaping (Payload) -> Void, onError: @escaping (String, String?, NSData?) -> Void, onDone: @escaping () -> Void, encode: @escaping @Sendable (Element) -> Payload) throws -> ${prefix}PigeonStreamCancelHandle {',
          '}',
          () {
            indent.writeln(
              'let callbacks = ${prefix}PigeonFfiStreamCallbacks<Payload>(onData: onData, onError: onError, onDone: onDone)',
            );
            indent.writeln('let taskHandle = ${prefix}PigeonStreamTaskHandle()');
            indent.writeScoped('let cancelHandle = ${prefix}PigeonStreamCancelHandle(', ')', () {
              indent.writeScoped('onCancel: {', '},', () {
                indent.writeln('callbacks.clear()');
                indent.writeln('taskHandle.cancel()');
              });
              indent.writeScoped('onFinish: { [weak self] handle in', '}', () {
                indent.writeln('self?.untrack(handle)');
              });
            });
            indent.writeln('try track(cancelHandle)');
            indent.writeln('try throwIfCancelled(cancelHandle)');
            indent.writeln('let streamBox = ${prefix}PigeonStreamBox(makeStream())');
            indent.writeln('try throwIfCancelled(cancelHandle)');
            indent.writeScoped('let task = Task {', '}', () {
              indent.writeScoped('do {', '}', () {
                indent.writeScoped('for try await event in streamBox.stream {', '}', () {
                  indent.writeln('if Task.isCancelled { break }');
                  indent.writeln('callbacks.sendData(encode(event))');
                });
                indent.writeln('cancelHandle.markFinished()');
                indent.writeScoped('if !Task.isCancelled {', '}', () {
                  indent.writeln('callbacks.sendDone()');
                });
              }, addTrailingNewline: false);
              indent.addScoped(' catch let error as $errorClassName {', '}', () {
                indent.writeln('cancelHandle.markFinished()');
                indent.writeScoped('if !Task.isCancelled {', '}', () {
                  indent.writeln(
                    'callbacks.sendError(code: error.code ?? "", message: error.message, details: $codec.encodeOrNil(error.details))',
                  );
                });
              }, addTrailingNewline: false);
              indent.addScoped(' catch {', '}', () {
                indent.writeln('cancelHandle.markFinished()');
                indent.writeScoped('if !Task.isCancelled {', '}', () {
                  indent.writeln(
                    r'callbacks.sendError(code: "\(error)", message: "\(Swift.type(of: error))", details: '
                    '$codec.encodeOrNil("Stacktrace: \\(Thread.callStackSymbols)"))',
                  );
                });
              });
            });
            indent.writeln('taskHandle.attach(task)');
            indent.writeln('try throwIfCancelled(cancelHandle)');
            indent.writeln('return cancelHandle');
          },
        );
      }
      if (hasCallbackStream) {
        indent.newln();
        indent.writeScoped(
          'func startCallbackStream<ReturnType>(onData: @escaping (ReturnType) -> Void, onError: @escaping (String, String?, NSData?) -> Void, onDone: @escaping () -> Void, start: (${prefix}PigeonEventSink<ReturnType>) -> (() -> Void)?) throws -> ${prefix}PigeonStreamCancelHandle {',
          '}',
          () {
            indent.writeScoped('let sink = ${prefix}PigeonEventSink<ReturnType>(', ')', () {
              indent.writeln('onData: onData,');
              indent.writeln('onError: onError,');
              indent.writeln('onDone: onDone');
            });
            indent.writeScoped('let cancelHandle = ${prefix}PigeonStreamCancelHandle(', ')', () {
              indent.writeln('onCancel: { sink.close() },');
              indent.writeScoped('onFinish: { [weak self] handle in', '}', () {
                indent.writeln('self?.untrack(handle)');
              });
            });
            indent.writeln('try track(cancelHandle)');
            indent.writeln('try throwIfCancelled(cancelHandle)');
            indent.writeln(
              'sink.attachOnClosed { [weak cancelHandle] in cancelHandle?.markFinished() }',
            );
            indent.writeln('let cancelCallback = start(sink)');
            indent.writeln('sink.attachCancel(cancelCallback)');
            indent.writeln('try throwIfCancelled(cancelHandle)');
            indent.writeln('return cancelHandle');
          },
        );
      }
    });
  }

  void _writeChannelStreamUtilities(
    InternalSwiftOptions generatorOptions,
    Root root,
    Indent indent,
  ) {
    final String prefix = _classNamePrefix;
    final bool strictConcurrency = generatorOptions.strictConcurrency;
    final (
      String mainActor,
      String sendable,
      String nonisolated,
      String unsafeNonisolated,
    ) = strictConcurrency
        ? ('@MainActor ', '@Sendable ', 'nonisolated ', 'nonisolated(unsafe) ')
        : ('', '', '', '');
    final cancelClosureType = '($sendable() -> Void)?';
    final bool hasCallbackStreams = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && method.isAsynchronousCallback),
    );
    final bool hasAsyncThrowingStreams = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && !method.isAsynchronousCallback),
    );
    if (hasCallbackStreams) {
      indent.newln();
      indent.format('''
private final class ${prefix}PigeonMessageBox: @unchecked Sendable {
  ${unsafeNonisolated}let value: [Any?]
  ${nonisolated}init(_ value: [Any?]) {
    self.value = value
  }
}''');
    }
    if (hasAsyncThrowingStreams) {
      _writeAsyncStreamHelpers(indent, strictConcurrency: strictConcurrency);
    }
    indent.newln();
    indent.writeScoped(
      'private final class ${prefix}PigeonChannelBox: @unchecked Sendable {',
      '}',
      () {
        indent.format('''
private ${unsafeNonisolated}let channel: FlutterBasicMessageChannel
private ${nonisolated}let lock = NSLock()
private ${unsafeNonisolated}var closed = false

${nonisolated}init(_ channel: FlutterBasicMessageChannel) {
  self.channel = channel
}

${nonisolated}func close() {
  lock.withLock {
    closed = true
  }
}

private ${nonisolated}var isClosed: Bool {
  lock.withLock { closed }
}''');
        if (hasAsyncThrowingStreams) {
          indent.newln();
          indent.format('''
@MainActor
@discardableResult
func sendOnMain(_ message: [Any?]) -> Bool {
  guard !isClosed else { return false }
  channel.sendMessage(message)
  return true
}''');
        }
        if (hasCallbackStreams) {
          indent.newln();
          indent.format('''
${nonisolated}func send(
  _ message: [Any?],
  closeAfterSend: Bool = false,
  completion: (@Sendable () -> Void)? = nil
) {
  guard !isClosed else {
    completion?()
    return
  }
  if Thread.isMainThread {
    channel.sendMessage(message)
    if closeAfterSend {
      close()
    }
    completion?()
  } else {
    let boxed = ${prefix}PigeonMessageBox(message)
    DispatchQueue.main.async {
      if !self.isClosed {
        self.channel.sendMessage(boxed.value)
        if closeAfterSend {
          self.close()
        }
      }
      completion?()
    }
  }
}''');
        }
      },
    );
    indent.newln();
    indent.writeScoped(
      'private final class ${prefix}PigeonStreamRegistry: @unchecked Sendable {',
      '}',
      () {
        void writeRegistryStructs({required bool nonisolatedType}) {
          final typeIsolation = nonisolatedType ? 'nonisolated ' : '';
          indent.format('''
private ${typeIsolation}struct StreamKey: Hashable {
  let messengerKey: Int64
  let channelName: String
}

private ${typeIsolation}struct Entry {
  let token: UInt64
  let onCancel: $sendable() -> Void
}''');
        }

        indent.format('''
${nonisolated}static let dataFrameKind: Int64 = $streamDataFrameKind
${nonisolated}static let errorFrameKind: Int64 = $streamErrorFrameKind
${nonisolated}static let doneFrameKind: Int64 = $streamDoneFrameKind
''');
        _writeCompilerGuardedNonisolatedTypeDeclaration(
          indent,
          strictConcurrency: strictConcurrency,
          writeDeclaration: writeRegistryStructs,
        );
        final registryInit = strictConcurrency ? '\nnonisolated init() {}\n' : '';
        indent.format('''

private ${nonisolated}let lock = NSLock()
private ${unsafeNonisolated}let messengerKeys = NSMapTable<AnyObject, NSNumber>(
  keyOptions: [.weakMemory, .objectPointerPersonality],
  valueOptions: [.strongMemory]
)
private ${unsafeNonisolated}var nextMessengerKey: Int64 = 1
private ${unsafeNonisolated}var nextToken: UInt64 = 1
private ${unsafeNonisolated}var subscriptions: [StreamKey: [Int64: Entry]] = [:]
$registryInit
private ${nonisolated}func messengerKey(for messenger: FlutterBinaryMessenger) -> Int64 {
  let obj = messenger as AnyObject
  return lock.withLock {
    if let existing = messengerKeys.object(forKey: obj) {
      return existing.int64Value
    }
    let key = nextMessengerKey
    nextMessengerKey += 1
    messengerKeys.setObject(NSNumber(value: key), forKey: obj)
    return key
  }
}

@discardableResult
private ${nonisolated}func register(
  messengerKey: Int64,
  channelName: String,
  subscriptionId: Int64,
  onCancel: @escaping $sendable() -> Void
) -> UInt64 {
  let key = StreamKey(messengerKey: messengerKey, channelName: channelName)
  let (token, previous) = lock.withLock { () -> (UInt64, Entry?) in
    let currentToken = nextToken
    nextToken &+= 1
    let existing = subscriptions[key, default: [:]].updateValue(
      Entry(token: currentToken, onCancel: onCancel), forKey: subscriptionId)
    return (currentToken, existing)
  }
  previous?.onCancel()
  return token
}

@discardableResult
private ${nonisolated}func remove(
  messengerKey: Int64,
  channelName: String,
  subscriptionId: Int64,
  token: UInt64
) -> Bool {
  let key = StreamKey(messengerKey: messengerKey, channelName: channelName)
  let removed = lock.withLock { () -> Entry? in
    guard subscriptions[key]?[subscriptionId]?.token == token else {
      return nil
    }
    let existing = subscriptions[key]?.removeValue(forKey: subscriptionId)
    if subscriptions[key]?.isEmpty == true {
      subscriptions.removeValue(forKey: key)
    }
    return existing
  }
  let didRemove = removed != nil
  // Keep removed alive past lock.unlock() so closure deallocation cannot re-enter lock.
  withExtendedLifetime(removed) {}
  return didRemove
}

private ${nonisolated}func cancel(messengerKey: Int64, channelName: String, subscriptionId: Int64) {
  let key = StreamKey(messengerKey: messengerKey, channelName: channelName)
  let action = lock.withLock { () -> $cancelClosureType in
    let existing = subscriptions[key]?.removeValue(forKey: subscriptionId)?.onCancel
    if subscriptions[key]?.isEmpty == true {
      subscriptions.removeValue(forKey: key)
    }
    return existing
  }
  action?()
}

private ${nonisolated}func cancelAll(messenger: FlutterBinaryMessenger, channelName: String) {
  let obj = messenger as AnyObject
  let actions = lock.withLock { () -> [$sendable() -> Void] in
    guard let messengerKey = messengerKeys.object(forKey: obj)?.int64Value else {
      return []
    }
    let key = StreamKey(messengerKey: messengerKey, channelName: channelName)
    return subscriptions.removeValue(forKey: key)?.values.map(\\.onCancel) ?? []
  }
  for action in actions {
    action()
  }
}

${mainActor}private func setUpControlChannel(
  binaryMessenger: FlutterBinaryMessenger,
  channelName: String,
  codec: FlutterStandardMessageCodec,
  onListen: ($mainActor(
    _ eventsChannel: FlutterBasicMessageChannel,
    _ eventsChannelName: String,
    _ messengerKey: Int64,
    _ subscriptionId: Int64,
    _ request: [Any?]
  ) -> Void)? = nil
) {
  let eventsChannelName = "\\(channelName).events"
  let controlChannel = FlutterBasicMessageChannel(
    name: channelName, binaryMessenger: binaryMessenger, codec: codec)
  cancelAll(messenger: binaryMessenger, channelName: eventsChannelName)
  guard let onListen = onListen else {
    controlChannel.setMessageHandler(nil)
    return
  }
  let messengerKey = self.messengerKey(for: binaryMessenger)
  let eventsChannel = FlutterBasicMessageChannel(
    name: eventsChannelName, binaryMessenger: binaryMessenger, codec: codec)''');
        indent.nest(1, () {
          final handlerHeader = strictConcurrency
              ? '${mainActor}func handler(message: Any?, reply: @escaping FlutterReply) {'
              : 'controlChannel.setMessageHandler { message, reply in';
          indent
              .scoped(handlerHeader, () {
                indent.format(r'''
let request = message as! [Any?]
let action = request[0] as! String
let subscriptionId = request[1] as? Int64 ?? (request[1] as! NSNumber).int64Value
if action == "cancel" {
  self.cancel(
    messengerKey: messengerKey, channelName: eventsChannelName, subscriptionId: subscriptionId)
  reply(wrapResult(nil))
  return
}
guard action == "listen" else {
  reply(
    wrapError(
      FlutterError(
        code: "invalid-action",
        message: "Unknown stream control action: \(action)",
        details: nil)))
  return
}
onListen(eventsChannel, eventsChannelName, messengerKey, subscriptionId, request)
reply(wrapResult(nil))''');
              })
              .end('}');
          if (strictConcurrency) {
            indent.writeln('controlChannel.setMessageHandler(handler)');
          }
        });
        indent.writeln('}');
        if (hasAsyncThrowingStreams) {
          indent.newln();
          indent.format('''
${mainActor}func setUpStreamChannel<Element>(
  binaryMessenger: FlutterBinaryMessenger,
  channelName: String,
  codec: FlutterStandardMessageCodec,
  onListen: ($mainActor([Any?]) -> AsyncThrowingStream<Element, Error>)?
) {
  setUpControlChannel(
    binaryMessenger: binaryMessenger,
    channelName: channelName,
    codec: codec,
    onListen: onListen.map { handler in
      { ${mainActor}eventsChannel, eventsChannelName, messengerKey, subscriptionId, request in
        self.collectStream(
          eventsChannel: eventsChannel,
          eventsChannelName: eventsChannelName,
          messengerKey: messengerKey,
          subscriptionId: subscriptionId,
          stream: handler(request)
        )
      }
    }
  )
}

${mainActor}private func collectStream<Element>(
  eventsChannel: FlutterBasicMessageChannel,
  eventsChannelName: String,
  messengerKey: Int64,
  subscriptionId: Int64,
  stream: AsyncThrowingStream<Element, Error>
) {
  let channelBox = ${prefix}PigeonChannelBox(eventsChannel)
  let streamBox = ${prefix}PigeonStreamBox(stream)
  let taskHandle = ${prefix}PigeonStreamTaskHandle()
  let registrationToken = register(
    messengerKey: messengerKey, channelName: eventsChannelName, subscriptionId: subscriptionId
  ) {
    channelBox.close()
    taskHandle.cancel()
  }
  let task = Task { @MainActor in
    do {
      for try await event in streamBox.stream {
        guard !Task.isCancelled, channelBox.sendOnMain([subscriptionId, ${prefix}PigeonStreamRegistry.dataFrameKind, event]) else {
          return
        }
      }
      if !Task.isCancelled,
        self.remove(
          messengerKey: messengerKey,
          channelName: eventsChannelName,
          subscriptionId: subscriptionId,
          token: registrationToken
        )
      {
        channelBox.sendOnMain([subscriptionId, ${prefix}PigeonStreamRegistry.doneFrameKind])
      }
    } catch {
      let wasActive = self.remove(
        messengerKey: messengerKey,
        channelName: eventsChannelName,
        subscriptionId: subscriptionId,
        token: registrationToken
      )
      if !Task.isCancelled, wasActive {
        channelBox.sendOnMain(
          [subscriptionId, ${prefix}PigeonStreamRegistry.errorFrameKind] + wrapError(error))
      }
    }
  }
  taskHandle.attach(task)
}''');
        }
        if (hasCallbackStreams) {
          indent.newln();
          indent.format('''
${mainActor}func setUpCallbackChannel<Element>(
  binaryMessenger: FlutterBinaryMessenger,
  channelName: String,
  codec: FlutterStandardMessageCodec,
  onListen: ($mainActor([Any?], ${prefix}PigeonEventSink<Element>) -> $cancelClosureType)?
) {
  setUpControlChannel(
    binaryMessenger: binaryMessenger,
    channelName: channelName,
    codec: codec,
    onListen: onListen.map { handler in
      { ${mainActor}eventsChannel, eventsChannelName, messengerKey, subscriptionId, request in
        self.listenCallback(
          eventsChannel: eventsChannel,
          eventsChannelName: eventsChannelName,
          messengerKey: messengerKey,
          subscriptionId: subscriptionId
        ) { (sink: ${prefix}PigeonEventSink<Element>) in
          handler(request, sink)
        }
      }
    }
  )
}

${mainActor}private func listenCallback<Element>(
  eventsChannel: FlutterBasicMessageChannel,
  eventsChannelName: String,
  messengerKey: Int64,
  subscriptionId: Int64,
  starter: $mainActor(${prefix}PigeonEventSink<Element>) -> $cancelClosureType
) {
  let channelBox = ${prefix}PigeonChannelBox(eventsChannel)
  let sink = ${prefix}PigeonEventSink<Element>(
    subscriptionId: subscriptionId, channelBox: channelBox)
  let registrationToken = register(
    messengerKey: messengerKey, channelName: eventsChannelName, subscriptionId: subscriptionId
  ) {
    channelBox.close()
    sink.close()
  }
  sink.attachOnClosed {
    _ = self.remove(
      messengerKey: messengerKey,
      channelName: eventsChannelName,
      subscriptionId: subscriptionId,
      token: registrationToken
    )
  }
  let cancelCallback = starter(sink)
  sink.attachCancel(cancelCallback)
}''');
        }
      },
    );
    if (hasCallbackStreams) {
      indent.newln();
      indent.format('''
/// Sink passed to `@asyncCallback` stream methods to emit typed events, errors, or completion.
final class ${prefix}PigeonEventSink<ReturnType>: @unchecked Sendable {
  private ${nonisolated}let subscriptionId: Int64
  private ${nonisolated}let lock = NSLock()
  private ${unsafeNonisolated}var channelBox: ${prefix}PigeonChannelBox?
  private ${unsafeNonisolated}var onClosed: (@Sendable () -> Void)?
  private ${unsafeNonisolated}var cancelCallback: $cancelClosureType
  private ${unsafeNonisolated}var terminated = false

  fileprivate ${nonisolated}init(
    subscriptionId: Int64,
    channelBox: ${prefix}PigeonChannelBox
  ) {
    self.subscriptionId = subscriptionId
    self.channelBox = channelBox
  }

  fileprivate ${nonisolated}func attachOnClosed(_ onClosed: @escaping @Sendable () -> Void) {
    lock.withLock {
      if !terminated {
        self.onClosed = onClosed
      }
    }
  }

  fileprivate ${nonisolated}func attachCancel(_ cancel: $cancelClosureType) {
    guard let cancel = cancel else { return }
    let shouldCancel = lock.withLock { () -> Bool in
      if terminated {
        return true
      }
      cancelCallback = cancel
      return false
    }
    if shouldCancel {
      cancel()
    }
  }

  ${nonisolated}func success(_ value: ReturnType) {
    let currentBox = lock.withLock { () -> ${prefix}PigeonChannelBox? in
      guard !terminated else { return nil }
      return channelBox
    }
    currentBox?.send([subscriptionId, ${prefix}PigeonStreamRegistry.dataFrameKind, value])
  }

  ${nonisolated}func error(code: String, message: String? = nil, details: Any? = nil) {
    terminate(frame: [
      subscriptionId, ${prefix}PigeonStreamRegistry.errorFrameKind, code, message, details,
    ])
  }

  ${nonisolated}func endOfStream() {
    terminate(frame: [subscriptionId, ${prefix}PigeonStreamRegistry.doneFrameKind])
  }

  private ${nonisolated}func terminate(frame: [Any?]) {
    let result = lock.withLock {
      () -> (${prefix}PigeonChannelBox?, (@Sendable () -> Void)?, $cancelClosureType)? in
      guard !terminated else { return nil }
      terminated = true
      let current = (channelBox, onClosed, cancelCallback)
      channelBox = nil
      onClosed = nil
      cancelCallback = nil
      return current
    }
    guard let (currentBox, closedAction, cancel) = result else { return }
    if let currentBox {
      currentBox.send(frame, closeAfterSend: true, completion: closedAction)
    } else {
      closedAction?()
    }
    cancel?()
  }

  fileprivate ${nonisolated}func close() {
    let result = lock.withLock {
      () -> (${prefix}PigeonChannelBox?, (@Sendable () -> Void)?, $cancelClosureType)? in
      guard !terminated else { return nil }
      terminated = true
      let current = (channelBox, onClosed, cancelCallback)
      channelBox = nil
      onClosed = nil
      cancelCallback = nil
      return current
    }
    guard let (currentBox, displacedOnClosed, cancel) = result else { return }
    currentBox?.close()
    cancel?()
    // Keep displacedOnClosed alive past lock.unlock() so deallocation cannot re-enter lock.
    withExtendedLifetime(displacedOnClosed) {}
  }
}''');
    }
  }

  void _writeHostStreamMessageHandler(
    Indent indent, {
    required InternalSwiftOptions generatorOptions,
    required String name,
    required String channelName,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required bool isAsynchronousCallback,
    required String? swiftFunction,
    List<String> documentationComments = const <String>[],
  }) {
    final components = _SwiftFunctionComponents(
      name: name,
      parameters: parameters,
      returnType: returnType,
      swiftFunction: swiftFunction,
    );
    final requestParam = components.arguments.isEmpty ? '_' : 'request';
    final mainActor = generatorOptions.strictConcurrency ? '@MainActor ' : '';
    final setUpCall = isAsynchronousCallback
        ? 'streamRegistry.setUpCallbackChannel('
        : 'streamRegistry.setUpStreamChannel(';
    // Omit parentheses and parameter types because Swift 5 parses `(` after
    // `@MainActor` (even with whitespace) as an attribute argument list.
    final closureHeader = isAsynchronousCallback
        ? '{ $mainActor$requestParam, sink in'
        : '{ $mainActor$requestParam in';
    addDocumentationComments(indent, documentationComments, _docCommentSpec);
    indent.writeScoped(setUpCall, ')', () {
      indent.writeln('binaryMessenger: binaryMessenger,');
      indent.writeln('channelName: "$channelName",');
      indent.writeln('codec: codec,');
      indent.writeScoped('onListen: api.map { api in', '}', () {
        indent.writeScoped(closureHeader, '}', () {
          final methodArgument = <String>[];
          enumerate(components.arguments, (int index, _SwiftFunctionArgument arg) {
            final String argName = _getSafeArgumentName(index, arg.namedType);
            final argIndex = 'request[${index + 2}]';
            final String fieldType = _swiftTypeForDartType(arg.type);
            final String enumMapForceUnwrap = _enumMapForceUnwrap(arg.type);
            _writeGenericCasting(
              indent: indent,
              value: argIndex,
              variableName: argName,
              fieldType: fieldType,
              type: arg.type,
            );
            if (arg.label == '_') {
              methodArgument.add('$argName$enumMapForceUnwrap');
            } else {
              methodArgument.add('${arg.label ?? arg.name}: $argName$enumMapForceUnwrap');
            }
          });
          if (isAsynchronousCallback) {
            methodArgument.add('sink: sink');
          }
          indent.writeln('return api.${components.name}(${methodArgument.join(', ')})');
        });
      });
    });
  }

  void _writeHostMethodMessageHandler(
    Indent indent, {
    required InternalSwiftOptions generatorOptions,
    required String name,
    required String channelName,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    required bool isAsynchronous,
    bool isAsynchronousCallback = false,
    required String? swiftFunction,
    String? serialBackgroundQueue,
    String setHandlerCondition = 'let api = api',
    List<String> documentationComments = const <String>[],
    String Function(List<String> safeArgNames, {required String apiVarName})? onCreateCall,
    bool replyOnMainThread = false,
  }) {
    assert(
      !replyOnMainThread || !(isAsynchronous && !isAsynchronousCallback),
      'replyOnMainThread is only supported for callback-based asynchronous handlers.',
    );
    final components = _SwiftFunctionComponents(
      name: name,
      parameters: parameters,
      returnType: returnType,
      swiftFunction: swiftFunction,
    );

    final varChannelName = '${name}Channel';
    addDocumentationComments(indent, documentationComments, _docCommentSpec);
    final baseArgs =
        'name: "$channelName", '
        'binaryMessenger: binaryMessenger, codec: codec';
    // The version with taskQueue: is an optional protocol method that isn't
    // implemented on macOS yet, so the call has to be conditionalized even
    // though the taskQueue argument is nullable. The runtime branching can be
    // removed once macOS supports task queues. The condition is on the task
    // queue variable not being nil because the earlier code to set it will
    // return nil on macOS where the optional parts of the protocol are not
    // implemented.
    final channelCreationWithoutTaskQueue = 'FlutterBasicMessageChannel($baseArgs)';
    if (serialBackgroundQueue == null) {
      indent.writeln('let $varChannelName = $channelCreationWithoutTaskQueue');
    } else {
      final channelCreationWithTaskQueue =
          'FlutterBasicMessageChannel($baseArgs, taskQueue: $serialBackgroundQueue)';

      indent.write('let $varChannelName = $serialBackgroundQueue == nil');
      indent.addScoped('', '', () {
        indent.writeln('? $channelCreationWithoutTaskQueue');
        indent.writeln(': $channelCreationWithTaskQueue');
      });
    }

    final String handlerAnnotation = switch ((
      generatorOptions.strictConcurrency,
      serialBackgroundQueue,
    )) {
      (true, null) => '@MainActor ',
      (true, _?) => '@Sendable nonisolated ',
      (false, _) => '',
    };

    indent.write('if $setHandlerCondition ');
    indent.addScoped('{', '}', () {
      final messageVarName = components.arguments.isNotEmpty ? 'message' : '_';
      // The parameter types must match `FlutterMessageHandler` exactly, or
      // `setMessageHandler(handler)` warns about converting a non-Sendable
      // function value.
      indent.writeScoped(
        '${handlerAnnotation}func handler($messageVarName: Any?, reply: @escaping FlutterReply) {',
        '}',
        () {
          if (generatorOptions.strictConcurrency && isAsynchronous) {
            // `reply` is captured by a `Task` or a `@Sendable` completion below.
            indent.writeln('let reply = $_sendableReplyName(reply)');
          }
          final bool useAsync = isAsynchronous && !isAsynchronousCallback;
          final bool boxArgsForTask =
              generatorOptions.strictConcurrency &&
              serialBackgroundQueue != null &&
              useAsync &&
              components.arguments.isNotEmpty;
          final methodArgument = <String>[];
          enumerate(components.arguments, (int index, _SwiftFunctionArgument arg) {
            final String argName = _getSafeArgumentName(index, arg.namedType);
            // There is a swift bug with unwrapping maps of nullable Enums;
            final String enumMapForceUnwrap = _enumMapForceUnwrap(arg.type);
            if (arg.label == '_') {
              methodArgument.add('$argName$enumMapForceUnwrap');
            } else {
              methodArgument.add('${arg.label ?? arg.name}: $argName$enumMapForceUnwrap');
            }
          });
          void writeArgumentUnpacking(String argsExpression) {
            indent.writeln('let args = $argsExpression');
            enumerate(components.arguments, (int index, _SwiftFunctionArgument arg) {
              _writeGenericCasting(
                indent: indent,
                value: 'args[$index]',
                variableName: _getSafeArgumentName(index, arg.namedType),
                fieldType: _swiftTypeForDartType(arg.type),
                type: arg.type,
              );
            });
          }

          if (boxArgsForTask) {
            // `message` is freshly decoded for this handler invocation and not
            // accessed after spawning the `Task`. Box it and unpack inside the
            // `Task` so non-`Sendable` arguments do not rely on a marker-protocol
            // cast or region-based isolation (SE-0414) to cross into `Task`.
            indent.writeln('let boxedArgs = $_sendableBoxName(message as! [Any?])');
          } else if (components.arguments.isNotEmpty) {
            writeArgumentUnpacking('message as! [Any?]');
          }
          final tryStatement = isAsynchronous ? '' : 'try ';
          final String call;
          if (onCreateCall == null) {
            // Empty parens are not required when calling a method whose only
            // argument is a trailing closure.
            final argumentString = methodArgument.isEmpty && isAsynchronousCallback
                ? ''
                : '(${methodArgument.join(', ')})';
            call = '${tryStatement}api.${components.name}$argumentString';
          } else {
            call = onCreateCall(methodArgument, apiVarName: 'api');
          }
          if (useAsync) {
            final taskDeclaration = serialBackgroundQueue == null
                ? 'Task { @MainActor in'
                : 'Task {';
            indent.writeScoped(taskDeclaration, '}', () {
              if (boxArgsForTask) {
                writeArgumentUnpacking('boxedArgs.value');
              }
              indent.write('do ');
              indent.addScoped('{', '}', () {
                if (returnType.isVoid) {
                  indent.writeln('try await $call');
                  indent.writeln('reply(wrapResult(nil))');
                } else {
                  indent.writeln('let result = try await $call');
                  indent.writeln('reply(wrapResult(result))');
                }
              }, addTrailingNewline: false);
              indent.addScoped(' catch {', '}', () {
                indent.writeln('reply(wrapError(error))');
              });
            });
          } else if (isAsynchronous) {
            final resultName = returnType.isVoid ? 'nil' : 'res';
            final successVariableInit = returnType.isVoid ? '' : '(let res)';
            // The completion may be called from any thread, but encoding a
            // ProxyApi result may first need to send the instance to Dart,
            // which must happen on the platform thread.
            final replyFunction = generatorOptions.strictConcurrency && replyOnMainThread
                ? 'reply.onMainThread'
                : 'reply';
            indent.write('$call ');

            indent.addScoped('{ result in', '}', () {
              indent.write('switch result ');
              indent.addScoped('{', '}', nestCount: 0, () {
                indent.writeln('case .success$successVariableInit:');
                indent.nest(1, () {
                  indent.writeln('$replyFunction(wrapResult($resultName))');
                });
                indent.writeln('case .failure(let error):');
                indent.nest(1, () {
                  indent.writeln('$replyFunction(wrapError(error))');
                });
              });
            });
          } else {
            indent.write('do ');
            indent.addScoped('{', '}', () {
              if (returnType.isVoid) {
                indent.writeln(call);
                indent.writeln('reply(wrapResult(nil))');
              } else {
                indent.writeln('let result = $call');
                indent.writeln('reply(wrapResult(result))');
              }
            }, addTrailingNewline: false);
            indent.addScoped(' catch {', '}', () {
              indent.writeln('reply(wrapError(error))');
            });
          }
        },
      );
      indent.writeln('$varChannelName.setMessageHandler(handler)');
    }, addTrailingNewline: false);
    indent.addScoped(' else {', '}', () {
      indent.writeln('$varChannelName.setMessageHandler(nil)');
    });
  }

  void _writeProxyApiRegistrar(
    Indent indent, {
    required InternalSwiftOptions generatorOptions,
    required Iterable<AstProxyApi> allProxyApis,
  }) {
    final mainActor = generatorOptions.strictConcurrency ? '@MainActor ' : '';
    final nonisolated = generatorOptions.strictConcurrency ? 'nonisolated ' : '';
    final delegateName =
        '${generatorOptions.fileSpecificClassNameComponent ?? ''}${proxyApiClassNamePrefix}ProxyApiDelegate';
    indent.writeScoped('protocol $delegateName {', '}', () {
      for (final api in allProxyApis) {
        final hostApiName = '$hostProxyApiPrefix${api.name}';
        addDocumentationComments(indent, <String>[
          ' An implementation of [$hostApiName] used to add a new Dart instance of',
          ' `${api.name}` to the Dart `InstanceManager` and make calls to Dart.',
        ], _docCommentSpec);
        indent.writeln(
          '${mainActor}func pigeonApi${api.name}(_ registrar: ${proxyApiRegistrarName(generatorOptions)}) -> $hostApiName',
        );
      }
    });
    indent.newln();

    // Some APIs don't have any methods to implement,
    // so this creates an extension of the PigeonProxyApiDelegate that adds
    // default implementations for these APIs.
    final Iterable<AstProxyApi> apisThatCanHaveADefaultImpl = allProxyApis.where(
      (AstProxyApi api) => !api.hasMethodsRequiringImplementation(),
    );
    if (apisThatCanHaveADefaultImpl.isNotEmpty) {
      indent.writeScoped('extension $delegateName {', '}', () {
        for (final api in apisThatCanHaveADefaultImpl) {
          final hostApiName = '$hostProxyApiPrefix${api.name}';
          final swiftApiDelegateName = '${hostProxyApiPrefix}Delegate${api.name}';
          // Calling into dart using the Flutter binaryMessenger can only happen on the main thread.
          indent.format('''
            ${mainActor}func pigeonApi${api.name}(_ registrar: ${proxyApiRegistrarName(generatorOptions)}) -> $hostApiName {
              return $hostApiName(pigeonRegistrar: registrar, delegate: $swiftApiDelegateName())
            }''');
        }
      });
      indent.newln();
    }

    final instanceManagerApiName = '${swiftInstanceManagerClassName(generatorOptions)}Api';

    indent.writeScoped('open class ${proxyApiRegistrarName(generatorOptions)} {', '}', () {
      indent.writeln('let binaryMessenger: FlutterBinaryMessenger');
      indent.writeln('let apiDelegate: $delegateName');
      indent.writeln(
        '${nonisolated}let instanceManager: ${swiftInstanceManagerClassName(generatorOptions)}',
      );

      addDocumentationComments(indent, <String>[
        ' Whether APIs should ignore calling to Dart.',
      ], _docCommentSpec);
      indent.writeln('public var ignoreCallsToDart = false');

      indent.format('''
        private(set) lazy var codec: FlutterStandardMessageCodec =
          FlutterStandardMessageCodec(readerWriter: ${proxyApiReaderWriterName(generatorOptions)}(pigeonRegistrar: self))
        ''');
      indent.newln();

      // TODO(tarrinneal): Prefix this class to avoid name collisions.
      indent.format('''
        final private class InstanceManagerApiFinalizerDelegate: ${instanceManagerFinalizerDelegateName(generatorOptions)} {
          ${nonisolated}let api: $instanceManagerApiName

          init(_ api: $instanceManagerApiName) {
            self.api = api
          }

          public ${nonisolated}func onDeinit(identifier: Int64) {
            // `api` is owned by `InstanceManager`, so it is only deallocated when the
            // entire `InstanceManager` (and registrar/engine) is torn down, in which
            // case Dart no longer needs to be notified.
            DispatchQueue.main.async { [weak api] in
              api?.removeStrongReference(identifier: identifier) {_ in }
            }
          }
        }''');
      indent.newln();

      indent.format('''
        ${mainActor}init(binaryMessenger: FlutterBinaryMessenger, apiDelegate: $delegateName) {
          self.binaryMessenger = binaryMessenger
          self.apiDelegate = apiDelegate
          self.instanceManager = ${swiftInstanceManagerClassName(generatorOptions)}(
            finalizerDelegate: InstanceManagerApiFinalizerDelegate(
              $instanceManagerApiName(binaryMessenger: binaryMessenger)))
        }''');
      indent.newln();

      indent.writeScoped('${mainActor}func setUp() {', '}', () {
        indent.writeln(
          '$instanceManagerApiName.setUpMessageHandlers(binaryMessenger: binaryMessenger, instanceManager: instanceManager)',
        );
        for (final api in allProxyApis) {
          if (api.hasAnyHostMessageCalls()) {
            indent.writeln(
              '$hostProxyApiPrefix${api.name}.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: apiDelegate.pigeonApi${api.name}(self))',
            );
          }
        }
      });

      indent.writeScoped('${mainActor}func tearDown() {', '}', () {
        indent.writeln(
          '$instanceManagerApiName.setUpMessageHandlers(binaryMessenger: binaryMessenger, instanceManager: nil)',
        );
        for (final api in allProxyApis) {
          if (api.hasAnyHostMessageCalls()) {
            indent.writeln(
              '$hostProxyApiPrefix${api.name}.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: nil)',
            );
          }
        }
      });
    });
  }

  // Writes the delegate method that instantiates a new instance of the Swift
  // class.
  void _writeProxyApiConstructorDelegateMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final Constructor constructor in api.constructors) {
      final allReferencedTypes = <TypeDeclaration>[
        apiAsTypeDeclaration,
        ...api.unattachedFields.map((ApiField field) => field.type),
        ...constructor.parameters.map((Parameter parameter) => parameter.type),
      ];

      final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
      if (unsupportedPlatforms != null) {
        indent.writeln('#if $unsupportedPlatforms');
      }

      addDocumentationComments(indent, constructor.documentationComments, _docCommentSpec);

      final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
      if (availableAnnotation != null) {
        indent.writeln('@$availableAnnotation');
      }

      final String methodSignature = _getMethodSignature(
        name: constructor.name.isNotEmpty ? constructor.name : 'pigeonDefaultConstructor',
        parameters: <Parameter>[
          Parameter(
            name: 'pigeonApi',
            type: TypeDeclaration(baseName: '$hostProxyApiPrefix${api.name}', isNullable: false),
          ),
          ...api.unattachedFields.map((ApiField field) {
            return Parameter(name: field.name, type: field.type);
          }),
          ...constructor.parameters,
        ],
        returnType: apiAsTypeDeclaration,
        errorTypeName: '',
        methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
      );
      indent.writeln(methodSignature);

      if (unsupportedPlatforms != null) {
        indent.writeln('#endif');
      }
    }
  }

  // Writes the delegate method that handles instantiating an attached field.
  void _writeProxyApiAttachedFieldDelegateMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final ApiField field in api.attachedFields) {
      final allReferencedTypes = <TypeDeclaration>[apiAsTypeDeclaration, field.type];

      final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
      if (unsupportedPlatforms != null) {
        indent.writeln('#if $unsupportedPlatforms');
      }

      addDocumentationComments(indent, field.documentationComments, _docCommentSpec);

      final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
      if (availableAnnotation != null) {
        indent.writeln('@$availableAnnotation');
      }

      final String methodSignature = _getMethodSignature(
        name: field.name,
        parameters: <Parameter>[
          Parameter(
            name: 'pigeonApi',
            type: TypeDeclaration(baseName: '$hostProxyApiPrefix${api.name}', isNullable: false),
          ),
          if (!field.isStatic) Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
        ],
        returnType: field.type,
        errorTypeName: '',
        methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
      );
      indent.writeln(methodSignature);

      if (unsupportedPlatforms != null) {
        indent.writeln('#endif');
      }
    }
  }

  // Writes the delegate method that handles accessing an unattached field.
  void _writeProxyApiUnattachedFieldDelegateMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final ApiField field in api.unattachedFields) {
      final allReferencedTypes = <TypeDeclaration>[apiAsTypeDeclaration, field.type];

      final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
      if (unsupportedPlatforms != null) {
        indent.writeln('#if $unsupportedPlatforms');
      }

      addDocumentationComments(indent, field.documentationComments, _docCommentSpec);

      final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
      if (availableAnnotation != null) {
        indent.writeln('@$availableAnnotation');
      }

      final String methodSignature = _getMethodSignature(
        name: field.name,
        parameters: <Parameter>[
          Parameter(
            name: 'pigeonApi',
            type: TypeDeclaration(baseName: '$hostProxyApiPrefix${api.name}', isNullable: false),
          ),
          Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
        ],
        returnType: field.type,
        errorTypeName: '',
        methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
      );
      indent.writeln(methodSignature);

      if (unsupportedPlatforms != null) {
        indent.writeln('#endif');
      }
    }
  }

  // Writes the delegate method that handles making a call from for a host
  // method.
  void _writeProxyApiHostMethodDelegateMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final Method method in api.hostMethods) {
      final allReferencedTypes = <TypeDeclaration>[
        if (!method.isStatic) apiAsTypeDeclaration,
        method.returnType,
        ...method.parameters.map((Parameter p) => p.type),
      ];

      final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
      if (unsupportedPlatforms != null) {
        indent.writeln('#if $unsupportedPlatforms');
      }

      addDocumentationComments(indent, method.documentationComments, _docCommentSpec);

      final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
      if (availableAnnotation != null) {
        indent.writeln('@$availableAnnotation');
      }

      final String methodSignature = _getMethodSignature(
        name: method.name,
        parameters: <Parameter>[
          Parameter(
            name: 'pigeonApi',
            type: TypeDeclaration(baseName: '$hostProxyApiPrefix${api.name}', isNullable: false),
          ),
          if (!method.isStatic) Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
          ...method.parameters,
        ],
        returnType: method.returnType,
        isAsynchronous: method.isAsynchronous,
        isAsynchronousCallback: true,
        errorTypeName: 'Error',
        methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
        completionClosureAnnotation: generatorOptions.strictConcurrency ? .sendable : .none,
      );
      indent.writeln(methodSignature);

      if (unsupportedPlatforms != null) {
        indent.writeln('#endif');
      }
    }
  }

  // Writes the getters for accessing the implementation of other ProxyApis.
  //
  // These are used for inherited Flutter methods.
  void _writeProxyApiInheritedApiMethods(Indent indent, AstProxyApi api) {
    final inheritedApiNames = <String>{
      if (api.superClass != null) api.superClass!.baseName,
      ...api.interfaces.map((TypeDeclaration type) => type.baseName),
    };
    for (final name in inheritedApiNames) {
      addDocumentationComments(indent, <String>[
        'An implementation of [$name] used to access callback methods',
      ], _docCommentSpec);
      indent.writeScoped('var pigeonApi$name: $hostProxyApiPrefix$name {', '}', () {
        indent.writeln('return pigeonRegistrar.apiDelegate.pigeonApi$name(pigeonRegistrar)');
      });
      indent.newln();
    }
  }

  // Writes the `..setUpMessageHandler` method to ensure incoming messages are
  // handled by the correct delegate host methods.
  void _writeProxyApiMessageHandlerMethod(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
    required String swiftApiName,
    required String dartPackageName,
  }) {
    indent.writeScoped(
      'static func setUpMessageHandlers(binaryMessenger: FlutterBinaryMessenger, api: $swiftApiName?) {',
      '}',
      () {
        indent.format('''
          let codec: FlutterStandardMessageCodec =
            api != nil
            ? FlutterStandardMessageCodec(
              readerWriter: ${proxyApiReaderWriterName(generatorOptions)}(pigeonRegistrar: api!.pigeonRegistrar))
            : FlutterStandardMessageCodec.sharedInstance()''');
        void writeWithApiCheckIfNecessary(
          List<TypeDeclaration> types, {
          required String methodName,
          required String channelName,
          required void Function() onWrite,
        }) {
          final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(types);
          if (unsupportedPlatforms != null) {
            indent.writeln('#if $unsupportedPlatforms');
          }

          final String? availableAnnotation = _tryGetAvailabilityAnnotation(types);
          if (availableAnnotation != null) {
            indent.writeScoped(
              'if #$availableAnnotation {',
              '}',
              onWrite,
              addTrailingNewline: false,
            );
            indent.writeScoped(' else {', '}', () {
              final varChannelName = '${methodName}Channel';
              indent.format('''
                let $varChannelName = FlutterBasicMessageChannel(
                  name: "$channelName",
                  binaryMessenger: binaryMessenger, codec: codec)
                if api != nil {
                  $varChannelName.setMessageHandler { message, reply in
                    reply(wrapError(FlutterError(code: "PigeonUnsupportedOperationError",
                                                 message: "Call to $methodName requires @$availableAnnotation.",
                                                 details: nil
                                                )))
                  }
                } else {
                  $varChannelName.setMessageHandler(nil)
                }''');
            });
          } else {
            onWrite();
          }

          if (unsupportedPlatforms != null) {
            indent.writeln('#endif');
          }
        }

        for (final Constructor constructor in api.constructors) {
          final String name = constructor.name.isNotEmpty
              ? constructor.name
              : 'pigeonDefaultConstructor';
          final String channelName = makeChannelNameWithStrings(
            apiName: api.name,
            methodName: constructor.name.isNotEmpty
                ? constructor.name
                : '${classMemberNamePrefix}defaultConstructor',
            dartPackageName: dartPackageName,
          );
          writeWithApiCheckIfNecessary(
            <TypeDeclaration>[
              apiAsTypeDeclaration,
              ...api.unattachedFields.map((ApiField f) => f.type),
              ...constructor.parameters.map((Parameter p) => p.type),
            ],
            methodName: name,
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: name,
                channelName: channelName,
                returnType: const TypeDeclaration.voidDeclaration(),
                swiftFunction: null,
                isAsynchronous: false,
                onCreateCall: (List<String> methodParameters, {required String apiVarName}) {
                  final parameters = <String>[
                    'pigeonApi: $apiVarName',
                    // Skip the identifier used by the InstanceManager.
                    ...methodParameters.skip(1),
                  ];
                  return '$apiVarName.pigeonRegistrar.instanceManager.addDartCreatedInstance(\n'
                      'try $apiVarName.pigeonDelegate.$name(${parameters.join(', ')}),\n'
                      'withIdentifier: pigeonIdentifierArg)';
                },
                parameters: <Parameter>[
                  Parameter(
                    name: 'pigeonIdentifier',
                    type: const TypeDeclaration(baseName: 'int', isNullable: false),
                  ),
                  ...api.unattachedFields.map((ApiField field) {
                    return Parameter(name: field.name, type: field.type);
                  }),
                  ...constructor.parameters,
                ],
              );
            },
          );
        }

        for (final ApiField field in api.attachedFields) {
          final String channelName = makeChannelNameWithStrings(
            apiName: api.name,
            methodName: field.name,
            dartPackageName: dartPackageName,
          );
          writeWithApiCheckIfNecessary(
            <TypeDeclaration>[apiAsTypeDeclaration, field.type],
            methodName: field.name,
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: field.name,
                channelName: channelName,
                swiftFunction: null,
                isAsynchronous: false,
                returnType: const TypeDeclaration.voidDeclaration(),
                onCreateCall: (List<String> methodParameters, {required String apiVarName}) {
                  final instanceArg = field.isStatic ? '' : ', pigeonInstance: pigeonInstanceArg';
                  return '$apiVarName.pigeonRegistrar.instanceManager.addDartCreatedInstance('
                      'try $apiVarName.pigeonDelegate.${field.name}(pigeonApi: api$instanceArg), '
                      'withIdentifier: pigeonIdentifierArg)';
                },
                parameters: <Parameter>[
                  if (!field.isStatic)
                    Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
                  Parameter(
                    name: 'pigeonIdentifier',
                    type: const TypeDeclaration(baseName: 'int', isNullable: false),
                  ),
                ],
              );
            },
          );
        }

        for (final Method method in api.hostMethods) {
          final String channelName = makeChannelName(api, method, dartPackageName);
          writeWithApiCheckIfNecessary(
            <TypeDeclaration>[
              apiAsTypeDeclaration,
              method.returnType,
              ...method.parameters.map((Parameter parameter) => parameter.type),
            ],
            methodName: method.name,
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: method.name,
                channelName: makeChannelName(api, method, dartPackageName),
                returnType: method.returnType,
                isAsynchronous: method.isAsynchronous,
                isAsynchronousCallback: true,
                swiftFunction: null,
                onCreateCall: (List<String> methodParameters, {required String apiVarName}) {
                  final tryStatement = method.isAsynchronous ? '' : 'try ';
                  final parameters = <String>[
                    'pigeonApi: $apiVarName',
                    // Skip the identifier used by the InstanceManager.
                    ...methodParameters,
                  ];

                  return '$tryStatement$apiVarName.pigeonDelegate.${method.name}(${parameters.join(', ')})';
                },
                parameters: <Parameter>[
                  if (!method.isStatic)
                    Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
                  ...method.parameters,
                ],
                replyOnMainThread: true,
              );
            },
          );
        }
      },
    );
  }

  // Writes the method that calls to Dart to instantiate a new Dart instance.
  void _writeProxyApiNewInstanceMethod(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
    required String newInstanceMethodName,
    required String dartPackageName,
  }) {
    final allReferencedTypes = <TypeDeclaration>[
      apiAsTypeDeclaration,
      ...api.unattachedFields.map((ApiField field) => field.type),
    ];

    final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
    if (unsupportedPlatforms != null) {
      indent.writeln('#if $unsupportedPlatforms');
    }

    addDocumentationComments(indent, <String>[
      'Creates a Dart instance of ${api.name} and attaches it to [pigeonInstance].',
    ], _docCommentSpec);

    final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
    if (availableAnnotation != null) {
      indent.writeln('@$availableAnnotation');
    }

    final String methodSignature = _getMethodSignature(
      name: 'pigeonNewInstance',
      parameters: <Parameter>[Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration)],
      returnType: const TypeDeclaration.voidDeclaration(),
      isAsynchronous: true,
      isAsynchronousCallback: true,
      errorTypeName: _getErrorClassName(generatorOptions),
      methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
      completionClosureAnnotation: generatorOptions.strictConcurrency ? .mainActor : .none,
    );
    indent.writeScoped('$methodSignature {', '}', () {
      indent.writeScoped('if pigeonRegistrar.ignoreCallsToDart {', '}', () {
        indent.format('''
            completion(
              .failure(
                ${_getErrorClassName(generatorOptions)}(
                  code: "ignore-calls-error",
                  message: "Calls to Dart are being ignored.", details: "")))''');
      }, addTrailingNewline: false);

      indent.writeScoped(
        ' else if pigeonRegistrar.instanceManager.containsInstance(pigeonInstance as AnyObject) {',
        '}',
        () {
          indent.writeln('completion(.success(()))');
        },
        addTrailingNewline: false,
      );
      indent.writeScoped(' else {', '}', () {
        if (api.hasCallbackConstructor()) {
          indent.writeln(
            'let pigeonIdentifierArg = pigeonRegistrar.instanceManager.addHostCreatedInstance(pigeonInstance as AnyObject)',
          );
          enumerate(api.unattachedFields, (int index, ApiField field) {
            final String argName = _getSafeArgumentName(index, field);
            indent.writeln(
              'let $argName = try! pigeonDelegate.${field.name}(pigeonApi: self, pigeonInstance: pigeonInstance)',
            );
          });
          indent.writeln('let binaryMessenger = pigeonRegistrar.binaryMessenger');
          indent.writeln('let codec = pigeonRegistrar.codec');
          _writeFlutterMethodMessageCall(
            indent,
            generatorOptions: generatorOptions,
            parameters: <Parameter>[
              Parameter(
                name: 'pigeonIdentifier',
                type: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
              ...api.unattachedFields.map((ApiField field) {
                return Parameter(name: field.name, type: field.type);
              }),
            ],
            returnType: const .voidDeclaration(),
            channelName: makeChannelNameWithStrings(
              apiName: api.name,
              methodName: newInstanceMethodName,
              dartPackageName: dartPackageName,
            ),
            isAsynchronousCallback: true,
          );
        } else {
          indent.format(
            '''
            completion(
              .failure(
                ${_getErrorClassName(generatorOptions)}(
                  code: "new-instance-error",
                  message: "Error: Attempting to create a new Dart instance of ${api.name}, but the class has a nonnull callback method.", details: "")))''',
          );
        }
      });
    });

    if (unsupportedPlatforms != null) {
      indent.writeln('#endif');
    }
  }

  // Writes the Flutter methods that call back to Dart.
  void _writeProxyApiFlutterMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalSwiftOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
    required String dartPackageName,
    bool writeBody = true,
  }) {
    for (final Method method in api.flutterMethods) {
      final allReferencedTypes = <TypeDeclaration>[
        apiAsTypeDeclaration,
        ...method.parameters.map((Parameter parameter) => parameter.type),
        method.returnType,
      ];

      final String? unsupportedPlatforms = _tryGetUnsupportedPlatformsCondition(allReferencedTypes);
      if (unsupportedPlatforms != null) {
        indent.writeln('#if $unsupportedPlatforms');
      }

      addDocumentationComments(indent, method.documentationComments, _docCommentSpec);

      final String? availableAnnotation = _tryGetAvailabilityAnnotation(allReferencedTypes);
      if (availableAnnotation != null) {
        indent.writeln('@$availableAnnotation');
      }

      final String methodSignature = _getMethodSignature(
        name: method.name,
        parameters: <Parameter>[
          Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
          ...method.parameters,
        ],
        returnType: method.returnType,
        isAsynchronous: true,
        isAsynchronousCallback: true,
        errorTypeName: _getErrorClassName(generatorOptions),
        methodAnnotations: <String>[if (generatorOptions.strictConcurrency) '@MainActor'],
        completionClosureAnnotation: generatorOptions.strictConcurrency ? .mainActor : .none,
        getParameterName: _getSafeArgumentName,
      );

      indent.write(methodSignature);
      if (writeBody) {
        indent.writeScoped(' {', '}', () {
          indent.writeScoped('if pigeonRegistrar.ignoreCallsToDart {', '}', () {
            indent.format('''
                completion(
                  .failure(
                    ${_getErrorClassName(generatorOptions)}(
                      code: "ignore-calls-error",
                      message: "Calls to Dart are being ignored.", details: "")))
                return''');
          }, addTrailingNewline: false);

          final String instanceArgName = _getSafeArgumentName(
            0,
            NamedType(name: 'pigeonInstance', type: apiAsTypeDeclaration),
          );
          indent.writeScoped(
            ' else if !pigeonRegistrar.instanceManager.containsInstance($instanceArgName as AnyObject) {',
            '}',
            () {
              indent.format('''
                completion(
                  .failure(
                    ${_getErrorClassName(generatorOptions)}(
                      code: "missing-instance-error",
                      message: "Callback to `${api.name}.${method.name}` failed because native instance was not in the instance manager.", details: "")))
                return''');
            },
          );

          indent.writeln('let binaryMessenger = pigeonRegistrar.binaryMessenger');
          indent.writeln('let codec = pigeonRegistrar.codec');

          _writeFlutterMethodMessageCall(
            indent,
            generatorOptions: generatorOptions,
            parameters: <Parameter>[
              Parameter(name: 'pigeonInstance', type: apiAsTypeDeclaration),
              ...method.parameters,
            ],
            returnType: method.returnType,
            channelName: makeChannelName(api, method, dartPackageName),
            isAsynchronousCallback: true,
          );
        });
      }
      if (unsupportedPlatforms != null) {
        indent.writeln('#endif');
      }
      indent.newln();
    }
  }

  void _writePigeonError(InternalSwiftOptions generatorOptions, Indent indent) {
    final objc = generatorOptions.useFfi ? '@objc ' : '';
    final nonisolated = generatorOptions.strictConcurrency && !generatorOptions.useFfi
        ? 'nonisolated '
        : '';
    indent.newln();
    indent.writeln('/// Error class for passing custom error details to Dart side.');
    indent.writeScoped(
      '${objc}final class ${_getErrorClassName(generatorOptions)}: ${generatorOptions.useFfi ? 'NSObject, ' : ''}Error {',
      '}',
      () {
        final declaration = generatorOptions.useFfi ? '${objc}var' : '${nonisolated}let';
        indent.writeln('$declaration code: String${generatorOptions.useFfi ? '?' : ''}');
        indent.writeln('$declaration message: String?');
        indent.writeln('$declaration details: ${generatorOptions.useFfi ? 'String' : 'Sendable'}?');
        if (generatorOptions.useFfi) {
          indent.newln();
          indent.writeln('@objc override init() {}');
        }
        indent.newln();
        indent.writeScoped(
          '$nonisolated${objc}init(code: String${generatorOptions.useFfi ? '?' : ''}, message: String?, details: ${generatorOptions.useFfi ? 'String' : 'Sendable'}?) {',
          '}',
          () {
            indent.writeln('self.code = code');
            indent.writeln('self.message = message');
            indent.writeln('self.details = details');
          },
        );
        indent.newln();
        indent.writeScoped('${nonisolated}var localizedDescription: String {', '}', () {
          indent.writeScoped('return', '', () {
            indent.writeln(
              '"${_getErrorClassName(generatorOptions)}(code: \\(code${generatorOptions.useFfi ? ' ?? "<nil>"' : ''}), message: \\(message ?? "<nil>"), details: \\(details ?? "<nil>"))"',
            );
          }, addTrailingNewline: false);
        });
      },
    );
  }

  void _writeProxyApiImports(Indent indent, Iterable<AstProxyApi> apis) {
    final apisOfImports = <String, List<AstProxyApi>>{};
    for (final proxyApi in apis) {
      final String? import = proxyApi.swiftOptions?.import;
      if (import != null) {
        if (apisOfImports.containsKey(import)) {
          apisOfImports[import]!.add(proxyApi);
        } else {
          apisOfImports[import] = <AstProxyApi>[proxyApi];
        }
      }
    }

    for (final String import in apisOfImports.keys) {
      // If every ProxyApi that shares an import excludes a platform for
      // support, surround the import with `#if !os(...) #endif`.
      final unsupportedPlatforms = <String>[
        if (!apisOfImports[import]!.any((AstProxyApi api) => api.swiftOptions?.supportsIos ?? true))
          '!os(iOS)',
        if (!apisOfImports[import]!.any(
          (AstProxyApi api) => api.swiftOptions?.supportsMacos ?? true,
        ))
          '!os(macOS)',
      ];

      if (unsupportedPlatforms.isNotEmpty) {
        indent.writeln('#if ${unsupportedPlatforms.join(' || ')}');
      }
      indent.writeln('import $import');
      if (unsupportedPlatforms.isNotEmpty) {
        indent.writeln('#endif');
      }
    }
  }
}

typedef _VersionRequirement = ({TypeDeclaration type, Version version});
({_VersionRequirement? ios, _VersionRequirement? macos}) _findHighestVersionRequirement(
  Iterable<TypeDeclaration> types,
) {
  final _VersionRequirement? iosApiRequirement = findHighestApiRequirement<Version>(
    types,
    onGetApiRequirement: (TypeDeclaration type) {
      final String? apiRequirement = type.associatedProxyApi?.swiftOptions?.minIosApi;
      if (apiRequirement != null) {
        return Version.parse(apiRequirement);
      }

      return null;
    },
    onCompare: (Version one, Version two) => one.compareTo(two),
  );

  final _VersionRequirement? macosApiRequirement = findHighestApiRequirement<Version>(
    types,
    onGetApiRequirement: (TypeDeclaration type) {
      final String? apiRequirement = type.associatedProxyApi?.swiftOptions?.minMacosApi;
      if (apiRequirement != null) {
        return Version.parse(apiRequirement);
      }

      return null;
    },
    onCompare: (Version one, Version two) => one.compareTo(two),
  );

  return (ios: iosApiRequirement, macos: macosApiRequirement);
}

/// Finds the highest api requirement for each supported platform and creates
/// the `available(platform version , platform version ..., *)` annotation.
///
/// Returns `null` if there is not api requirement in [types].
String? _tryGetAvailabilityAnnotation(Iterable<TypeDeclaration> types) {
  final ({_VersionRequirement? ios, _VersionRequirement? macos}) versionRequirement =
      _findHighestVersionRequirement(types);

  final apis = <String>[
    if (versionRequirement.ios != null) 'iOS ${versionRequirement.ios!.version}',
    if (versionRequirement.macos != null) 'macOS ${versionRequirement.macos!.version}',
  ];

  return apis.isNotEmpty ? 'available(${apis.join(', ')}, *)' : null;
}

/// Creates the string used to indicate a platform is unsupported.
///
/// Recursively iterates through all types to find any that are not supported
/// by a platform.
///
/// Returns `null` if every type supports all platforms.
String? _tryGetUnsupportedPlatformsCondition(Iterable<TypeDeclaration> types) {
  Iterable<TypeDeclaration> addAllRecursive(TypeDeclaration type) sync* {
    yield type;
    if (type.typeArguments.isNotEmpty) {
      for (final TypeDeclaration typeArg in type.typeArguments) {
        yield* addAllRecursive(typeArg);
      }
    }
  }

  final Iterable<TypeDeclaration> allReferencedTypes = types.expand(addAllRecursive);

  final unsupportedPlatforms = <String>[
    if (!allReferencedTypes.every((TypeDeclaration type) {
      return type.associatedProxyApi?.swiftOptions?.supportsIos ?? true;
    }))
      '!os(iOS)',
    if (!allReferencedTypes.every((TypeDeclaration type) {
      return type.associatedProxyApi?.swiftOptions?.supportsMacos ?? true;
    }))
      '!os(macOS)',
  ];

  return unsupportedPlatforms.isNotEmpty ? unsupportedPlatforms.join(' || ') : null;
}

/// Calculates the name of the codec that will be generated for [api].
String _getMessageCodecName(InternalSwiftOptions options) {
  return toUpperCamelCase('${options.fileSpecificClassNameComponent}PigeonCodec');
}

String _getErrorClassName(InternalSwiftOptions generatorOptions) {
  return generatorOptions.errorClassName ?? 'PigeonError';
}

String _getArgumentName(int count, NamedType argument) {
  return argument.name.isEmpty ? 'arg$count' : argument.name;
}

/// Returns an argument name that can be used in a context where it is possible to collide.
String _getSafeArgumentName(int count, NamedType argument) {
  return '${_getArgumentName(count, argument)}Arg';
}

String _camelCase(String text) {
  final String pascal = text.split('_').map((String part) {
    return part.isEmpty ? '' : part[0].toUpperCase() + part.substring(1);
  }).join();
  return pascal[0].toLowerCase() + pascal.substring(1);
}

/// Converts a [List] of [TypeDeclaration]s to a comma separated [String] to be
/// used in Swift code.
String _flattenSwiftTypeArguments(List<TypeDeclaration> args, {bool useFfi = false}) {
  return args.map((TypeDeclaration e) => _swiftTypeForDartType(e, useFfi: useFfi)).join(', ');
}

String _swiftTypeForBuiltinGenericDartType(TypeDeclaration type, {bool useFfi = false}) {
  if (useFfi) {
    return _ffiTypeForBuiltinGenericDartType(type);
  }
  if (type.typeArguments.isEmpty) {
    if (type.baseName == 'List') {
      return '[Any?]';
    } else if (type.baseName == 'Map') {
      return '[AnyHashable?: Any?]';
    } else {
      return 'Any';
    }
  } else {
    if (type.baseName == 'List') {
      return '[${_nullSafeSwiftTypeForDartType(type.typeArguments.first)}]';
    } else if (type.baseName == 'Map') {
      return '[${_nullSafeSwiftTypeForDartType(type.typeArguments.first, mapKey: true)}: ${_nullSafeSwiftTypeForDartType(type.typeArguments.last)}]';
    } else {
      return '${type.baseName}<${_flattenSwiftTypeArguments(type.typeArguments)}>';
    }
  }
}

String _ffiTypeForBuiltinGenericDartType(TypeDeclaration type) {
  // if (type.typeArguments.isEmpty) {
  if (type.baseName == 'List') {
    return '[NSObject]';
  } else if (type.baseName == 'Map') {
    return '[NSObject: NSObject]';
  } else {
    return 'NSObject';
  }
}

String? _swiftTypeForBuiltinDartType(
  TypeDeclaration type, {
  bool mapKey = false,
  bool useFfi = false,
  bool ffiTypedData = false,
}) {
  const swiftTypeForDartTypeMap = <String, String>{
    'void': 'Void',
    'bool': 'Bool',
    'String': 'String',
    'int': 'Int64',
    'double': 'Double',
    'Uint8List': 'FlutterStandardTypedData',
    'Int32List': 'FlutterStandardTypedData',
    'Int64List': 'FlutterStandardTypedData',
    'Float32List': 'FlutterStandardTypedData',
    'Float64List': 'FlutterStandardTypedData',
    'Object': 'Any',
  };
  if (mapKey && type.baseName == 'Object') {
    return useFfi ? 'NSObject' : 'AnyHashable';
  } else if (swiftTypeForDartTypeMap.containsKey(type.baseName)) {
    if (useFfi && !type.isNullable && isPrimitiveType(type)) {
      return swiftTypeForDartTypeMap[type.baseName];
    }
    if (ffiTypedData) {
      if (type.baseName == 'Uint8List') {
        return '[UInt8]';
      } else if (type.baseName == 'Int32List') {
        return '[Int32]';
      } else if (type.baseName == 'Int64List') {
        return '[Int64]';
      } else if (type.baseName == 'Float32List') {
        return '[Float32]';
      } else if (type.baseName == 'Float64List') {
        return '[Float64]';
      }
    }
    return useFfi ? _ffiTypeForBuiltinDartType(type) : swiftTypeForDartTypeMap[type.baseName];
  } else if (type.baseName == 'List' || type.baseName == 'Map') {
    return _swiftTypeForBuiltinGenericDartType(type, useFfi: useFfi);
  } else {
    return null;
  }
}

String? _ffiTypeForBuiltinDartType(
  TypeDeclaration type, {
  bool collectionSubType = false,
  bool forceNullable = false,
}) {
  final ffiTypeForDartTypeMap = <String, String>{
    'void': 'Void',
    'bool': 'NSNumber',
    'String': 'NSString',
    'int': 'NSNumber',
    'double': 'NSNumber',
    'Uint8List': '${_classNamePrefix}PigeonTypedData',
    'Int32List': '${_classNamePrefix}PigeonTypedData',
    'Int64List': '${_classNamePrefix}PigeonTypedData',
    'Float32List': '${_classNamePrefix}PigeonTypedData',
    'Float64List': '${_classNamePrefix}PigeonTypedData',
    'Object': 'NSObject',
  };
  if (type.baseName == 'Object' && collectionSubType) {
    return 'NSObject';
  } else if (ffiTypeForDartTypeMap.containsKey(type.baseName)) {
    if (!type.isNullable && !forceNullable && !collectionSubType && isPrimitiveType(type)) {
      return _swiftTypeForDartType(type);
    }
    return ffiTypeForDartTypeMap[type.baseName];
  } else if (type.baseName == 'List' || type.baseName == 'Map') {
    return _ffiTypeForBuiltinGenericDartType(type);
  } else if (type.isEnum && (type.isNullable || forceNullable)) {
    return 'NSNumber';
  } else {
    return null;
  }
}

String? _swiftTypeForProxyApiType(TypeDeclaration type) {
  if (type.isProxyApi) {
    return type.associatedProxyApi!.swiftOptions?.name ?? type.associatedProxyApi!.name;
  }

  return null;
}

String _swiftTypeForDartType(
  TypeDeclaration type, {
  bool mapKey = false,
  bool useFfi = false,
  bool ffiTypedData = false,
}) {
  if (useFfi && type.isEnum && type.isNullable) {
    return 'NSNumber';
  }
  return _swiftTypeForBuiltinDartType(
        type,
        mapKey: mapKey,
        useFfi: useFfi,
        ffiTypedData: ffiTypedData,
      ) ??
      _swiftTypeForProxyApiType(type) ??
      (useFfi && type.isClass ? '${type.baseName}Bridge' : type.baseName);
}

String _ffiTypeForDartType(
  TypeDeclaration type, {
  bool collectionSubType = false,
  bool forceNullable = false,
}) {
  return _ffiTypeForBuiltinDartType(
        type,
        collectionSubType: collectionSubType,
        forceNullable: forceNullable,
      ) ??
      (type.isClass ? '${type.baseName}Bridge' : type.baseName);
}

String _nullSafeSwiftTypeForDartType(
  TypeDeclaration type, {
  bool mapKey = false,
  bool useFfi = false,
  bool ffiTypedData = false,
}) {
  final nullSafe = type.isNullable ? '?' : '';
  return '${_swiftTypeForDartType(type, mapKey: mapKey, useFfi: useFfi, ffiTypedData: ffiTypedData)}$nullSafe';
}

String _nullSafeFfiTypeForDartType(
  TypeDeclaration type, {
  bool collectionSubType = false,
  bool forceNullable = false,
}) {
  return '${_ffiTypeForDartType(type, collectionSubType: collectionSubType, forceNullable: forceNullable)}${(type.isNullable && type.baseName != 'Object' && !collectionSubType) || forceNullable ? '?' : ''}';
}

/// A class that represents a Swift function argument.
///
/// The [name] is the name of the argument.
/// The [type] is the type of the argument.
/// The [namedType] is the [NamedType] that this argument is generated from.
/// The [label] is the label of the argument.
class _SwiftFunctionArgument {
  _SwiftFunctionArgument({
    required this.name,
    required this.type,
    required this.namedType,
    this.label,
  });

  final String name;
  final TypeDeclaration type;
  final NamedType namedType;
  final String? label;
}

enum _ActorIsolation {
  nonisolated('nonisolated'),
  mainActor('@MainActor');

  const _ActorIsolation(this.annotation);
  final String annotation;

  static _ActorIsolation from({required TaskQueueType taskQueueType}) {
    return switch (taskQueueType) {
      .serial => .mainActor,
      .serialBackgroundThread => .nonisolated,
    };
  }
}

enum _CompletionClosureAnnotation {
  none(''),
  sendable('@Sendable '),
  // With `GlobalActorIsolatedTypesUsability` (SE-0434, default in Swift 6.0
  // language mode), `@MainActor` function types are implicitly `@Sendable`.
  // Keep `@Sendable` explicit for targets in Swift 5 mode without that flag
  // (or older compilers).
  mainActor('@Sendable @MainActor ');

  const _CompletionClosureAnnotation(this.prefix);
  final String prefix;
}

String _getMethodSignature({
  required String name,
  required Iterable<Parameter> parameters,
  required TypeDeclaration returnType,
  required String errorTypeName,
  bool isAsynchronous = false,
  bool ffiUserApi = false,
  bool isAsynchronousCallback = false,
  _CompletionClosureAnnotation completionClosureAnnotation = .none,
  Iterable<String> methodAnnotations = const <Never>[],
  bool isStream = false,
  String classNamePrefix = '',
  String? swiftFunction,
  bool ffiBridgeApi = false,
  _SwiftFunctionComponents? components,
  String Function(int index, NamedType argument) getParameterName = _getArgumentName,
}) {
  components ??= _SwiftFunctionComponents(
    name: name,
    parameters: parameters,
    returnType: returnType,
    swiftFunction: swiftFunction,
  );
  String returnTypeString = returnType.isVoid
      ? 'Void'
      : _nullSafeSwiftTypeForDartType(returnType, ffiTypedData: ffiUserApi);

  Iterable<String> types = parameters.map(
    (NamedType e) => _nullSafeSwiftTypeForDartType(e.type, ffiTypedData: ffiUserApi),
  );
  final Iterable<String> labels = indexMap(components.arguments, (
    int index,
    _SwiftFunctionArgument argument,
  ) {
    return argument.label != null && !ffiBridgeApi
        ? argument.label!
        : _getArgumentName(index, argument.namedType);
  });

  final objc = ffiBridgeApi ? '@objc ' : '';
  var throwString = ' throws';
  var errorParam = '';
  var asyncString = '';

  if (ffiBridgeApi) {
    returnTypeString = returnType.isVoid
        ? ''
        : _nullSafeFfiTypeForDartType(returnType, forceNullable: true);
    types = parameters.map((NamedType e) => _nullSafeFfiTypeForDartType(e.type));
    throwString = '';
    errorParam = '${parameters.isEmpty ? '' : ', '}wrappedError: $errorTypeName';
    asyncString = isAsynchronous ? ' async${returnType.isVoid ? '' : ' -> $returnTypeString'}' : '';
  }

  final Iterable<String> names = indexMap(parameters, getParameterName);
  final String parameterSignature = map3(types, labels, names, (
    String type,
    String label,
    String name,
  ) {
    return '${label != name ? '$label ' : ''}$name: $type';
  }).join(', ');

  final String prefix = methodAnnotations.map((String annotation) => '$annotation ').join();
  final String methodName = ffiBridgeApi ? name : components.name;

  if (ffiBridgeApi) {
    if (isAsynchronous) {
      return '${objc}func $methodName($parameterSignature$errorParam)$asyncString';
    } else {
      final returnTypeSuffix = returnType.isVoid ? '' : ' -> $returnTypeString';
      return '${objc}func $methodName($parameterSignature$errorParam)$throwString$returnTypeSuffix';
    }
  }

  if (isStream) {
    if (isAsynchronousCallback) {
      final sinkParam = 'sink: ${classNamePrefix}PigeonEventSink<$returnTypeString>';
      final params = parameters.isEmpty ? sinkParam : '$parameterSignature, $sinkParam';
      final cancelClosure = '(${completionClosureAnnotation.prefix}() -> Void)?';
      return '${prefix}func $methodName($params) -> $cancelClosure';
    }
    return '${prefix}func ${components.name}($parameterSignature) -> AsyncThrowingStream<$returnTypeString, Error>';
  }

  if (isAsynchronous && !isAsynchronousCallback) {
    final returnTypeSuffix = returnType.isVoid ? '' : ' -> $returnTypeString';
    return '${prefix}func $methodName($parameterSignature) async throws$returnTypeSuffix';
  }

  if (isAsynchronous) {
    final completion =
        'completion: @escaping ${completionClosureAnnotation.prefix}(Result<$returnTypeString, $errorTypeName>) -> Void';
    final params = parameters.isEmpty ? completion : '$parameterSignature, $completion';
    return '${prefix}func $methodName($params)';
  }

  final returnTypeSuffix = returnType.isVoid ? '' : ' -> $returnTypeString';
  return '${prefix}func $methodName($parameterSignature) throws$returnTypeSuffix';
}

/// A class that represents a Swift function signature.
///
/// The [name] is the name of the function.
/// The [arguments] are the arguments of the function.
/// The [returnType] is the return type of the function.
/// The [method] is the method that this function signature is generated from.
class _SwiftFunctionComponents {
  /// Constructor that generates a [_SwiftFunctionComponents] from a [Method].
  factory _SwiftFunctionComponents({
    required String name,
    required Iterable<Parameter> parameters,
    required TypeDeclaration returnType,
    String? swiftFunction,
  }) {
    if (swiftFunction == null || swiftFunction.isEmpty) {
      return _SwiftFunctionComponents._(
        name: name,
        returnType: returnType,
        arguments: parameters
            .map(
              (NamedType field) =>
                  _SwiftFunctionArgument(name: field.name, type: field.type, namedType: field),
            )
            .toList(),
      );
    }

    final String argsExtractor = repeat(r'(\w+):', parameters.length).join();
    final signatureRegex = RegExp(r'(\w+) *\(' + argsExtractor + r'\)');
    final RegExpMatch match = signatureRegex.firstMatch(swiftFunction)!;

    final Iterable<String> labels = match
        .groups(List<int>.generate(parameters.length, (int index) => index + 2))
        .whereType();

    return _SwiftFunctionComponents._(
      name: match.group(1)!,
      returnType: returnType,
      arguments: map2(
        parameters,
        labels,
        (NamedType field, String label) => _SwiftFunctionArgument(
          name: field.name,
          label: label == field.name ? null : label,
          type: field.type,
          namedType: field,
        ),
      ).toList(),
    );
  }

  _SwiftFunctionComponents._({
    required this.name,
    required this.arguments,
    required this.returnType,
  });

  final String name;
  final List<_SwiftFunctionArgument> arguments;
  final TypeDeclaration returnType;
}

/// The Swift element type of the typed data type [typedDataName].
String _swiftTypedDataElement(String typedDataName) => switch (typedDataName) {
  'Uint8List' => 'UInt8',
  'Int32List' => 'Int32',
  'Int64List' => 'Int64',
  'Float32List' => 'Float32',
  'Float64List' => 'Float64',
  _ => throw ArgumentError.value(typedDataName),
};

bool _isSwiftTypedData(TypeDeclaration type) => const <String>{
  'Uint8List',
  'Int32List',
  'Int64List',
  'Float32List',
  'Float64List',
}.contains(type.baseName);

/// The Objective-C compatible Swift type of a parameter of [type] that the
/// hybrid native interop transport passes directly.
///
/// Enums are passed as their raw index, with [nativeInteropNullEnumIndex] for
/// null.
String _hybridSwiftDirectParameterType(TypeDeclaration type) {
  final nullable = type.isNullable ? '?' : '';
  if (type.isEnum) {
    return 'Int64';
  }
  if (_isSwiftTypedData(type)) {
    return 'NSData$nullable';
  }
  return switch (type.baseName) {
    'bool' => type.isNullable ? 'NSNumber?' : 'Bool',
    'int' => type.isNullable ? 'NSNumber?' : 'Int64',
    'double' => type.isNullable ? 'NSNumber?' : 'Double',
    'String' => 'NSString$nullable',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// The Objective-C compatible Swift type of a return value of [type] that the
/// hybrid native interop transport passes directly.
///
/// Return values are always optional, so that errors can return `nil`.
String _hybridSwiftDirectReturnType(TypeDeclaration type) {
  if (type.isEnum || const <String>{'bool', 'int', 'double'}.contains(type.baseName)) {
    return 'NSNumber?';
  }
  if (_isSwiftTypedData(type)) {
    return 'NSData?';
  }
  if (type.baseName == 'String') {
    return 'NSString?';
  }
  throw ArgumentError.value(type.baseName);
}

/// Converts [value], a parameter of [type] passed directly by the hybrid
/// transport, to the type the API uses.
String _hybridSwiftParameterToSwift(String value, TypeDeclaration type, String codec) {
  if (type.isEnum) {
    final rawValue = '${type.baseName}(rawValue: Int($value))';
    return type.isNullable
        ? '$value == $nativeInteropNullEnumIndex ? nil : $rawValue'
        : '$rawValue!';
  }
  if (_isSwiftTypedData(type)) {
    final String element = _swiftTypedDataElement(type.baseName);
    return type.isNullable
        ? '$value.map { $codec.typedData(\$0, as: $element.self) }'
        : '$codec.typedData($value, as: $element.self)';
  }
  return switch (type.baseName) {
    'bool' => type.isNullable ? '$value?.boolValue' : value,
    'int' => type.isNullable ? '$value?.int64Value' : value,
    'double' => type.isNullable ? '$value?.doubleValue' : value,
    'String' => type.isNullable ? '$value as String?' : '$value as String',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts [value] of [type] to a parameter that the hybrid transport passes
/// directly.
String _swiftToHybridParameter(String value, TypeDeclaration type, String codec) {
  if (type.isEnum) {
    return type.isNullable
        ? '$value.map { Int64(\$0.rawValue) } ?? $nativeInteropNullEnumIndex'
        : 'Int64($value.rawValue)';
  }
  if (_isSwiftTypedData(type)) {
    return type.isNullable ? '$value.map { $codec.data(\$0) }' : '$codec.data($value)';
  }
  return switch (type.baseName) {
    'bool' || 'int' || 'double' => type.isNullable ? '$value.map { NSNumber(value: \$0) }' : value,
    'String' => type.isNullable ? '$value as NSString?' : '$value as NSString',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts [value] of [type] to a return value that the hybrid transport
/// passes directly.
String _swiftToHybridReturn(String value, TypeDeclaration type, String codec) {
  if (type.isEnum) {
    return type.isNullable
        ? '$value.map { NSNumber(value: Int64(\$0.rawValue)) }'
        : 'NSNumber(value: Int64($value.rawValue))';
  }
  if (_isSwiftTypedData(type)) {
    return type.isNullable ? '$value.map { $codec.data(\$0) }' : '$codec.data($value)';
  }
  return switch (type.baseName) {
    'bool' ||
    'int' ||
    'double' => type.isNullable ? '$value.map { NSNumber(value: \$0) }' : 'NSNumber(value: $value)',
    'String' => type.isNullable ? '$value as NSString?' : '$value as NSString',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// Converts [value], a return value of [type] passed directly by the hybrid
/// transport, to the type the API uses.
String _hybridSwiftReturnToSwift(String value, TypeDeclaration type, String codec) {
  final unwrap = type.isNullable ? '?' : '!';
  if (type.isEnum) {
    return type.isNullable
        ? '$value.map { ${type.baseName}(rawValue: \$0.intValue)! }'
        : '${type.baseName}(rawValue: $value!.intValue)!';
  }
  if (_isSwiftTypedData(type)) {
    final String element = _swiftTypedDataElement(type.baseName);
    return type.isNullable
        ? '$value.map { $codec.typedData(\$0, as: $element.self) }'
        : '$codec.typedData($value!, as: $element.self)';
  }
  return switch (type.baseName) {
    'bool' => '$value$unwrap.boolValue',
    'int' => '$value$unwrap.int64Value',
    'double' => '$value$unwrap.doubleValue',
    'String' => type.isNullable ? '$value as String?' : '$value! as String',
    _ => throw ArgumentError.value(type.baseName),
  };
}

/// The parameter list of a hybrid transport entry point for a method with
/// [parameters], ending with an error parameter labeled [errorLabel] of type
/// [errorType].
String _hybridSwiftEntryPointParameters(
  List<Parameter> parameters, {
  required String errorLabel,
  required String errorType,
}) {
  return <String>[
    for (final Parameter parameter in parameters)
      if (isNativeInteropDirectType(parameter.type))
        '${parameter.name} ${_hybridSwiftParameterName(parameter)}: ${_hybridSwiftDirectParameterType(parameter.type)}',
    if (nativeInteropEncodedParameters(parameters).isNotEmpty)
      '$nativeInteropArgsParameterName: NSData',
    '$errorLabel: $errorType',
  ].join(', ');
}

/// Whether [type] is or contains a non-nullable `List<int>` or `List<double>`,
/// which Swift represents with the same array type as `Int64List` or
/// `Float64List`.
bool _hasAmbiguousSwiftListType(TypeDeclaration type) {
  if (type.baseName == 'List' && type.typeArguments.length == 1) {
    final TypeDeclaration element = type.typeArguments.first;
    if (!element.isNullable && (element.baseName == 'int' || element.baseName == 'double')) {
      return true;
    }
  }
  return (type.baseName == 'List' || type.baseName == 'Map') &&
      type.typeArguments.any(_hasAmbiguousSwiftListType);
}

/// The statement that writes [value] of the declared [type] with the hybrid
/// transport's writer, using the type tags defined by [codec].
///
/// Lists, maps and typed data are written by their declared types, because
/// Swift represents `Int64List` and a `List<int>` with the same type.
String _swiftInteropWrite(String value, TypeDeclaration type, String codec, {String writer = ''}) {
  final prefix = writer.isEmpty ? '' : '$writer.';
  if (_isSwiftTypedData(type)) {
    final (String tag, int alignment) = switch (type.baseName) {
      'Uint8List' => ('typeUint8List', 1),
      'Int32List' => ('typeInt32List', 4),
      'Int64List' => ('typeInt64List', 8),
      'Float64List' => ('typeFloat64List', 8),
      'Float32List' => ('typeFloat32List', 4),
      _ => throw ArgumentError.value(type.baseName),
    };
    return '${prefix}writeTypedData($codec.$tag, $value, alignment: $alignment)';
  }
  if (type.baseName == 'List') {
    if (type.typeArguments.length == 1 && _hasAmbiguousSwiftListType(type.typeArguments.first)) {
      return '${prefix}writeList($value) { ${_swiftInteropWrite(r'$1', type.typeArguments.first, codec, writer: r'$0')} }';
    }
    return '${prefix}writeList($value)';
  }
  if (type.baseName == 'Map') {
    if (type.typeArguments.length == 2 &&
        (_hasAmbiguousSwiftListType(type.typeArguments[0]) ||
            _hasAmbiguousSwiftListType(type.typeArguments[1]))) {
      return '${prefix}writeMap($value) { '
          '${_swiftInteropWrite(r'$1', type.typeArguments[0], codec, writer: r'$0')}; '
          '${_swiftInteropWrite(r'$2', type.typeArguments[1], codec, writer: r'$0')} }';
    }
    return '${prefix}writeMap($value)';
  }
  return '${prefix}writeValue($value)';
}

/// The expression that reads a value of the declared [type] with the hybrid
/// transport's reader.
String _swiftInteropRead(TypeDeclaration type, {String reader = ''}) {
  final prefix = reader.isEmpty ? '' : '$reader.';
  if (type.baseName == 'Object') {
    return type.isNullable ? '${prefix}readValue()' : '${prefix}readValue()!';
  }
  return '${prefix}read(${_nullSafeSwiftTypeForDartType(type, ffiTypedData: true)}.self)';
}

/// The expression that encodes [value] of the declared [type] into a buffer,
/// or `nil` if [value] is `nil`.
String _swiftInteropEncode(String value, TypeDeclaration type, String codec) {
  if (type.baseName != 'List' && type.baseName != 'Map') {
    return '$codec.encodeOrNil($value)';
  }
  final encode = '$codec.encode { ${_swiftInteropWrite(value, type, codec, writer: r'$0')} }';
  return type.isNullable ? '$value == nil ? nil : $encode' : encode;
}

/// The internal name of [parameter] in hybrid transport entry points.
String _hybridSwiftParameterName(Parameter parameter) => '${parameter.name}Arg';

/// The arguments of a call to a hybrid transport entry point, where
/// [directValue] converts each directly passed parameter, [encodedArgs] is
/// the buffer of all other parameters, and [error] is the error argument.
String _hybridSwiftEntryPointArguments(
  List<Parameter> parameters, {
  required String Function(int index, Parameter parameter) directValue,
  required String? encodedArgs,
  required String errorLabel,
  required String error,
}) {
  return <String>[
    for (final (int index, Parameter parameter) in parameters.indexed)
      if (isNativeInteropDirectType(parameter.type))
        '${parameter.name}: ${directValue(index, parameter)}',
    if (encodedArgs != null) '$nativeInteropArgsParameterName: $encodedArgs',
    '$errorLabel: $error',
  ].join(', ');
}

/// The return type suffix of a hybrid transport entry point for [returnType],
/// including the leading ` -> `, or an empty string for `void`.
String _hybridSwiftEntryPointReturnType(TypeDeclaration returnType) {
  if (returnType.isVoid) {
    return '';
  }
  return ' -> ${nativeInteropReturnsBuffer(returnType) ? 'NSData?' : _hybridSwiftDirectReturnType(returnType)}';
}
