// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:path/path.dart' as path;

import '../ast.dart';
import '../generator.dart';
import '../generator_tools.dart';
import 'cpp_generator.dart';

/// Options for the C++ FFIgen configuration script.
class InternalCppFfigenConfigOptions extends InternalOptions {
  /// Creates configuration options with already resolved output paths.
  const InternalCppFfigenConfigOptions({
    required this.cppOptions,
    required this.headerPath,
    required this.dartPath,
    required this.configPath,
  });

  /// C++ generator options.
  final InternalCppOptions cppOptions;

  /// Path to the C ABI header.
  final String headerPath;

  /// Path to the main Dart output.
  final String dartPath;

  /// Path to this configuration script.
  final String configPath;
}

/// Path distinct from the Swift FFIgen configuration for the same input.
String getCppFfigenConfigPath(String directory, [String? input]) {
  return getFfigenConfigPath(directory, input)
      .replaceFirst('_ffigen_config.dart', '_cpp_ffigen_config.dart')
      .replaceFirst('/ffigen_config.dart', '/cpp_ffigen_config.dart');
}

/// Generates the programmatic FFIgen configuration for the C ABI.
class CppFfigenConfigGenerator extends Generator<InternalCppFfigenConfigOptions> {
  @override
  void generate(
    InternalCppFfigenConfigOptions generatorOptions,
    Root root,
    StringSink sink, {
    required String dartPackageName,
  }) {
    final indent = Indent();
    if (generatorOptions.cppOptions.copyrightHeader != null) {
      addLines(indent, generatorOptions.cppOptions.copyrightHeader!, linePrefix: '// ');
    }
    String literal(String value) => "'${escapeStringSingleQuotes(value)}'";
    String relative(String target) =>
        makeRelative(target, path.dirname(generatorOptions.configPath));
    final String prefix = cppFfiPrefix(dartPackageName, generatorOptions.cppOptions);
    indent.format('''
// ${getGeneratedCodeWarning()}
// $seeAlsoWarning
// ignore_for_file: depend_on_referenced_packages

import 'dart:io';
import 'package:ffigen/ffigen.dart' as fg;

Future<void> main() async {
  final Uri directory = Platform.script.resolve('.');
  await fg.FfiGenerator(
    input: fg.Input(entryPoints: <Uri>[directory.resolve(${literal(relative(generatorOptions.headerPath))})]),
    output: fg.Output(
      dart: fg.DartOutput(path: directory.resolve(${literal(relative('${path.withoutExtension(generatorOptions.dartPath)}.cpp_ffi.dart'))})),
      style: const fg.DynamicLibraryBindings(wrapperName: 'PigeonCppBindings'),
    ),
    visitors: <fg.Visitor>[
      fg.Visitor(struct: (fg.Struct node) {
        node.isIncluded = node.originalName == 'PigeonCppResult' || node.originalName.startsWith(${literal('${prefix}Callbacks_')});
        if (node.originalName.startsWith(${literal('${prefix}Callbacks_')})) {
          node.name = 'PigeonCppCallbacks\${node.originalName.substring(${prefix.length + 'Callbacks_'.length})}';
        }
      }, func: (fg.Func node) {
        node.isIncluded = node.originalName.startsWith(${literal(prefix)});
        if (node.isIncluded) {
          node.name = 'pigeon_\${node.originalName.substring(${prefix.length})}';
          node.exposeSymbolAddress = node.originalName.endsWith('_release');
        }
      }),
    ],
  ).generate();
}
''');
    sink.write('${indent.toString().trimRight()}\n');
  }
}
