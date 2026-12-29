// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:pigeon/src/ast.dart';
import 'package:pigeon/src/dart/dart_generator.dart';
import 'package:pigeon/src/generator_tools.dart';
import 'package:pigeon/src/kotlin/jnigen_config_generator.dart';
import 'package:pigeon/src/kotlin/kotlin_generator.dart';
import 'package:pigeon/src/pigeon_lib.dart';
import 'package:pigeon/src/pigeon_lib_internal.dart';
import 'package:pigeon/src/swift/swift_generator.dart';
import 'package:test/test.dart';

import '../tool/benchmark.dart';

class _ValidatorGeneratorAdapter implements GeneratorAdapter {
  _ValidatorGeneratorAdapter(this.sink);

  @override
  List<FileType> fileTypeList = const <FileType>[FileType.na];

  bool didCallValidate = false;

  final IOSink? sink;

  @override
  void generate(StringSink sink, InternalPigeonOptions options, Root root, FileType fileType) {}

  @override
  IOSink? shouldGenerate(InternalPigeonOptions options, FileType _) => sink;

  @override
  List<Error> validate(InternalPigeonOptions options, Root root) {
    didCallValidate = true;
    return <Error>[Error(message: '_ValidatorGenerator')];
  }
}

void main() {
  /// Creates a temporary file named [filename] then calls [callback] with a
  /// [File] representing that temporary directory. The file will be deleted
  /// after the [callback] is executed.
  void withTempFile(String filename, void Function(File) callback) {
    final Directory dir = Directory.systemTemp.createTempSync();
    final filePath = '${dir.path}/$filename';
    final file = File(filePath);
    file.createSync();
    try {
      callback(file);
    } finally {
      dir.deleteSync(recursive: true);
    }
  }

  /// Asynchronous version of [withTempFile]. Creates a temporary file named
  /// [filename] then awaits [callback]. The temporary directory will only be
  /// deleted after the [callback] Future completes.
  Future<void> withTempFileAsync(String filename, Future<void> Function(File) callback) async {
    final Directory dir = Directory.systemTemp.createTempSync();
    final filePath = '${dir.path}/$filename';
    final file = File(filePath);
    file.createSync();
    try {
      await callback(file);
    } finally {
      dir.deleteSync(recursive: true);
    }
  }

  ParseResults parseSource(String source) {
    final Pigeon dartle = Pigeon.setup();
    ParseResults? results;
    withTempFile('source.dart', (File file) {
      file.writeAsStringSync(source);
      results = dartle.parseFile(file.path);
    });
    return results!;
  }

  test('parse args - input', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--input', 'foo.dart']);
    expect(opts.input, equals('foo.dart'));
  });

  test('parse args - dart_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--dart_out', 'foo.dart']);
    expect(opts.dartOut, equals('foo.dart'));
  });

  test('parse args - java_package', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--java_package', 'com.google.foo']);
    expect(opts.javaOptions?.package, equals('com.google.foo'));
  });

  test('parse args - input', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--java_out', 'foo.java']);
    expect(opts.javaOut, equals('foo.java'));
  });

  test('parse args - objc_header_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--objc_header_out', 'foo.h']);
    expect(opts.objcHeaderOut, equals('foo.h'));
  });

  test('parse args - objc_source_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--objc_source_out', 'foo.m']);
    expect(opts.objcSourceOut, equals('foo.m'));
  });

  test('parse args - swift_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--swift_out', 'Foo.swift']);
    expect(opts.swiftOut, equals('Foo.swift'));
  });

  test('parse args - multiple swift_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--swift_out',
      'Foo.swift',
      '--swift_out',
      'Bar.swift',
    ]);
    expect(opts.swiftOut, equals(<String>['Foo.swift', 'Bar.swift']));
  });

  test('parse args - comma-separated swift_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--swift_out', 'Foo.swift,Bar.swift']);
    expect(opts.swiftOut, equals(<String>['Foo.swift', 'Bar.swift']));
  });

  test('parse args - kotlin_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--kotlin_out', 'Foo.kt']);
    expect(opts.kotlinOut, equals('Foo.kt'));
  });

  test('parse args - kotlin_package', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--kotlin_package', 'com.google.foo']);
    expect(opts.kotlinOptions?.package, equals('com.google.foo'));
  });

  test('parse args - kotlin_use_generated_annotation', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--kotlin_use_generated_annotation']);
    expect(opts.kotlinOptions!.useGeneratedAnnotation, isTrue);
  });

  test('parse args - kotlin_jni_classpaths', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--kotlin_jni_classpaths',
      'foo/bar',
      '--kotlin_jni_classpaths',
      'baz.jar',
    ]);
    expect(opts.kotlinOptions?.jniClassPaths, equals(<String>['foo/bar', 'baz.jar']));
  });

  test('parse args - cpp_header_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--cpp_header_out', 'foo.h']);
    expect(opts.cppHeaderOut, equals('foo.h'));
  });

  test('parse args - java_use_generated_annotation', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--java_use_generated_annotation']);
    expect(opts.javaOptions!.useGeneratedAnnotation, isTrue);
  });

  test('parse args - cpp_source_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--cpp_source_out', 'foo.cpp']);
    expect(opts.cppSourceOut, equals('foo.cpp'));
  });

  test('parse args - ast_out', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--ast_out', 'stdout']);
    expect(opts.astOut, equals('stdout'));
  });

  test('parse args - base_path', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--base_path', './foo/']);
    expect(opts.basePath, equals('./foo/'));
  });

  test('parse args - app_directory', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--app_directory', './foo/']);
    expect(opts.appDirectory, equals('./foo/'));
  });

  test('parse args - native_interop_transport', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--native_interop_transport', 'hybrid']);
    expect(opts.nativeInteropTransport, NativeInteropTransport.hybrid);
    expect(Pigeon.parseArgs(<String>[]).nativeInteropTransport, isNull);
  });

  test('native interop transport round trips through a map', () {
    const options = PigeonOptions(nativeInteropTransport: NativeInteropTransport.hybrid);
    expect(options.toMap()['nativeInteropTransport'], 'hybrid');
    expect(
      PigeonOptions.fromMap(options.toMap()).nativeInteropTransport,
      NativeInteropTransport.hybrid,
    );
  });

  test('ConfigurePigeon parses the native interop transport', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(nativeInteropTransport: NativeInteropTransport.hybrid))
@HostApi()
abstract class Api {
  void doSomething();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(
      PigeonOptions.fromMap(results.pigeonOptions!).nativeInteropTransport,
      NativeInteropTransport.hybrid,
    );
  });

  test('ConfigurePigeon reports other prefixed identifiers as unrecognized', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(dartOut: Paths.dartOut))
@HostApi()
abstract class Api {
  void doSomething();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('unrecognized expression type'));
    expect(results.errors[0].message, contains('Paths.dartOut'));
  });

  test('parse args - swift options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--swift_error_class_name',
      'MyError',
      '--no-swift_include_error_class',
      '--swift_use_ffi',
      '--swift_ffi_module_name',
      'MyModule',
      '--swift_app_directory',
      './app/',
      '--swift_apple_sdk_path',
      '/path/to/sdk',
      '--swift_apple_sdk_triple',
      'arm64-apple-ios',
    ]);
    expect(opts.swiftOptions?.errorClassName, equals('MyError'));
    expect(opts.swiftOptions?.includeErrorClass, isFalse);
    expect(opts.swiftOptions?.useFfi, isTrue);
    expect(opts.swiftOptions?.ffiModuleName, equals('MyModule'));
    expect(opts.swiftOptions?.appDirectory, equals('./app/'));
    expect(opts.swiftOptions?.appleSdkPath, equals('/path/to/sdk'));
    expect(opts.swiftOptions?.appleSdkTriple, equals('arm64-apple-ios'));
  });

  test('parse args - java options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--java_class_name', 'MyClass']);
    expect(opts.javaOptions?.className, equals('MyClass'));
  });

  test('parse args - kotlin options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--kotlin_use_jni',
      '--kotlin_app_directory',
      './app/',
      '--kotlin_error_class_name',
      'MyError',
      '--no-kotlin_include_error_class',
      '--kotlin_file_specific_class_name_component',
      'MyComponent',
    ]);
    expect(opts.kotlinOptions?.useJni, isTrue);
    expect(opts.kotlinOptions?.appDirectory, equals('./app/'));
    expect(opts.kotlinOptions?.errorClassName, equals('MyError'));
    expect(opts.kotlinOptions?.includeErrorClass, isFalse);
    expect(opts.kotlinOptions?.fileSpecificClassNameComponent, equals('MyComponent'));
  });

  test('parse args - cpp options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--cpp_header_include_path',
      'foo.h',
      '--cpp_header_out_path',
      'out.h',
    ]);
    expect(opts.cppOptions?.headerIncludePath, equals('foo.h'));
    expect(opts.cppOptions?.headerOutPath, equals('out.h'));
  });

  test('parse args - gobject options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>[
      '--gobject_header_include_path',
      'foo.h',
      '--gobject_header_out_path',
      'out.h',
    ]);
    expect(opts.gobjectOptions?.headerIncludePath, equals('foo.h'));
    expect(opts.gobjectOptions?.headerOutPath, equals('out.h'));
  });

  test('parse args - objc options', () {
    final PigeonOptions opts = Pigeon.parseArgs(<String>['--objc_header_include_path', 'foo.h']);
    expect(opts.objcOptions?.headerIncludePath, equals('foo.h'));
  });

  test('simple parse api', () {
    const code = '''
class Input1 {
  String? input;
}

class Output1 {
  String? output;
}

class Unused {
  String? field;
}

@HostApi()
abstract class Api1 {
  Output1 doit(Input1 input);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
    final Root root = parseResult.root;
    expect(root.classes, hasLength(3));
    expect(root.apis, hasLength(1));
    expect(root.apis[0].name, equals('Api1'));
    expect(root.apis[0].methods, hasLength(1));
    expect(root.apis[0].methods[0].name, equals('doit'));
    expect(root.apis[0].methods[0].parameters[0].name, equals('input'));
    expect(root.apis[0].methods[0].parameters[0].type.baseName, equals('Input1'));
    expect(root.apis[0].methods[0].returnType.baseName, equals('Output1'));

    Class? input;
    Class? output;
    Class? unused;
    for (final Class classDefinition in root.classes) {
      if (classDefinition.name == 'Input1') {
        input = classDefinition;
      } else if (classDefinition.name == 'Output1') {
        output = classDefinition;
      } else if (classDefinition.name == 'Unused') {
        unused = classDefinition;
      }
    }
    expect(input, isNotNull);
    expect(output, isNotNull);
    expect(unused, isNotNull);

    expect(input?.fields, hasLength(1));
    expect(input?.fields[0].name, equals('input'));
    expect(input?.fields[0].type.baseName, equals('String'));
    expect(input?.fields[0].type.isNullable, isTrue);

    expect(output?.fields, hasLength(1));
    expect(output?.fields[0].name, equals('output'));
    expect(output?.fields[0].type.baseName, equals('String'));
    expect(output?.fields[0].type.isNullable, isTrue);

    expect(unused?.fields, hasLength(1));
    expect(unused?.fields[0].name, equals('field'));
    expect(unused?.fields[0].type.baseName, equals('String'));
    expect(unused?.fields[0].type.isNullable, isTrue);
  });

  test('invalid datatype', () {
    const source = '''
class InvalidDatatype {
  dynamic something;
}

@HostApi()
abstract class Api {
  InvalidDatatype foo();
}
''';
    final ParseResults results = parseSource(source);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('InvalidDatatype'));
    expect(results.errors[0].message, contains('dynamic'));
  });

  test('Only allow one api annotation', () {
    const source = '''
@HostApi()
@FlutterApi()
abstract class Api {
  int foo();
}
''';
    final ParseResults results = parseSource(source);
    expect(results.errors, hasLength(1));
    expect(
      results.errors[0].message,
      contains(
        'API "Api" can only have one API annotation but contains: [@HostApi(), @FlutterApi()]',
      ),
    );
  });

  test('Only allow one api annotation plus @ConfigurePigeon', () {
    const source = '''
@ConfigurePigeon(InternalPigeonOptions(
  dartOut: 'stdout',
  javaOut: 'stdout',
  dartOptions: DartOptions(),
))
@HostApi()
abstract class Api {
  void ping();
}

''';
    final ParseResults results = parseSource(source);
    expect(results.errors, isEmpty);
  });

  test('enum in classes', () {
    const code = '''
enum Enum1 {
  one,
  two,
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(1));
    expect(results.root.classes[0].name, equals('ClassWithEnum'));
    expect(results.root.classes[0].fields, hasLength(1));
    expect(results.root.classes[0].fields[0].type.baseName, equals('Enum1'));
    expect(results.root.classes[0].fields[0].type.isNullable, isTrue);
    expect(results.root.classes[0].fields[0].name, equals('enum1'));
  });

  test('enhanced enum with a constructor and fields is an error', () {
    const code = '''
enum Enum1 {
  one(1),
  two(2);

  const Enum1(this.value);
  final int value;
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('enhanced enums'));
    expect(results.errors[0].message, contains('Enum1'));
  });

  test('enum with a mixin or interface is an error', () {
    const code = '''
mixin Mixin1 {}

abstract class Interface1 {}

enum Enum1 with Mixin1 implements Interface1 {
  one,
  two,
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('enhanced enums'));
    expect(results.errors[0].message, contains('Enum1'));
  });

  test('plain enum with a trailing semicolon is not an error', () {
    const code = '''
enum Enum1 {
  one,
  two;
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
  });

  test('enhanced enum with a getter is an error and does not crash', () {
    const code = '''
enum Enum1 {
  one(1),
  two(2);

  const Enum1(this.value);
  final int value;
  int get doubled => value * 2;
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('enhanced enums'));
    expect(results.errors[0].message, contains('Enum1'));
  });

  test('enum with arguments on its values is an error', () {
    const code = '''
enum Enum1 {
  one(1),
  two(2);
}

class ClassWithEnum {
  Enum1? enum1;
}

@HostApi
abstract class Api {
  ClassWithEnum foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('enhanced enums'));
    expect(results.errors[0].message, contains('Enum1'));
  });

  test('two methods', () {
    const code = '''
class Input1 {
  String? input;
}

class Output1 {
  int? output;
}

@HostApi()
abstract class ApiTwoMethods {
  Output1 method1(Input1 input);
  Output1 method2(Input1 input);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(2));
    expect(results.root.apis[0].methods[0].name, equals('method1'));
    expect(results.root.apis[0].methods[1].name, equals('method2'));
  });

  test('nested', () {
    const code = '''
class Input1 {
  String? input;
}

class Nested {
  Input1? input;
}

@HostApi()
abstract class Api {
  Nested foo();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(2));
    final Class nested = results.root.classes.firstWhere((Class x) => x.name == 'Nested');
    expect(nested.fields, hasLength(1));
    expect(nested.fields[0].type.baseName, equals('Input1'));
    expect(nested.fields[0].type.isNullable, isTrue);
  });

  test('flutter api', () {
    const code = '''
class Input1 {
  String? input;
}

class Output1 {
  int? output;
}

@FlutterApi()
abstract class AFlutterApi {
  Output1 doit(Input1 input);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].name, equals('AFlutterApi'));
    expect(results.root.apis[0], isA<AstFlutterApi>());
  });

  test('void host api', () {
    const code = '''
class Input1 {
  String? input;
}

@HostApi()
abstract class VoidApi {
  void doit(Input1 input);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].name, equals('VoidApi'));
    expect(results.root.apis[0].methods[0].returnType.isVoid, isTrue);
  });

  test('void arg host api', () {
    const code = '''
class Output1 {
  String? output;
}

@HostApi()
abstract class VoidArgApi {
  Output1 doit();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].name, equals('VoidArgApi'));
    expect(results.root.apis[0].methods[0].returnType.baseName, equals('Output1'));
    expect(results.root.apis[0].methods[0].parameters.isEmpty, isTrue);
  });

  test('mockDartClass', () {
    const code = '''
class Output1 {
  String? output;
}

@HostApi(dartHostTestHandler: 'ApiWithMockDartClassMock')
abstract class ApiWithMockDartClass {
  Output1 doit();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(
      (results.root.apis[0] as AstHostApi).dartHostTestHandler,
      equals('ApiWithMockDartClassMock'),
    );
  });

  test('only visible from nesting', () {
    const code = '''
class OnlyVisibleFromNesting {
  String? foo;
}

class Nestor {
  OnlyVisibleFromNesting? nested;
}

@HostApi()
abstract class NestorApi {
  Nestor getit();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    final List<String> classNames = results.root.classes.map((Class x) => x.name).toList();
    expect(classNames, hasLength(2));
    expect(classNames, containsAll(['Nestor', 'OnlyVisibleFromNesting']));
  });

  test('copyright flag', () {
    final PigeonOptions results = Pigeon.parseArgs(<String>['--copyright_header', 'foobar.txt']);
    expect(results.copyrightHeader, 'foobar.txt');
  });

  test('Dart generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(copyrightHeader: './copyright_header.txt', dartOut: '');
    const dartGeneratorAdapter = DartGeneratorAdapter();
    final buffer = StringBuffer();
    dartGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.na,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('Java generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(javaOut: 'Foo.java', copyrightHeader: './copyright_header.txt');
    const javaGeneratorAdapter = JavaGeneratorAdapter();
    final buffer = StringBuffer();
    javaGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.na,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('Objc header generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(
      copyrightHeader: './copyright_header.txt',
      objcHeaderOut: '',
      objcSourceOut: '',
    );
    const objcHeaderGeneratorAdapter = ObjcGeneratorAdapter();
    final buffer = StringBuffer();
    objcHeaderGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.header,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('Objc source generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(
      copyrightHeader: './copyright_header.txt',
      objcHeaderOut: '',
      objcSourceOut: '',
    );
    const objcSourceGeneratorAdapter = ObjcGeneratorAdapter();
    final buffer = StringBuffer();
    objcSourceGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.source,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('Swift generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(swiftOut: 'Foo.swift', copyrightHeader: './copyright_header.txt');
    const swiftGeneratorAdapter = SwiftGeneratorAdapter();
    final buffer = StringBuffer();
    swiftGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.na,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('C++ header generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(
      cppSourceOut: '',
      cppHeaderOut: 'Foo.h',
      copyrightHeader: './copyright_header.txt',
    );
    const cppHeaderGeneratorAdapter = CppGeneratorAdapter();
    final buffer = StringBuffer();
    cppHeaderGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.header,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('C++ source generator copyright flag', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(
      copyrightHeader: './copyright_header.txt',
      cppHeaderOut: '',
      cppSourceOut: '',
    );
    const cppSourceGeneratorAdapter = CppGeneratorAdapter();
    final buffer = StringBuffer();
    cppSourceGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.source,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('nested enum', () {
    const code = '''
enum NestedEnum { one, two }

class NestedEnum1 {
  NestedEnum? test;
}

class NestedEnum2 {
  NestedEnum1? class1;
}

class NestedEnum3 {
  NestedEnum2? class1;
  int? n;
}

@HostApi()
abstract class NestedEnumApi {
  void method(NestedEnum3 foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
    expect(parseResult.root.apis, hasLength(1));
    expect(parseResult.root.classes, hasLength(3));
    expect(parseResult.root.enums, hasLength(1));
  });

  test('test circular references', () {
    const code = '''
class Foo {
  Bar? bar;
}

class Bar {
  Foo? foo;
}

@HostApi()
abstract class NotificationsHostApi {
  void doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(2));
    final Class foo = results.root.classes.firstWhere((Class aClass) => aClass.name == 'Foo');
    expect(foo.fields, hasLength(1));
    expect(foo.fields[0].type.baseName, 'Bar');
  });

  test('test compilation error', () {
    const code = 'Hello\n';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(greaterThanOrEqualTo(1)));
    expect(results.errors[0].lineNumber, 1);
  });

  test('test method in data class error', () {
    const code = '''
class Foo {
  int? x;
  int? foo() { return x; }
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Method'));
  });

  test('test field initialization', () {
    const code = '''
class Foo {
  int? x = 123;
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 2);
    expect(results.errors[0].message, contains('Initialization'));
  });

  test('test field in api error', () {
    const code = '''
class Foo {
  int? x;
}

@HostApi()
abstract class Api {
  int? x;
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 7);
    expect(results.errors[0].message, contains('Field'));
  });

  test('constructor in data class', () {
    const code = '''
class Foo {
  int? x;
  Foo({this.x});
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
  });

  test('data class default values do not depend on member order', () {
    const code = '''
class FieldsFirst {
  int x;
  String y;
  int? z;
  FieldsFirst({this.x = 5, this.y = 'hi', this.z});
}

class ConstructorFirst {
  ConstructorFirst({this.x = 5, this.y = 'hi', this.z});
  int x;
  String y;
  int? z;
}

@HostApi()
abstract class Api {
  FieldsFirst doit(FieldsFirst a, ConstructorFirst b);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(2));
    for (final Class classDefinition in results.root.classes) {
      expect(classDefinition.fields.map((NamedType field) => field.defaultValue), <String?>[
        '5',
        "'hi'",
        null,
      ], reason: classDefinition.name);
    }
  });

  test('literal values of data class default values', () {
    const code = '''
class Foo {
  Foo({
    this.anInt = -5,
    this.aDouble = 1,
    this.aNegativeDouble = -2.5,
    this.aBool = true,
    this.aString = 'a' "b",
    this.aColor = Color.darkBlue,
    this.aShorthandColor = .red,
    this.aList = const <int>[],
    this.aNullableInt,
    this.aMinInt = -9223372036854775808,
    this.anInfiniteDouble = double.infinity,
    this.aTooLargeDouble = 1e309,
    this.aTooSmallDouble = -1e309,
  });

  int anInt;
  double aDouble;
  double aNegativeDouble;
  bool aBool;
  String aString;
  Color aColor;
  Color? aShorthandColor;
  List<int> aList;
  int? aNullableInt;
  int aMinInt;
  double anInfiniteDouble;
  double aTooLargeDouble;
  double aTooSmallDouble;
}

enum Color { red, darkBlue }

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    final List<NamedType> fields = results.root.classes.single.fields;
    expect(fields[0].literalDefaultValue, -5);
    expect(fields[1].literalDefaultValue, isA<double>());
    expect(fields[1].literalDefaultValue, 1.0);
    expect(fields[2].literalDefaultValue, -2.5);
    expect(fields[3].literalDefaultValue, true);
    expect(fields[4].literalDefaultValue, 'ab');
    expect(
      fields[5].literalDefaultValue,
      isA<EnumMember>().having((EnumMember member) => member.name, 'name', 'darkBlue'),
    );
    expect(
      fields[6].literalDefaultValue,
      isA<EnumMember>().having((EnumMember member) => member.name, 'name', 'red'),
    );
    expect(fields[7].defaultValue, 'const <int>[]');
    expect(fields[7].literalDefaultValue, isNull);
    expect(fields[8].literalDefaultValue, isNull);
    expect(fields[9].literalDefaultValue, -9223372036854775808);
    expect(fields[10].defaultValue, 'double.infinity');
    expect(fields[10].literalDefaultValue, isNull);
    expect(fields[11].defaultValue, '1e309');
    expect(fields[11].literalDefaultValue, isNull);
    expect(fields[12].defaultValue, '-1e309');
    expect(fields[12].literalDefaultValue, isNull);
  });

  test('data class default value that is not a member of its enum', () {
    const code = '''
enum Color { red, darkBlue }

class Foo {
  Foo({this.aColor = Color.typo});

  Color aColor;
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 6);
    expect(results.errors[0].message, contains('isn\'t a member of enum "Color"'));
  });

  test('constructor body in data class', () {
    const code = '''
class Foo {
  int? x;
  Foo({this.x}) { print('hi'); }
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Constructor'));
  });

  test('constructor body in data class', () {
    const code = '''
class Foo {
  int? x;
  Foo() : x = 0;
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Constructor'));
  });

  test('data class fields declared by a primary constructor', () {
    const code = '''
class Primary({required final double latitude, required final double longitude});

class Mixed(
  /// The first value.
  final int? first, {
  var List<String?> tags = const <String?>[],
  this.last = 2,
}) {
  int last;
}

@HostApi()
abstract class Api {
  Primary echo(Mixed value);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);

    final Class primary = results.root.classes.firstWhere((Class x) => x.name == 'Primary');
    expect(primary.fields.map((NamedType f) => f.name), <String>['latitude', 'longitude']);
    expect(primary.fields[0].type.baseName, 'double');
    expect(primary.fields[0].type.isNullable, isFalse);

    final Class mixed = results.root.classes.firstWhere((Class x) => x.name == 'Mixed');
    expect(mixed.fields.map((NamedType f) => f.name), <String>['first', 'tags', 'last']);
    expect(mixed.fields[0].type.baseName, 'int');
    expect(mixed.fields[0].type.isNullable, isTrue);
    expect(mixed.fields[0].documentationComments, <String>[' The first value.']);
    expect(mixed.fields[1].type.baseName, 'List');
    expect(mixed.fields[1].type.isNullable, isFalse);
    expect(mixed.fields[1].type.typeArguments.single.baseName, 'String');
    expect(mixed.fields[1].type.typeArguments.single.isNullable, isTrue);
    expect(mixed.fields[1].defaultValue, 'const <String?>[]');
    expect(mixed.fields[1].literalDefaultValue, isNull);
    expect(mixed.fields[2].defaultValue, '2');
    expect(mixed.fields[2].literalDefaultValue, 2);
  });

  test('primary constructor field without a named type is an error', () {
    const code = '''
class Primary(final int Function() callback);

@HostApi()
abstract class Api {
  void echo(Primary value);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('Expected a named type'));
    expect(results.errors[0].lineNumber, 1);
  });

  test('old-style function-typed primary constructor field is an error', () {
    const code = '''
class Primary(final int callback());

@HostApi()
abstract class Api {
  void echo(Primary value);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('Expected a named type'));
    expect(results.errors[0].lineNumber, 1);
  });

  test('non-declaring primary constructor parameter in data class is an error', () {
    const code = '''
class Point([double latitude = 0.0]);

@HostApi()
abstract class Api {
  void echo(Point value);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('"final" or "var"'));
    expect(results.errors[0].lineNumber, 1);
  });

  test('primary constructor body in data class', () {
    const code = '''
class Foo(final int x) {
  this { print('hi'); }
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 2);
    expect(results.errors[0].message, contains('Constructor bodies'));
  });

  test('primary constructor initializer list in data class', () {
    const code = '''
class Foo(final int x) {
  this : assert(x > 0);
}

@HostApi()
abstract class Api {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 2);
    expect(results.errors[0].message, contains('Constructor initializers'));
  });

  test('primary constructor on api class', () {
    const code = '''
class Foo {
  int? x;
}

@HostApi()
abstract class Api(final int x) {
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 6);
    expect(results.errors[0].message, contains('Primary constructors'));
  });

  test('constructor in api class', () {
    const code = '''
class Foo {
  int? x;
}

@HostApi()
abstract class Api {
  Api() { print('hi'); }
  Foo doit(Foo foo);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 7);
    expect(results.errors[0].message, contains('Constructor'));
  });

  test('test invalid import', () {
    const code = "import 'foo.dart';\n";
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(greaterThanOrEqualTo(1)));
    expect(results.errors[0].lineNumber, 1);
  });

  test('test valid import', () {
    const code = "import 'package:pigeon/pigeon.dart';\n";
    final ParseResults parseResults = parseSource(code);
    expect(parseResults.errors, isEmpty);
  });

  test('error with static field', () {
    const code = '''
class WithStaticField {
  static int? x;
  int? y;
}

@HostApi()
abstract class WithStaticFieldApi {
  void doit(WithStaticField withTemplate);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, hasLength(1));
    expect(parseResult.errors[0].message, contains('static field'));
    expect(parseResult.errors[0].lineNumber, isNotNull);
  });

  test('parse generics', () {
    const code = '''
class Foo {
  List<int?>? list;
}

@HostApi()
abstract class Api {
  void doit(Foo foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
    final NamedType field = parseResult.root.classes[0].fields[0];
    expect(field.type.typeArguments, hasLength(1));
    expect(field.type.typeArguments[0].baseName, 'int');
  });

  test('parse recursive generics', () {
    const code = '''
class Foo {
  List<List<int?>?>? list;
}

@HostApi()
abstract class Api {
  void doit(Foo foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
    final NamedType field = parseResult.root.classes[0].fields[0];
    expect(field.type.typeArguments, hasLength(1));
    expect(field.type.typeArguments[0].baseName, 'List');
    expect(field.type.typeArguments[0].typeArguments[0].baseName, 'int');
  });

  test('enums argument host', () {
    const code = '''
enum Foo {
  one,
  two,
}

@HostApi()
abstract class Api {
  void doit(Foo foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('enums argument flutter', () {
    const code = '''

enum Foo {
  one,
  two,
}

@FlutterApi()
abstract class Api {
  void doit(Foo foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('enums list argument', () {
    const code = '''
enum Foo { one, two }

@HostApi()
abstract class Api {
  void doit(List<Foo> foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('enums map argument key', () {
    const code = '''
enum Foo { one, two }

@HostApi()
abstract class Api {
  void doit(Map<Foo, Object> foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('enums map argument value', () {
    const code = '''
enum Foo { one, two }

@HostApi()
abstract class Api {
  void doit(Map<Foo, Object> foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('enums return value', () {
    const code = '''

enum Foo {
  one,
  two,
}

@HostApi()
abstract class Api {
  Foo doit();
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
  });

  test('return type generics', () {
    const code = '''
@HostApi()
abstract class Api {
  List<double?> doit();
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.root.apis[0].methods[0].returnType.baseName, 'List');
    expect(parseResult.root.apis[0].methods[0].returnType.typeArguments[0].baseName, 'double');
    expect(parseResult.root.apis[0].methods[0].returnType.typeArguments[0].isNullable, isTrue);
  });

  test('argument generics', () {
    const code = '''
@HostApi()
abstract class Api {
  void doit(int x, List<double?> value);
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.root.apis[0].methods[0].parameters[1].type.baseName, 'List');
    expect(
      parseResult.root.apis[0].methods[0].parameters[1].type.typeArguments[0].baseName,
      'double',
    );
    expect(
      parseResult.root.apis[0].methods[0].parameters[1].type.typeArguments[0].isNullable,
      isTrue,
    );
  });

  test('map generics', () {
    const code = '''
class Foo {
  Map<String?, int?> map;
}

@HostApi()
abstract class Api {
  void doit(Foo foo);
}
''';
    final ParseResults parseResult = parseSource(code);
    final NamedType field = parseResult.root.classes[0].fields[0];
    expect(field.type.typeArguments, hasLength(2));
    expect(field.type.typeArguments[0].baseName, 'String');
    expect(field.type.typeArguments[1].baseName, 'int');
  });

  test('two parameters', () {
    const code = '''
class Input {
  String? input;
}

@HostApi()
abstract class Api {
  void method(Input input1, Input input2);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].methods[0].name, equals('method'));
    expect(results.root.apis[0].methods[0].parameters, hasLength(2));
  });

  test('no type name argument', () {
    const code = '''
@HostApi()
abstract class Api {
  void method(x);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Parameters must specify their type'));
  });

  test('custom objc selector', () {
    const code = '''
@HostApi()
abstract class Api {
  @ObjCSelector('subtractValue:by:')
  void subtract(int x, int y);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].methods[0].objcSelector, equals('subtractValue:by:'));
  });

  test('custom objc invalid selector', () {
    const code = '''
@HostApi()
abstract class Api {
  @ObjCSelector('subtractValue:by:error:')
  void subtract(int x, int y);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Invalid selector, expected 2 parameters'));
  });

  test('custom objc no parameters', () {
    const code = '''
@HostApi()
abstract class Api {
  @ObjCSelector('foobar')
  void initialize();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].methods[0].objcSelector, equals('foobar'));
  });

  test('custom swift valid function signature', () {
    const code = '''
@HostApi()
abstract class Api {
  @SwiftFunction('subtractValue(_:by:)')
  void subtract(int x, int y);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].methods[0].swiftFunction, equals('subtractValue(_:by:)'));
  });

  test('custom swift invalid function signature', () {
    const code = '''
@HostApi()
abstract class Api {
  @SwiftFunction('subtractValue(_:by:error:)')
  void subtract(int x, int y);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(
      results.errors[0].message,
      contains('Invalid function signature, expected 2 parameters'),
    );
  });

  test('custom swift function signature no parameters', () {
    const code = '''
@HostApi()
abstract class Api {
  @SwiftFunction('foobar()')
  void initialize();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis, hasLength(1));
    expect(results.root.apis[0].methods, hasLength(1));
    expect(results.root.apis[0].methods[0].swiftFunction, equals('foobar()'));
  });

  test('dart test has copyright', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    const options = PigeonOptions(
      copyrightHeader: './copyright_header.txt',
      dartTestOut: 'stdout',
      dartOut: 'stdout',
    );
    const dartTestGeneratorAdapter = DartTestGeneratorAdapter();
    final buffer = StringBuffer();
    dartTestGeneratorAdapter.generate(
      buffer,
      InternalPigeonOptions.fromPigeonOptions(options),
      root,
      FileType.source,
    );
    expect(buffer.toString(), startsWith('// Copyright 2013'));
  });

  test('only class reference is type argument for return value', () {
    const code = '''
class Foo {
  int? foo;
}

@HostApi()
abstract class Api {
  List<Foo?> grabAll();
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(1));
    expect(results.root.classes[0].name, 'Foo');
  });

  test('only class reference is type argument for argument', () {
    const code = '''
class Foo {
  int? foo;
}

@HostApi()
abstract class Api {
  void storeAll(List<Foo?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(1));
    expect(results.root.classes[0].name, 'Foo');
  });

  test('recurse into type parameters', () {
    const code = '''
class Foo {
  int? foo;
  List<Bar?> bars;
}

class Bar {
  int? bar;
}

@HostApi()
abstract class Api {
  void storeAll(List<Foo?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.classes, hasLength(2));
    expect(results.root.classes.where((Class element) => element.name == 'Foo'), hasLength(1));
    expect(results.root.classes.where((Class element) => element.name == 'Bar'), hasLength(1));
  });

  test('undeclared class in argument type argument', () {
    const code = '''
@HostApi()
abstract class Api {
  void storeAll(List<Foo?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(results.errors[0].message, contains('Unknown type: Foo'));
  });

  test('function return type is missing', () {
    const code = '''
@HostApi()
abstract class Api {
  storeAll(List<int?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(
      results.errors[0].message,
      contains('Expected a named type for the return type of ("Api.storeAll")'),
    );
  });

  test('function return type is record type', () {
    const code = '''
@HostApi()
abstract class Api {
  (int, int) storeAll(List<int?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].lineNumber, 3);
    expect(
      results.errors[0].message,
      contains('Expected a named type for the return type of ("Api.storeAll")'),
    );
  });

  test('Object type argument', () {
    const code = '''
@HostApi()
abstract class Api {
  void storeAll(List<Object?> foos);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
  });

  test('Export unreferenced enums', () {
    const code = '''
enum MessageKey {
  title,
  subtitle,
  description,
}

class Message {
  int? id;
  Map<int?, String?>? additionalProperties;
}

@HostApi()
abstract class HostApiBridge {
  void sendMessage(Message message);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.root.enums, hasLength(1));
    expect(results.root.enums[0].name, 'MessageKey');
  });

  test('@ConfigurePigeon JavaOptions.copyrightHeader', () {
    const code = '''
@ConfigurePigeon(InternalPigeonOptions(
  javaOptions: JavaOptions(copyrightHeader: <String>['A', 'Header']),
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.javaOptions!.copyrightHeader, <String>['A', 'Header']);
  });

  test('@ConfigurePigeon DartOptions.copyrightHeader', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  dartOptions: DartOptions(copyrightHeader: <String>['A', 'Header']),
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.dartOptions!.copyrightHeader, <String>['A', 'Header']);
  });

  test('@ConfigurePigeon ObjcOptions.copyrightHeader', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  objcOptions: ObjcOptions(copyrightHeader: <String>['A', 'Header']),
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.objcOptions!.copyrightHeader, <String>['A', 'Header']);
  });

  test('@ConfigurePigeon ObjcOptions.headerIncludePath', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  objcOptions: ObjcOptions(headerIncludePath: 'Header.path'),
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.objcOptions?.headerIncludePath, 'Header.path');
  });

  test('@ConfigurePigeon CppOptions.headerIncludePath', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  cppOptions: CppOptions(headerIncludePath: 'Header.path'),
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.cppOptions?.headerIncludePath, 'Header.path');
  });

  test('@ConfigurePigeon swiftOut single', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  swiftOut: 'Foo.swift',
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.swiftOut, 'Foo.swift');
    expect(options.swiftOutPaths, <String>['Foo.swift']);
  });

  test('@ConfigurePigeon swiftOut multiple', () {
    const code = '''
@ConfigurePigeon(PigeonOptions(
  swiftOut: <String>['Foo.swift', 'Bar.swift'],
))
class Message {
  int? id;
}
''';

    final ParseResults results = parseSource(code);
    final PigeonOptions options = PigeonOptions.fromMap(results.pigeonOptions!);
    expect(options.swiftOut, <String>['Foo.swift', 'Bar.swift']);
    expect(options.swiftOutPaths, <String>['Foo.swift', 'Bar.swift']);
  });

  test('multiple swiftOut generation', () async {
    final completer = Completer<void>();
    const code = '''
@HostApi()
abstract class Api {
  void doSomething();
}
''';
    final Directory dir = Directory.systemTemp.createTempSync();
    try {
      final input = File(path.join(dir.path, 'input.dart'));
      input.writeAsStringSync(code);
      final String swift1 = path.join(dir.path, 'one.swift');
      final String swift2 = path.join(dir.path, 'two.swift');
      final int result = await Pigeon.runWithOptions(
        PigeonOptions(
          input: input.path,
          swiftOut: <String>[swift1, swift2],
          dartOut: path.join(dir.path, 'out.dart'),
          dartPackageName: 'test_package',
        ),
      );
      expect(result, equals(0));
      expect(File(swift1).existsSync(), isTrue);
      expect(File(swift2).existsSync(), isTrue);
      final String content1 = File(swift1).readAsStringSync();
      final String content2 = File(swift2).readAsStringSync();
      expect(content1, isNotEmpty);
      expect(content1, equals(content2));
      expect(content1, contains('protocol Api'));
      completer.complete();
    } finally {
      dir.deleteSync(recursive: true);
    }
    await completer.future;
  });

  test('multiple swift_out args generation', () async {
    final completer = Completer<void>();
    const code = '''
@HostApi()
abstract class Api {
  void doSomething();
}
''';
    final Directory dir = Directory.systemTemp.createTempSync();
    try {
      final input = File(path.join(dir.path, 'input.dart'));
      input.writeAsStringSync(code);
      final String swift1 = path.join(dir.path, 'one.swift');
      final String swift2 = path.join(dir.path, 'two.swift');
      final int result = await Pigeon.run(<String>[
        '--input',
        input.path,
        '--dart_out',
        path.join(dir.path, 'out.dart'),
        '--package_name',
        'test_package',
        '--swift_out',
        swift1,
        '--swift_out',
        swift2,
      ]);
      expect(result, equals(0));
      expect(File(swift1).existsSync(), isTrue);
      expect(File(swift2).existsSync(), isTrue);
      final String content1 = File(swift1).readAsStringSync();
      final String content2 = File(swift2).readAsStringSync();
      expect(content1, isNotEmpty);
      expect(content1, equals(content2));
      completer.complete();
    } finally {
      dir.deleteSync(recursive: true);
    }
    await completer.future;
  });

  test('return nullable', () {
    const code = '''
@HostApi()
abstract class Api {
  int? calc();
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis[0].methods[0].returnType.isNullable, isTrue);
  });

  test('nullable parameters', () {
    const code = '''
@HostApi()
abstract class Api {
  void calc(int? value);
}
''';
    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis[0].methods[0].parameters[0].type.isNullable, isTrue);
  });

  test('task queue specified', () {
    const code = '''
@HostApi()
abstract class Api {
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  int? calc();
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(
      results.root.apis[0].methods[0].taskQueueType,
      equals(TaskQueueType.serialBackgroundThread),
    );
  });

  test('task queue unspecified', () {
    const code = '''
@HostApi()
abstract class Api {
  int? calc();
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, isEmpty);
    expect(results.root.apis[0].methods[0].taskQueueType, equals(TaskQueueType.serial));
  });

  test('unsupported task queue on FlutterApi', () {
    const code = '''
@FlutterApi()
abstract class Api {
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  int? calc();
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('Unsupported TaskQueue specification'));
  });

  test('generator validation', () async {
    await withTempFileAsync('foo.dart', (File input) async {
      final generator = _ValidatorGeneratorAdapter(stdout);
      final int result = await Pigeon.run(
        <String>['--input', input.path],
        adapters: <GeneratorAdapter>[generator],
      );
      expect(generator.didCallValidate, isTrue);
      expect(result, isNot(0));
    });
  });

  test('generator validation skipped', () async {
    await withTempFileAsync('foo.dart', (File input) async {
      final generator = _ValidatorGeneratorAdapter(null);
      final int result = await Pigeon.run(
        <String>['--input', input.path, '--dart_out', 'foo.dart'],
        adapters: <GeneratorAdapter>[generator],
      );
      expect(generator.didCallValidate, isFalse);
      expect(result, equals(0));
    });
  });

  test('run with PigeonOptions', () async {
    await withTempFileAsync('foo.dart', (File input) async {
      final generator = _ValidatorGeneratorAdapter(null);
      final int result = await Pigeon.runWithOptions(
        PigeonOptions(input: input.path, dartOut: 'foo.dart'),
        adapters: <GeneratorAdapter>[generator],
      );
      expect(generator.didCallValidate, isFalse);
      expect(result, equals(0));
    });
  });

  test('unsupported non-positional parameters on FlutterApi', () {
    const code = '''
@FlutterApi()
abstract class Api {
  int? calc({int? anInt});
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(results.errors[0].message, contains('FlutterApi method parameters must be positional'));
  });

  test('unsupported optional parameters on FlutterApi', () {
    const code = '''
@FlutterApi()
abstract class Api {
  int? calc([int? anInt]);
}
''';

    final ParseResults results = parseSource(code);
    expect(results.errors, hasLength(1));
    expect(
      results.errors[0].message,
      contains('FlutterApi method parameters must not be optional'),
    );
  });

  test('simple parse ProxyApi', () {
    const code = '''
@ProxyApi()
abstract class MyClass {
  MyClass();
  late String aField;
  late void Function() aCallbackMethod;
  void aMethod();
}
''';
    final ParseResults parseResult = parseSource(code);
    expect(parseResult.errors, isEmpty);
    final Root root = parseResult.root;
    expect(root.apis, hasLength(1));

    final proxyApi = root.apis.single as AstProxyApi;
    expect(proxyApi.name, equals('MyClass'));
    expect(proxyApi.constructors.single.name, equals(''));
    expect(proxyApi.methods, hasLength(2));

    for (final Method method in proxyApi.methods) {
      if (method.location == ApiLocation.host) {
        expect(method.name, equals('aMethod'));
      } else if (method.location == ApiLocation.flutter) {
        expect(method.name, equals('aCallbackMethod'));
      }
    }
  });

  group('ProxyApi validation', () {
    test('error with using data class', () {
      const code = '''
class DataClass {
  late int input;
}

@ProxyApi()
abstract class MyClass {
  MyClass(DataClass input);
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, hasLength(1));
      expect(parseResult.errors.single.message, contains('ProxyApis do not support data classes'));
    });

    test('super class must be proxy api', () {
      const code = '''
class DataClass {
  late int input;
}

@ProxyApi()
abstract class MyClass extends DataClass {
  void aMethod();
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Super class of MyClass is not annotated with @ProxyApi'),
      );
    });

    test('interface must be proxy api', () {
      const code = '''
class DataClass {
  late int input;
}

@ProxyApi()
abstract class MyClass implements DataClass {
  void aMethod();
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Interface of MyClass is not annotated with a @ProxyApi'),
      );
    });

    test('unattached fields can not be inherited', () {
      const code = '''
@ProxyApi()
abstract class MyClass extends MyOtherClass { }

@ProxyApi()
abstract class MyOtherClass {
  late int aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'Unattached fields can not be inherited. Unattached field found for parent class: aField',
        ),
      );
    });

    test('api is not used as an attached field while having an unattached field', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  @attached
  late MyOtherClass anAttachedField;
}

@ProxyApi()
abstract class MyOtherClass {
  late int aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'ProxyApis with unattached fields can not be used as attached fields: anAttachedField',
        ),
      );
    });

    test('api is not used as an attached field while having a required Flutter method', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  @attached
  late MyOtherClass anAttachedField;
}

@ProxyApi()
abstract class MyOtherClass {
  late void Function() aCallbackMethod;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'ProxyApis with required callback methods can not be used as attached fields: anAttachedField',
        ),
      );
    });

    test('interfaces can only have callback methods', () {
      const code = '''
@ProxyApi()
abstract class MyClass implements MyOtherClass {
}

@ProxyApi()
abstract class MyOtherClass {
  MyOtherClass();
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'ProxyApis used as interfaces can only have callback methods: `MyClass` implements `MyOtherClass`',
        ),
      );
    });

    test('attached fields must be a ProxyApi', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  @attached
  late int aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(parseResult.errors[0].message, contains('Attached fields must be a ProxyApi: int'));
    });

    test('attached fields must not be nullable', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  @attached
  late MyClass? aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Attached fields must not be nullable: MyClass?'),
      );
    });

    test('callback methods with non-null return types must be non-null', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  late String Function()? aCallbackMethod;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'Callback methods that return a non-null value must be non-null: aCallbackMethod.',
        ),
      );
    });

    test('constructor parameters can share name of attached fields', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  MyClass(int aField);

  @attached
  late MyClass aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isEmpty);
    });

    test('constructor parameters can not share name of unattached fields', () {
      const code = '''
@ProxyApi()
abstract class MyClass {
  MyClass(int aField);

  late MyClass? aField;
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'Parameter names must not share a name with a field or callback method in constructor "" in API: "MyClass"',
        ),
      );
    });
  });

  group('removed EventChannelApi validation', () {
    test('reports actionable error when @EventChannelApi is used', () {
      const code = '''
@EventChannelApi()
abstract class EventChannelApi {
  int streamInts();
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, hasLength(1));
      expect(
        parseResult.errors.single.message,
        contains(
          '@EventChannelApi has been removed (in API "EventChannelApi"). Declare Stream<T> return types on @HostApi() methods instead.',
        ),
      );
    });
  });

  group('sealed inheritance validation', () {
    test('super class must be sealed', () {
      const code = '''
class DataClass {}
class ChildClass extends DataClass {
  ChildClass(this.input);
  int input;
}

@HostApi()
abstract class events {
  void aMethod(ChildClass param);
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Child class: "ChildClass" must extend a sealed class.'),
      );
    });

    test('super class must be sealed', () {
      const code = '''
sealed class DataClass {
  DataClass(this.input);
  int input;
}
class ChildClass extends DataClass {
  ChildClass(this.input);
  int input;
}

@HostApi()
abstract class events {
  void aMethod(ChildClass param);
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Sealed class: "DataClass" must not contain fields.'),
      );
    });

    test('swift description field error', () async {
      const code = '''
class Foo {
  String? description;
}

@HostApi()
abstract class Api {
  void method(Foo foo);
}
''';
      await withTempFileAsync('foo.dart', (File input) async {
        input.writeAsStringSync(code);
        final int result = await Pigeon.runWithOptions(
          PigeonOptions(
            input: input.path,
            swiftOut: path.join(input.parent.path, 'Foo.swift'),
            dartOut: path.join(input.parent.path, 'foo_out.dart'),
            dartPackageName: 'foo_package',
          ),
        );
        expect(result, isNot(0));
      });
    });
  });

  group('Dependency Validation', () {
    test(
      'FfigenConfigGeneratorAdapter validation passes if ffi, objective_c, ffigen exist',
      () async {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
        try {
          final pubspecFile = File('${tempDir.path}/pubspec.yaml');
          pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c: ^1.0.0
dev_dependencies:
  ffigen: ^20.0.0
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: '${tempDir.path}/lib/messages.dart',
              swiftOut: '${tempDir.path}/lib/messages.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
            ),
          );
          const adapter = FfigenConfigGeneratorAdapter();
          final List<Error> errors = adapter.validate(
            options,
            Root(apis: [], classes: [], enums: []),
          );
          expect(errors, isEmpty);
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test('FfigenConfigGeneratorAdapter validation fails if objective_c is missing', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
dev_dependencies:
  ffigen: ^20.0.0
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${tempDir.path}/lib/messages.dart',
            swiftOut: '${tempDir.path}/lib/messages.swift',
            swiftOptions: const SwiftOptions(useFfi: true),
            dartPackageName: 'my_package',
          ),
        );
        const adapter = FfigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isNotEmpty);
        expect(errors[0].message, contains('Missing required dependency "objective_c"'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'FfigenConfigGeneratorAdapter validation fails if runtime dependency is in dev_dependencies',
      () async {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
        try {
          final pubspecFile = File('${tempDir.path}/pubspec.yaml');
          pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
dev_dependencies:
  objective_c: ^1.0.0
  ffigen: ^20.0.0
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: '${tempDir.path}/lib/messages.dart',
              swiftOut: '${tempDir.path}/lib/messages.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
            ),
          );
          const adapter = FfigenConfigGeneratorAdapter();
          final List<Error> errors = adapter.validate(
            options,
            Root(apis: [], classes: [], enums: []),
          );
          expect(errors, isNotEmpty);
          expect(
            errors[0].message,
            contains('must be in "dependencies", but was found in "dev_dependencies"'),
          );
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test('FfigenConfigGeneratorAdapter validation fails if ffigen is missing', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c: ^1.0.0
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${tempDir.path}/lib/messages.dart',
            swiftOut: '${tempDir.path}/lib/messages.swift',
            swiftOptions: const SwiftOptions(useFfi: true),
            dartPackageName: 'my_package',
          ),
        );
        const adapter = FfigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isNotEmpty);
        expect(errors[0].message, contains('Missing required dev dependency "ffigen"'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('JnigenConfigGeneratorAdapter validation passes if jni and jnigen exist', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  jni: ^2.0.0
dev_dependencies:
  jnigen: ^20.0.0
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${tempDir.path}/lib/messages.dart',
            kotlinOut: '${tempDir.path}/lib/messages.kt',
            kotlinOptions: const KotlinOptions(useJni: true),
            dartPackageName: 'my_package',
          ),
        );
        const adapter = JnigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isEmpty);
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('JnigenConfigGeneratorAdapter validation fails if jni is missing', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_dependency_test_');
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('''
name: my_package
dev_dependencies:
  jnigen: ^20.0.0
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${tempDir.path}/lib/messages.dart',
            kotlinOut: '${tempDir.path}/lib/messages.kt',
            kotlinOptions: const KotlinOptions(useJni: true),
            dartPackageName: 'my_package',
          ),
        );
        const adapter = JnigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isNotEmpty);
        expect(errors[0].message, contains('Missing required dependency "jni"'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('validation fails if pubspec.yaml is not found', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_no_pubspec_test_');
      try {
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            swiftOut: '${tempDir.path}/lib/messages.swift',
            appDirectory: tempDir.path,
            swiftOptions: const SwiftOptions(useFfi: true),
          ),
        );
        const adapter = FfigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isNotEmpty);
        expect(errors[0].message, contains('Could not find pubspec.yaml'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('validation fails if pubspec.yaml is malformed', () async {
      final Directory tempDir = Directory.systemTemp.createTempSync(
        'pigeon_malformed_pubspec_test_',
      );
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('invalid_yaml: [unclosed list');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            swiftOut: '${tempDir.path}/lib/messages.swift',
            appDirectory: tempDir.path,
            swiftOptions: const SwiftOptions(useFfi: true),
          ),
        );
        const adapter = FfigenConfigGeneratorAdapter();
        final List<Error> errors = adapter.validate(
          options,
          Root(apis: [], classes: [], enums: []),
        );
        expect(errors, isNotEmpty);
        expect(errors[0].message, contains('Failed to read or parse'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('checkObjectiveCPubspecVersion returns null when constraint matches ObjCVersionCheck', () {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_objc_version_test_');
      try {
        File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c: ^9.6.2
''');
        final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
        File('${libDir.path}/messages.g.ffi.dart').writeAsStringSync(r'''
const _$objcVersionCheck = objc.ObjCVersionCheck(9, 6);
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${libDir.path}/messages.g.dart',
            swiftOut: '${libDir.path}/messages.g.swift',
            swiftOptions: const SwiftOptions(useFfi: true),
            dartPackageName: 'my_package',
          ),
        );
        expect(checkObjectiveCPubspecVersion(options), isNull);
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'checkObjectiveCPubspecVersion warns when constraint allows lower minor version than ObjCVersionCheck',
      () {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_objc_version_test_');
        try {
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c: ^9.5.0
''');
          final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
          File('${libDir.path}/messages.g.ffi.dart').writeAsStringSync(r'''
const _$objcVersionCheck = objc.ObjCVersionCheck(9, 6);
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: '${libDir.path}/messages.g.dart',
              swiftOut: '${libDir.path}/messages.g.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
            ),
          );
          final String? warning = checkObjectiveCPubspecVersion(options);
          expect(warning, isNotNull);
          expect(warning, contains('require package:objective_c ^9.6.0'));
          expect(warning, contains('ObjCVersionCheck(9, 6)'));
          expect(warning, contains('objective_c: ^9.5.0'));
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'checkJniPubspecVersion returns null when constraint matches JniVersionCheck and >=1.1.1',
      () {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_jni_version_test_');
        try {
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  jni: ^1.1.1
''');
          final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
          File('${libDir.path}/messages.g.jni.dart').writeAsStringSync(r'''
const _$jniVersionCheck = jni$_.JniVersionCheck(1, 1);
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: '${libDir.path}/messages.g.dart',
              kotlinOut: '${libDir.path}/Messages.g.kt',
              kotlinOptions: const KotlinOptions(useJni: true),
              dartPackageName: 'my_package',
            ),
          );
          expect(checkJniPubspecVersion(options), isNull);
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'checkJniPubspecVersion warns when constraint allows version below 1.1.1 floor or JniVersionCheck',
      () {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_jni_version_test_');
        try {
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  jni: ^1.1.0
''');
          final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
          File('${libDir.path}/messages.g.jni.dart').writeAsStringSync(r'''
const _$jniVersionCheck = jni$_.JniVersionCheck(1, 1);
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: '${libDir.path}/messages.g.dart',
              kotlinOut: '${libDir.path}/Messages.g.kt',
              kotlinOptions: const KotlinOptions(useJni: true),
              dartPackageName: 'my_package',
            ),
          );
          final String? warning = checkJniPubspecVersion(options);
          expect(warning, isNotNull);
          expect(warning, contains('require package:jni ^1.1.1'));
          expect(warning, contains('JniVersionCheck(1, 1)'));
          expect(warning, contains('jni: ^1.1.0'));
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test('checkObjectiveCPubspecVersion checks version key when dependency is a map', () {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_objc_version_test_');
      try {
        File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c:
    hosted: https://some-package-server.com
    version: ^9.5.0
''');
        final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
        File('${libDir.path}/messages.g.ffi.dart').writeAsStringSync(r'''
const _$objcVersionCheck = objc.ObjCVersionCheck(9, 6);
''');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'foo.dart',
            dartOut: '${libDir.path}/messages.g.dart',
            swiftOut: '${libDir.path}/messages.g.swift',
            swiftOptions: const SwiftOptions(useFfi: true),
            dartPackageName: 'my_package',
          ),
        );
        final String? warning = checkObjectiveCPubspecVersion(options);
        expect(warning, isNotNull);
        expect(warning, contains('require package:objective_c ^9.6.0'));
        expect(warning, contains('objective_c: ^9.5.0'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'checkObjectiveCPubspecVersion warns on disjoint major, higher major range, bare, and versionless hosted dependencies, and skips path dependencies',
      () {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_objc_version_test_');
        try {
          final libDir = Directory('${tempDir.path}/lib')..createSync(recursive: true);
          File('${libDir.path}/messages.g.ffi.dart').writeAsStringSync(r'''
const _$objcVersionCheck = objc.ObjCVersionCheck(9, 6);
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              dartOut: 'lib/messages.g.dart',
              swiftOut: 'lib/messages.g.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
              basePath: tempDir.path,
            ),
          );

          // Constraint allowing no valid version (^10.0.0)
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c: ^10.0.0
''');
          expect(
            checkObjectiveCPubspecVersion(options),
            allOf(isNotNull, contains('objective_c: ^10.0.0')),
          );

          // Constraint allowing a higher major (>=9.6.0 <11.0.0)
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c: ">=9.6.0 <11.0.0"
''');
          expect(
            checkObjectiveCPubspecVersion(options),
            allOf(isNotNull, contains('objective_c: >=9.6.0 <11.0.0')),
          );

          // Bare dependency (parsed as null -> treated as 'any')
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c:
''');
          expect(
            checkObjectiveCPubspecVersion(options),
            allOf(isNotNull, contains('objective_c: any')),
          );

          // Versionless hosted dependency (treated as 'any')
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c:
    hosted: https://some-package-server.com
''');
          expect(
            checkObjectiveCPubspecVersion(options),
            allOf(isNotNull, contains('objective_c: any')),
          );

          // Path dependency without version is skipped
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c:
    path: ../objective_c
''');
          expect(checkObjectiveCPubspecVersion(options), isNull);

          // dependency_overrides takes precedence over dependencies
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  objective_c: ^9.5.0
dependency_overrides:
  objective_c: ^9.6.0
''');
          expect(checkObjectiveCPubspecVersion(options), isNull);
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test('KotlinOptions serialization/deserialization with jniClassPaths', () {
      const options = KotlinOptions(jniClassPaths: <String>['foo/bar', 'baz.jar']);
      final Map<String, Object> map = options.toMap();
      expect(map['jniClassPaths'], equals(<String>['foo/bar', 'baz.jar']));

      final KotlinOptions roundTrip = KotlinOptions.fromMap(map);
      expect(roundTrip.jniClassPaths, equals(<String>['foo/bar', 'baz.jar']));
    });

    test('JnigenConfigGenerator generates custom classPaths', () {
      final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
      final sink = StringBuffer();
      final generator = JnigenConfigGenerator();
      final options = InternalJnigenConfigOptions(
        const InternalDartOptions(dartOut: 'lib/messages.dart', ignoreLints: false),
        const InternalKotlinOptions(
          kotlinOut: 'android/Messages.kt',
          jniClassPaths: <String>['foo/bar', 'baz.jar'],
        ),
        null,
        null,
      );
      generator.generate(options, root, sink, dartPackageName: 'foo_package');
      final output = sink.toString();
      expect(output, contains("classPath: [Uri.directory('foo/bar'), Uri.file('baz.jar')]"));
    });

    test('JnigenConfigGenerator only binds the Registrar for host APIs', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(name: 'MyHostApi', methods: <Method>[]),
          AstFlutterApi(name: 'MyFlutterApi', methods: <Method>[]),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      final generator = JnigenConfigGenerator();
      final options = InternalJnigenConfigOptions(
        const InternalDartOptions(dartOut: 'lib/messages.dart', ignoreLints: false),
        const InternalKotlinOptions(kotlinOut: 'android/Messages.kt', package: 'com.example'),
        null,
        null,
      );
      generator.generate(options, root, sink, dartPackageName: 'foo_package');
      final output = sink.toString();
      expect(output, isNot(contains("'com.example.MyHostApi',")));
      expect(output, contains("'com.example.MyHostApiRegistrar',"));
      expect(output, contains("'com.example.MyFlutterApi',"));
      expect(output, contains("'com.example.MyFlutterApiRegistrar',"));
    });

    test(
      'JnigenConfigGeneratorAdapter resolves relative output path using kotlinOptions.appDirectory',
      () {
        final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
        final sink = StringBuffer();
        const adapter = JnigenConfigGeneratorAdapter();
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            input: 'pigeons/messages.dart',
            dartOut: 'lib/src/messages.g.dart',
            kotlinOut: 'android/src/main/kotlin/com/example/Messages.g.kt',
            kotlinOptions: KotlinOptions(useJni: true, appDirectory: 'example/'),
          ),
        );

        adapter.generate(sink, options, root, FileType.na);
        final code = sink.toString();

        expect(code, contains("path: Uri.file('lib/src/messages.g.jni.dart')"));
      },
    );

    test(
      'FfigenConfigGeneratorAdapter resolves relative output path using swiftOptions.appDirectory',
      () {
        final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
        final sink = StringBuffer();
        const adapter = FfigenConfigGeneratorAdapter();
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            input: 'pigeons/messages.dart',
            dartOut: 'lib/src/messages.g.dart',
            swiftOut: 'darwin/Messages.g.swift',
            swiftOptions: SwiftOptions(useFfi: true, appDirectory: 'example/'),
          ),
        );

        adapter.generate(sink, options, root, FileType.na);
        final code = sink.toString();

        expect(code, contains("dartFile: Uri.file('../lib/src/messages.g.ffi.dart')"));
      },
    );

    test(
      'FfigenConfigGeneratorAdapter and JnigenConfigGeneratorAdapter prepend basePath when paths share a prefix or directory name with basePath',
      () {
        final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);

        final ffiSink = StringBuffer();
        const ffiAdapter = FfigenConfigGeneratorAdapter();
        final InternalPigeonOptions ffiOptions = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            input: 'pigeons/messages.dart',
            basePath: 'app',
            dartOut: 'app/lib/src/messages.g.dart',
            swiftOut: 'app_darwin/Messages.g.swift',
            swiftOptions: SwiftOptions(useFfi: true, configDirectory: 'app_config'),
          ),
        );
        ffiAdapter.generate(ffiSink, ffiOptions, root, FileType.na);
        final ffiCode = ffiSink.toString();
        expect(ffiCode, contains("dartFile: Uri.file('../app/lib/src/messages.g.ffi.dart')"));
        expect(ffiCode, contains("Uri.file('../app_darwin/Messages.g.swift')"));

        final jniSink = StringBuffer();
        const jniAdapter = JnigenConfigGeneratorAdapter();
        final InternalPigeonOptions jniOptions = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            input: 'pigeons/messages.dart',
            basePath: 'app',
            dartOut: 'app_bindings/lib/src/messages.g.dart',
            kotlinOut: 'app_android/Messages.g.kt',
            kotlinOptions: KotlinOptions(
              useJni: true,
              appDirectory: 'app_example',
              configDirectory: 'app_config',
            ),
          ),
        );
        jniAdapter.generate(jniSink, jniOptions, root, FileType.na);
        final jniCode = jniSink.toString();
        expect(jniCode, contains("path: Uri.file('../app_bindings/lib/src/messages.g.jni.dart')"));
        expect(jniCode, contains("androidExample: Uri.directory('../app_example')"));
      },
    );

    test(
      'checkObjectiveCPubspecVersion resolves dartOut when it shares a string prefix with basePath',
      () {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_objc_prefix_test_');
        try {
          final baseDir = Directory('${tempDir.path}/app')..createSync(recursive: true);
          File('${baseDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  ffi: ^2.0.0
  objective_c: ^9.5.0
''');
          final libDir = Directory('${baseDir.path}/app_bindings/lib')..createSync(recursive: true);
          File('${libDir.path}/messages.g.ffi.dart').writeAsStringSync(r'''
const _$objcVersionCheck = objc.ObjCVersionCheck(9, 6);
''');
          final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
            PigeonOptions(
              input: 'foo.dart',
              basePath: baseDir.path,
              dartOut: 'app_bindings/lib/messages.g.dart',
              swiftOut: 'app_bindings/lib/messages.g.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
            ),
          );
          final String? warning = checkObjectiveCPubspecVersion(options);
          expect(warning, isNotNull);
          expect(warning, contains('require package:objective_c ^9.6.0'));
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test('FfigenConfigGeneratorAdapter only lists the Setup class for host APIs', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(name: 'MyHostApi', methods: <Method>[]),
          AstFlutterApi(name: 'MyFlutterApi', methods: <Method>[]),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const adapter = FfigenConfigGeneratorAdapter();
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          input: 'pigeons/messages.dart',
          dartOut: 'lib/src/messages.g.dart',
          swiftOut: 'darwin/Messages.g.swift',
          swiftOptions: SwiftOptions(useFfi: true, appDirectory: 'example/'),
        ),
      );

      adapter.generate(sink, options, root, FileType.na);
      final code = sink.toString();

      expect(code, isNot(contains("'MyHostApi',")));
      expect(code, contains("'MyHostApiSetup',"));
      expect(code, isNot(contains("'MyFlutterApi',")));
      expect(code, contains("'MyFlutterApiBridge',"));
      expect(code, contains("'MyFlutterApiRegistrar',"));
    });

    test('SwiftGeneratorAdapter errors on TaskQueue when useFfi is true', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'Api',
            methods: <Method>[
              Method(
                name: 'foo',
                returnType: const TypeDeclaration.voidDeclaration(),
                parameters: <Parameter>[],
                taskQueueType: TaskQueueType.serialBackgroundThread,
                location: ApiLocation.host,
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      const adapter = SwiftGeneratorAdapter();
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          swiftOut: 'darwin/Messages.g.swift',
          swiftOptions: SwiftOptions(useFfi: true),
        ),
      );
      final List<Error> errors = adapter.validate(options, root);
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('Swift FFI does not support TaskQueue'));
    });

    test('KotlinGeneratorAdapter errors on TaskQueue when useJni is true', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'Api',
            methods: <Method>[
              Method(
                name: 'foo',
                returnType: const TypeDeclaration.voidDeclaration(),
                parameters: <Parameter>[],
                taskQueueType: TaskQueueType.serialBackgroundThread,
                location: ApiLocation.host,
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      const adapter = KotlinGeneratorAdapter();
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          kotlinOut: 'android/Messages.g.kt',
          kotlinOptions: KotlinOptions(useJni: true),
        ),
      );
      final List<Error> errors = adapter.validate(options, root);
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('Kotlin JNI does not support TaskQueue'));
    });

    test('KotlinGeneratorAdapter errors on JNI property name collisions', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'Api',
            methods: <Method>[
              Method(
                name: 'getFish',
                returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
                parameters: <Parameter>[],
                location: ApiLocation.host,
              ),
              Method(
                name: 'fish',
                returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                parameters: <Parameter>[],
                location: ApiLocation.host,
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      const adapter = KotlinGeneratorAdapter();
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          kotlinOut: 'android/Messages.g.kt',
          kotlinOptions: KotlinOptions(useJni: true),
        ),
      );
      final List<Error> errors = adapter.validate(options, root);
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('collides with method "fish" under JNI generation'));
    });

    test('JnigenConfigGeneratorAdapter errors on JNI property name collisions', () {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_collision_test_');
      try {
        final pubspecFile = File('${tempDir.path}/pubspec.yaml');
        pubspecFile.writeAsStringSync('''
name: my_package
dependencies:
  jni: ^1.0.0
dev_dependencies:
  jnigen: ^1.0.0
''');
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'Api',
              methods: <Method>[
                Method(
                  name: 'setFish',
                  returnType: const TypeDeclaration.voidDeclaration(),
                  parameters: <Parameter>[
                    Parameter(
                      name: 'value',
                      type: const TypeDeclaration(baseName: 'int', isNullable: false),
                    ),
                  ],
                  location: ApiLocation.host,
                ),
                Method(
                  name: 'fish',
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                  parameters: <Parameter>[],
                  location: ApiLocation.host,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        const adapter = JnigenConfigGeneratorAdapter();
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            dartOut: '${tempDir.path}/lib/messages.g.dart',
            kotlinOut: '${tempDir.path}/android/Messages.g.kt',
            kotlinOptions: const KotlinOptions(useJni: true),
            dartPackageName: 'my_package',
          ),
        );
        final List<Error> errors = adapter.validate(options, root);
        expect(errors, hasLength(1));
        expect(errors[0].message, contains('collides with method "fish" under JNI generation'));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
  });

  group('native interop validation', () {
    List<Error> validate(
      GeneratorAdapter adapter,
      String source, {
      SwiftOptions swiftOptions = const SwiftOptions(useFfi: true),
      KotlinOptions kotlinOptions = const KotlinOptions(useJni: true),
      NativeInteropTransport? nativeInteropTransport,
    }) {
      final ParseResults results = parseSource(source);
      expect(results.errors, isEmpty);
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        PigeonOptions(
          dartOut: 'lib/messages.g.dart',
          swiftOut: 'darwin/Messages.g.swift',
          swiftOptions: swiftOptions,
          kotlinOut: 'android/Messages.g.kt',
          kotlinOptions: kotlinOptions,
          nativeInteropTransport: nativeInteropTransport,
        ),
      );
      return adapter.validate(options, results.root);
    }

    const unsupportedFeaturesSource = '''
@HostApi()
abstract class Events {
  Stream<int> numbers();
}
''';

    test('Swift FFI allows Stream return types', () {
      final List<Error> errors = validate(const SwiftGeneratorAdapter(), unsupportedFeaturesSource);
      expect(errors, isEmpty);
    });

    test(
      'Swift FFI rejects streaming parameters named pigeonOnData/pigeonOnError/pigeonOnDone',
      () {
        final List<Error> errors = validate(const SwiftGeneratorAdapter(), '''
@HostApi()
abstract class Api {
  Stream<int> watch(String pigeonOnData, String pigeonOnError, String pigeonOnDone);
}
''');
        expect(errors.map((Error e) => e.message), <Matcher>[
          contains('Parameter "pigeonOnData" in streaming method "watch"'),
          contains('Parameter "pigeonOnError" in streaming method "watch"'),
          contains('Parameter "pigeonOnDone" in streaming method "watch"'),
        ]);
      },
    );

    test('Swift without FFI allows Stream return types', () {
      final List<Error> errors = validate(
        const SwiftGeneratorAdapter(),
        unsupportedFeaturesSource,
        swiftOptions: const SwiftOptions(),
      );
      expect(errors, isEmpty);
    });

    test('Swift FFI rejects ProxyApis', () {
      final List<Error> errors = validate(const SwiftGeneratorAdapter(), '''
@ProxyApi()
abstract class Proxy {
  Proxy();
}
''');
      expect(errors, hasLength(1));
      expect(
        errors[0].message,
        contains('Swift FFI does not support ProxyApis yet (in API "Proxy")'),
      );
    });

    test('Swift FFI rejects fields named after NSObject members', () {
      final List<Error> errors = validate(const SwiftGeneratorAdapter(), '''
class Data {
  Data(this.hash, this.isProxy, this.value);
  int hash;
  bool isProxy;
  String value;
}

@HostApi()
abstract class Api {
  Data data();
}
''');
      expect(errors.map((Error e) => e.message), <Matcher>[
        contains('Field "hash" is not allowed in class "Data" with Swift FFI'),
        contains('Field "isProxy" is not allowed in class "Data" with Swift FFI'),
      ]);
    });

    test('Swift FFI rejects host API parameters named wrappedError', () {
      final List<Error> errors = validate(const SwiftGeneratorAdapter(), '''
@HostApi()
abstract class Api {
  void report(String error, int wrappedError);
}
''');
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('Parameter "wrappedError" in method "report"'));
    });

    test('Swift FFI requires includeErrorClass', () {
      final List<Error> errors = validate(const SwiftGeneratorAdapter(), '''
@HostApi()
abstract class Api {
  void doIt();
}
''', swiftOptions: const SwiftOptions(useFfi: true, includeErrorClass: false));
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('Swift FFI requires `includeErrorClass: true`'));
    });

    test('Kotlin JNI allows Stream return types', () {
      final List<Error> errors = validate(
        const KotlinGeneratorAdapter(),
        unsupportedFeaturesSource,
      );
      expect(errors, isEmpty);
    });

    test('Kotlin JNI rejects streaming parameters named pigeonCallback', () {
      final List<Error> errors = validate(const KotlinGeneratorAdapter(), '''
@HostApi()
abstract class Api {
  Stream<int> watch(String pigeonCallback);
}
''');
      expect(errors, hasLength(1));
      expect(errors[0].message, contains('Parameter "pigeonCallback" in streaming method "watch"'));
    });

    test('Kotlin JNI allows zero-arg get* Stream<T> alongside matching method name', () {
      final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_stream_collision_');
      try {
        File('${tempDir.path}/pubspec.yaml').writeAsStringSync('''
name: my_package
dependencies:
  jni: ^1.0.0
dev_dependencies:
  jnigen: ^1.0.0
''');
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'Api',
              methods: <Method>[
                Method(
                  name: 'getEvents',
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                  parameters: <Parameter>[],
                  location: ApiLocation.host,
                  isStream: true,
                ),
                Method(
                  name: 'events',
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                  parameters: <Parameter>[],
                  location: ApiLocation.host,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            dartOut: '${tempDir.path}/lib/messages.g.dart',
            kotlinOut: '${tempDir.path}/android/Messages.g.kt',
            kotlinOptions: const KotlinOptions(useJni: true),
            dartPackageName: 'my_package',
          ),
        );
        expect(const JnigenConfigGeneratorAdapter().validate(options, root), isEmpty);
        expect(const KotlinGeneratorAdapter().validate(options, root), isEmpty);
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Kotlin without JNI allows Stream return types', () {
      final List<Error> errors = validate(
        const KotlinGeneratorAdapter(),
        unsupportedFeaturesSource,
        kotlinOptions: const KotlinOptions(),
      );
      expect(errors, isEmpty);
    });

    test('Kotlin JNI rejects ProxyApis', () {
      final List<Error> errors = validate(const KotlinGeneratorAdapter(), '''
@ProxyApi()
abstract class Proxy {
  Proxy();
}
''');
      expect(errors, hasLength(1));
      expect(
        errors[0].message,
        contains('Kotlin JNI does not support ProxyApis yet (in API "Proxy")'),
      );
    });

    const reservedMethodNamesSource = '''
@HostApi()
abstract class Api {
  int getInstance();
  void createWithNativeInteropApi();
  void pigeonResolveInstance();
  int pigeonEngineKey();
  int pigeonEngineKeyOf();
}

@FlutterApi()
abstract class Callbacks {
  void implement();
  void register();
  void dartApi();
  void pigeonResolveInstance();
}
''';

    final reservedMethodNameMatchers = <Matcher>[
      contains('Method name "getInstance" in API "Api"'),
      contains('Method name "createWithNativeInteropApi" in API "Api"'),
      contains('Method name "pigeonResolveInstance" in API "Api"'),
      contains('Method name "pigeonEngineKey" in API "Api"'),
      contains('Method name "pigeonEngineKeyOf" in API "Api"'),
      contains('Method name "implement" in API "Callbacks"'),
    ];

    test(
      'Dart rejects method names reserved by JNI interop code and allows register/dartApi on FlutterApi',
      () {
        final List<Error> errors = validate(
          const DartGeneratorAdapter(),
          reservedMethodNamesSource,
          swiftOptions: const SwiftOptions(),
        );
        expect(errors.map((Error e) => e.message), reservedMethodNameMatchers);
      },
    );

    test(
      'Dart rejects method names reserved by FFI interop code and allows register/dartApi on FlutterApi',
      () {
        final List<Error> errors = validate(
          const DartGeneratorAdapter(),
          reservedMethodNamesSource,
          kotlinOptions: const KotlinOptions(),
        );
        expect(errors.map((Error e) => e.message), reservedMethodNameMatchers);
      },
    );

    test('Dart allows those method names without native interop', () {
      final List<Error> errors = validate(
        const DartGeneratorAdapter(),
        reservedMethodNamesSource,
        swiftOptions: const SwiftOptions(),
        kotlinOptions: const KotlinOptions(),
      );
      expect(errors, isEmpty);
    });
  });

  group('constants parsing', () {
    test('valid constants', () {
      const code = '''
const String myString = 'hello';
const int myInt = 42;
const double myDouble = 3.14;
const bool myBool = true;
const int myNegativeInt = -10;
const double myNegativeDouble = -2.5;
const String myAdjacentString = 'hello ' 'world';
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isEmpty);
      expect(parseResult.root.constants.length, 7);

      final Constant myString = parseResult.root.constants[0];
      expect(myString.name, 'myString');
      expect(myString.type.baseName, 'String');
      expect(myString.value, 'hello');

      final Constant myInt = parseResult.root.constants[1];
      expect(myInt.name, 'myInt');
      expect(myInt.type.baseName, 'int');
      expect(myInt.value, 42);

      final Constant myDouble = parseResult.root.constants[2];
      expect(myDouble.name, 'myDouble');
      expect(myDouble.type.baseName, 'double');
      expect(myDouble.value, 3.14);

      final Constant myBool = parseResult.root.constants[3];
      expect(myBool.name, 'myBool');
      expect(myBool.type.baseName, 'bool');
      expect(myBool.value, true);

      final Constant myNegativeInt = parseResult.root.constants[4];
      expect(myNegativeInt.name, 'myNegativeInt');
      expect(myNegativeInt.type.baseName, 'int');
      expect(myNegativeInt.value, -10);

      final Constant myNegativeDouble = parseResult.root.constants[5];
      expect(myNegativeDouble.name, 'myNegativeDouble');
      expect(myNegativeDouble.type.baseName, 'double');
      expect(myNegativeDouble.value, -2.5);

      final Constant myAdjacentString = parseResult.root.constants[6];
      expect(myAdjacentString.name, 'myAdjacentString');
      expect(myAdjacentString.type.baseName, 'String');
      expect(myAdjacentString.value, 'hello world');
    });
    test('missing type annotation error', () {
      const code = '''
const myConst = 42;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Top-level constants must have an explicit type annotation.'),
      );
    });

    test('unsupported constant type error', () {
      const code = '''
const List<int> myConst = 42;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains(
          'Unsupported constant type: "List". Only String, int, double, and bool are supported.',
        ),
      );
    });

    test('constant value type mismatch error', () {
      const code = '''
const String myConst = 42;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Constant "myConst" type is String but value is int.'),
      );
    });

    test('unsupported expression type error', () {
      const code = '''
const int myConst = 1 + 2;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('Unsupported expression type BinaryExpressionImpl for constant initializer.'),
      );
    });

    test('string interpolation error', () {
      const code = r'''
const String myConst = 'hello ${1 + 2}';
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isNotEmpty);
      expect(
        parseResult.errors[0].message,
        contains('String interpolation is not supported in Pigeon constants.'),
      );
    });

    test('the minimum int and a negated bool', () {
      const code = '''
const int minInt = -9223372036854775808;
const bool notTrue = !true;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isEmpty);
      expect(parseResult.root.constants.map((Constant c) => c.value), <Object>[
        -9223372036854775808,
        false,
      ]);
    });

    test('the minimum int with digit separators', () {
      const code = '''
const int minInt = -9_223_372_036_854_775_808;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isEmpty);
      expect(parseResult.root.constants.single.value, -9223372036854775808);
    });

    test('numbers out of range are errors', () {
      const code = '''
const int tooLarge = 9223372036854775808;
const int tooSmall = -9223372036854775809;
const double huge = 1e309;
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors.map((Error e) => e.message), <Matcher>[
        contains('"9223372036854775808" does not fit in 64 bits'),
        contains('"-9223372036854775809" does not fit in 64 bits'),
        contains('"1e309" is too large for a double'),
      ]);
      expect(parseResult.errors.map((Error e) => e.lineNumber), <int>[1, 2, 3]);
    });

    test('an unsupported prefix operator is an error', () {
      const code = '''
const int myConst = -true;
''';
      final ParseResults parseResult = parseSource(code);
      expect(
        parseResult.errors.single.message,
        contains('Unsupported prefix operator "-" on type "bool".'),
      );
    });
  });

  group('Jnigen and Ffigen configDirectory placement', () {
    test('JnigenConfigGeneratorAdapter defaults target to plugin pubspec root level', () {
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          input: 'pigeons/messages.dart',
          kotlinOut: 'android/src/main/kotlin/com/example/Messages.kt',
          kotlinOptions: KotlinOptions(useJni: true),
          basePath: '.',
        ),
      );

      final String targetDir =
          options.kotlinOptions?.configDirectory ??
          options.configDirectory ??
          options.basePath ??
          '';
      final String configPath = getJnigenConfigPath(targetDir, options.input);
      expect(configPath, equals('./tool/pigeon/messages_jnigen_config.dart'));
    });

    test('JnigenConfigGeneratorAdapter uses explicit configDirectory', () {
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          input: 'pigeons/messages.dart',
          kotlinOut: 'android/src/main/kotlin/com/example/Messages.kt',
          kotlinOptions: KotlinOptions(useJni: true, configDirectory: 'custom/config/dir'),
          basePath: '.',
        ),
      );

      final String targetDir =
          options.kotlinOptions?.configDirectory ??
          options.configDirectory ??
          options.basePath ??
          '';
      final String configPath = getJnigenConfigPath(targetDir, options.input);
      expect(configPath, equals('custom/config/dir/tool/pigeon/messages_jnigen_config.dart'));
    });

    test('FfigenConfigGeneratorAdapter defaults target to plugin pubspec root level', () {
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          input: 'pigeons/messages.dart',
          swiftOut: 'ios/Classes/Messages.swift',
          swiftOptions: SwiftOptions(useFfi: true),
          basePath: '.',
        ),
      );

      final String targetDir =
          options.swiftOptions?.configDirectory ??
          options.configDirectory ??
          options.basePath ??
          '';
      final String configPath = getFfigenConfigPath(targetDir, options.input);
      expect(configPath, equals('./tool/pigeon/messages_ffigen_config.dart'));
    });

    test('FfigenConfigGeneratorAdapter uses explicit configDirectory', () {
      final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(
          input: 'pigeons/messages.dart',
          swiftOut: 'ios/Classes/Messages.swift',
          swiftOptions: SwiftOptions(useFfi: true, configDirectory: 'example/'),
          basePath: '.',
        ),
      );

      final String targetDir =
          options.swiftOptions?.configDirectory ??
          options.configDirectory ??
          options.basePath ??
          '';
      final String configPath = getFfigenConfigPath(targetDir, options.input);
      expect(configPath, equals('example/tool/pigeon/messages_ffigen_config.dart'));
    });

    test('JnigenConfigGenerator binds Registrar and Bridge in hybrid mode', () {
      final ParseResults parseResult = parseSource('''
enum MyEnum { one }
class MyData { int? x; }
@HostApi()
abstract class MyHostApi {
  int ping();
}
@FlutterApi()
abstract class MyFlutterApi {
  int pong();
}
''');
      expect(parseResult.errors, isEmpty);

      String generateConfig(NativeInteropTransport transport) {
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            input: 'pigeons/messages.dart',
            dartOut: 'lib/messages.dart',
            kotlinOut: 'android/src/main/kotlin/com/example/Messages.kt',
            kotlinOptions: const KotlinOptions(package: 'com.example', useJni: true),
            nativeInteropTransport: transport,
          ),
        );
        final buffer = StringBuffer();
        const JnigenConfigGeneratorAdapter().generate(
          buffer,
          options,
          parseResult.root,
          FileType.na,
        );
        return buffer.toString();
      }

      final String objectsConfig = generateConfig(NativeInteropTransport.objects);
      expect(objectsConfig, isNot(contains("'com.example.MyHostApi',")));
      expect(objectsConfig, contains("'com.example.MyHostApiRegistrar',"));
      expect(objectsConfig, contains("'com.example.MyFlutterApi',"));
      expect(objectsConfig, isNot(contains("'com.example.MyFlutterApiBridge',")));
      expect(objectsConfig, contains("'com.example.MyFlutterApiRegistrar',"));
      expect(objectsConfig, contains("'com.example.MyData',"));
      expect(objectsConfig, contains("'com.example.MyEnum',"));

      final String hybridConfig = generateConfig(NativeInteropTransport.hybrid);
      expect(hybridConfig, isNot(contains("'com.example.MyHostApi',")));
      expect(hybridConfig, contains("'com.example.MyHostApiRegistrar',"));
      expect(hybridConfig, isNot(contains("'com.example.MyFlutterApi',")));
      expect(hybridConfig, contains("'com.example.MyFlutterApiBridge',"));
      expect(hybridConfig, contains("'com.example.MyFlutterApiRegistrar',"));
      expect(hybridConfig, contains("'com.example.MyData',"));
      expect(hybridConfig, contains("'com.example.MyEnum',"));
    });

    test(
      'SwiftGeneratorAdapter errors on async HostApi parameter named completionHandler when useFfi is true',
      () {
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'Api',
              methods: <Method>[
                Method(
                  name: 'doWork',
                  isAsynchronous: true,
                  returnType: const TypeDeclaration.voidDeclaration(),
                  parameters: <Parameter>[
                    Parameter(
                      name: 'completionHandler',
                      type: const TypeDeclaration(baseName: 'int', isNullable: false),
                    ),
                  ],
                  location: ApiLocation.host,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        const adapter = SwiftGeneratorAdapter();
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            swiftOut: 'darwin/Messages.g.swift',
            swiftOptions: SwiftOptions(useFfi: true),
          ),
        );
        final List<Error> errors = adapter.validate(options, root);
        expect(errors, hasLength(1));
        expect(
          errors[0].message,
          contains(
            'Parameter "completionHandler" in asynchronous method "doWork" in API "Api" '
            'conflicts with the completion handler parameter that Swift FFI adds',
          ),
        );
      },
    );

    test('benchmark tool parses output lines and formats comparison table', () {
      expect(parseBenchmarkLine('unrelated log line'), isNull);
      final BenchmarkResult? channelResult = parseBenchmarkLine(
        'I/flutter (1234): PIGEON_BENCHMARK|{"name":"large_class","transport":"channel","median":1250.5,"p90":1500.0,"samples":200}',
      );
      final BenchmarkResult? interopResult = parseBenchmarkLine(
        'flutter: PIGEON_BENCHMARK|{"name":"large_class","transport":"native_interop","median":250.1,"p90":300.25,"samples":200}',
      );
      expect(channelResult, isNotNull);
      expect(channelResult!.name, 'large_class');
      expect(channelResult.transport, 'channel');
      expect(channelResult.median, 1250.5);
      expect(channelResult.p90, 1500.0);
      expect(channelResult.samples, 200);
      expect(interopResult, isNotNull);

      final List<String> tableLines = formatBenchmarkTable(<BenchmarkResult>[
        channelResult,
        interopResult!,
      ]);
      expect(
        tableLines,
        equals(<String>[
          '| Case | Channel median | Native interop median | Native interop p90 | Ratio |',
          '| :--- | ---: | ---: | ---: | ---: |',
          '| large_class | 1.25 ms | 250.10 µs | 300.25 µs | 5.00x |',
        ]),
      );
    });
  });

  test(
    'DartGeneratorAdapter writes .native_interop.g.dart companion file when native interop is enabled',
    () {
      final Directory dir = Directory.systemTemp.createTempSync();
      try {
        final String dartOutPath = path.join(dir.path, 'messages.g.dart');
        final String nativeInteropPath = path.join(dir.path, 'messages.native_interop.g.dart');
        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          PigeonOptions(
            dartOut: dartOutPath,
            swiftOut: path.join(dir.path, 'Messages.swift'),
            swiftOptions: const SwiftOptions(useFfi: true),
            dartPackageName: 'test_package',
          ),
        );
        const adapter = DartGeneratorAdapter();
        final sink = StringBuffer();
        adapter.generate(
          sink,
          options,
          Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]),
          FileType.na,
        );

        expect(
          sink.toString(),
          contains(
            "import './messages.g.dart'\n"
            "    if (dart.library.ffi) './messages.native_interop.g.dart'\n"
            '    as pigeon_native;',
          ),
        );
        final companionFile = File(nativeInteropPath);
        expect(companionFile.existsSync(), isTrue);
        expect(companionFile.readAsStringSync(), contains('class _PigeonFfiCodec'));

        // Verify validate rejects 'stdout' and empty dartOut when native interop is enabled.
        final emptyRoot = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
        expect(
          adapter.validate(
            InternalPigeonOptions.fromPigeonOptions(
              const PigeonOptions(dartOut: 'stdout', swiftOptions: SwiftOptions(useFfi: true)),
            ),
            emptyRoot,
          ),
          isNotEmpty,
        );
        expect(
          adapter.validate(
            InternalPigeonOptions.fromPigeonOptions(
              const PigeonOptions(dartOut: '', swiftOptions: SwiftOptions(useFfi: true)),
            ),
            emptyRoot,
          ),
          isNotEmpty,
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    },
  );

  group('HostApi Stream<T> parsing and validation', () {
    test('parses valid Stream<T> and @asyncCallback Stream<T> methods on @HostApi', () {
      const code = '''
class SensorReading {
  SensorReading(this.value);
  double value;
}

@HostApi()
abstract class SensorApi {
  Stream<SensorReading> readings({int intervalMs = 16});

  @asyncCallback
  Stream<List<int?>> rawBatches(String sensorId);
}
''';
      final ParseResults parseResult = parseSource(code);
      expect(parseResult.errors, isEmpty);
      final api = parseResult.root.apis.single as AstHostApi;
      expect(api.methods, hasLength(2));

      final Method readings = api.methods[0];
      expect(readings.name, 'readings');
      expect(readings.isStream, isTrue);
      expect(readings.isAsynchronous, isFalse);
      expect(readings.isAsynchronousCallback, isFalse);
      expect(readings.returnType.baseName, 'SensorReading');
      expect(readings.returnType.isClass, isTrue);
      expect(readings.parameters.single.name, 'intervalMs');

      final Method rawBatches = api.methods[1];
      expect(rawBatches.name, 'rawBatches');
      expect(rawBatches.isStream, isTrue);
      expect(rawBatches.isAsynchronous, isFalse);
      expect(rawBatches.isAsynchronousCallback, isTrue);
      expect(rawBatches.returnType.baseName, 'List');
      expect(parseResult.root.containsHostStream, isTrue);
      expect(parseResult.root.lists, contains('List<int?>'));
    });

    test('rejects invalid Stream declarations and placements', () {
      for (final (String source, String expectedMessage) in <(String, String)>[
        (
          '@HostApi()\nabstract class Api {\n  Stream watch();\n}',
          'Stream return types must specify a single type argument',
        ),
        (
          '@HostApi()\nabstract class Api {\n  Stream<void> watch();\n}',
          'Stream<void> is not supported',
        ),
        (
          '@HostApi()\nabstract class Api {\n  Stream<int>? watch();\n}',
          'Stream return types must not be nullable',
        ),
        (
          '@HostApi()\nabstract class Api {\n  @async\n  Stream<int> watch();\n}',
          'Stream methods are already asynchronous; remove @async',
        ),
        (
          '@HostApi()\nabstract class Api {\n  @async\n  @asyncCallback\n  Stream<int> watch();\n}',
          'Stream methods are already asynchronous; remove @async',
        ),
        (
          '@HostApi()\nabstract class Api {\n  @TaskQueue(type: TaskQueueType.serialBackgroundThread)\n  Stream<int> watch();\n}',
          '@TaskQueue is not supported on Stream methods',
        ),
        (
          '@HostApi()\nabstract class Api {\n  @asyncCallback\n  Stream<int> watch(String sink);\n}',
          'Parameter "sink" in @asyncCallback stream method "watch"',
        ),
        (
          '@HostApi()\nabstract class Api {\n  void push(Stream<int> values);\n}',
          'Stream is only supported as a HostApi method return type.',
        ),
        ('class Box {\n  Stream<int>? values;\n}', 'Unsupported datatype:"Stream" in class "Box".'),
        (
          '@FlutterApi()\nabstract class Api {\n  Stream<int> watch();\n}',
          'Stream return types are not supported in @FlutterApi yet',
        ),
        (
          '@ProxyApi()\nabstract class Api {\n  Stream<int> watch();\n}',
          'Stream return types are not supported in @ProxyApi',
        ),
      ]) {
        final ParseResults parseResult = parseSource(source);
        expect(
          parseResult.errors.map((Error e) => e.message),
          anyElement(contains(expectedMessage)),
          reason: 'Expected error "$expectedMessage" for:\n$source',
        );
      }
    });

    test('unsupported language generators reject Stream<T> methods', () {
      final ParseResults parseResult = parseSource('''
@HostApi()
abstract class Api {
  Stream<int> watch();
}
''');
      expect(parseResult.errors, isEmpty);
      final Root root = parseResult.root;

      const options = PigeonOptions(
        javaOut: 'Foo.java',
        objcHeaderOut: 'Foo.h',
        cppHeaderOut: 'Foo.h',
        gobjectHeaderOut: 'Foo.h',
      );
      final InternalPigeonOptions internalOptions = InternalPigeonOptions.fromPigeonOptions(
        options,
      );

      expect(
        const JavaGeneratorAdapter().validate(internalOptions, root).single.message,
        contains('Java does not support Stream return types'),
      );
      expect(
        const ObjcGeneratorAdapter().validate(internalOptions, root).single.message,
        contains('Objective-C does not support Stream return types'),
      );
      expect(
        const CppGeneratorAdapter().validate(internalOptions, root).single.message,
        contains('C++ does not support Stream return types'),
      );
      expect(
        const GObjectGeneratorAdapter().validate(internalOptions, root).single.message,
        contains('GObject does not support Stream return types'),
      );

      final InternalPigeonOptions dartJniOptions = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(dartOut: 'lib/foo.g.dart', kotlinOptions: KotlinOptions(useJni: true)),
      );
      expect(const DartGeneratorAdapter().validate(dartJniOptions, root), isEmpty);

      final InternalPigeonOptions dartFfiOptions = InternalPigeonOptions.fromPigeonOptions(
        const PigeonOptions(dartOut: 'lib/foo.g.dart', swiftOptions: SwiftOptions(useFfi: true)),
      );
      expect(const DartGeneratorAdapter().validate(dartFfiOptions, root), isEmpty);
    });

    test('parses multiple @HostApi classes with colliding Stream method names', () {
      const code = '''
@HostApi()
abstract class FirstStreamApi {
  Stream<int> watch();
  @asyncCallback
  Stream<String> events(String filter);
}

@HostApi()
abstract class SecondStreamApi {
  Stream<String> watch();
  @asyncCallback
  Stream<int> events(int limit);
}
''';
      final ParseResults results = parseSource(code);
      expect(results.errors, isEmpty);
      expect(results.root.apis.length, 2);
      expect(results.root.containsHostStream, isTrue);
      final first = results.root.apis[0] as AstHostApi;
      final second = results.root.apis[1] as AstHostApi;
      expect(first.name, 'FirstStreamApi');
      expect(second.name, 'SecondStreamApi');
      expect(first.methods.map((Method m) => m.name), <String>['watch', 'events']);
      expect(second.methods.map((Method m) => m.name), <String>['watch', 'events']);
      expect(first.methods.every((Method m) => m.isStream), isTrue);
      expect(second.methods.every((Method m) => m.isStream), isTrue);
    });
  });

  group('JNIgen execution and error reporting', () {
    test('JnigenConfigGenerator does not emit a Java pre-skip guard or logging imports', () {
      final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
      final sink = StringBuffer();
      const JnigenConfigGeneratorAdapter().generate(
        sink,
        InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            input: 'pigeons/messages.dart',
            dartOut: 'lib/messages.g.dart',
            kotlinOut: 'android/Messages.g.kt',
            kotlinOptions: KotlinOptions(useJni: true),
          ),
        ),
        root,
        FileType.na,
      );
      final generated = sink.toString();
      expect(generated, isNot(contains('_hasJava')));
      expect(generated, isNot(contains('package:logging')));
      expect(generated, isNot(contains('package:path')));
      expect(generated, isNot(contains('Level.ALL')));
      expect(generated, isNot(contains('avoid_print')));
      expect(generated, contains('await generator.generate();'));
    });

    test(
      'runWithOptions finishes generation and surfaces JNIgen stdout, stderr, and hints to errorSink',
      () async {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_jnigen_error_test_');
        try {
          File(path.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: my_package
environment:
  sdk: ^3.0.0
dependencies:
  jni: ^1.0.0
dev_dependencies:
  jnigen: ^1.0.0
''');
          File(path.join(tempDir.path, 'lib', 'messages.g.jni.dart'))
            ..createSync(recursive: true)
            ..writeAsStringSync('// JniVersionCheck(1, 0)\n');
          final inputFile = File(path.join(tempDir.path, 'messages.dart'))
            ..writeAsStringSync('''
import 'package:pigeon/pigeon.dart';

@HostApi()
abstract class Api {
  int ping();
}
''');
          // Write a failing JNIgen config script in a custom configDirectory under
          // basePath and invoke runWithOptions without JnigenConfigGeneratorAdapter
          // so _runJnigen executes our failing script.
          final configFile = File(
            path.join(tempDir.path, 'custom_cfg', 'tool', 'pigeon', 'messages_jnigen_config.dart'),
          )..createSync(recursive: true);
          configFile.writeAsStringSync('''
import 'dart:io';

void main() {
  stdout.writeln('Gradle task failed.');
  stderr.writeln('SDK location not found. Define a valid SDK location.');
  exit(1);
}
''');

          final errorBuffer = StringBuffer();
          final int exitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              dartOut: 'lib/messages.g.dart',
              kotlinOut: 'android/Messages.g.kt',
              kotlinOptions: const KotlinOptions(
                useJni: true,
                appDirectory: '',
                configDirectory: 'custom_cfg',
              ),
              dartPackageName: 'my_package',
            ),
            adapters: const <GeneratorAdapter>[DartGeneratorAdapter(), KotlinGeneratorAdapter()],
            errorSink: errorBuffer,
          );

          expect(exitCode, equals(1));
          // Dart and Kotlin outputs, as well as post-run pubspec version warnings,
          // still complete even when JNIgen fails.
          expect(File(path.join(tempDir.path, 'lib', 'messages.g.dart')).existsSync(), isTrue);
          expect(File(path.join(tempDir.path, 'android', 'Messages.g.kt')).existsSync(), isTrue);
          final errorOutput = errorBuffer.toString();
          expect(errorOutput, contains('Error: JNIgen failed while running'));
          expect(errorOutput, contains('Gradle task failed.'));
          expect(errorOutput, contains('SDK location not found.'));
          expect(errorOutput, contains('Possible causes and settings to check:'));
          expect(errorOutput, contains('ANDROID_HOME'));
          expect(errorOutput, contains('ANDROID_SDK_ROOT'));
          expect(errorOutput, contains('JAVA_HOME'));
          expect(errorOutput, contains("currently './'"));
          expect(errorOutput, contains('jniClassPaths'));
          expect(errorOutput, contains('KotlinOptions.package'));
          expect(errorOutput, contains('Warning:'));
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'runWithOptions skips JNIgen and FFIgen config generation and execution when dartOut or host output is missing or stdout',
      () async {
        final Directory tempDir = Directory.systemTemp.createTempSync('pigeon_host_only_interop_');
        try {
          final inputFile = File(path.join(tempDir.path, 'messages.dart'))
            ..writeAsStringSync('''
import 'package:pigeon/pigeon.dart';

@HostApi()
abstract class Api {
  int ping();
}
''');

          final errorBuffer = StringBuffer();
          final int kotlinExitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              kotlinOut: 'android/Messages.g.kt',
              kotlinOptions: const KotlinOptions(useJni: true),
            ),
            errorSink: errorBuffer,
          );
          expect(kotlinExitCode, equals(0));
          expect(errorBuffer.toString(), isEmpty);
          expect(File(path.join(tempDir.path, 'android', 'Messages.g.kt')).existsSync(), isTrue);
          expect(
            File(
              path.join(tempDir.path, 'tool', 'pigeon', 'messages_jnigen_config.dart'),
            ).existsSync(),
            isFalse,
          );

          final int swiftExitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              swiftOut: 'ios/Messages.g.swift',
              swiftOptions: const SwiftOptions(useFfi: true),
            ),
            errorSink: errorBuffer,
          );
          expect(swiftExitCode, equals(0));
          expect(errorBuffer.toString(), isEmpty);
          expect(File(path.join(tempDir.path, 'ios', 'Messages.g.swift')).existsSync(), isTrue);
          expect(
            File(
              path.join(tempDir.path, 'tool', 'pigeon', 'messages_ffigen_config.dart'),
            ).existsSync(),
            isFalse,
          );

          final int kotlinStdoutExitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              dartOut: 'lib/messages.g.dart',
              kotlinOut: 'stdout',
              kotlinOptions: const KotlinOptions(useJni: true),
              dartPackageName: 'my_package',
            ),
            errorSink: errorBuffer,
          );
          expect(kotlinStdoutExitCode, equals(0));
          expect(errorBuffer.toString(), isEmpty);
          expect(File(path.join(tempDir.path, 'lib', 'messages.g.dart')).existsSync(), isTrue);
          expect(
            File(
              path.join(tempDir.path, 'tool', 'pigeon', 'messages_jnigen_config.dart'),
            ).existsSync(),
            isFalse,
          );

          final int swiftStdoutExitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              dartOut: 'lib/messages.g.dart',
              swiftOut: 'stdout',
              swiftOptions: const SwiftOptions(useFfi: true),
              dartPackageName: 'my_package',
            ),
            errorSink: errorBuffer,
          );
          expect(swiftStdoutExitCode, equals(0));
          expect(errorBuffer.toString(), isEmpty);
          expect(
            File(
              path.join(tempDir.path, 'tool', 'pigeon', 'messages_ffigen_config.dart'),
            ).existsSync(),
            isFalse,
          );

          final stdoutErrorBuffer = StringBuffer();
          final int stdoutExitCode = await Pigeon.runWithOptions(
            PigeonOptions(
              input: inputFile.path,
              basePath: tempDir.path,
              dartOut: 'stdout',
              kotlinOut: 'android/Messages.g.kt',
              kotlinOptions: const KotlinOptions(useJni: true),
            ),
            errorSink: stdoutErrorBuffer,
          );
          expect(stdoutExitCode, equals(1));
          expect(stdoutErrorBuffer.toString(), contains('requires a file path for dartOut'));
          expect(
            File(
              path.join(tempDir.path, 'tool', 'pigeon', 'messages_jnigen_config.dart'),
            ).existsSync(),
            isFalse,
          );
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'InternalPigeonOptions resolves jniFileSpecificClassNameComponent from Kotlin options',
      () {
        final InternalPigeonOptions explicit = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            dartOut: 'lib/messages.g.dart',
            kotlinOut: 'android/KotlinFile.g.kt',
            swiftOut: 'ios/SwiftFile.g.swift',
            kotlinOptions: KotlinOptions(
              useJni: true,
              fileSpecificClassNameComponent: 'CustomKotlinPrefix',
            ),
            swiftOptions: SwiftOptions(
              useFfi: true,
              fileSpecificClassNameComponent: 'CustomSwiftPrefix',
            ),
          ),
        );
        expect(explicit.dartOptions?.jniFileSpecificClassNameComponent, 'CustomKotlinPrefix');
        expect(explicit.dartOptions?.fileSpecificClassNameComponent, 'CustomSwiftPrefix');

        final InternalPigeonOptions derived = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            dartOut: 'lib/messages.g.dart',
            kotlinOut: 'android/AndroidMessages.g.kt',
            swiftOut: 'ios/DarwinMessages.g.swift',
            kotlinOptions: KotlinOptions(useJni: true),
            swiftOptions: SwiftOptions(useFfi: true),
          ),
        );
        expect(derived.dartOptions?.jniFileSpecificClassNameComponent, 'AndroidMessages');
        expect(derived.dartOptions?.fileSpecificClassNameComponent, 'DarwinMessages');

        final InternalPigeonOptions disabled = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            dartOut: 'lib/messages.g.dart',
            kotlinOut: 'android/AndroidMessages.g.kt',
            kotlinOptions: KotlinOptions(),
          ),
        );
        expect(disabled.dartOptions?.jniFileSpecificClassNameComponent, isNull);
      },
    );

    test(
      'JnigenConfigGenerator and FfigenConfigGenerator include stream classes iff root has host streams',
      () {
        final streamRoot = Root(
          apis: <Api>[
            AstHostApi(
              name: 'StreamApi',
              methods: <Method>[
                Method(
                  name: 'numbers',
                  location: ApiLocation.host,
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                  isStream: true,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final plainRoot = Root(
          apis: <Api>[
            AstHostApi(
              name: 'PlainApi',
              methods: <Method>[
                Method(
                  name: 'ping',
                  location: ApiLocation.host,
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );

        final InternalPigeonOptions options = InternalPigeonOptions.fromPigeonOptions(
          const PigeonOptions(
            dartOut: 'lib/streams.g.dart',
            kotlinOut: 'android/Streams.g.kt',
            swiftOut: 'ios/Streams.g.swift',
            kotlinOptions: KotlinOptions(package: 'com.example', useJni: true),
            swiftOptions: SwiftOptions(useFfi: true),
          ),
        );

        final jniStreamSink = StringBuffer();
        const JnigenConfigGeneratorAdapter().generate(
          jniStreamSink,
          options,
          streamRoot,
          FileType.na,
        );
        final jniStreamConfig = jniStreamSink.toString();
        expect(jniStreamConfig, contains('com.example.StreamsPigeonIntStreamCallback'));
        expect(jniStreamConfig, isNot(contains('com.example.StreamsPigeonStreamCallback')));
        expect(jniStreamConfig, contains('com.example.StreamsPigeonStreamCancelHandle'));

        final jniPlainSink = StringBuffer();
        const JnigenConfigGeneratorAdapter().generate(
          jniPlainSink,
          options,
          plainRoot,
          FileType.na,
        );
        final jniPlainConfig = jniPlainSink.toString();
        expect(jniPlainConfig, isNot(contains('PigeonStreamCallback')));
        expect(jniPlainConfig, isNot(contains('PigeonStreamCancelHandle')));

        final ffiStreamSink = StringBuffer();
        const FfigenConfigGeneratorAdapter().generate(
          ffiStreamSink,
          options,
          streamRoot,
          FileType.na,
        );
        final ffiStreamConfig = ffiStreamSink.toString();
        expect(ffiStreamConfig, contains('StreamsPigeonStreamCancelHandle'));

        final ffiPlainSink = StringBuffer();
        const FfigenConfigGeneratorAdapter().generate(
          ffiPlainSink,
          options,
          plainRoot,
          FileType.na,
        );
        final ffiPlainConfig = ffiPlainSink.toString();
        expect(ffiPlainConfig, isNot(contains('PigeonStreamCancelHandle')));
      },
    );
  });
}
