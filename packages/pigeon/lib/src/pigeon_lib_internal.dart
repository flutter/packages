// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart' as dart_ast;
import 'package:analyzer/dart/ast/syntactic_entity.dart' as dart_ast_syntactic_entity;
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart' as dart_ast_visitor;
import 'package:collection/collection.dart' as collection;
import 'package:path/path.dart' as path;
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart' as yaml;

import 'ast.dart';
import 'ast_generator.dart';
import 'cpp/cpp_generator.dart';
import 'dart/dart_generator.dart';
import 'generator_tools.dart';
import 'gobject/gobject_generator.dart';
import 'java/java_generator.dart';
import 'kotlin/jnigen_config_generator.dart';
import 'kotlin/kotlin_generator.dart';
import 'objc/objc_generator.dart';
import 'pigeon_lib.dart';
import 'swift/ffigen_config_generator.dart';
import 'swift/swift_generator.dart';

/// Options used when running the code generator.
class InternalPigeonOptions {
  /// Creates a instance of InternalPigeonOptions
  const InternalPigeonOptions({
    required this.input,
    required this.appDirectory,
    this.configDirectory,
    required this.objcOptions,
    required this.javaOptions,
    required this.swiftOptions,
    required this.kotlinOptions,
    required this.cppOptions,
    required this.gobjectOptions,
    required this.dartOptions,
    this.copyrightHeader,
    this.astOut,
    this.debugGenerators,
    this.basePath,
    required this.dartPackageName,
  });

  InternalPigeonOptions._fromPigeonOptionsWithHeader(
    PigeonOptions options,
    Iterable<String>? copyrightHeader,
  ) : input = options.input,
      appDirectory = (options.basePath != null && options.basePath!.isNotEmpty)
          ? (options.appDirectory != null
                ? path.posix.join(options.basePath!, options.appDirectory)
                : options.basePath)
          : options.appDirectory,
      configDirectory = (options.basePath != null && options.basePath!.isNotEmpty)
          ? (options.configDirectory != null
                ? path.posix.join(options.basePath!, options.configDirectory)
                : options.basePath)
          : options.configDirectory,
      objcOptions = (options.objcHeaderOut == null || options.objcSourceOut == null)
          ? null
          : InternalObjcOptions.fromObjcOptions(
              options.objcOptions ?? const ObjcOptions(),
              objcHeaderOut: options.objcHeaderOut!,
              objcSourceOut: options.objcSourceOut!,
              fileSpecificClassNameComponent:
                  options.objcOptions?.fileSpecificClassNameComponent ??
                  options.fileSpecificClassNameComponent ??
                  deduceClassNameComponent(options.objcSourceOut),
              copyrightHeader: copyrightHeader,
            ),
      javaOptions = options.javaOut == null
          ? null
          : InternalJavaOptions.fromJavaOptions(
              options.javaOptions ?? const JavaOptions(),
              javaOut: options.javaOut!,
              copyrightHeader: copyrightHeader,
            ),
      swiftOptions = (options.swiftOutPaths == null || options.swiftOutPaths!.isEmpty)
          ? null
          : InternalSwiftOptions.fromSwiftOptions(
              options.swiftOptions ?? const SwiftOptions(),
              swiftOuts: options.swiftOutPaths,
              copyrightHeader: copyrightHeader,
              fileSpecificClassNameComponent:
                  options.swiftOptions?.fileSpecificClassNameComponent ??
                  options.fileSpecificClassNameComponent,
              nativeInteropTransport:
                  // ignore: invalid_use_of_visible_for_testing_member
                  options.nativeInteropTransport ?? NativeInteropTransport.hybrid,
            ),
      kotlinOptions = options.kotlinOut == null
          ? null
          : InternalKotlinOptions.fromKotlinOptions(
              options.kotlinOptions ?? const KotlinOptions(),
              kotlinOut: options.kotlinOut!,
              copyrightHeader: copyrightHeader,
              fileSpecificClassNameComponent:
                  options.kotlinOptions?.fileSpecificClassNameComponent ??
                  options.fileSpecificClassNameComponent,
              nativeInteropTransport:
                  // ignore: invalid_use_of_visible_for_testing_member
                  options.nativeInteropTransport ?? NativeInteropTransport.hybrid,
            ),
      cppOptions = (options.cppHeaderOut == null || options.cppSourceOut == null)
          ? null
          : InternalCppOptions.fromCppOptions(
              options.cppOptions ?? const CppOptions(),
              cppHeaderOut: options.cppHeaderOut!,
              cppSourceOut: options.cppSourceOut!,
              copyrightHeader: copyrightHeader,
            ),
      gobjectOptions = options.gobjectHeaderOut == null || options.gobjectSourceOut == null
          ? null
          : InternalGObjectOptions.fromGObjectOptions(
              options.gobjectOptions ?? const GObjectOptions(),
              gobjectHeaderOut: options.gobjectHeaderOut!,
              gobjectSourceOut: options.gobjectSourceOut!,
              copyrightHeader: copyrightHeader,
            ),
      dartOptions = (options.dartOut == null && options.dartOptions?.sourceOutPath == null)
          ? null
          : InternalDartOptions.fromDartOptions(
              options.dartOptions ?? DartOptions(ignoreLints: options.ignoreLints),
              dartOut: options.dartOut,
              testOut: options.dartTestOut,
              copyrightHeader: copyrightHeader,
              useJni: options.kotlinOptions?.useJni ?? false,
              useFfi: options.swiftOptions?.useFfi ?? false,
              ffiErrorClassName: options.swiftOptions?.errorClassName ?? 'PigeonError',
              jniErrorClassName: options.kotlinOptions?.errorClassName ?? 'FlutterError',
              fileSpecificClassNameComponent: _dartNativeInteropClassNameComponent(options),
              jniFileSpecificClassNameComponent: _dartJniClassNameComponent(options),
              nativeInteropTransport:
                  // ignore: invalid_use_of_visible_for_testing_member
                  options.nativeInteropTransport ?? NativeInteropTransport.hybrid,
            ),
      copyrightHeader = options.copyrightHeader != null
          ? _lineReader(path.posix.join(options.basePath ?? '', options.copyrightHeader))
          : null,
      astOut = options.astOut,
      debugGenerators = options.debugGenerators,
      basePath = options.basePath,
      dartPackageName = options.getPackageName();

  /// Creates a instance of InternalPigeonOptions from PigeonOptions.
  static InternalPigeonOptions fromPigeonOptions(PigeonOptions options) {
    final Iterable<String>? copyrightHeader = options.copyrightHeader != null
        ? _lineReader(path.posix.join(options.basePath ?? '', options.copyrightHeader))
        : null;

    return InternalPigeonOptions._fromPigeonOptionsWithHeader(options, copyrightHeader);
  }

  /// Path to the file which will be processed.
  final String? input;

  /// Path to the app directory.
  final String? appDirectory;

  /// The directory where generated configuration files for native interop tooling (such as JNIgen and FFIgen) will be written.
  final String? configDirectory;

  /// Options that control how Dart will be generated.
  final InternalDartOptions? dartOptions;

  /// Options that control how Objective-C will be generated.
  final InternalObjcOptions? objcOptions;

  /// Options that control how Java will be generated.
  final InternalJavaOptions? javaOptions;

  /// Options that control how Swift will be generated.
  final InternalSwiftOptions? swiftOptions;

  /// Options that control how Kotlin will be generated.
  final InternalKotlinOptions? kotlinOptions;

  /// Options that control how C++ will be generated.
  final InternalCppOptions? cppOptions;

  /// Options that control how GObject source will be generated.
  final InternalGObjectOptions? gobjectOptions;

  /// Path to a copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// Path to AST debugging output.
  final String? astOut;

  /// True means print out line number of generators in comments at newlines.
  final bool? debugGenerators;

  /// A base path to be prepended to all provided output paths.
  final String? basePath;

  /// The name of the package the pigeon files will be used in.
  final String dartPackageName;
}

Iterable<String> _lineReader(String path) sync* {
  final String contents = File(path).readAsStringSync();
  const lineSplitter = LineSplitter();
  final List<String> lines = lineSplitter.convert(contents);
  for (final line in lines) {
    yield line;
  }
}

/// The class name component that the Dart generator uses to reference the
/// per-file helper classes declared by the native interop generators.
///
/// This must match the derivation in `InternalSwiftOptions.fromSwiftOptions`
/// and `InternalKotlinOptions.fromKotlinOptions`, including the precedence of
/// the language-specific option and the conversion to UpperCamelCase.
String? _dartNativeInteropClassNameComponent(PigeonOptions options) {
  final String? component;
  if (options.swiftOptions?.useFfi ?? false) {
    component =
        options.swiftOptions?.fileSpecificClassNameComponent ??
        options.fileSpecificClassNameComponent ??
        deduceClassNameComponent(options.swiftOutPaths?.firstOrNull);
  } else if (options.kotlinOptions?.useJni ?? false) {
    component =
        options.kotlinOptions?.fileSpecificClassNameComponent ??
        options.fileSpecificClassNameComponent ??
        deduceClassNameComponent(options.kotlinOut);
  } else {
    component = options.fileSpecificClassNameComponent;
  }
  return component == null ? null : toUpperCamelCase(component);
}

String? _dartJniClassNameComponent(PigeonOptions options) {
  if (!(options.kotlinOptions?.useJni ?? false)) {
    return null;
  }
  final String component =
      options.kotlinOptions?.fileSpecificClassNameComponent ??
      options.fileSpecificClassNameComponent ??
      deduceClassNameComponent(options.kotlinOut);
  return toUpperCamelCase(component);
}

File _getFile(String output, {String basePath = ''}) {
  final file = File(path.posix.join(basePath, output));
  file.createSync(recursive: true);
  return file;
}

IOSink? _openSink(String? output, {String basePath = ''}) {
  if (output == null) {
    return null;
  }
  if (output == 'stdout') {
    return stdout;
  }
  return _getFile(output, basePath: basePath).openWrite();
}

void _writeToOutput(String output, String content, {String basePath = ''}) {
  if (output == 'stdout') {
    stdout.write(content);
  } else {
    _getFile(output, basePath: basePath).writeAsStringSync(content);
  }
}

/// An adapter that will call a generator to write code to a sink
/// based on the contents of [InternalPigeonOptions].
abstract class GeneratorAdapter {
  /// A list of file types the generator should create.
  List<FileType> get fileTypeList;

  /// Returns an [IOSink] instance to be written to
  /// if the [GeneratorAdapter] should generate.
  ///
  /// If it returns `null`, the [GeneratorAdapter] will be skipped.
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType fileType);

  /// Write the generated code described in [root] to [sink] using the [options].
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType);

  /// Generates errors that would only be appropriate for this [GeneratorAdapter].
  ///
  /// For example, if a certain feature isn't implemented in a [GeneratorAdapter] yet.
  List<Error> validate(InternalPigeonOptions options, Root root);
}

void _errorOnStreamMethod(List<Error> errors, String generator, Root root) {
  for (final Api api in root.apis) {
    for (final Method method in api.methods) {
      if (method.isStream) {
        errors.add(
          Error(
            message:
                '$generator does not support Stream return types (in method "${method.name}" in API "${api.name}")',
          ),
        );
      }
    }
  }
}

void _errorOnSealedClass(List<Error> errors, String generator, Root root) {
  if (root.classes.any((Class element) => element.isSealed)) {
    errors.add(Error(message: '$generator does not support sealed classes'));
  }
}

void _errorOnInheritedClass(List<Error> errors, String generator, Root root) {
  if (root.classes.any((Class element) => element.superClass != null)) {
    errors.add(Error(message: '$generator does not support inheritance in classes'));
  }
}

void _errorOnTaskQueueInNativeInterop(List<Error> errors, String generator, Root root) {
  for (final Api api in root.apis) {
    for (final Method method in api.methods) {
      if (method.taskQueueType != TaskQueueType.serial) {
        errors.add(
          Error(
            message:
                '$generator does not support TaskQueue because native interop calls bypass Flutter Engine message queues and run directly on the caller\'s thread (in method "${method.name}" in API "${api.name}").',
          ),
        );
      }
    }
  }
}

void _errorOnJniPropertyCollisions(List<Error> errors, Root root) {
  for (final Api api in root.apis) {
    final Set<String> methodNames = api.methods.map((Method m) => m.name).toSet();
    for (final Method method in api.methods) {
      final bool isGetter =
          !method.isAsynchronous &&
          !method.isStream &&
          method.parameters.isEmpty &&
          !method.returnType.isVoid &&
          RegExp(r'^get[A-Z]').hasMatch(method.name);
      final bool isSetter =
          !method.isAsynchronous &&
          method.parameters.length == 1 &&
          method.returnType.isVoid &&
          RegExp(r'^set[A-Z]').hasMatch(method.name);
      if (isGetter || isSetter) {
        final propertyName = '${method.name[3].toLowerCase()}${method.name.substring(4)}';
        if (methodNames.contains(propertyName)) {
          errors.add(
            Error(
              message:
                  'Method "${method.name}" in API "${api.name}" collides with method "$propertyName" under JNI generation because JavaBean property naming maps "${method.name}" to "$propertyName".',
            ),
          );
        }
      }
    }
  }
}

/// Names that Swift FFI data class fields can't use.
///
/// FFI bridge classes subclass `NSObject`, so a field with one of these names
/// either fails to compile in Swift, because it conflicts with an `NSObject`
/// member, or is renamed by FFIgen, because it conflicts with a member of the
/// Dart `NSObject` bindings.
const Set<String> _swiftFfiReservedFieldNames = <String>{
  // Swift compile errors.
  'attributeKeys',
  'autoContentAccessingProxy',
  'autorelease',
  'classCode',
  'classDescription',
  'classForArchiver',
  'classForCoder',
  'classForKeyedArchiver',
  'classForPortCoder',
  'className',
  'copy',
  'dealloc',
  'debugDescription',
  'description',
  'finalize',
  'hash',
  'hashValue',
  'isProxy',
  'mutableCopy',
  'objectSpecifier',
  'observationInfo',
  'release',
  'retain',
  'retainCount',
  'scriptingProperties',
  'superclass',
  'toManyRelationshipKeys',
  'toOneRelationshipKeys',
  'zone',
  // FFIgen renames.
  'alloc',
  'allocWithZone',
  'conformsToProtocol',
  'copyWithZone',
  'doesNotRecognizeSelector',
  'forwardInvocation',
  'forwardingTargetForSelector',
  'initialize',
  'instanceMethodForSelector',
  'instanceMethodSignatureForSelector',
  'instancesRespondToSelector',
  'isA',
  'isEqual',
  'isKindOfClass',
  'isMemberOfClass',
  'isSubclassOfClass',
  'load',
  'methodSignatureForSelector',
  'mutableCopyWithZone',
  'performSelector',
  'ref',
  'resolveClassMethod',
  'resolveInstanceMethod',
};

const String _moveToNonFfiFileSuggestion =
    "Move them to a separate pigeon file that doesn't use Swift FFI (`SwiftOptions.useFfi` or `--swift_use_ffi`).";

void _errorOnSwiftFfiUnsupportedFeatures(
  List<Error> errors,
  InternalSwiftOptions swiftOptions,
  Root root,
) {
  for (final Api api in root.apis) {
    if (api is AstProxyApi) {
      errors.add(
        Error(
          message:
              'Swift FFI does not support ProxyApis yet (in API "${api.name}"). $_moveToNonFfiFileSuggestion',
        ),
      );
    } else if (api is AstHostApi) {
      for (final Method method in api.methods) {
        if (method.parameters.any((Parameter parameter) => parameter.name == 'wrappedError')) {
          errors.add(
            Error(
              message:
                  'Parameter "wrappedError" in method "${method.name}" in API "${api.name}" conflicts with the error parameter that Swift FFI adds to host API methods. Rename the parameter.',
            ),
          );
        }
        if (method.isAsynchronous &&
            method.parameters.any((Parameter parameter) => parameter.name == 'completionHandler')) {
          errors.add(
            Error(
              message:
                  'Parameter "completionHandler" in asynchronous method "${method.name}" in API "${api.name}" conflicts with the completion handler parameter that Swift FFI adds to asynchronous host API methods. Rename the parameter.',
            ),
          );
        }
        if (method.isStream) {
          for (final reserved in const <String>['pigeonOnData', 'pigeonOnError', 'pigeonOnDone']) {
            if (method.parameters.any((Parameter parameter) => parameter.name == reserved)) {
              errors.add(
                Error(
                  message:
                      'Parameter "$reserved" in streaming method "${method.name}" in API "${api.name}" conflicts with a callback parameter that Swift FFI adds to streaming host API methods. Rename the parameter.',
                ),
              );
            }
          }
        }
      }
    }
  }
  for (final Class classDefinition in root.classes) {
    for (final NamedType field in classDefinition.fields) {
      // `description` has its own error for all Swift generation.
      if (field.name != 'description' && _swiftFfiReservedFieldNames.contains(field.name)) {
        errors.add(
          Error(
            message:
                'Field "${field.name}" is not allowed in class "${classDefinition.name}" with Swift FFI because it conflicts with a member of NSObject, which FFI bridge classes extend. Rename the field.',
          ),
        );
      }
    }
  }
  if (!swiftOptions.includeErrorClass) {
    errors.add(
      Error(
        message:
            'Swift FFI requires `includeErrorClass: true`, because the FFI bindings are generated from this file alone, so the error class "${swiftOptions.errorClassName ?? 'PigeonError'}" must be declared in it. To use Swift FFI in more than one pigeon file in the same module, give each file a different `errorClassName` instead.',
      ),
    );
  }
}

const String _moveToNonJniFileSuggestion =
    "Move them to a separate pigeon file that doesn't use Kotlin JNI (`KotlinOptions.useJni` or `--kotlin_use_jni`).";

void _errorOnKotlinJniUnsupportedFeatures(List<Error> errors, Root root) {
  for (final Api api in root.apis) {
    if (api is AstProxyApi) {
      errors.add(
        Error(
          message:
              'Kotlin JNI does not support ProxyApis yet (in API "${api.name}"). $_moveToNonJniFileSuggestion',
        ),
      );
    } else if (api is AstHostApi) {
      for (final Method method in api.methods) {
        if (method.isStream &&
            method.parameters.any((Parameter parameter) => parameter.name == 'pigeonCallback')) {
          errors.add(
            Error(
              message:
                  'Parameter "pigeonCallback" in streaming method "${method.name}" in API "${api.name}" conflicts with the callback parameter that Kotlin JNI adds to streaming host API methods. Rename the parameter.',
            ),
          );
        }
      }
    }
  }
}

/// A [GeneratorAdapter] that generates the AST.
class AstGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [AstGeneratorAdapter].
  const AstGeneratorAdapter();

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    generateAst(root, sink);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) =>
      _openSink(options.astOut, basePath: options.basePath ?? '');

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) => <Error>[];
}

/// A [GeneratorAdapter] that generates Dart source code.
class DartGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [DartGeneratorAdapter].
  const DartGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'Dart';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.dartOptions == null) {
      return;
    }

    const generator = DartGenerator();
    generator.generate(options.dartOptions!, root, sink, dartPackageName: options.dartPackageName);
    if (usesNativeInterop(options.dartOptions!) &&
        options.dartOptions!.dartOut != null &&
        options.dartOptions!.dartOut!.isNotEmpty &&
        options.dartOptions!.dartOut != 'stdout') {
      final buffer = StringBuffer();
      generator.generateNativeInterop(
        options.dartOptions!,
        root,
        buffer,
        dartPackageName: options.dartPackageName,
      );
      _writeToOutput(
        getNativeInteropDartPath(options.dartOptions!.dartOut!),
        buffer.toString(),
        basePath: options.basePath ?? '',
      );
    }
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) =>
      _openSink(options.dartOptions?.dartOut, basePath: options.basePath ?? '');

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final InternalDartOptions? dartOptions = options.dartOptions;
    if (dartOptions == null || !usesNativeInterop(dartOptions)) {
      return <Error>[];
    }
    final errors = <Error>[];
    if (dartOptions.dartOut != null &&
        (dartOptions.dartOut!.isEmpty || dartOptions.dartOut == 'stdout')) {
      errors.add(
        Error(
          message: 'Native interop requires a file path for dartOut (cannot be empty or "stdout").',
        ),
      );
    }
    errors.addAll(_errorOnNativeInteropReservedMethodNames(root));
    return errors;
  }
}

/// Returns errors for API methods whose names conflict with members of the
/// Dart classes that native interop generates for the API.
List<Error> _errorOnNativeInteropReservedMethodNames(Root root) {
  final errors = <Error>[];
  for (final Api api in root.apis) {
    final Set<String> reservedNames = switch (api) {
      AstHostApi() => const <String>{
        'createWithNativeInteropApi',
        'getInstance',
        'pigeonResolveInstance',
        'pigeonEngineKey',
        'pigeonEngineKeyOf',
      },
      AstFlutterApi() => const <String>{'implement'},
      _ => const <String>{},
    };
    for (final Method method in api.methods) {
      if (reservedNames.contains(method.name)) {
        errors.add(
          Error(
            message:
                'Method name "${method.name}" in API "${api.name}" conflicts with a member of the Dart code that native interop generates for the API. Rename the method.',
          ),
        );
      }
    }
  }
  return errors;
}

/// A [GeneratorAdapter] that generates Dart test source code.
class DartTestGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [DartTestGeneratorAdapter].
  const DartTestGeneratorAdapter();

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.dartOptions == null) {
      return;
    }
    const testGenerator = DartGenerator();
    // The test code needs the actual package name of the Dart output, even if
    // the package name has been overridden for other uses.
    final String outputPackageName =
        deducePackageName(options.dartOptions?.dartOut ?? '') ?? options.dartPackageName;
    testGenerator.generateTest(
      options.dartOptions!,
      root,
      sink,
      dartPackageName: options.dartPackageName,
      dartOutputPackageName: outputPackageName,
    );
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) {
    if (options.dartOptions?.testOut != null) {
      return _openSink(options.dartOptions?.testOut, basePath: options.basePath ?? '');
    }
    return null;
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) => <Error>[];
}

/// A [GeneratorAdapter] that generates Objective-C code.
class ObjcGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [ObjcGeneratorAdapter].
  const ObjcGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'Objective-C';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.header, FileType.source];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.objcOptions == null) {
      return;
    }
    final outputFileOptions = OutputFileOptions<InternalObjcOptions>(
      fileType: fileType,
      languageOptions: options.objcOptions!,
    );
    const generator = ObjcGenerator();
    generator.generate(outputFileOptions, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType fileType) {
    if (fileType == FileType.source) {
      return _openSink(options.objcOptions?.objcSourceOut, basePath: options.basePath ?? '');
    } else {
      return _openSink(options.objcOptions?.objcHeaderOut, basePath: options.basePath ?? '');
    }
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    _errorOnStreamMethod(errors, languageString, root);
    _errorOnSealedClass(errors, languageString, root);
    _errorOnInheritedClass(errors, languageString, root);
    return errors;
  }
}

/// A [GeneratorAdapter] that generates Java source code.
class JavaGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [JavaGeneratorAdapter].
  const JavaGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'Java';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.javaOptions == null) {
      return;
    }
    const generator = JavaGenerator();
    generator.generate(options.javaOptions!, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) =>
      _openSink(options.javaOptions?.javaOut, basePath: options.basePath ?? '');

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    _errorOnStreamMethod(errors, languageString, root);
    _errorOnSealedClass(errors, languageString, root);
    _errorOnInheritedClass(errors, languageString, root);
    return errors;
  }
}

/// A [GeneratorAdapter] that generates Swift source code.
class SwiftGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [SwiftGeneratorAdapter].
  const SwiftGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'Swift';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.swiftOptions == null) {
      return;
    }
    const generator = SwiftGenerator();
    final List<String> outputs = options.swiftOptions!.allSwiftOuts.toList();
    if (outputs.isEmpty) {
      generator.generate(
        options.swiftOptions!,
        root,
        sink,
        dartPackageName: options.dartPackageName,
      );
      return;
    }
    final buffer = StringBuffer();
    generator.generate(
      options.swiftOptions!,
      root,
      buffer,
      dartPackageName: options.dartPackageName,
    );
    final content = buffer.toString();
    // [sink] was opened for the first entry in [outputs] by [shouldGenerate],
    // so only the remaining output files need to be written here.
    sink.write(content);
    for (final String outputPath in outputs.skip(1)) {
      _writeToOutput(outputPath, content, basePath: options.basePath ?? '');
    }
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) =>
      _openSink(options.swiftOptions?.allSwiftOuts.firstOrNull, basePath: options.basePath ?? '');

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    for (final Class classDefinition in root.classes) {
      for (final NamedType field in classDefinition.fields) {
        if (field.name == 'description') {
          errors.add(
            Error(
              message:
                  'Field "description" is not allowed in class "${classDefinition.name}" because it conflicts with Swift\'s NSObject/CustomStringConvertible.description property.',
            ),
          );
        }
      }
    }
    if (options.swiftOptions?.useFfi ?? false) {
      _errorOnTaskQueueInNativeInterop(errors, 'Swift FFI', root);
      _errorOnSwiftFfiUnsupportedFeatures(errors, options.swiftOptions!, root);
    }
    return errors;
  }
}

/// Returns true when [out] is a non-empty file path (not `'stdout'`).
bool hasFileOutput(String? out) => out != null && out.isNotEmpty && out != 'stdout';

/// Resolves the output directory for generated FFIgen and JNIgen config scripts.
String resolveInteropConfigDir(String? languageConfigDir, InternalPigeonOptions options) {
  final String? targetDir = (languageConfigDir != null && languageConfigDir.isNotEmpty)
      ? languageConfigDir
      : options.configDirectory;
  final String basePath = options.basePath ?? '';
  if (basePath.isNotEmpty &&
      targetDir != null &&
      targetDir.isNotEmpty &&
      !isWithinOrEquals(basePath, targetDir)) {
    return path.join(basePath, targetDir);
  }
  return (targetDir != null && targetDir.isNotEmpty) ? targetDir : basePath;
}

/// A [GeneratorAdapter] that generates FFIgen config source code.
class FfigenConfigGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [FfigenConfigGeneratorAdapter].
  const FfigenConfigGeneratorAdapter();

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    final InternalSwiftOptions? swiftOptions = options.swiftOptions;
    final InternalDartOptions? dartOptions = options.dartOptions;
    if (swiftOptions == null || dartOptions == null || !hasFileOutput(dartOptions.dartOut)) {
      return;
    }
    final generator = FfigenConfigGenerator();

    final ffigenYamlOptions = InternalFfigenConfigOptions(
      dartOptions,
      swiftOptions,
      options.basePath,
      dartOptions.dartOut,
      options.swiftOptions?.appDirectory ?? options.appDirectory,
      configDirectory: options.swiftOptions?.configDirectory ?? options.configDirectory,
    );

    generator.generate(ffigenYamlOptions, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) {
    if (!(options.swiftOptions?.useFfi ?? false) ||
        !hasFileOutput(options.swiftOptions?.allSwiftOuts.firstOrNull) ||
        !hasFileOutput(options.dartOptions?.dartOut)) {
      return null;
    }
    return _openSink(
      getFfigenConfigPath('', options.input),
      basePath: resolveInteropConfigDir(options.swiftOptions?.configDirectory, options),
    );
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    if (!(options.swiftOptions?.useFfi ?? false)) {
      return <Error>[];
    }
    final errors = <Error>[];
    _errorOnTaskQueueInNativeInterop(errors, 'Swift FFI', root);
    errors.addAll(
      _validateDependencies(
        appDirectory: options.swiftOptions?.appDirectory ?? options.appDirectory,
        dartOutPath: options.dartOptions?.dartOut,
        basePath: options.basePath,
        apiName: 'Swift FFI',
        requiredDeps: const <String>['ffi', 'objective_c'],
        requiredDevDeps: const <String>['ffigen'],
      ),
    );
    return errors;
  }
}

/// A [GeneratorAdapter] that generates C++ source code.
class CppGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [CppGeneratorAdapter].
  const CppGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'C++';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.header, FileType.source];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.cppOptions == null) {
      return;
    }
    final outputFileOptions = OutputFileOptions<InternalCppOptions>(
      fileType: fileType,
      languageOptions: options.cppOptions!,
    );
    const generator = CppGenerator();
    generator.generate(outputFileOptions, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType fileType) {
    if (fileType == FileType.source) {
      return _openSink(options.cppOptions?.cppSourceOut, basePath: options.basePath ?? '');
    } else {
      return _openSink(options.cppOptions?.cppHeaderOut, basePath: options.basePath ?? '');
    }
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    _errorOnStreamMethod(errors, languageString, root);
    _errorOnSealedClass(errors, languageString, root);
    _errorOnInheritedClass(errors, languageString, root);
    return errors;
  }
}

/// A [GeneratorAdapter] that generates GObject source code.
class GObjectGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [GObjectGeneratorAdapter].
  const GObjectGeneratorAdapter();

  /// A string representing the name of the language being generated.
  static const String languageString = 'GObject';

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.header, FileType.source];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.gobjectOptions == null) {
      return;
    }
    final outputFileOptions = OutputFileOptions<InternalGObjectOptions>(
      fileType: fileType,
      languageOptions: options.gobjectOptions!,
    );
    const generator = GObjectGenerator();
    generator.generate(outputFileOptions, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType fileType) {
    if (fileType == FileType.source) {
      return _openSink(options.gobjectOptions?.gobjectSourceOut, basePath: options.basePath ?? '');
    } else {
      return _openSink(options.gobjectOptions?.gobjectHeaderOut, basePath: options.basePath ?? '');
    }
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    // TODO(tarrinneal): Remove once overflow class is added to gobject generator.
    // https://github.com/flutter/flutter/issues/152916
    if (root.classes.length + root.enums.length > totalCustomCodecKeysAllowed) {
      errors.add(
        Error(
          message:
              'GObject generator does not yet support more than $totalCustomCodecKeysAllowed custom types.',
        ),
      );
    }
    _errorOnStreamMethod(errors, languageString, root);
    _errorOnSealedClass(errors, languageString, root);
    _errorOnInheritedClass(errors, languageString, root);

    return errors;
  }
}

/// A [GeneratorAdapter] that generates Kotlin source code.
class KotlinGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [KotlinGeneratorAdapter].
  const KotlinGeneratorAdapter();

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.kotlinOptions == null) {
      return;
    }
    const generator = KotlinGenerator();
    generator.generate(
      options.kotlinOptions!,
      root,
      sink,
      dartPackageName: options.dartPackageName,
    );
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) =>
      _openSink(options.kotlinOptions?.kotlinOut, basePath: options.basePath ?? '');

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    final errors = <Error>[];
    if (options.kotlinOptions?.useJni ?? false) {
      _errorOnTaskQueueInNativeInterop(errors, 'Kotlin JNI', root);
      _errorOnJniPropertyCollisions(errors, root);
      _errorOnKotlinJniUnsupportedFeatures(errors, root);
    }
    return errors;
  }
}

/// A [GeneratorAdapter] that generates JNIgen config source code.
class JnigenConfigGeneratorAdapter implements GeneratorAdapter {
  /// Constructor for [JnigenConfigGeneratorAdapter].
  const JnigenConfigGeneratorAdapter();

  @override
  List<FileType> get fileTypeList => const <FileType>[FileType.na];

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {
    if (options.kotlinOptions == null || !hasFileOutput(options.dartOptions?.dartOut)) {
      return;
    }
    final generator = JnigenConfigGenerator();
    final jnigenYamlOptions = InternalJnigenConfigOptions(
      options.dartOptions!,
      options.kotlinOptions!,
      options.basePath,
      options.kotlinOptions?.appDirectory ?? options.appDirectory,
      configDirectory: options.kotlinOptions?.configDirectory ?? options.configDirectory,
    );

    generator.generate(jnigenYamlOptions, root, sink, dartPackageName: options.dartPackageName);
  }

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) {
    if (!hasFileOutput(options.kotlinOptions?.kotlinOut) ||
        !(options.kotlinOptions?.useJni ?? false) ||
        !hasFileOutput(options.dartOptions?.dartOut)) {
      return null;
    }
    return _openSink(
      getJnigenConfigPath('', options.input),
      basePath: resolveInteropConfigDir(options.kotlinOptions?.configDirectory, options),
    );
  }

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    if (!(options.kotlinOptions?.useJni ?? false)) {
      return <Error>[];
    }
    final errors = <Error>[];
    _errorOnTaskQueueInNativeInterop(errors, 'Kotlin JNI', root);
    _errorOnJniPropertyCollisions(errors, root);
    errors.addAll(
      _validateDependencies(
        appDirectory: options.kotlinOptions?.appDirectory ?? options.appDirectory,
        dartOutPath: options.dartOptions?.dartOut,
        basePath: options.basePath,
        apiName: 'Kotlin JNI',
        requiredDeps: const <String>['jni'],
        requiredDevDeps: const <String>['jnigen'],
      ),
    );
    return errors;
  }
}

dart_ast.Annotation? _findMetadata(dart_ast.NodeList<dart_ast.Annotation> metadata, String query) {
  final Iterable<dart_ast.Annotation> annotations = metadata.where(
    (dart_ast.Annotation element) => element.name.name == query,
  );
  return annotations.isEmpty ? null : annotations.first;
}

bool _hasMetadata(dart_ast.NodeList<dart_ast.Annotation> metadata, String query) {
  return _findMetadata(metadata, query) != null;
}

extension _ObjectAs on Object {
  /// A convenience for chaining calls with casts.
  T? asNullable<T>() => this as T?;
}

List<Error> _validateAst(Root root, String source) {
  final result = <Error>[];
  final List<String> customClasses = root.classes.map((Class x) => x.name).toList();
  final Iterable<String> customEnums = root.enums.map((Enum x) => x.name);
  for (final Enum enumDefinition in root.enums) {
    final String? matchingPrefix = _findMatchingPrefixOrNull(
      enumDefinition.name,
      prefixes: disallowedPrefixes,
    );
    if (matchingPrefix != null) {
      result.add(
        Error(
          message:
              'Enum name must not begin with "$matchingPrefix" in enum "${enumDefinition.name}"',
        ),
      );
    }
    for (final EnumMember enumMember in enumDefinition.members) {
      final String? matchingPrefix = _findMatchingPrefixOrNull(
        enumMember.name,
        prefixes: disallowedPrefixes,
      );
      if (matchingPrefix != null) {
        result.add(
          Error(
            message:
                'Enum member name must not begin with "$matchingPrefix" in enum member "${enumMember.name}" of enum "${enumDefinition.name}"',
          ),
        );
      }
    }
  }
  for (final Class classDefinition in root.classes) {
    final String? matchingPrefix = _findMatchingPrefixOrNull(
      classDefinition.name,
      prefixes: disallowedPrefixes,
    );
    if (matchingPrefix != null) {
      result.add(
        Error(
          message:
              'Class name must not begin with "$matchingPrefix" in class "${classDefinition.name}"',
        ),
      );
    }
    for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
      final String? matchingPrefix = _findMatchingPrefixOrNull(
        field.name,
        prefixes: disallowedPrefixes,
      );
      if (matchingPrefix != null) {
        result.add(
          Error(
            message:
                'Class field name must not begin with "$matchingPrefix" in field "${field.name}" of class "${classDefinition.name}"',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      }
      if (!(validTypes.contains(field.type.baseName) ||
          customClasses.contains(field.type.baseName) ||
          customEnums.contains(field.type.baseName))) {
        result.add(
          Error(
            message:
                'Unsupported datatype:"${field.type.baseName}" in class "${classDefinition.name}".',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      }
      if (classDefinition.isSealed) {
        if (classDefinition.fields.isNotEmpty) {
          result.add(
            Error(
              message: 'Sealed class: "${classDefinition.name}" must not contain fields.',
              lineNumber: _calculateLineNumberNullable(source, field.offset),
            ),
          );
        }
      }
      if (classDefinition.superClass != null) {
        if (!classDefinition.superClass!.isSealed) {
          result.add(
            Error(
              message: 'Child class: "${classDefinition.name}" must extend a sealed class.',
              lineNumber: _calculateLineNumberNullable(source, field.offset),
            ),
          );
        }
      }
    }
  }

  for (final Api api in root.apis) {
    final String? matchingPrefix = _findMatchingPrefixOrNull(
      api.name,
      prefixes: disallowedPrefixes,
    );
    if (matchingPrefix != null) {
      result.add(
        Error(message: 'API name must not begin with "$matchingPrefix" in API "${api.name}"'),
      );
    }
    if (api is AstProxyApi) {
      result.addAll(
        _validateProxyApi(
          api,
          source,
          customClasses: customClasses.toSet(),
          proxyApis: root.apis.whereType<AstProxyApi>().toSet(),
        ),
      );
    }
    for (final Method method in api.methods) {
      final String? matchingPrefix = _findMatchingPrefixOrNull(
        method.name,
        prefixes: disallowedPrefixes,
      );
      if (matchingPrefix != null) {
        result.add(
          Error(
            message:
                'Method name must not begin with "$matchingPrefix" in method "${method.name}" in API: "${api.name}"',
            lineNumber: _calculateLineNumberNullable(source, method.offset),
          ),
        );
      }
      if (method.isStream) {
        if (api is AstFlutterApi) {
          result.add(
            Error(
              message:
                  'Stream return types are not supported in @FlutterApi yet, in method "${method.name}" in API: "${api.name}"',
              lineNumber: _calculateLineNumberNullable(source, method.offset),
            ),
          );
        } else if (api is AstProxyApi) {
          result.add(
            Error(
              message:
                  'Stream return types are not supported in @ProxyApi, in method "${method.name}" in API: "${api.name}"',
              lineNumber: _calculateLineNumberNullable(source, method.offset),
            ),
          );
        }
        if (method.isAsynchronousCallback &&
            method.parameters.any((Parameter p) => p.name == 'sink')) {
          result.add(
            Error(
              message:
                  'Parameter "sink" in @asyncCallback stream method "${method.name}" in API: "${api.name}" conflicts with the generated event sink parameter. Rename the parameter.',
              lineNumber: _calculateLineNumberNullable(source, method.offset),
            ),
          );
        }
      }
      for (final Parameter param in method.parameters) {
        if (param.type.baseName.isEmpty) {
          result.add(
            Error(
              message:
                  'Parameters must specify their type in method "${method.name}" in API: "${api.name}"',
              lineNumber: _calculateLineNumberNullable(source, param.offset),
            ),
          );
        } else {
          final String? matchingPrefix = _findMatchingPrefixOrNull(
            param.name,
            prefixes: disallowedPrefixes,
          );
          if (matchingPrefix != null) {
            result.add(
              Error(
                message:
                    'Parameter name must not begin with "$matchingPrefix" in method "${method.name}" in API: "${api.name}"',
                lineNumber: _calculateLineNumberNullable(source, param.offset),
              ),
            );
          }
        }
        if (api is AstFlutterApi) {
          if (!param.isPositional) {
            result.add(
              Error(
                message:
                    'FlutterApi method parameters must be positional, in method "${method.name}" in API: "${api.name}"',
                lineNumber: _calculateLineNumberNullable(source, param.offset),
              ),
            );
          } else if (param.isOptional) {
            result.add(
              Error(
                message:
                    'FlutterApi method parameters must not be optional, in method "${method.name}" in API: "${api.name}"',
                lineNumber: _calculateLineNumberNullable(source, param.offset),
              ),
            );
          }
        }
      }
      if (method.objcSelector.isNotEmpty) {
        if (':'.allMatches(method.objcSelector).length != method.parameters.length) {
          result.add(
            Error(
              message: 'Invalid selector, expected ${method.parameters.length} parameters.',
              lineNumber: _calculateLineNumberNullable(source, method.offset),
            ),
          );
        }
      }
      if (method.swiftFunction.isNotEmpty) {
        final signatureRegex = RegExp('\\w+ *\\((\\w+:){${method.parameters.length}}\\)');
        if (!signatureRegex.hasMatch(method.swiftFunction)) {
          result.add(
            Error(
              message:
                  'Invalid function signature, expected ${method.parameters.length} parameters.',
              lineNumber: _calculateLineNumberNullable(source, method.offset),
            ),
          );
        }
      }
      if (method.taskQueueType != TaskQueueType.serial && method.location == ApiLocation.flutter) {
        result.add(
          Error(
            message: 'Unsupported TaskQueue specification on ${method.name}',
            lineNumber: _calculateLineNumberNullable(source, method.offset),
          ),
        );
      }
    }
  }

  return result;
}

List<Error> _validateProxyApi(
  AstProxyApi api,
  String source, {
  required Set<String> customClasses,
  required Set<AstProxyApi> proxyApis,
}) {
  final result = <Error>[];

  bool isDataClass(NamedType type) => customClasses.contains(type.type.baseName);
  bool isProxyApi(NamedType type) =>
      proxyApis.any((AstProxyApi api) => api.name == type.type.baseName);
  Error unsupportedDataClassError(NamedType type) {
    return Error(
      message: 'ProxyApis do not support data classes: ${type.type.baseName}.',
      lineNumber: _calculateLineNumberNullable(source, type.offset),
    );
  }

  AstProxyApi? directSuperClass;

  // Validate direct super class is annotated with @ProxyApi
  if (api.superClass != null) {
    directSuperClass = proxyApis.firstWhereOrNull(
      (AstProxyApi proxyApi) => proxyApi.name == api.superClass?.baseName,
    );
    if (directSuperClass == null) {
      result.add(
        Error(
          message:
              'Super class of ${api.name} is not annotated with @ProxyApi: '
              '${api.superClass?.baseName}',
        ),
      );
    }
  }

  // Validate that the api does not inherit an unattached field from its super class.
  if (directSuperClass != null && directSuperClass.unattachedFields.isNotEmpty) {
    result.add(
      Error(
        message:
            'Unattached fields can not be inherited. Unattached field found for parent class: ${directSuperClass.unattachedFields.first.name}',
        lineNumber: _calculateLineNumberNullable(
          source,
          directSuperClass.unattachedFields.first.offset,
        ),
      ),
    );
  }

  // Validate all interfaces are annotated with @ProxyApi
  final Iterable<String> interfaceNames = api.interfaces.map(
    (TypeDeclaration type) => type.baseName,
  );
  for (final interfaceName in interfaceNames) {
    if (!proxyApis.any((AstProxyApi api) => api.name == interfaceName)) {
      result.add(
        Error(
          message: 'Interface of ${api.name} is not annotated with a @ProxyApi: $interfaceName',
        ),
      );
    }
  }

  final bool hasUnattachedField = api.unattachedFields.isNotEmpty;
  final bool hasRequiredFlutterMethod = api.flutterMethods.any(
    (Method method) => method.isRequired,
  );
  for (final proxyApi in proxyApis) {
    // Validate this api is not used as an attached field while either:
    // 1. Having an unattached field.
    // 2. Having a required Flutter method.
    if (hasUnattachedField || hasRequiredFlutterMethod) {
      for (final ApiField field in proxyApi.attachedFields) {
        if (field.type.baseName == api.name) {
          if (hasUnattachedField) {
            result.add(
              Error(
                message:
                    'ProxyApis with unattached fields can not be used as attached fields: ${field.name}',
                lineNumber: _calculateLineNumberNullable(source, field.offset),
              ),
            );
          }
          if (hasRequiredFlutterMethod) {
            result.add(
              Error(
                message:
                    'ProxyApis with required callback methods can not be used as attached fields: ${field.name}',
                lineNumber: _calculateLineNumberNullable(source, field.offset),
              ),
            );
          }
        }
      }
    }

    // Validate this api isn't used as an interface and contains anything except
    // Flutter methods, a static host method, attached methods.
    final bool isValidInterfaceProxyApi =
        api.constructors.isEmpty &&
        api.fields.where((ApiField field) => !field.isStatic).isEmpty &&
        api.hostMethods.where((Method method) => !method.isStatic).isEmpty;
    if (!isValidInterfaceProxyApi) {
      final Iterable<String> interfaceNames = proxyApi.interfaces.map(
        (TypeDeclaration type) => type.baseName,
      );
      for (final interfaceName in interfaceNames) {
        if (interfaceName == api.name) {
          result.add(
            Error(
              message:
                  'ProxyApis used as interfaces can only have callback methods: `${proxyApi.name}` implements `${api.name}`',
            ),
          );
        }
      }
    }
  }

  // Validate constructor parameters
  for (final Constructor constructor in api.constructors) {
    for (final Parameter parameter in constructor.parameters) {
      if (isDataClass(parameter)) {
        result.add(unsupportedDataClassError(parameter));
      }

      if (api.fields.any((ApiField field) => field.name == parameter.name && !field.isAttached) ||
          api.flutterMethods.any((Method method) => method.name == parameter.name)) {
        result.add(
          Error(
            message:
                'Parameter names must not share a name with a field or callback method in constructor "${constructor.name}" in API: "${api.name}"',
            lineNumber: _calculateLineNumberNullable(source, parameter.offset),
          ),
        );
      }

      if (parameter.type.baseName.isEmpty) {
        result.add(
          Error(
            message:
                'Parameters must specify their type in constructor "${constructor.name}" in API: "${api.name}"',
            lineNumber: _calculateLineNumberNullable(source, parameter.offset),
          ),
        );
      } else {
        final String? matchingPrefix = _findMatchingPrefixOrNull(
          parameter.name,
          prefixes: disallowedPrefixes,
        );
        if (matchingPrefix != null) {
          result.add(
            Error(
              message:
                  'Parameter name must not begin with "$matchingPrefix" in constructor "${constructor.name} in API: "${api.name}"',
              lineNumber: _calculateLineNumberNullable(source, parameter.offset),
            ),
          );
        }
      }
    }
    if (constructor.swiftFunction.isNotEmpty) {
      final signatureRegex = RegExp('\\w+ *\\((\\w+:){${constructor.parameters.length}}\\)');
      if (!signatureRegex.hasMatch(constructor.swiftFunction)) {
        result.add(
          Error(
            message:
                'Invalid constructor signature, expected ${constructor.parameters.length} parameters.',
            lineNumber: _calculateLineNumberNullable(source, constructor.offset),
          ),
        );
      }
    }
  }

  // Validate method parameters
  for (final Method method in api.methods) {
    for (final Parameter parameter in method.parameters) {
      if (isDataClass(parameter)) {
        result.add(unsupportedDataClassError(parameter));
      }

      final String? matchingPrefix = _findMatchingPrefixOrNull(
        parameter.name,
        prefixes: <String>[classNamePrefix, varNamePrefix],
      );
      if (matchingPrefix != null) {
        result.add(
          Error(
            message:
                'Parameter name must not begin with "$matchingPrefix" in method "${method.name} in API: "${api.name}"',
            lineNumber: _calculateLineNumberNullable(source, parameter.offset),
          ),
        );
      }
    }

    if (method.location == ApiLocation.flutter) {
      if (!method.returnType.isVoid && !method.returnType.isNullable && !method.isRequired) {
        result.add(
          Error(
            message:
                'Callback methods that return a non-null value must be non-null: ${method.name}.',
            lineNumber: _calculateLineNumberNullable(source, method.offset),
          ),
        );
      }
      if (method.isStatic) {
        result.add(
          Error(
            message: 'Static callback methods are not supported: ${method.name}.',
            lineNumber: _calculateLineNumberNullable(source, method.offset),
          ),
        );
      }
    }
  }

  // Validate fields
  for (final ApiField field in api.fields) {
    if (isDataClass(field)) {
      result.add(unsupportedDataClassError(field));
    } else if (field.isStatic) {
      if (!isProxyApi(field)) {
        result.add(
          Error(
            message:
                'Static fields are considered attached fields and must be a ProxyApi: ${field.type.baseName}',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      } else if (field.type.isNullable) {
        result.add(
          Error(
            message:
                'Static fields are considered attached fields and must not be nullable: ${field.type.baseName}?',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      }
    } else if (field.isAttached) {
      if (!isProxyApi(field)) {
        result.add(
          Error(
            message: 'Attached fields must be a ProxyApi: ${field.type.baseName}',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      }
      if (field.type.isNullable) {
        result.add(
          Error(
            message: 'Attached fields must not be nullable: ${field.type.baseName}?',
            lineNumber: _calculateLineNumberNullable(source, field.offset),
          ),
        );
      }
    }
  }

  return result;
}

String? _findMatchingPrefixOrNull(String value, {required List<String> prefixes}) {
  for (final prefix in prefixes) {
    if (value.startsWith(prefix)) {
      return prefix;
    }
  }

  return null;
}

class _FindInitializer extends dart_ast_visitor.RecursiveAstVisitor<Object?> {
  dart_ast.Expression? initializer;
  @override
  Object? visitVariableDeclaration(dart_ast.VariableDeclaration node) {
    if (node.initializer != null) {
      initializer = node.initializer;
    }
    return null;
  }
}

/// Class used to parse, and check the validity of input files.
/// Builds the [Root] class used throughout generation.
class RootBuilder extends dart_ast_visitor.RecursiveAstVisitor<Object?> {
  /// Constructor for RootBuilder.
  RootBuilder(this.source);

  final List<Api> _apis = <Api>[];
  final List<Enum> _enums = <Enum>[];
  final List<Class> _classes = <Class>[];
  final List<Constant> _constants = <Constant>[];
  final List<Error> _errors = <Error>[];

  /// Input file location.
  final String source;

  Class? _currentClass;
  Map<String, dart_ast.Expression> _currentClassDefaultValues = <String, dart_ast.Expression>{};
  Api? _currentApi;
  Map<String, Object>? _pigeonOptions;

  void _storeCurrentApi() {
    if (_currentApi != null) {
      _apis.add(_currentApi!);
      _currentApi = null;
    }
  }

  void _storeCurrentClass() {
    if (_currentClass != null) {
      _classes.add(_currentClass!);
      _currentClass = null;
      _currentClassDefaultValues = <String, dart_ast.Expression>{};
    }
  }

  /// The results after parsing the input files.
  ParseResults results() {
    _storeCurrentApi();
    _storeCurrentClass();
    final referencedLists = <String, TypeDeclaration>{};
    final referencedMaps = <String, TypeDeclaration>{};

    final Map<TypeDeclaration, List<int>> referencedTypes = getReferencedTypes(_apis, _classes);
    final Set<String> referencedTypeNames = referencedTypes.keys
        .map((TypeDeclaration e) => e.baseName)
        .toSet();
    final nonReferencedTypes = List<Class>.from(_classes);
    nonReferencedTypes.removeWhere((Class x) => referencedTypeNames.contains(x.name));
    for (final x in nonReferencedTypes) {
      x.isReferenced = false;
    }

    final referencedEnums = List<Enum>.from(_enums);

    var containsHostApi = false;
    var containsFlutterApi = false;
    var containsProxyApi = false;

    for (final Api api in _apis) {
      switch (api) {
        case AstHostApi():
          containsHostApi = true;
        case AstFlutterApi():
          containsFlutterApi = true;
        case AstProxyApi():
          containsProxyApi = true;
      }
      if (containsFlutterApi && containsProxyApi && containsHostApi) {
        break;
      }
    }

    final totalErrors = List<Error>.from(_errors);

    for (final MapEntry<TypeDeclaration, List<int>> element in referencedTypes.entries) {
      if (!_classes.map((Class e) => e.name).contains(element.key.baseName) &&
          !referencedEnums.map((Enum e) => e.name).contains(element.key.baseName) &&
          !_apis
              .whereType<AstProxyApi>()
              .map((AstProxyApi e) => e.name)
              .contains(element.key.baseName) &&
          !validTypes.contains(element.key.baseName) &&
          !element.key.isVoid &&
          element.key.baseName != 'dynamic' &&
          element.key.baseName != 'Object' &&
          element.key.baseName.isNotEmpty) {
        final int? lineNumber = element.value.isEmpty
            ? null
            : calculateLineNumber(source, element.value.first);
        if (element.key.baseName == 'Stream') {
          totalErrors.add(
            Error(
              message: 'Stream is only supported as a HostApi method return type.',
              lineNumber: lineNumber,
            ),
          );
        } else {
          totalErrors.add(
            Error(message: 'Unknown type: ${element.key.baseName}', lineNumber: lineNumber),
          );
        }
      }
    }
    for (final Class classDefinition in _classes) {
      classDefinition.fields = _attachAssociatedDefinitions(
        classDefinition.fields,
      ).map((NamedType field) => _resolveEnumDefaultValue(field, totalErrors)).toList();
      classDefinition.superClass = _attachSuperClass(classDefinition);
    }

    for (final Api api in _apis) {
      for (final Method func in api.methods) {
        func.parameters = _attachAssociatedDefinitions(func.parameters);
        func.returnType = _attachAssociatedDefinition(func.returnType);
      }
      if (api is AstProxyApi) {
        for (final Constructor constructor in api.constructors) {
          constructor.parameters = _attachAssociatedDefinitions(constructor.parameters);
        }

        api.fields = _attachAssociatedDefinitions(api.fields);

        if (api.superClass != null) {
          api.superClass = _attachAssociatedDefinition(api.superClass!);
        }

        final newInterfaceSet = <TypeDeclaration>{};
        for (final TypeDeclaration interface in api.interfaces) {
          newInterfaceSet.add(_attachAssociatedDefinition(interface));
        }
        api.interfaces = newInterfaceSet;
      }
    }

    final Map<TypeDeclaration, List<int>> referencedTypesAfterAssoc = getReferencedTypes(
      _apis,
      _classes,
    );

    for (final TypeDeclaration type in referencedTypesAfterAssoc.keys) {
      if (type.baseName == 'List') {
        referencedLists[type.getFullName(withNullable: false)] = type;
      } else if (type.baseName == 'Map') {
        referencedMaps[type.getFullName(withNullable: false)] = type;
      }
    }

    final completeRoot = Root(
      apis: _apis,
      classes: _classes,
      enums: referencedEnums,
      lists: referencedLists,
      maps: referencedMaps,
      constants: _constants,
      containsHostApi: containsHostApi,
      containsFlutterApi: containsFlutterApi,
      containsProxyApi: containsProxyApi,
    );

    final List<Error> validateErrors = _validateAst(completeRoot, source);
    totalErrors.addAll(validateErrors);

    final allowedValueValidators = <String, bool Function(Object?)>{
      'String': (Object? v) => v is String,
      'int': (Object? v) => v is int,
      'double': (Object? v) => v is num,
      'bool': (Object? v) => v is bool,
    };
    for (final Constant constant in _constants) {
      final String typeName = constant.type.baseName;
      final bool Function(Object?)? validator = allowedValueValidators[typeName];
      if (validator == null) {
        totalErrors.add(
          Error(
            message:
                'Unsupported constant type: "$typeName". Only String, int, double, and bool are supported.',
            lineNumber: constant.offset != null
                ? calculateLineNumber(source, constant.offset!)
                : null,
          ),
        );
      } else if (!validator(constant.value)) {
        totalErrors.add(
          Error(
            message:
                'Constant "${constant.name}" type is $typeName but value is ${constant.value.runtimeType}.',
            lineNumber: constant.offset != null
                ? calculateLineNumber(source, constant.offset!)
                : null,
          ),
        );
      }
    }

    return ParseResults(
      root: totalErrors.isEmpty
          ? completeRoot
          : Root(
              apis: <Api>[],
              classes: <Class>[],
              enums: <Enum>[],
              lists: <String, TypeDeclaration>{},
              maps: <String, TypeDeclaration>{},
            ),
      errors: totalErrors,
      pigeonOptions: _pigeonOptions,
    );
  }

  TypeDeclaration _attachAssociatedDefinition(TypeDeclaration type) {
    final Enum? assocEnum = _enums.firstWhereOrNull(
      (Enum enumDefinition) => enumDefinition.name == type.baseName,
    );
    final Class? assocClass = _classes.firstWhereOrNull(
      (Class classDefinition) => classDefinition.name == type.baseName,
    );
    final AstProxyApi? assocProxyApi = _apis.whereType<AstProxyApi>().firstWhereOrNull(
      (Api apiDefinition) => apiDefinition.name == type.baseName,
    );
    if (assocClass != null) {
      type = type.copyWithClass(assocClass);
    } else if (assocEnum != null) {
      type = type.copyWithEnum(assocEnum);
    } else if (assocProxyApi != null) {
      type = type.copyWithProxyApi(assocProxyApi);
    }
    if (type.typeArguments.isNotEmpty) {
      final newTypes = <TypeDeclaration>[];
      for (final TypeDeclaration type in type.typeArguments) {
        newTypes.add(_attachAssociatedDefinition(type));
      }
      type = type.copyWithTypeArguments(newTypes);
    }

    return type;
  }

  /// Keeps an [EnumMember] default value of a data class field only when the
  /// field's type is an enum with that member.
  ///
  /// The parser can't tell whether `Type.name` or `.name` names an enum member,
  /// because the enum may be declared after the class.
  NamedType _resolveEnumDefaultValue(NamedType field, List<Error> errors) {
    final Object? value = field.literalDefaultValue;
    if (value is! EnumMember) {
      return field;
    }
    final Enum? associatedEnum = field.type.associatedEnum;
    final bool isMember =
        associatedEnum?.members.any((EnumMember member) => member.name == value.name) ?? false;
    if (associatedEnum != null && !isMember) {
      errors.add(
        Error(
          message:
              'Default value "${field.defaultValue}" of field "${field.name}" isn\'t a member of enum "${associatedEnum.name}".',
          lineNumber: field.offset == null ? null : calculateLineNumber(source, field.offset!),
        ),
      );
    }
    return NamedType(
      name: field.name,
      type: field.type,
      offset: field.offset,
      defaultValue: field.defaultValue,
      literalDefaultValue: isMember ? value : null,
      documentationComments: field.documentationComments,
    );
  }

  List<T> _attachAssociatedDefinitions<T extends NamedType>(Iterable<T> types) {
    final result = <T>[];
    for (final NamedType type in types) {
      result.add(type.copyWithType(_attachAssociatedDefinition(type.type)) as T);
    }
    return result;
  }

  Class? _attachSuperClass(Class childClass) {
    if (childClass.superClassName == null) {
      return null;
    }

    for (final Class parentClass in _classes) {
      if (parentClass.name == childClass.superClassName) {
        parentClass.children.add(childClass);
        return parentClass;
      }
    }
    return null;
  }

  Object _expressionToMap(dart_ast.Expression expression) {
    if (expression is dart_ast.MethodInvocation) {
      final result = <String, Object>{};
      for (final dart_ast.Argument argument in expression.argumentList.arguments) {
        if (argument is dart_ast.NamedArgument) {
          result[argument.name.lexeme] = _expressionToMap(argument.argumentExpression);
        } else {
          _errors.add(
            Error(
              message: 'expected NamedArgument but found $argument',
              lineNumber: calculateLineNumber(source, argument.offset),
            ),
          );
        }
      }
      return result;
    } else if (expression is dart_ast.SimpleStringLiteral) {
      return expression.value;
    } else if (expression is dart_ast.IntegerLiteral) {
      return expression.value!;
    } else if (expression is dart_ast.BooleanLiteral) {
      return expression.value;
    } else if (expression is dart_ast.SimpleIdentifier) {
      return expression.name;
    } else if (expression is dart_ast.PrefixedIdentifier &&
        expression.prefix.name == 'NativeInteropTransport') {
      // `NativeInteropTransport` values are stored by name. Any other prefixed
      // identifier is reported as unrecognized below.
      return expression.identifier.name;
    } else if (expression is dart_ast.ListLiteral) {
      final list = <dynamic>[];
      for (final dart_ast.CollectionElement element in expression.elements) {
        if (element is dart_ast.Expression) {
          list.add(_expressionToMap(element));
        } else {
          _errors.add(
            Error(
              message: 'expected Expression but found $element',
              lineNumber: calculateLineNumber(source, element.offset),
            ),
          );
        }
      }
      return list;
    } else if (expression is dart_ast.SetOrMapLiteral) {
      final set = <dynamic>{};
      for (final dart_ast.CollectionElement element in expression.elements) {
        if (element is dart_ast.Expression) {
          set.add(_expressionToMap(element));
        } else {
          _errors.add(
            Error(
              message: 'expected Expression but found $element',
              lineNumber: calculateLineNumber(source, element.offset),
            ),
          );
        }
      }
      return set;
    } else {
      _errors.add(
        Error(
          message: 'unrecognized expression type ${expression.runtimeType} $expression',
          lineNumber: calculateLineNumber(source, expression.offset),
        ),
      );
      return 0;
    }
  }

  @override
  Object? visitImportDirective(dart_ast.ImportDirective node) {
    if (node.uri.stringValue != 'package:pigeon/pigeon.dart') {
      _errors.add(
        Error(
          message:
              "Unsupported import ${node.uri}, only imports of 'package:pigeon/pigeon.dart' are supported.",
          lineNumber: calculateLineNumber(source, node.offset),
        ),
      );
    }
    return null;
  }

  @override
  Object? visitTopLevelVariableDeclaration(dart_ast.TopLevelVariableDeclaration node) {
    if (node.variables.isConst) {
      final dart_ast.TypeAnnotation? typeAnnotation = node.variables.type;
      if (typeAnnotation == null) {
        _errors.add(
          Error(
            message: 'Top-level constants must have an explicit type annotation.',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
        return null;
      }
      if (typeAnnotation is! dart_ast.NamedType) {
        _errors.add(
          Error(
            message: 'Top-level constants must have a named type annotation.',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
        return null;
      }
      for (final dart_ast.VariableDeclaration variable in node.variables.variables) {
        final dart_ast.Expression? initializer = variable.initializer;
        if (initializer == null) {
          _errors.add(
            Error(
              message: 'Top-level constant "${variable.name.lexeme}" must have an initializer.',
              lineNumber: calculateLineNumber(source, variable.offset),
            ),
          );
          continue;
        }

        Object? value = _evaluateExpression(initializer);
        if (value == null) {
          continue;
        }

        if (_getNamedTypeQualifiedName(typeAnnotation) == 'double' && value is num) {
          value = value.toDouble();
        }

        final type = TypeDeclaration(
          baseName: _getNamedTypeQualifiedName(typeAnnotation),
          isNullable: typeAnnotation.question != null,
          typeArguments: _typeAnnotationsToTypeArguments(typeAnnotation.typeArguments),
        );

        _constants.add(
          Constant(
            name: variable.name.lexeme,
            type: type,
            value: value,
            offset: variable.offset,
            documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
          ),
        );
      }
    }
    node.visitChildren(this);
    return null;
  }

  /// The value of a top-level constant's initializer, or null after adding an
  /// error when it is not a literal Pigeon can generate.
  Object? _evaluateExpression(dart_ast.Expression expression) {
    switch (_readLiteral(expression)) {
      case _Literal(:final Object value):
        return value;
      case final _NotLiteral notLiteral:
        _errors.add(
          Error(
            message: switch (notLiteral) {
              _StringInterpolation() =>
                'String interpolation is not supported in Pigeon constants.',
              _UnsupportedPrefix(
                :final dart_ast.PrefixExpression prefix,
                :final Object operandValue,
              ) =>
                'Unsupported prefix operator "${prefix.operator.lexeme}" on type "${operandValue.runtimeType}".',
              _IntOutOfRange(:final dart_ast.Expression expression) =>
                'The int constant value "$expression" does not fit in 64 bits.',
              _DoubleOutOfRange(:final dart_ast.Expression expression) =>
                'The double constant value "$expression" is too large for a double.',
              _UnsupportedExpression(:final dart_ast.Expression expression) =>
                'Unsupported expression type ${expression.runtimeType} for constant initializer.',
            },
            lineNumber: calculateLineNumber(source, notLiteral.expression.offset),
          ),
        );
        return null;
    }
  }

  @override
  Object? visitAnnotation(dart_ast.Annotation node) {
    if (node.name.name == 'ConfigurePigeon') {
      final dart_ast.ArgumentList? arguments = node.arguments;
      if (arguments == null) {
        _errors.add(
          Error(
            message: 'ConfigurePigeon expects a PigeonOptions() call.',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else {
        final pigeonOptionsMap =
            _expressionToMap(arguments.arguments.first.argumentExpression) as Map<String, Object>;
        _pigeonOptions = pigeonOptionsMap;
      }
    }
    node.visitChildren(this);
    return null;
  }

  @override
  Object? visitClassDeclaration(dart_ast.ClassDeclaration node) {
    _storeCurrentApi();
    _storeCurrentClass();

    if (node.abstractKeyword != null) {
      if (node.namePart is dart_ast.PrimaryConstructorDeclaration) {
        _errors.add(
          Error(
            message:
                'Primary constructors aren\'t supported in API classes ("${node.namePart.typeName.lexeme}").',
            lineNumber: calculateLineNumber(source, node.namePart.offset),
          ),
        );
      }
      if (node.metadata.length > 2 ||
          (node.metadata.length > 1 && !_hasMetadata(node.metadata, 'ConfigurePigeon'))) {
        _errors.add(
          Error(
            message:
                'API "${node.namePart.typeName.lexeme}" can only have one API annotation but contains: ${node.metadata}',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      }
      if (_hasMetadata(node.metadata, 'HostApi')) {
        final dart_ast.Annotation hostApi = node.metadata.firstWhere(
          (dart_ast.Annotation element) => element.name.name == 'HostApi',
        );
        String? dartHostTestHandler;
        final dart_ast.ArgumentList? arguments = hostApi.arguments;
        if (arguments != null) {
          for (final dart_ast.Argument argument in arguments.arguments) {
            if (argument is dart_ast.NamedArgument) {
              if (argument.name.lexeme == 'dartHostTestHandler') {
                final dart_ast.Expression dartHostTestHandlerExpression =
                    argument.argumentExpression;
                if (dartHostTestHandlerExpression is dart_ast.SimpleStringLiteral) {
                  dartHostTestHandler = dartHostTestHandlerExpression.value;
                }
              }
            }
          }
        }

        _currentApi = AstHostApi(
          name: node.namePart.typeName.lexeme,
          methods: <Method>[],
          dartHostTestHandler: dartHostTestHandler,
          documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
        );
      } else if (_hasMetadata(node.metadata, 'FlutterApi')) {
        _currentApi = AstFlutterApi(
          name: node.namePart.typeName.lexeme,
          methods: <Method>[],
          documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
        );
      } else if (_hasMetadata(node.metadata, 'ProxyApi')) {
        final dart_ast.Annotation proxyApiAnnotation = node.metadata.firstWhere(
          (dart_ast.Annotation element) => element.name.name == 'ProxyApi',
        );

        final annotationMap = <String, Object?>{};
        final dart_ast.ArgumentList? arguments = proxyApiAnnotation.arguments;
        if (arguments != null) {
          for (final dart_ast.Argument argument in arguments.arguments) {
            if (argument is dart_ast.NamedArgument) {
              annotationMap[argument.name.lexeme] = _expressionToMap(argument.argumentExpression);
            }
          }
        }

        final superClassName = annotationMap['superClass'] as String?;
        TypeDeclaration? superClass;
        if (superClassName != null && node.extendsClause != null) {
          _errors.add(
            Error(
              message:
                  'ProxyApis should either set the super class in the annotation OR use extends: ("${node.namePart.typeName.lexeme}").',
              lineNumber: calculateLineNumber(source, node.offset),
            ),
          );
        } else if (superClassName != null) {
          superClass = TypeDeclaration(baseName: superClassName, isNullable: false);
        } else if (node.extendsClause != null) {
          superClass = TypeDeclaration(
            baseName: node.extendsClause!.superclass.name.lexeme,
            isNullable: false,
          );
        }

        final interfaces = <TypeDeclaration>{};
        if (node.implementsClause != null) {
          for (final dart_ast.NamedType type in node.implementsClause!.interfaces) {
            interfaces.add(TypeDeclaration(baseName: type.name.lexeme, isNullable: false));
          }
        }

        SwiftProxyApiOptions? swiftOptions;
        final swiftOptionsMap = annotationMap['swiftOptions'] as Map<String, Object?>?;
        if (swiftOptionsMap != null) {
          swiftOptions = SwiftProxyApiOptions(
            name: swiftOptionsMap['name'] as String?,
            import: swiftOptionsMap['import'] as String?,
            minIosApi: swiftOptionsMap['minIosApi'] as String?,
            minMacosApi: swiftOptionsMap['minMacosApi'] as String?,
            supportsIos: swiftOptionsMap['supportsIos'] as bool? ?? true,
            supportsMacos: swiftOptionsMap['supportsMacos'] as bool? ?? true,
          );
        }

        void tryParseApiRequirement(String? version) {
          if (version == null) {
            return;
          }
          try {
            Version.parse(version);
          } on FormatException catch (error) {
            _errors.add(
              Error(
                message:
                    'Could not parse version: ${error.message}. Please use semantic versioning format: "1.2.3".',
                lineNumber: calculateLineNumber(source, node.offset),
              ),
            );
          }
        }

        tryParseApiRequirement(swiftOptions?.minIosApi);
        tryParseApiRequirement(swiftOptions?.minMacosApi);

        KotlinProxyApiOptions? kotlinOptions;
        final kotlinOptionsMap = annotationMap['kotlinOptions'] as Map<String, Object?>?;
        if (kotlinOptionsMap != null) {
          kotlinOptions = KotlinProxyApiOptions(
            fullClassName: kotlinOptionsMap['fullClassName'] as String?,
            minAndroidApi: kotlinOptionsMap['minAndroidApi'] as int?,
          );
        }

        _currentApi = AstProxyApi(
          name: node.namePart.typeName.lexeme,
          methods: <Method>[],
          constructors: <Constructor>[],
          fields: <ApiField>[],
          superClass: superClass,
          interfaces: interfaces,
          swiftOptions: swiftOptions,
          kotlinOptions: kotlinOptions,
          documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
        );
      } else if (_hasMetadata(node.metadata, 'EventChannelApi')) {
        _errors.add(
          Error(
            message:
                '@EventChannelApi has been removed (in API "${node.namePart.typeName.lexeme}"). Declare Stream<T> return types on @HostApi() methods instead.',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      }
    } else {
      _currentClass = Class(
        name: node.namePart.typeName.lexeme,
        fields: <NamedType>[],
        superClassName:
            node.implementsClause?.interfaces.first.name.toString() ??
            node.extendsClause?.superclass.name.toString(),
        isSealed: node.sealedKeyword != null,
        isSwiftClass: _hasMetadata(node.metadata, 'SwiftClass'),
        documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
      );
      // Fields are usually declared before the constructor, so the defaults
      // have to be known before the fields are visited.
      _currentClassDefaultValues = _constructorDefaultValues(node);
      final dart_ast.ClassNamePart namePart = node.namePart;
      if (namePart is dart_ast.PrimaryConstructorDeclaration) {
        _addPrimaryConstructorFields(namePart);
      }
    }

    node.visitChildren(this);
    return null;
  }

  /// Adds the fields that a data class's primary constructor declares, such as
  /// `latitude` in `class Point({required final double latitude})`.
  void _addPrimaryConstructorFields(dart_ast.PrimaryConstructorDeclaration constructor) {
    for (final dart_ast.FormalParameter param in constructor.formalParameters.parameters) {
      final Token? name = param.name;
      if (name == null) {
        continue;
      }
      final dart_ast.Expression? defaultValue = param.defaultClause?.value;
      final Keyword? keyword = param.constFinalOrVarKeyword?.keyword;
      if (keyword != Keyword.FINAL && keyword != Keyword.VAR) {
        if (param is dart_ast.FieldFormalParameter) {
          // `this.x` for a field declared in the class body: like a body
          // constructor, it only adds a default.
          if (defaultValue != null) {
            _currentClassDefaultValues[name.lexeme] = defaultValue;
          }
        } else {
          _errors.add(
            Error(
              message:
                  'Primary constructor parameters in data classes must declare a field with "final" or "var", or use "this.fieldName" ("$param").',
              lineNumber: calculateLineNumber(source, param.offset),
            ),
          );
        }
        continue;
      }
      final dart_ast.TypeAnnotation? type = param.type;
      if (type is! dart_ast.NamedType || param.functionTypedSuffix != null) {
        _errors.add(
          Error(
            message: 'Expected a named type but found "$param".',
            lineNumber: calculateLineNumber(source, param.offset),
          ),
        );
        continue;
      }
      final String typeName = _getNamedTypeQualifiedName(type);
      _currentClass!.fields.add(
        NamedType(
          type: TypeDeclaration(
            baseName: typeName,
            isNullable: type.question != null,
            typeArguments: _typeAnnotationsToTypeArguments(type.typeArguments),
          ),
          name: name.lexeme,
          offset: param.offset,
          defaultValue: defaultValue?.toString(),
          literalDefaultValue: defaultValue == null
              ? null
              : _literalDefaultValue(defaultValue, typeName),
          documentationComments: _documentationCommentsParser(param.documentationComment?.tokens),
        ),
      );
    }
  }

  /// Converts Token's to Strings and removes documentation comment symbol.
  List<String> _documentationCommentsParser(List<Token>? comments) {
    const docCommentPrefix = '///';
    return comments
            ?.map(
              (Token line) => line.length > docCommentPrefix.length
                  ? line.toString().substring(docCommentPrefix.length)
                  : '',
            )
            .toList() ??
        <String>[];
  }

  Parameter _formalParameterToPigeonParameter(
    dart_ast.FormalParameter formalParameter, {
    bool? isNamed,
    bool? isOptional,
    bool? isPositional,
    bool? isRequired,
    String? defaultValue,
  }) {
    final dart_ast.NamedType? parameter = _getFirstChildOfType<dart_ast.NamedType>(formalParameter);
    if (parameter != null) {
      final String argTypeBaseName = _getNamedTypeQualifiedName(parameter);
      final isNullable = parameter.question != null;
      final List<TypeDeclaration> argTypeArguments = _typeAnnotationsToTypeArguments(
        parameter.typeArguments,
      );
      return Parameter(
        type: TypeDeclaration(
          baseName: argTypeBaseName,
          isNullable: isNullable,
          typeArguments: argTypeArguments,
        ),
        name: formalParameter.name?.lexeme ?? '',
        offset: formalParameter.offset,
        isNamed: isNamed ?? formalParameter.isNamed,
        isOptional: isOptional ?? formalParameter.isOptional,
        isPositional: isPositional ?? formalParameter.isPositional,
        isRequired: isRequired ?? formalParameter.isRequired,
        defaultValue: defaultValue ?? formalParameter.defaultClause?.value.toString(),
      );
    } else {
      return Parameter(
        name: '',
        type: const TypeDeclaration(baseName: '', isNullable: false),
        offset: formalParameter.offset,
      );
    }
  }

  static T? _getFirstChildOfType<T>(dart_ast.AstNode entity) {
    for (final dart_ast_syntactic_entity.SyntacticEntity child in entity.childEntities) {
      if (child is T) {
        return child as T;
      }
    }
    return null;
  }

  T? _stringToEnum<T>(List<T> values, String? str) {
    if (str == null) {
      return null;
    }
    for (final value in values) {
      if (value.toString() == str) {
        return value;
      }
    }
    return null;
  }

  @override
  Object? visitMethodDeclaration(dart_ast.MethodDeclaration node) {
    final dart_ast.FormalParameterList parameters = node.parameters!;
    final List<Parameter> arguments = parameters.parameters
        .map(_formalParameterToPigeonParameter)
        .toList();
    final bool hasAsync = _hasMetadata(node.metadata, 'async');
    final bool hasAsyncCallback = _hasMetadata(node.metadata, 'asyncCallback');
    final bool isUseCallback =
        hasAsyncCallback ||
        (_findMetadata(
              node.metadata,
              'async',
            )?.arguments?.arguments.any((arg) => arg.toSource().contains('useCallback: true')) ??
            false);
    final bool isAsynchronous = hasAsync || hasAsyncCallback;
    final bool isAsynchronousCallback = isAsynchronous && isUseCallback;
    final bool isStatic = _hasMetadata(node.metadata, 'static');
    final String objcSelector =
        _findMetadata(
          node.metadata,
          'ObjCSelector',
        )?.arguments?.arguments.first.asNullable<dart_ast.SimpleStringLiteral>()?.value ??
        '';
    final String swiftFunction =
        _findMetadata(
          node.metadata,
          'SwiftFunction',
        )?.arguments?.arguments.first.asNullable<dart_ast.SimpleStringLiteral>()?.value ??
        '';
    final dart_ast.ArgumentList? taskQueueArguments = _findMetadata(
      node.metadata,
      'TaskQueue',
    )?.arguments;
    final String? taskQueueTypeName = taskQueueArguments == null
        ? null
        : _getFirstChildOfType<dart_ast.NamedArgument>(
            taskQueueArguments,
          )?.argumentExpression.asNullable<dart_ast.PrefixedIdentifier>()?.name;
    final TaskQueueType taskQueueType =
        _stringToEnum(TaskQueueType.values, taskQueueTypeName) ?? TaskQueueType.serial;

    if (_currentApi != null) {
      // Methods without named return types aren't supported.
      final dart_ast.TypeAnnotation? returnType = node.returnType;
      if (returnType is! dart_ast.NamedType) {
        // In order to support implicit types (either `dynamic` or inherited
        // return types), type aliases, function types, or record types, we'd
        // need to use the analyzer's element model, via `getParsedUnit` instead
        // of `getParsedUnit` in `Pigeon.parseFile`, and then access the
        // resolved return type, via
        // `node.declaredFragment!.element.returnType`.
        String erroneousDeclaration = node.name.lexeme;
        dart_ast.AstNode? enclosingDeclaration = node.parent;
        while (enclosingDeclaration != null && enclosingDeclaration is! dart_ast.ClassDeclaration) {
          enclosingDeclaration = enclosingDeclaration.parent;
        }
        if (enclosingDeclaration is dart_ast.ClassDeclaration) {
          erroneousDeclaration = '${enclosingDeclaration.namePart.typeName}.$erroneousDeclaration';
        }
        _errors.add(
          Error(
            message:
                'Expected a named type for the return type of '
                '("$erroneousDeclaration").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else {
        final String returnTypeName = _getNamedTypeQualifiedName(returnType);
        final List<TypeDeclaration> returnTypeArgs = _typeAnnotationsToTypeArguments(
          returnType.typeArguments,
        );
        final isStream = returnTypeName == 'Stream';
        late final TypeDeclaration resolvedReturnType;
        if (isStream) {
          final int lineNumber = calculateLineNumber(source, node.offset);
          if (returnType.question != null) {
            _errors.add(
              Error(
                message:
                    'Stream return types must not be nullable, in method "${node.name.lexeme}" in API: "${_currentApi!.name}". Use Stream<T?> for nullable events.',
                lineNumber: lineNumber,
              ),
            );
          }
          if (hasAsync) {
            _errors.add(
              Error(
                message:
                    'Stream methods are already asynchronous; remove @async (or use @asyncCallback for callback-based stream sinks), in method "${node.name.lexeme}" in API: "${_currentApi!.name}".',
                lineNumber: lineNumber,
              ),
            );
          }
          if (taskQueueArguments != null) {
            _errors.add(
              Error(
                message:
                    '@TaskQueue is not supported on Stream methods, in method "${node.name.lexeme}" in API: "${_currentApi!.name}".',
                lineNumber: lineNumber,
              ),
            );
          }
          if (returnTypeArgs.length != 1) {
            _errors.add(
              Error(
                message:
                    'Stream return types must specify a single type argument (e.g. Stream<int>), in method "${node.name.lexeme}" in API: "${_currentApi!.name}".',
                lineNumber: lineNumber,
              ),
            );
            resolvedReturnType = const TypeDeclaration.voidDeclaration();
          } else if (returnTypeArgs.single.isVoid) {
            _errors.add(
              Error(
                message:
                    'Stream<void> is not supported, in method "${node.name.lexeme}" in API: "${_currentApi!.name}".',
                lineNumber: lineNumber,
              ),
            );
            resolvedReturnType = const TypeDeclaration.voidDeclaration();
          } else {
            resolvedReturnType = returnTypeArgs.single;
          }
        } else {
          resolvedReturnType = TypeDeclaration(
            baseName: returnTypeName,
            typeArguments: returnTypeArgs,
            isNullable: returnType.question != null,
          );
        }
        _currentApi!.methods.add(
          Method(
            name: node.name.lexeme,
            returnType: resolvedReturnType,
            parameters: arguments,
            isStatic: isStatic,
            location: switch (_currentApi!) {
              AstHostApi() => ApiLocation.host,
              AstProxyApi() => ApiLocation.host,
              AstFlutterApi() => ApiLocation.flutter,
            },
            isAsynchronous: !isStream && isAsynchronous,
            isAsynchronousCallback: isAsynchronousCallback,
            isStream: isStream,
            objcSelector: objcSelector,
            swiftFunction: swiftFunction,
            offset: node.offset,
            taskQueueType: taskQueueType,
            documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
          ),
        );
      }
    } else if (_currentClass != null) {
      _errors.add(
        Error(
          message: 'Methods aren\'t supported in Pigeon data classes ("${node.name.lexeme}").',
          lineNumber: calculateLineNumber(source, node.offset),
        ),
      );
    }
    node.visitChildren(this);
    return null;
  }

  @override
  Object? visitEnumDeclaration(dart_ast.EnumDeclaration node) {
    // Enhanced enums (those with a constructor, fields, methods, or arguments
    // on their values) aren't supported by Pigeon.
    final bool isEnhancedEnum =
        node.body.members.isNotEmpty ||
        node.body.constants.any((dart_ast.EnumConstantDeclaration e) => e.arguments != null) ||
        node.namePart.typeParameters != null ||
        node.namePart is dart_ast.PrimaryConstructorDeclaration ||
        node.withClause != null ||
        node.implementsClause != null;
    if (isEnhancedEnum) {
      _errors.add(
        Error(
          message:
              'Pigeon doesn\'t support enhanced enums ("${node.namePart.typeName.lexeme}"). '
              'Use a plain enum without a constructor, fields, methods, type parameters, '
              'mixins, interfaces, or arguments on its values.',
          lineNumber: calculateLineNumber(source, node.offset),
        ),
      );
    }
    _enums.add(
      Enum(
        name: node.namePart.typeName.lexeme,
        members: node.body.constants
            .map(
              (dart_ast.EnumConstantDeclaration e) => EnumMember(
                name: e.name.lexeme,
                documentationComments: _documentationCommentsParser(e.documentationComment?.tokens),
              ),
            )
            .toList(),
        documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
      ),
    );
    // Don't visit the children of an enhanced enum: the declaration is
    // already reported as unsupported, and the visitor doesn't expect
    // class-like members outside of a class.
    if (!isEnhancedEnum) {
      node.visitChildren(this);
    }
    return null;
  }

  List<TypeDeclaration> _typeAnnotationsToTypeArguments(dart_ast.TypeArgumentList? typeArguments) {
    final result = <TypeDeclaration>[];
    if (typeArguments != null) {
      for (final Object x in typeArguments.childEntities) {
        if (x is dart_ast.NamedType) {
          result.add(
            TypeDeclaration(
              baseName: _getNamedTypeQualifiedName(x),
              isNullable: x.question != null,
              typeArguments: _typeAnnotationsToTypeArguments(x.typeArguments),
            ),
          );
        }
      }
    }
    return result;
  }

  @override
  Object? visitFieldDeclaration(dart_ast.FieldDeclaration node) {
    final dart_ast.TypeAnnotation? type = node.fields.type;
    if (_currentClass != null) {
      if (node.isStatic) {
        _errors.add(
          Error(
            message: 'Pigeon doesn\'t support static fields ("$node"), consider using enums.',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else if (type is dart_ast.NamedType) {
        final findInitializerVisitor = _FindInitializer();
        node.visitChildren(findInitializerVisitor);
        if (findInitializerVisitor.initializer != null) {
          _errors.add(
            Error(
              message:
                  'Initialization isn\'t supported for fields in Pigeon data classes ("$node"), use a constructor parameter default instead (example "MyClass({this.x = 0});") or a nullable type with no initializer (example "int? x;").',
              lineNumber: calculateLineNumber(source, node.offset),
            ),
          );
        } else {
          final dart_ast.TypeArgumentList? typeArguments = type.typeArguments;
          final String name = node.fields.variables[0].name.lexeme;
          final String typeName = _getNamedTypeQualifiedName(type);
          final dart_ast.Expression? defaultValue = _currentClassDefaultValues[name];
          final field = NamedType(
            type: TypeDeclaration(
              baseName: typeName,
              isNullable: type.question != null,
              typeArguments: _typeAnnotationsToTypeArguments(typeArguments),
            ),
            name: name,
            offset: node.offset,
            defaultValue: defaultValue?.toString(),
            literalDefaultValue: defaultValue == null
                ? null
                : _literalDefaultValue(defaultValue, typeName),
            documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
          );
          _currentClass!.fields.add(field);
        }
      } else {
        _errors.add(
          Error(
            message: 'Expected a named type but found "$node".',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      }
    } else if (_currentApi is AstProxyApi) {
      _addProxyApiField(type, node);
    } else if (_currentApi != null) {
      _errors.add(
        Error(
          message: 'Fields aren\'t supported in Pigeon API classes ("$node").',
          lineNumber: calculateLineNumber(source, node.offset),
        ),
      );
    }
    node.visitChildren(this);
    return null;
  }

  @override
  Object? visitPrimaryConstructorBody(dart_ast.PrimaryConstructorBody node) {
    // `this : ...;` or `this { ... }` in a data class: the same rules as a
    // constructor declared in the class body.
    if (_currentApi == null && _currentClass != null) {
      if (node.body.beginToken.lexeme != ';') {
        _errors.add(
          Error(
            message: 'Constructor bodies aren\'t supported in data classes ("$node").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else if (node.initializers.isNotEmpty) {
        _errors.add(
          Error(
            message:
                'Constructor initializers aren\'t supported in data classes (use "this.fieldName") ("$node").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      }
    }
    node.visitChildren(this);
    return null;
  }

  @override
  Object? visitConstructorDeclaration(dart_ast.ConstructorDeclaration node) {
    if (_currentApi is AstProxyApi) {
      final dart_ast.FormalParameterList parameters = node.parameters;
      final List<Parameter> arguments = parameters.parameters
          .map(_formalParameterToPigeonParameter)
          .toList();
      final String swiftFunction =
          _findMetadata(
            node.metadata,
            'SwiftFunction',
          )?.arguments?.arguments.first.asNullable<dart_ast.SimpleStringLiteral>()?.value ??
          '';

      (_currentApi as AstProxyApi?)!.constructors.add(
        Constructor(
          name: node.name?.lexeme ?? '',
          parameters: arguments,
          swiftFunction: swiftFunction,
          offset: node.offset,
          documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
        ),
      );
    } else if (_currentApi != null) {
      _errors.add(
        Error(
          message: 'Constructors aren\'t supported in API classes ("$node").',
          lineNumber: calculateLineNumber(source, node.offset),
        ),
      );
    } else {
      if (node.body.beginToken.lexeme != ';') {
        _errors.add(
          Error(
            message: 'Constructor bodies aren\'t supported in data classes ("$node").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else if (node.initializers.isNotEmpty) {
        _errors.add(
          Error(
            message:
                'Constructor initializers aren\'t supported in data classes (use "this.fieldName") ("$node").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      }
    }
    node.visitChildren(this);
    return null;
  }

  /// The default values of the data class constructor parameters, by name.
  static Map<String, dart_ast.Expression> _constructorDefaultValues(
    dart_ast.ClassDeclaration node,
  ) {
    return <String, dart_ast.Expression>{
      for (final dart_ast.ConstructorDeclaration constructor
          in node.body.members.whereType<dart_ast.ConstructorDeclaration>())
        for (final dart_ast.FormalParameter param in constructor.parameters.parameters)
          if (param.name != null && param.defaultClause != null)
            param.name!.lexeme: param.defaultClause!.value,
    };
  }

  /// The value of a data class field's default value, when it is a literal of
  /// the field's type or a member of the field's enum.
  ///
  /// Other default values are left to the Dart generator, so they don't add
  /// errors here.
  static Object? _literalDefaultValue(dart_ast.Expression defaultValue, String typeName) {
    // The type may be an enum that is declared later in the file, so
    // `_resolveEnumDefaultValue` checks the member once every enum is parsed.
    switch (defaultValue) {
      case dart_ast.PrefixedIdentifier(:final dart_ast.SimpleIdentifier prefix)
          when prefix.name == typeName:
        return EnumMember(name: defaultValue.identifier.name);
      case dart_ast.DotShorthandPropertyAccess(:final dart_ast.SimpleIdentifier propertyName):
        return EnumMember(name: propertyName.name);
    }
    final Object? value = switch (_readLiteral(defaultValue)) {
      _Literal(:final Object value) => value,
      _NotLiteral() => null,
    };
    return switch (value) {
      bool() when typeName == 'bool' => value,
      int() when typeName == 'int' => value,
      num() when typeName == 'double' => value.toDouble(),
      String() when typeName == 'String' => value,
      _ => null,
    };
  }

  /// Reads [expression] as a bool, int, double or String literal, with a
  /// leading `-` or `!` applied. Shared by top-level constants, where anything
  /// else is an error, and data class default values, where anything else is
  /// left to the Dart generator.
  static _LiteralRead _readLiteral(dart_ast.Expression expression) {
    switch (expression) {
      case dart_ast.BooleanLiteral(:final bool value):
        return _Literal(value);
      case dart_ast.IntegerLiteral(:final int? value):
        return value == null ? _IntOutOfRange(expression) : _Literal(value);
      case dart_ast.DoubleLiteral(:final double value):
        // A literal too large for a double, such as 1e309, reads as infinity,
        // which Kotlin and Swift have no literal for.
        return value.isFinite ? _Literal(value) : _DoubleOutOfRange(expression);
      case dart_ast.StringLiteral(:final String? stringValue):
        return stringValue == null ? _StringInterpolation(expression) : _Literal(stringValue);
      case dart_ast.PrefixExpression(:final dart_ast.Expression operand):
        final String operator = expression.operator.lexeme;
        // The minimum int only fits once it is negated, so the unnegated
        // literal has no value and is parsed with its sign.
        if (operator == '-' && operand is dart_ast.IntegerLiteral && operand.value == null) {
          final int? value = int.tryParse('-${operand.literal.lexeme.replaceAll('_', '')}');
          return value == null ? _IntOutOfRange(expression) : _Literal(value);
        }
        return switch ((operator, _readLiteral(operand))) {
          (_, final _NotLiteral notLiteral) => notLiteral,
          ('-', _Literal(value: final num value)) => _Literal(-value),
          ('!', _Literal(value: final bool value)) => _Literal(!value),
          (_, _Literal(:final Object value)) => _UnsupportedPrefix(expression, value),
        };
      default:
        return _UnsupportedExpression(expression);
    }
  }

  static String _getNamedTypeQualifiedName(dart_ast.NamedType node) {
    final dart_ast.ImportPrefixReference? importPrefix = node.importPrefix;
    if (importPrefix != null) {
      return '${importPrefix.name.lexeme}.${node.name.lexeme}';
    }
    return node.name.lexeme;
  }

  void _addProxyApiField(dart_ast.TypeAnnotation? type, dart_ast.FieldDeclaration node) {
    final bool isStatic = _hasMetadata(node.metadata, 'static');
    if (type is dart_ast.GenericFunctionType) {
      final List<Parameter> parameters = type.parameters.parameters
          .map(_formalParameterToPigeonParameter)
          .toList();
      final String swiftFunction =
          _findMetadata(
            node.metadata,
            'SwiftFunction',
          )?.arguments?.arguments.first.asNullable<dart_ast.SimpleStringLiteral>()?.value ??
          '';
      final dart_ast.ArgumentList? taskQueueArguments = _findMetadata(
        node.metadata,
        'TaskQueue',
      )?.arguments;
      final String? taskQueueTypeName = taskQueueArguments == null
          ? null
          : _getFirstChildOfType<dart_ast.NamedArgument>(
              taskQueueArguments,
            )?.argumentExpression.asNullable<dart_ast.PrefixedIdentifier>()?.name;
      final TaskQueueType taskQueueType =
          _stringToEnum(TaskQueueType.values, taskQueueTypeName) ?? TaskQueueType.serial;

      // Methods without named return types aren't supported.
      final dart_ast.TypeAnnotation returnType = type.returnType!;
      returnType as dart_ast.NamedType;

      _currentApi!.methods.add(
        Method(
          name: node.fields.variables[0].name.lexeme,
          returnType: TypeDeclaration(
            baseName: _getNamedTypeQualifiedName(returnType),
            typeArguments: _typeAnnotationsToTypeArguments(returnType.typeArguments),
            isNullable: returnType.question != null,
          ),
          location: ApiLocation.flutter,
          isRequired: type.question == null,
          isStatic: isStatic,
          parameters: parameters,
          isAsynchronous: _hasMetadata(node.metadata, 'async'),
          swiftFunction: swiftFunction,
          offset: node.offset,
          taskQueueType: taskQueueType,
          documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
        ),
      );
    } else if (type is dart_ast.NamedType) {
      final findInitializerVisitor = _FindInitializer();
      node.visitChildren(findInitializerVisitor);
      if (findInitializerVisitor.initializer != null) {
        _errors.add(
          Error(
            message:
                'Initialization isn\'t supported for fields in ProxyApis ("$node"), just use nullable types with no initializer (example "int? x;").',
            lineNumber: calculateLineNumber(source, node.offset),
          ),
        );
      } else {
        final dart_ast.TypeArgumentList? typeArguments = type.typeArguments;
        (_currentApi as AstProxyApi?)!.fields.add(
          ApiField(
            type: TypeDeclaration(
              baseName: _getNamedTypeQualifiedName(type),
              isNullable: type.question != null,
              typeArguments: _typeAnnotationsToTypeArguments(typeArguments),
            ),
            name: node.fields.variables[0].name.lexeme,
            isAttached: _hasMetadata(node.metadata, 'attached') || isStatic,
            isStatic: isStatic,
            offset: node.offset,
            documentationComments: _documentationCommentsParser(node.documentationComment?.tokens),
          ),
        );
      }
    }
  }
}

int? _calculateLineNumberNullable(String contents, int? offset) {
  return (offset == null) ? null : calculateLineNumber(contents, offset);
}

/// Calculates the line number for debugging.
int calculateLineNumber(String contents, int offset) {
  var result = 1;
  for (var i = 0; i < offset; ++i) {
    if (contents[i] == '\n') {
      result += 1;
    }
  }
  return result;
}

String? _findTargetPubspecPath({
  required String? appDirectory,
  required String? dartOutPath,
  String? basePath,
}) {
  String? pubspecPath;
  if (dartOutPath != null && dartOutPath.isNotEmpty) {
    final String fullDartOut = (basePath != null && basePath.isNotEmpty)
        ? path.join(basePath, dartOutPath)
        : dartOutPath;
    pubspecPath = findPubspecPath(File(fullDartOut).parent);
  }
  if (pubspecPath == null && appDirectory != null && appDirectory.isNotEmpty) {
    final String fullAppDir =
        (basePath != null && basePath.isNotEmpty && !isWithinOrEquals(basePath, appDirectory))
        ? path.join(basePath, appDirectory)
        : appDirectory;
    pubspecPath = findPubspecPath(Directory(fullAppDir));
  }
  if (pubspecPath == null && basePath != null && basePath.isNotEmpty) {
    pubspecPath = findPubspecPath(Directory(basePath));
  }
  if (pubspecPath == null &&
      (appDirectory == null || appDirectory.isEmpty) &&
      (dartOutPath == null || dartOutPath.isEmpty)) {
    pubspecPath = findPubspecPath(Directory.current);
  }
  return pubspecPath;
}

/// Checks whether the `objective_c` dependency constraint in `pubspec.yaml`
/// matches the `ObjCVersionCheck(major, minor)` emitted by `ffigen` in the
/// generated `.ffi.dart` file.
///
/// Returns a warning message if the constraint allows incompatible versions, or
/// `null` if the constraint is compatible or cannot be checked.
String? checkObjectiveCPubspecVersion(InternalPigeonOptions options) {
  return _checkGeneratedBindingsPubspecVersion(
    options: options,
    appDirectory: options.swiftOptions?.appDirectory ?? options.appDirectory,
    generatedFileSuffix: '.ffi.dart',
    versionCheckName: 'ObjCVersionCheck',
    packageName: 'objective_c',
    bindingTypeLabel: 'FFI',
  );
}

/// Checks whether the `jni` dependency constraint in `pubspec.yaml`
/// matches the `JniVersionCheck(major, minor)` emitted by `jnigen` in the
/// generated `.jni.dart` file (and is at least `1.1.1`, which includes the
/// required Android R8 keep rules).
///
/// Returns a warning message if the constraint allows incompatible versions, or
/// `null` if the constraint is compatible or cannot be checked.
String? checkJniPubspecVersion(InternalPigeonOptions options) {
  return _checkGeneratedBindingsPubspecVersion(
    options: options,
    appDirectory: options.kotlinOptions?.appDirectory ?? options.appDirectory,
    generatedFileSuffix: '.jni.dart',
    versionCheckName: 'JniVersionCheck',
    packageName: 'jni',
    bindingTypeLabel: 'JNI',
    minimumVersionFloor: Version(1, 1, 1),
  );
}

String? _checkGeneratedBindingsPubspecVersion({
  required InternalPigeonOptions options,
  required String? appDirectory,
  required String generatedFileSuffix,
  required String versionCheckName,
  required String packageName,
  required String bindingTypeLabel,
  Version? minimumVersionFloor,
}) {
  final String? dartOutPath = options.dartOptions?.dartOut;
  if (dartOutPath == null || dartOutPath.isEmpty) {
    return null;
  }
  final String basePath = options.basePath ?? '';
  final String fullDartOut = basePath.isNotEmpty ? path.join(basePath, dartOutPath) : dartOutPath;
  final bindingsDartFile = File('${path.withoutExtension(fullDartOut)}$generatedFileSuffix');
  if (!bindingsDartFile.existsSync()) {
    return null;
  }

  final String bindingsContent;
  try {
    bindingsContent = bindingsDartFile.readAsStringSync();
  } catch (_) {
    return null;
  }

  final RegExpMatch? match = RegExp(
    '$versionCheckName\\(\\s*(\\d+)\\s*,\\s*(\\d+)\\s*\\)',
  ).firstMatch(bindingsContent);
  if (match == null) {
    return null;
  }

  final int major = int.parse(match.group(1)!);
  final int minor = int.parse(match.group(2)!);
  final versionCheckMinVersion = Version(major, minor, 0);
  final Version requiredMinVersion =
      (minimumVersionFloor != null && versionCheckMinVersion < minimumVersionFloor)
      ? minimumVersionFloor
      : versionCheckMinVersion;
  final nextMajorVersion = Version(requiredMinVersion.major + 1, 0, 0);

  final String? pubspecPath = _findTargetPubspecPath(
    appDirectory: appDirectory,
    dartOutPath: dartOutPath,
    basePath: options.basePath,
  );
  if (pubspecPath == null) {
    return null;
  }

  final resolvedPubspec = File(pubspecPath);
  if (!resolvedPubspec.existsSync()) {
    return null;
  }

  try {
    final dynamic doc = yaml.loadYaml(resolvedPubspec.readAsStringSync());
    if (doc is! yaml.YamlMap) {
      return null;
    }
    final dependencies = doc['dependencies'] as yaml.YamlMap?;
    final dependencyOverrides = doc['dependency_overrides'] as yaml.YamlMap?;
    final bool hasOverride =
        dependencyOverrides != null && dependencyOverrides.containsKey(packageName);
    final bool hasDependency =
        hasOverride || (dependencies != null && dependencies.containsKey(packageName));
    if (!hasDependency) {
      return null;
    }
    final Object? rawDependency = hasOverride
        ? dependencyOverrides[packageName]
        : dependencies![packageName];
    final Object? rawConstraint;
    if (rawDependency == null) {
      rawConstraint = 'any';
    } else if (rawDependency is Map) {
      if (!rawDependency.containsKey('version') &&
          (rawDependency.containsKey('path') ||
              rawDependency.containsKey('git') ||
              rawDependency.containsKey('sdk'))) {
        return null;
      }
      rawConstraint = rawDependency['version'] ?? 'any';
    } else {
      rawConstraint = rawDependency;
    }
    if (rawConstraint is! String) {
      return null;
    }

    final constraint = VersionConstraint.parse(rawConstraint);
    final bool allowsValidVersion = constraint.allowsAny(
      VersionRange(min: requiredMinVersion, max: nextMajorVersion, includeMin: true),
    );
    final bool allowsLowerVersion = constraint.allowsAny(VersionRange(max: requiredMinVersion));
    final bool allowsHigherMajorVersion = constraint.allowsAny(
      VersionRange(min: nextMajorVersion.firstPreRelease, includeMin: true),
    );

    if (!allowsValidVersion || allowsLowerVersion || allowsHigherMajorVersion) {
      return 'Generated $bindingTypeLabel bindings in "${path.basename(bindingsDartFile.path)}" require '
          'package:$packageName ^$requiredMinVersion (from $versionCheckName($major, $minor)), '
          'but "$pubspecPath" specifies "$packageName: $rawConstraint". '
          'Consider updating pubspec.yaml to "$packageName: ^$requiredMinVersion".';
    }
  } catch (_) {
    return null;
  }

  return null;
}

List<Error> _validateDependencies({
  required String? appDirectory,
  required String? dartOutPath,
  String? basePath,
  required String apiName,
  required List<String> requiredDeps,
  List<String> requiredDevDeps = const <String>[],
}) {
  final errors = <Error>[];

  final String? pubspecPath = _findTargetPubspecPath(
    appDirectory: appDirectory,
    dartOutPath: dartOutPath,
    basePath: basePath,
  );

  if (pubspecPath == null) {
    errors.add(
      Error(
        message:
            'Could not find pubspec.yaml to validate dependencies for $apiName native interop support.',
      ),
    );
    return errors;
  }

  final resolvedPubspec = File(pubspecPath);

  try {
    final String content = resolvedPubspec.readAsStringSync();
    final dynamic doc = yaml.loadYaml(content);
    if (doc is yaml.YamlMap) {
      final dependencies = doc['dependencies'] as yaml.YamlMap?;
      final devDependencies = doc['dev_dependencies'] as yaml.YamlMap?;
      final dependencyOverrides = doc['dependency_overrides'] as yaml.YamlMap?;

      for (final dep in requiredDeps) {
        final bool inDeps = dependencies?.containsKey(dep) ?? false;
        final bool inDevDeps = devDependencies?.containsKey(dep) ?? false;
        final bool inOverrides = dependencyOverrides?.containsKey(dep) ?? false;
        if (!inDeps && !inOverrides) {
          if (inDevDeps) {
            errors.add(
              Error(
                message:
                    'Required dependency "$dep" for $apiName native interop support must be in "dependencies", but was found in "dev_dependencies" in pubspec.yaml.\n'
                    'Please move "$dep" to dependencies in your pubspec.yaml file.',
              ),
            );
          } else {
            errors.add(
              Error(
                message:
                    'Missing required dependency "$dep" in pubspec.yaml for $apiName native interop support.\n'
                    'Please add "$dep" to your dependencies in your pubspec.yaml file.',
              ),
            );
          }
        }
      }

      for (final dep in requiredDevDeps) {
        final bool inDeps = dependencies?.containsKey(dep) ?? false;
        final bool inDevDeps = devDependencies?.containsKey(dep) ?? false;
        final bool inOverrides = dependencyOverrides?.containsKey(dep) ?? false;
        if (!inDeps && !inDevDeps && !inOverrides) {
          errors.add(
            Error(
              message:
                  'Missing required dev dependency "$dep" in pubspec.yaml for $apiName native interop support.\n'
                  'Please add "$dep" to your dev_dependencies in your pubspec.yaml file.',
            ),
          );
        }
      }
    } else {
      errors.add(
        Error(
          message:
              'Failed to parse "$pubspecPath" for $apiName native interop support: expected a YAML map.',
        ),
      );
    }
  } catch (e) {
    errors.add(
      Error(
        message: 'Failed to read or parse "$pubspecPath" for $apiName native interop support: $e',
      ),
    );
  }

  return errors;
}

/// What [RootBuilder._readLiteral] found in an expression.
sealed class _LiteralRead {
  const _LiteralRead();
}

final class _Literal extends _LiteralRead {
  const _Literal(this.value);

  final Object value;
}

/// Why an expression is not a literal. [expression] is the part that stopped
/// the reading, which can be inside the expression that was read.
sealed class _NotLiteral extends _LiteralRead {
  const _NotLiteral(this.expression);

  final dart_ast.Expression expression;
}

final class _StringInterpolation extends _NotLiteral {
  const _StringInterpolation(super.expression);
}

final class _UnsupportedPrefix extends _NotLiteral {
  const _UnsupportedPrefix(this.prefix, this.operandValue) : super(prefix);

  final dart_ast.PrefixExpression prefix;
  final Object operandValue;
}

final class _IntOutOfRange extends _NotLiteral {
  const _IntOutOfRange(super.expression);
}

final class _DoubleOutOfRange extends _NotLiteral {
  const _DoubleOutOfRange(super.expression);
}

final class _UnsupportedExpression extends _NotLiteral {
  const _UnsupportedExpression(super.expression);
}
