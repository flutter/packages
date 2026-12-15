// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:pigeon/pigeon.dart';
import 'package:pigeon/src/ast.dart';
import 'package:pigeon/src/cpp/cpp_generator.dart';
import 'package:pigeon/src/cpp/ffigen_config_generator.dart';
import 'package:pigeon/src/dart/dart_generator.dart';
import 'package:pigeon/src/generator_tools.dart';
import 'package:pigeon/src/pigeon_lib_internal.dart';
import 'package:test/test.dart';

void main() {
  late Directory directory;
  late Root root;
  setUpAll(() {
    final ParseResults parsed = Pigeon.setup().parseFile('pigeons/cpp_native_interop_tests.dart');
    expect(parsed.errors, isEmpty);
    root = parsed.root;
  });
  setUp(() {
    directory = Directory.systemTemp.createTempSync('pigeon_cpp_interop_');
    File(path.join(directory.path, 'pubspec.yaml')).writeAsStringSync('''
name: test_package
dependencies:
  ffi: ^2.2.0
  meta: ^1.9.0
dev_dependencies:
  ffigen: 22.0.0
''');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  InternalPigeonOptions options({
    CppOptions cpp = const CppOptions(useFfi: true, namespace: 'example'),
    NativeInteropTransport transport = NativeInteropTransport.hybrid,
    bool outputs = true,
  }) => InternalPigeonOptions.fromPigeonOptions(
    PigeonOptions(
      input: 'api.dart',
      dartOut: outputs ? path.join(directory.path, 'messages.dart') : null,
      cppHeaderOut: outputs ? path.join(directory.path, 'messages.h') : null,
      cppSourceOut: outputs ? path.join(directory.path, 'messages.cpp') : null,
      appDirectory: directory.path,
      dartPackageName: 'test_package',
      cppOptions: cpp,
      // ignore: invalid_use_of_visible_for_testing_member
      nativeInteropTransport: transport,
    ),
  );

  test('validates the consumer and required outputs before FFIgen', () {
    const adapter = CppFfigenConfigGeneratorAdapter();
    expect(adapter.validate(options(), root), isEmpty);
    expect(
      adapter.validate(options(outputs: false), root).map((Error e) => e.message),
      contains(contains('requires file paths')),
    );
    expect(
      adapter
          .validate(options(transport: NativeInteropTransport.objects), root)
          .map((Error e) => e.message),
      contains(contains('only the hybrid transport')),
    );
    for (final library in <String>['', '../library', r'C:\library.dll', "a'b"]) {
      expect(
        adapter
            .validate(options(cpp: CppOptions(useFfi: true, ffiLibraryName: library)), root)
            .map((Error e) => e.message),
        contains(contains('library base name')),
      );
    }
    File(path.join(directory.path, 'pubspec.yaml')).writeAsStringSync('name: test_package\n');
    expect(
      adapter.validate(options(), root).map((Error e) => e.message),
      containsAll(<Matcher>[contains('"ffi"'), contains('"ffigen"')]),
    );
  });

  test('C symbols are independent of checkout and distinguish namespaces', () {
    InternalCppOptions cpp(String header, String namespace) => InternalCppOptions.fromCppOptions(
      CppOptions(useFfi: true, namespace: namespace),
      cppHeaderOut: header,
      cppSourceOut: 'messages.cpp',
    );
    expect(
      cppFfiPrefix('package', cpp('/first/messages.h', 'a_b')),
      cppFfiPrefix('package', cpp('/second/messages.h', 'a_b')),
    );
    expect(
      cppFfiPrefix('package', cpp('messages.h', 'a_b')),
      isNot(cppFfiPrefix('package', cpp('messages.h', 'a::b'))),
    );
    expect(cppFfiMember('A_B', 'C'), isNot(cppFfiMember('A', 'B_C')));
  });

  test('the ABI has typed arguments and one buffer for complex values', () {
    final sink = StringBuffer();
    CppFfiHeaderGenerator().generate(
      options().cppOptions!,
      root,
      sink,
      dartPackageName: 'test_package',
    );
    final header = sink.toString();
    expect(
      header,
      contains(
        '10_CppTestApi_5_mixed(void* instance, int64_t arg0, const uint8_t* arg2, size_t arg2_length, const uint8_t* buffer, size_t buffer_length)',
      ),
    );
    expect(header, contains('const int32_t* arg0, size_t arg0_length, uint8_t arg0_is_null'));
    expect(header, contains('int64_t request_id, PigeonCppReply reply'));
    expect(header, contains('13_CppFlutterApi_acknowledge'));
    expect(header, isNot(contains('#include <flutter/')));
    expect(header, isNot(contains('std::')));
  });

  test('FFIgen preserves result fields, namespaced callbacks, and finalizer addresses', () {
    final InternalPigeonOptions internal = options();
    final sink = StringBuffer();
    CppFfigenConfigGenerator().generate(
      InternalCppFfigenConfigOptions(
        cppOptions: internal.cppOptions!,
        headerPath: cppFfiHeaderPath(internal.cppOptions!.cppHeaderOut),
        dartPath: internal.dartOptions!.dartOut!,
        configPath: getCppFfigenConfigPath(directory.path, 'api.dart'),
      ),
      root,
      sink,
      dartPackageName: 'test_package',
    );
    expect(sink.toString(), contains("node.originalName == 'PigeonCppResult'"));
    expect(sink.toString(), contains('Callbacks_'));
    expect(sink.toString(), contains('node.exposeSymbolAddress'));
    expect(sink.toString(), contains('messages.cpp_ffi.dart'));
    expect(
      getCppFfigenConfigPath('example', 'api.dart'),
      'example/tool/pigeon/api_cpp_ffigen_config.dart',
    );
    expect(getCppFfigenConfigPath('example'), 'example/tool/pigeon/cpp_ffigen_config.dart');
  });

  test('the main Dart file remains usable without loading dart:ffi', () {
    final sink = StringBuffer();
    const DartGenerator().generate(
      options().dartOptions!,
      root,
      sink,
      dartPackageName: 'test_package',
    );
    expect(sink.toString(), contains("if (dart.library.ffi) './messages.native_interop.dart'"));
    expect(sink.toString(), isNot(contains("import 'dart:ffi'")));
    expect(sink.toString(), contains('Future<int> add('));
  });

  test('synchronous Host APIs omit asynchronous reply state', () {
    final ParseResults parsed = Pigeon.setup().parseFile(
      'pigeons/cpp_native_interop_sync_tests.dart',
    );
    expect(parsed.errors, isEmpty);
    for (final (input, hasAsync) in <(Root, bool)>[(parsed.root, false), (root, true)]) {
      final cpp = StringBuffer();
      const CppGenerator().generate(
        OutputFileOptions<InternalCppOptions>(
          fileType: FileType.source,
          languageOptions: options().cppOptions!,
        ),
        input,
        cpp,
        dartPackageName: 'test_package',
      );
      expect(cpp.toString().contains('struct PigeonFfiReply'), hasAsync);
      expect(cpp.toString().contains('registration->Cancel();'), hasAsync);
      expect(cpp.toString().contains('#include <atomic>'), hasAsync);
      expect(cpp.toString(), contains('PigeonFfiLease lease(registration->gate)'));
      final dart = StringBuffer();
      const DartGenerator().generateNativeInterop(
        options().dartOptions!,
        input,
        dart,
        dartPackageName: 'test_package',
      );
      expect(dart.toString().contains('_pigeonCppCallAsync'), hasAsync);
    }
  });

  test('C++ coexists with Swift and JNI without changing their platform routing', () {
    final sink = StringBuffer();
    const DartGenerator().generateNativeInterop(
      const InternalDartOptions(
        ignoreLints: false,
        dartOut: 'messages.dart',
        useCppFfi: true,
        useFfi: true,
        useJni: true,
        ffiErrorClassName: 'PigeonError',
        jniErrorClassName: 'FlutterError',
      ),
      root,
      sink,
      dartPackageName: 'test_package',
    );
    final code = sink.toString();
    expect(code, contains("import './messages.cpp_ffi.dart' as cpp;"));
    expect(code, contains("import './messages.ffi.dart'"));
    expect(code, contains("import './messages.jni.dart'"));
    expect(code, contains('if (Platform.isAndroid)'));
    expect(code, contains('Platform.isIOS || Platform.isMacOS'));
    expect(code, contains('if (!(Platform.isAndroid || Platform.isIOS || Platform.isMacOS))'));
    expect(code, contains('if (_cppApi != null)'));
    expect(code, contains('if (_jniApi != null)'));
    expect(code, contains('if (_ffiApi != null)'));
    expect(code, contains('_cppFinalizer.attach(this, cppApi)'));
  });

  test('Flutter-only generation omits Host result readers and engine affinity', () {
    final input = File(path.join(directory.path, 'flutter_only.dart'))
      ..writeAsStringSync('''
import 'package:pigeon/pigeon.dart';
@FlutterApi()
abstract class Notifications {
  void changed(int value);
}
''');
    final Root flutterRoot = Pigeon.setup().parseFile(input.path).root;
    final sink = StringBuffer();
    const DartGenerator().generateNativeInterop(
      options().dartOptions!,
      flutterRoot,
      sink,
      dartPackageName: 'test_package',
    );
    expect(sink.toString(), contains('NativeCallable<_PigeonCppNotificationsMethod0>.listener'));
    expect(sink.toString(), isNot(contains('_pigeonCppRead')));
    expect(sink.toString(), isNot(contains('PlatformDispatcher')));
    expect(sink.toString(), isNot(contains('_pigeonEngineAffinity')));
  });

  test('FFIgen config escapes paths that contain quotes and dollar signs', () {
    final sink = StringBuffer();
    CppFfigenConfigGenerator().generate(
      InternalCppFfigenConfigOptions(
        cppOptions: options().cppOptions!,
        headerPath: r"output/a'b$/messages.ffi.h",
        dartPath: 'output/messages.dart',
        configPath: 'output/config.dart',
      ),
      root,
      sink,
      dartPackageName: 'test_package',
    );
    expect(sink.toString(), contains(r"a\'b\$/messages.ffi.h"));
  });
}
