// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/pigeon.dart' show TaskQueueType;
import 'package:pigeon/src/ast.dart';
import 'package:pigeon/src/generator_tools.dart' show NativeInteropTransport;
import 'package:pigeon/src/swift/swift_generator.dart';
import 'package:test/test.dart';

import 'dart_generator_test.dart';

final Class emptyClass = Class(
  name: 'className',
  fields: <NamedType>[
    NamedType(
      name: 'namedTypeName',
      type: const TypeDeclaration(baseName: 'baseName', isNullable: false),
    ),
  ],
);

final Enum emptyEnum = Enum(
  name: 'enumName',
  members: <EnumMember>[EnumMember(name: 'enumMemberName')],
);

void main() {
  test('gen one class', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'field1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Foobar'));
    expect(code, contains('var field1: Int64? = nil'));
    expect(code, contains('static func fromList(_ pigeonVar_list: [Any?]) -> Foobar?'));
    expect(code, contains('func toList() -> [Any?]'));
    expect(code, isNot(contains('if (')));
  });

  Root defaultValuesRoot() {
    final anEnum = Enum(
      name: 'Color',
      members: <EnumMember>[
        EnumMember(name: 'red'),
        EnumMember(name: 'darkBlue'),
        EnumMember(name: 'none'),
      ],
    );
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: false),
          name: 'anInt',
          defaultValue: '-5',
          literalDefaultValue: -5,
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'double', isNullable: false),
          name: 'aDouble',
          defaultValue: '0',
          literalDefaultValue: 0.0,
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'bool', isNullable: false),
          name: 'aBool',
          defaultValue: 'true',
          literalDefaultValue: true,
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'String', isNullable: false),
          name: 'aString',
          defaultValue: r"""'\$5 "a"'""",
          literalDefaultValue: r'$5 "a"',
        ),
        NamedType(
          type: TypeDeclaration(baseName: 'Color', isNullable: false, associatedEnum: anEnum),
          name: 'aColor',
          defaultValue: 'Color.darkBlue',
          literalDefaultValue: EnumMember(name: 'darkBlue'),
        ),
        NamedType(
          type: TypeDeclaration(baseName: 'Color', isNullable: true, associatedEnum: anEnum),
          name: 'aNullableColor',
          defaultValue: 'Color.none',
          literalDefaultValue: EnumMember(name: 'none'),
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'aNullableInt',
          defaultValue: '7',
          literalDefaultValue: 7,
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'List', isNullable: false),
          name: 'aList',
          defaultValue: 'const <Object?>[]',
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: false),
          name: 'aMinInt',
          defaultValue: '-9223372036854775808',
          literalDefaultValue: -9223372036854775808,
        ),
      ],
    );
    return Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[anEnum]);
  }

  test('gen struct with default values', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      defaultValuesRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();
    expect(code, contains('var anInt: Int64 = -5\n'));
    expect(code, contains('var aDouble: Double = 0.0\n'));
    expect(code, contains('var aBool: Bool = true\n'));
    expect(code, contains('var aString: String = "\$5 \\"a\\""\n'));
    expect(code, contains('var aColor: Color = Color.darkBlue\n'));
    expect(code, contains('var aNullableColor: Color? = Color.none\n'));
    expect(code, contains('var aNullableInt: Int64? = 7\n'));
    expect(code, contains('var aList: [Any?]\n'));
    expect(code, contains('var aMinInt: Int64 = -9223372036854775808\n'));
  });

  test('gen struct with default values and an FFI bridge without them', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      defaultValuesRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();
    expect(code, contains('var anInt: Int64 = -5\n'));
    expect(code, contains('var aColor: Color = Color.darkBlue\n'));
    expect(code, contains('var aNullableInt: Int64? = 7\n'));
    expect(code, contains('@objc class FoobarBridge'));
    expect(code, contains('    anInt: Int64,\n'));
    expect(code, contains('    aColor: Color,\n'));
    expect(code, contains('    aNullableInt: NSNumber? = nil,\n'));
    expect(code, contains('@objc var anInt: Int64\n'));
    expect(code, contains('@objc var aColor: Color\n'));
    expect(code, contains('@objc var aNullableInt: NSNumber? = nil\n'));
  });

  test('gen class with default values in the initializer', () {
    final classDefinition = Class(
      name: 'Foobar',
      isSwiftClass: true,
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: false),
          name: 'anInt',
          defaultValue: '5',
          literalDefaultValue: 5,
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'String', isNullable: true),
          name: 'aString',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('class Foobar'));
    expect(code, contains('anInt: Int64 = 5,\n'));
    expect(code, contains('aString: String? = nil\n'));
    expect(code, contains('var anInt: Int64\n'));
    expect(code, contains('var aString: String?\n'));
  });

  test('fileSpecificClassNameComponent defaults to UpperCamelCase from swiftOut', () {
    final swiftOptions = InternalSwiftOptions.fromSwiftOptions(
      const SwiftOptions(),
      swiftOut: 'path/to/messages.g.swift',
    );
    expect(swiftOptions.fileSpecificClassNameComponent, equals('Messages'));
  });

  test('gen one enum', () {
    final anEnum = Enum(
      name: 'Foobar',
      members: <EnumMember>[
        EnumMember(name: 'one'),
        EnumMember(name: 'two'),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[anEnum]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('enum Foobar: Int, CaseIterable'));
    expect(code, contains('  case one = 0'));
    expect(code, contains('  case two = 1'));
    expect(code, isNot(contains('if (')));
  });

  test('primitive enum host', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Bar',
          methods: <Method>[
            Method(
              name: 'bar',
              location: ApiLocation.host,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  name: 'foo',
                  type: TypeDeclaration(
                    baseName: 'Foo',
                    associatedEnum: emptyEnum,
                    isNullable: false,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[
        Enum(
          name: 'Foo',
          members: <EnumMember>[
            EnumMember(name: 'one'),
            EnumMember(name: 'two'),
          ],
        ),
      ],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('enum Foo: Int'));
    expect(code, contains('let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)'));
    expect(code, contains('return Foo(rawValue: enumResultAsInt)'));
    expect(code, contains('let fooArg = args[0] as! Foo'));
    expect(code, isNot(contains('if (')));
  });

  test('gen one host api', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('protocol Api'));
    expect(code, matches('func doSomething.*Input.*Output'));
    expect(code, contains('doSomethingChannel.setMessageHandler'));
    expect(code, isNot(contains('if (')));
  });

  test('all the simple datatypes header', () {
    final root = Root(
      apis: <Api>[],
      classes: <Class>[
        Class(
          name: 'Foobar',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'bool', isNullable: true),
              name: 'aBool',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'int', isNullable: true),
              name: 'aInt',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'double', isNullable: true),
              name: 'aDouble',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'aString',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'Uint8List', isNullable: true),
              name: 'aUint8List',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'Int32List', isNullable: true),
              name: 'aInt32List',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'Int64List', isNullable: true),
              name: 'aInt64List',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'Float32List', isNullable: true),
              name: 'aFloat32List',
            ),
            NamedType(
              type: const TypeDeclaration(baseName: 'Float64List', isNullable: true),
              name: 'aFloat64List',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );

    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('var aBool: Bool? = nil'));
    expect(code, contains('var aInt: Int64? = nil'));
    expect(code, contains('var aDouble: Double? = nil'));
    expect(code, contains('var aString: String? = nil'));
    expect(code, contains('var aUint8List: FlutterStandardTypedData? = nil'));
    expect(code, contains('var aInt32List: FlutterStandardTypedData? = nil'));
    expect(code, contains('var aInt64List: FlutterStandardTypedData? = nil'));
    expect(code, contains('var aFloat32List: FlutterStandardTypedData? = nil'));
    expect(code, contains('var aFloat64List: FlutterStandardTypedData? = nil'));
  });

  test('gen pigeon error type', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();

    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('class PigeonError: Error'));
    expect(code, contains('let code: String'));
    expect(code, contains('let message: String?'));
    expect(code, contains('let details: Sendable?'));
    expect(code, contains('init(code: String, message: String?, details: Sendable?)'));
  });

  test('gen one flutter api', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('class Api'));
    expect(
      code,
      contains('init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "")'),
    );
    expect(code, matches('func doSomething.*Input.*Output'));
    expect(code, isNot(contains('if (')));
    expect(code, isNot(matches(RegExp(r';$', multiLine: true))));
  });

  test('gen host void api', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, isNot(matches('.*doSomething(.*) ->')));
    expect(code, matches('doSomething(.*)'));
    expect(code, isNot(contains('if (')));
  });

  test('gen flutter void return api', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doSomething(arg0 arg0Arg: Input) async throws'));
    expect(code, contains('continuation.resume()'));
    expect(code, isNot(contains('if (')));
  });

  test('gen host void argument api', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              parameters: <Parameter>[],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doSomething() throws -> Output'));
    expect(code, contains('let result = try api.doSomething()'));
    expect(code, contains('reply(wrapResult(result))'));
    expect(code, isNot(contains('if (')));
  });

  test('gen flutter void argument api', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.flutter,
              parameters: <Parameter>[],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doSomething() async throws -> Output'));
    expect(code, contains('channel.sendMessage(nil'));
    expect(code, isNot(contains('if (')));
  });

  test('gen list', () {
    final root = Root(
      apis: <Api>[],
      classes: <Class>[
        Class(
          name: 'Foobar',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'List', isNullable: true),
              name: 'field1',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Foobar'));
    expect(code, contains('var field1: [Any?]? = nil'));
    expect(code, isNot(contains('if (')));
  });

  test('gen map', () {
    final root = Root(
      apis: <Api>[],
      classes: <Class>[
        Class(
          name: 'Foobar',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'Map', isNullable: true),
              name: 'field1',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Foobar'));
    expect(code, contains('var field1: [AnyHashable?: Any?]? = nil'));
    expect(code, isNot(contains('if (')));
  });

  test('gen nested', () {
    final classDefinition = Class(
      name: 'Outer',
      fields: <NamedType>[
        NamedType(
          type: TypeDeclaration(baseName: 'Nested', associatedClass: emptyClass, isNullable: true),
          name: 'nested',
        ),
      ],
    );
    final nestedClass = Class(
      name: 'Nested',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'data',
        ),
      ],
    );
    final root = Root(
      apis: <Api>[],
      classes: <Class>[classDefinition, nestedClass],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Outer'));
    expect(code, contains('struct Nested'));
    expect(code, contains('var nested: Nested? = nil'));
    expect(code, contains('static func fromList(_ pigeonVar_list: [Any?]) -> Outer?'));
    expect(code, contains('let nested: Nested? = nilOrValue(pigeonVar_list[0])'));
    expect(code, contains('func toList() -> [Any?]'));
    expect(code, isNot(contains('if (')));
    // Single-element list serializations should not have a trailing comma.
    expect(code, matches(RegExp(r'return \[\s*data\s*]')));
  });

  test('gen one async Host Api', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: 'arg',
                ),
              ],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
              isAsynchronous: true,
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('protocol Api'));
    expect(code, contains('func doSomething(arg: Input) async throws -> Output'));
    expect(
      code,
      contains(
        'Task { @MainActor in\n          do {\n            let result = try await api.doSomething(arg: argArg)\n            reply(wrapResult(result))',
      ),
    );
  });

  test('async method with TaskQueue generates Task without @MainActor', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              returnType: const TypeDeclaration(baseName: 'Output', isNullable: false),
              isAsynchronous: true,
              taskQueueType: TaskQueueType.serialBackgroundThread,
              parameters: <Parameter>[
                Parameter(
                  name: 'arg',
                  type: const TypeDeclaration(baseName: 'Input', isNullable: false),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('protocol Api'));
    expect(code, contains('func doSomething(arg: Input) async throws -> Output'));
    expect(
      code,
      contains(
        'Task {\n          do {\n            let result = try await api.doSomething(arg: argArg)\n            reply(wrapResult(result))',
      ),
    );
    expect(code, isNot(contains('Task { @MainActor in')));
  });

  test('asyncCallback emits callback-based host api method', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              returnType: const TypeDeclaration(baseName: 'Output', isNullable: false),
              isAsynchronous: true,
              isAsynchronousCallback: true,
              parameters: <Parameter>[
                Parameter(
                  name: 'arg',
                  type: const TypeDeclaration(baseName: 'Input', isNullable: false),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('protocol Api'));
    expect(
      code,
      contains(
        'func doSomething(arg: Input, completion: @escaping (Result<Output, Error>) -> Void)',
      ),
    );
    expect(code, contains('api.doSomething(arg: argArg) { result in'));
  });

  test('gen one async Flutter Api', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
              isAsynchronous: true,
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('class Api'));
    expect(code, matches(r'@MainActor func doSomething.*Input.*async throws -> Output'));
    expect(code, isNot(contains('if (')));
  });

  test('flutter api methods use @MainActor for async but not callback', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'asyncMethod',
              location: ApiLocation.flutter,
              parameters: <Parameter>[],
              returnType: const TypeDeclaration.voidDeclaration(),
              isAsynchronous: true,
            ),
            Method(
              name: 'callbackMethod',
              location: ApiLocation.flutter,
              parameters: <Parameter>[],
              returnType: const TypeDeclaration.voidDeclaration(),
              isAsynchronous: true,
              isAsynchronousCallback: true,
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('@MainActor func asyncMethod() async throws'));
    expect(
      code,
      contains('func callbackMethod(completion: @escaping (Result<Void, PigeonError>) -> Void)'),
    );
    expect(code, isNot(contains('@MainActor func callbackMethod')));
  });

  test('gen one enum class', () {
    final anEnum = Enum(
      name: 'Enum1',
      members: <EnumMember>[
        EnumMember(name: 'one'),
        EnumMember(name: 'two'),
      ],
    );
    final classDefinition = Class(
      name: 'EnumClass',
      fields: <NamedType>[
        NamedType(
          type: TypeDeclaration(baseName: 'Enum1', associatedEnum: emptyEnum, isNullable: true),
          name: 'enum1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[anEnum]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('enum Enum1: Int'));
    expect(code, contains('case one = 0'));
    expect(code, contains('case two = 1'));
    expect(code, isNot(contains('if (')));
  });

  test('header', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(
      swiftOut: '',
      copyrightHeader: <String>['hello world', ''],
    );
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, startsWith('// hello world'));
    // There should be no trailing whitespace on generated comments.
    expect(code, isNot(matches(RegExp(r'^//.* $', multiLine: true))));
  });

  test('generics - list', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(
            baseName: 'List',
            isNullable: true,
            typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'int', isNullable: true)],
          ),
          name: 'field1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Foobar'));
    expect(code, contains('var field1: [Int64?]'));
  });

  test('generics - maps', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(
            baseName: 'Map',
            isNullable: true,
            typeArguments: <TypeDeclaration>[
              TypeDeclaration(baseName: 'String', isNullable: true),
              TypeDeclaration(baseName: 'String', isNullable: true),
            ],
          ),
          name: 'field1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('struct Foobar'));
    expect(code, contains('var field1: [String?: String?]'));
  });

  test('host generics argument', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.host,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  type: const TypeDeclaration(
                    baseName: 'List',
                    isNullable: false,
                    typeArguments: <TypeDeclaration>[
                      TypeDeclaration(baseName: 'int', isNullable: true),
                    ],
                  ),
                  name: 'arg',
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit(arg: [Int64?]'));
  });

  test('flutter generics argument', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  type: const TypeDeclaration(
                    baseName: 'List',
                    isNullable: false,
                    typeArguments: <TypeDeclaration>[
                      TypeDeclaration(baseName: 'int', isNullable: true),
                    ],
                  ),
                  name: 'arg',
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit(arg argArg: [Int64?]'));
  });

  test('host generics return', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.host,
              returnType: const TypeDeclaration(
                baseName: 'List',
                isNullable: false,
                typeArguments: <TypeDeclaration>[
                  TypeDeclaration(baseName: 'int', isNullable: true),
                ],
              ),
              parameters: <Parameter>[],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit() throws -> [Int64?]'));
    expect(code, contains('let result = try api.doit()'));
    expect(code, contains('reply(wrapResult(result))'));
  });

  test('flutter generics return', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration(
                baseName: 'List',
                isNullable: false,
                typeArguments: <TypeDeclaration>[
                  TypeDeclaration(baseName: 'int', isNullable: true),
                ],
              ),
              parameters: <Parameter>[],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit() async throws -> [Int64?]'));
    expect(code, contains('let result = listResponse[0] as! [Int64?]'));
    expect(code, contains('continuation.resume(returning: result)'));
  });

  test('host multiple args', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'add',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                ),
                Parameter(
                  name: 'y',
                  type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                ),
              ],
              returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func add(x: Int64, y: Int64) throws -> Int64'));
    expect(code, contains('let args = message as! [Any?]'));
    expect(code, contains('let xArg = args[0] as! Int64'));
    expect(code, contains('let yArg = args[1] as! Int64'));
    expect(code, contains('let result = try api.add(x: xArg, y: yArg)'));
    expect(code, contains('reply(wrapResult(result))'));
  });

  test('flutter multiple args', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'add',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: const TypeDeclaration(baseName: 'int', isNullable: false),
                ),
                Parameter(
                  name: 'y',
                  type: const TypeDeclaration(baseName: 'int', isNullable: false),
                ),
              ],
              returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('let channel = FlutterBasicMessageChannel'));
    expect(code, contains('let result = listResponse[0] as! Int64'));
    expect(code, contains('continuation.resume(returning: result)'));
    expect(code, contains('func add(x xArg: Int64, y yArg: Int64) async throws -> Int64'));
    expect(code, contains('channel.sendMessage([xArg, yArg] as [Any?]) { response in'));
  });

  test('non-null return from flutter api treats NSNull as null', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.flutter,
              parameters: <Parameter>[],
              returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('else if PigeonInternal.isNullish(listResponse[0]) {'));
  });

  test('return nullable host', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.host,
              returnType: const TypeDeclaration(baseName: 'int', isNullable: true),
              parameters: <Parameter>[],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit() throws -> Int64?'));
  });

  test('return nullable host async', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.host,
              returnType: const TypeDeclaration(baseName: 'int', isNullable: true),
              isAsynchronous: true,
              parameters: <Parameter>[],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit() async throws -> Int64?'));
  });

  test('nullable argument host', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.host,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  name: 'foo',
                  type: const TypeDeclaration(baseName: 'int', isNullable: true),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('let fooArg: Int64? = nilOrValue(args[0])'));
  });

  test('nullable argument flutter', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doit',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  name: 'foo',
                  type: const TypeDeclaration(baseName: 'int', isNullable: true),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func doit(foo fooArg: Int64?) async throws'));
  });

  test('nonnull fields', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: false),
              name: 'input',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('var input: String\n'));
  });

  test('transfers documentation comments', () {
    final comments = <String>[
      ' api comment',
      ' api method comment',
      ' class comment',
      ' class field comment',
      ' enum comment',
      ' enum member comment',
    ];
    var count = 0;

    final unspacedComments = <String>['////////'];
    var unspacedCount = 0;

    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'api',
          documentationComments: <String>[comments[count++]],
          methods: <Method>[
            Method(
              name: 'method',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration.voidDeclaration(),
              documentationComments: <String>[comments[count++]],
              parameters: <Parameter>[
                Parameter(
                  name: 'field',
                  type: const TypeDeclaration(baseName: 'int', isNullable: true),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'class',
          documentationComments: <String>[comments[count++]],
          fields: <NamedType>[
            NamedType(
              documentationComments: <String>[comments[count++]],
              type: const TypeDeclaration(
                baseName: 'Map',
                isNullable: true,
                typeArguments: <TypeDeclaration>[
                  TypeDeclaration(baseName: 'String', isNullable: true),
                  TypeDeclaration(baseName: 'int', isNullable: true),
                ],
              ),
              name: 'field1',
            ),
          ],
        ),
      ],
      enums: <Enum>[
        Enum(
          name: 'enum',
          documentationComments: <String>[comments[count++], unspacedComments[unspacedCount++]],
          members: <EnumMember>[
            EnumMember(name: 'one', documentationComments: <String>[comments[count++]]),
            EnumMember(name: 'two'),
          ],
        ),
      ],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    for (final comment in comments) {
      expect(code, contains('///$comment'));
    }
    expect(code, contains('/// ///'));
  });

  test('creates custom codecs', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  type: TypeDeclaration(
                    baseName: 'Input',
                    associatedClass: emptyClass,
                    isNullable: false,
                  ),
                  name: '',
                ),
              ],
              returnType: TypeDeclaration(
                baseName: 'Output',
                associatedClass: emptyClass,
                isNullable: false,
              ),
              isAsynchronous: true,
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Input',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'input',
            ),
          ],
        ),
        Class(
          name: 'Output',
          fields: <NamedType>[
            NamedType(
              type: const TypeDeclaration(baseName: 'String', isNullable: true),
              name: 'output',
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains(': FlutterStandardReader '));
  });

  test('swift function signature', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'set',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: const TypeDeclaration(baseName: 'int', isNullable: false),
                  name: 'value',
                ),
                Parameter(
                  type: const TypeDeclaration(baseName: 'String', isNullable: false),
                  name: 'key',
                ),
              ],
              swiftFunction: 'setValue(_:for:)',
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func setValue(_ value: Int64, for key: String)'));
  });

  test('swift function signature with same name argument', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'set',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  type: const TypeDeclaration(baseName: 'String', isNullable: false),
                  name: 'key',
                ),
              ],
              swiftFunction: 'removeValue(key:)',
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func removeValue(key: String)'));
  });

  test('swift function signature with no arguments', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'clear',
              location: ApiLocation.host,
              parameters: <Parameter>[],
              swiftFunction: 'removeAll()',
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('func removeAll()'));
  });

  test('connection error contains channel name', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'method',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[
                Parameter(
                  name: 'field',
                  type: const TypeDeclaration(baseName: 'int', isNullable: true),
                ),
              ],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
      containsFlutterApi: true,
    );
    final sink = StringBuffer();
    const kotlinOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(kotlinOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(
      code,
      contains(
        'continuation.resume(throwing: createConnectionError(withChannelName: channelName))',
      ),
    );
    expect(
      code,
      contains(
        'return PigeonError(code: "channel-error", message: "Unable to establish connection on channel: \'\\(channelName)\'.", details: "")',
      ),
    );
  });

  test('data class equality', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'field1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('static func == (lhs: Foobar, rhs: Foobar) -> Bool {'));
    expect(code, contains('func hash(into hasher: inout Hasher) {'));
  });

  test('data class equality multi-field', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'field1',
        ),
        NamedType(
          type: const TypeDeclaration(baseName: 'String', isNullable: true),
          name: 'field2',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('static func == (lhs: Foobar, rhs: Foobar) -> Bool {'));
    expect(code, contains('func hash(into hasher: inout Hasher) {'));
  });

  test('data class toString', () {
    final classDefinition = Class(
      name: 'Foobar',
      fields: <NamedType>[
        NamedType(
          type: const TypeDeclaration(baseName: 'int', isNullable: true),
          name: 'field1',
        ),
      ],
    );
    final root = Root(apis: <Api>[], classes: <Class>[classDefinition], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains(': Hashable, CustomStringConvertible'));
    expect(code, contains('public var description: String {'));
    expect(code, contains(r'return "Foobar(field1: \(String(describing: field1)))"'));
  });

  test('gen constants', () {
    final root = Root(
      apis: <Api>[],
      classes: <Class>[],
      enums: <Enum>[],
      constants: <Constant>[
        Constant(
          name: 'stringConst',
          type: const TypeDeclaration(baseName: 'String', isNullable: false),
          value: 'hello',
        ),
        Constant(
          name: 'intConst',
          type: const TypeDeclaration(baseName: 'int', isNullable: false),
          value: 42,
        ),
        Constant(
          name: 'doubleConst',
          type: const TypeDeclaration(baseName: 'double', isNullable: false),
          value: 3.14,
        ),
        Constant(
          name: 'boolConst',
          type: const TypeDeclaration(baseName: 'bool', isNullable: false),
          value: true,
        ),
      ],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '');
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('let stringConst: String = "hello"'));
    expect(code, contains('let intConst: Int64 = 42'));
    expect(code, contains('let doubleConst: Double = 3.14'));
    expect(code, contains('let boolConst: Bool = true'));
  });

  test('ffi codec initializes NSMutableArray and NSMutableDictionary with capacity', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('let res: NSMutableArray = NSMutableArray(capacity: list.count)'));
    expect(
      code,
      contains('let res: NSMutableDictionary = NSMutableDictionary(capacity: dict.count)'),
    );
  });

  test('swift generator handles HostApi and FlutterApi multi-instance registration and unregister', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'HostApi',
          methods: <Method>[
            Method(
              name: 'doSomething',
              location: ApiLocation.host,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[],
            ),
          ],
        ),
        AstFlutterApi(
          name: 'FlutterApi',
          methods: <Method>[
            Method(
              name: 'onEvent',
              location: ApiLocation.flutter,
              returnType: const TypeDeclaration.voidDeclaration(),
              parameters: <Parameter>[],
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('  static let defaultInstanceName'));
    expect(code, isNot(contains('fileprivate static let defaultInstanceName')));
    expect(code, contains('protocol HostApi: AnyObject {'));
    expect(code, contains('\nclass HostApiInstanceTracker {'));
    expect(code, contains('static let lock = NSLock()'));
    expect(code, contains('static var instancesOfHostApi = [String: [HostApiSetup]]()'));
    expect(code, isNot(contains('@discardableResult')));
    expect(code, contains('\n  override init() {}'));
    expect(code, isNot(contains('private override init() {}')));
    expect(code, isNot(contains('name: String?')));
    expect(
      code,
      contains(
        'static func register(api: HostApi, registrar: FlutterPluginRegistrar, name: String = PigeonInternal.defaultInstanceName) {',
      ),
    );
    expect(
      code,
      contains(
        'static func unregister(api: HostApi, registrar: FlutterPluginRegistrar, name: String = PigeonInternal.defaultInstanceName) {',
      ),
    );
    expect(
      code,
      contains('fileprivate static func register(api: HostApi, engineKey: Int64, name: String) {'),
    );
    expect(
      code,
      contains(
        'fileprivate static func unregister(api: HostApi, engineKey: Int64, name: String) {',
      ),
    );
    expect(code, isNot(contains('@objc static func register(api: HostApi')));
    expect(code, isNot(contains('static func unregister(setup:')));
    expect(code, isNot(contains('static func getInstance(name: String')));
    expect(
      code,
      contains(
        '@objc static func pigeonResolveInstance(engineId: Int64, affinityKey: Int64, name: String = PigeonInternal.defaultInstanceName) -> HostApiSetup? {',
      ),
    );
    expect(
      code,
      contains('@objc static func pigeonEngineKey(of instance: HostApiSetup) -> Int64 {'),
    );
    expect(code, contains('private var engineKey: Int64 = Int64.min'));
    expect(
      code,
      contains(
        r'if engineId != Int64.min, let match = list.last(where: { $0.engineKey == engineId }) {',
      ),
    );
    expect(
      code,
      contains(
        r'if affinityKey != Int64.min, let match = list.last(where: { $0.engineKey == affinityKey }) {',
      ),
    );
    expect(
      code,
      contains(r'if list.contains(where: { $0.api === api && $0.engineKey == engineKey }) {'),
    );
    expect(code, contains(r'let keys = Set(list.filter { $0.api === api }.map { $0.engineKey })'));
    expect(code, contains('guard keys.count == 1, let onlyKey = keys.first else {'));
    expect(code, contains('if existing === api && entry.engineKey == removeKey {'));
    expect(code, isNot(contains('resolvedName')));
    expect(code, contains('private func resolveApi() throws -> HostApi'));
    expect(code, contains('code: "unregistered-instance"'));
    expect(code, isNot(contains('api!.')));
    expect(code, isNot(contains('Swift.type(of: api) is AnyClass')));
    expect(code, contains('HostApiInstanceTracker.instancesOfHostApi.removeValue(forKey: name)'));
    expect(code, isNot(contains('return HostApiInstanceTracker.instancesOfHostApi[name]?.last')));
    expect(
      code,
      contains('@objc class FlutterApiRegistrar: NSObject {\n  static var registeredFlutterApi'),
    );
    expect(code, contains('  static var registeredFlutterApi = [String: [FlutterApi]]()'));
    expect(code, isNot(contains('private static var registeredFlutterApi')));
    expect(
      code,
      contains(
        '@objc static func registerInstance(api: FlutterApiBridge, engineId: Int64, affinityKey: Int64, name: String = PigeonInternal.defaultInstanceName)',
      ),
    );
    expect(code, isNot(contains('@objc static func register(api: FlutterApiBridge')));
    expect(
      code,
      contains(r'if let index = list.firstIndex(where: { ($0.api as AnyObject) === apiObject }) {'),
    );
    expect(code, contains('list[index] = registration'));
    expect(
      code,
      contains(
        '@objc static func unregisterInstance(api: FlutterApiBridge, name: String = PigeonInternal.defaultInstanceName)',
      ),
    );
    expect(
      code,
      contains(
        'static func getInstance(registrar: FlutterPluginRegistrar, name: String = PigeonInternal.defaultInstanceName) -> FlutterApi? {',
      ),
    );
    expect(
      code,
      isNot(
        contains(
          'static func getInstance(name: String = PigeonInternal.defaultInstanceName) -> FlutterApi?',
        ),
      ),
    );
    expect(code, isNot(contains('FlutterApiRegistrar.getInstance(name: name)')));
    expect(
      code,
      contains(
        r'if engineKey != Int64.min, let match = list.last(where: { $0.engineId == engineKey }) ?? list.last(where: { $0.affinityKey == engineKey }) {',
      ),
    );
    expect(code, isNot(contains(r'$0.engineId == engineKey || $0.affinityKey == engineKey')));
    expect(code, contains('fileprivate let engineId: Int64'));
    expect(code, contains('fileprivate let affinityKey: Int64'));
    expect(code, contains('FlutterApiRegistrar.registeredFlutterApi.removeValue(forKey: name)'));
    expect(
      code,
      contains(
        r'if let index = list.firstIndex(where: { $0.api === api && $0.engineKey == engineKey }) {',
      ),
    );
    expect(code, contains('list.append(list.remove(at: index))'));
    expect(code, contains('/// Registers `api` under `name`'));
    expect(code, contains('/// Instances are matched by identity.'));
    expect(code, isNot(contains('/// Returns an instance registered under `name`')));

    // Flutter-typed members must compile without the Flutter module (swiftgen).
    expect(
      code,
      contains(
        '#if canImport(Flutter)\n  import Flutter\n#elseif canImport(FlutterMacOS)\n  import FlutterMacOS\n#endif',
      ),
    );
    expect(code, isNot(contains('#error("Unsupported platform.")')));
    final flutterTypedMember = RegExp(r'^.*FlutterPluginRegistrar.*$', multiLine: true);
    final guard = RegExp(r'^\s*#if canImport\(Flutter\) \|\| canImport\(FlutterMacOS\)$');
    final List<String> lines = code.split('\n');
    for (final RegExpMatch match in flutterTypedMember.allMatches(code)) {
      final int lineIndex = code.substring(0, match.start).split('\n').length - 1;
      final int guardIndex = lines.lastIndexWhere(guard.hasMatch, lineIndex);
      final int endIndex = lines.lastIndexWhere(
        (String line) => line.trim() == '#endif',
        lineIndex,
      );
      expect(guardIndex, greaterThan(endIndex), reason: 'Unguarded: ${match.group(0)}');
      expect(match.group(0), isNot(contains('@objc')));
    }

    // Engine key helper.
    expect(code, contains('fileprivate enum PigeonEngineKeys {'));
    expect(code, contains('NSMapTable<AnyObject, NSNumber>.weakToStrongObjects()'));
    expect(code, contains('private static var nextSyntheticKey: Int64 = -1'));
    expect(code, contains('NSSelectorFromString("engineIdentifier")'));
    expect(code, contains('value(forKey: "engineIdentifier") as? NSNumber'));
    expect(code, contains('identifier.int64Value != 0'));
    expect(code, contains('private static let lock = NSRecursiveLock()'));
    expect(code, contains('static func key(messenger: AnyObject) -> Int64 {'));
    expect(code, isNot(contains('exactKey')));
    // The messenger is read via KVC because it can be nil during engine
    // teardown, and keys are cached per registrar for detach.
    expect(code, contains('value(forKey: "messenger") as AnyObject?'));
    expect(code, isNot(contains('registrar.messenger() as AnyObject')));
    expect(code, contains('private static let registrarKeys'));
    expect(
      code,
      contains('registrarKeys.setObject(NSNumber(value: resolved), forKey: registrarObject)'),
    );

    final nonFfiSink = StringBuffer();
    generator.generate(
      const InternalSwiftOptions(swiftOut: ''),
      root,
      nonFfiSink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    expect(nonFfiSink.toString(), contains('protocol HostApi {'));
    expect(nonFfiSink.toString(), isNot(contains('protocol HostApi: AnyObject')));
  });

  test('ffi bridges of sealed class subclasses extend the sealed bridge', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      buildSealedClassRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();

    expect(code, contains('protocol Shape {'));
    expect(code, contains('struct Circle: Shape, Hashable, CustomStringConvertible {'));
    expect(code, contains('@objc class ShapeBridge: NSObject {'));
    expect(code, contains('@objc class CircleBridge: ShapeBridge {'));
    expect(code, contains('@objc class EmptyShapeBridge: ShapeBridge {'));
    expect(code, isNot(contains('NSObject, Shape')));
  });

  test('ffi bridge of a sealed class dispatches to its subclasses', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(
      swiftOut: '',
      useFfi: true,
      nativeInteropTransport: NativeInteropTransport.objects,
    );
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      buildSealedClassRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();

    expect(code, contains('static func fromSwift(_ pigeonVar_Class: Shape?) -> ShapeBridge? {'));
    expect(code, contains('case let pigeonVar_value as Circle:'));
    expect(code, contains('return CircleBridge.fromSwift(pigeonVar_value)'));
    expect(code, contains('static func toSwift(_ pigeonVar_bridge: ShapeBridge?) -> Shape? {'));
    expect(code, contains('case let pigeonVar_value as CircleBridge:'));
    expect(code, contains('return pigeonVar_value.toSwift()'));
    expect(code, contains('ShapeBridge.toSwift(shapeArg)!'));
    expect(code, contains('ShapeBridge.toSwift(shapeArg))'));
    expect(code, contains('ShapeBridge.fromSwift(res)'));
  });

  test('ffi codec has no branch for sealed classes', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      buildSealedClassRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();

    expect(code, contains('} else if (value is CircleBridge) {'));
    expect(code, isNot(contains('} else if (value is ShapeBridge) {')));
    expect(code, contains('} else if (value is Circle) {'));
    expect(code, isNot(contains('} else if (value is Shape) {')));
  });

  test('ffi bridge without fields inherits init', () {
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(
      swiftOptions,
      buildSealedClassRoot(),
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();

    expect(code, contains(RegExp(r'@objc class CircleBridge: ShapeBridge \{\s*@objc init\(')));
    expect(code, isNot(contains(RegExp(r'@objc class ShapeBridge: NSObject \{\s*@objc init\('))));
    expect(
      code,
      isNot(contains(RegExp(r'@objc class EmptyShapeBridge: ShapeBridge \{\s*@objc init\('))),
    );
  });

  test('ffi codec is private to its file', () {
    final root = Root(apis: <Api>[], classes: <Class>[], enums: <Enum>[]);
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('private class _PigeonFfiCodec {'));
    expect(code, isNot(contains('PigeonEngineKeys')));
    expect(code, isNot(contains('import Flutter')));
  });

  test('ffi bridge for a class without fields overrides the NSObject initializer', () {
    final root = Root(
      apis: <Api>[],
      classes: <Class>[Class(name: 'Empty', fields: <NamedType>[])],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(swiftOut: '', useFfi: true);
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('@objc class EmptyBridge: NSObject {\n  @objc override init(\n  ) {'));
  });

  test('ffi host api bridge', () {
    const string = TypeDeclaration(baseName: 'String', isNullable: false);
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'echo',
              location: ApiLocation.host,
              parameters: <Parameter>[Parameter(name: 'error', type: string)],
              returnType: string,
            ),
            Method(
              name: 'later',
              location: ApiLocation.host,
              isAsynchronous: true,
              isAsynchronousCallback: true,
              parameters: <Parameter>[Parameter(name: 'value', type: string)],
              returnType: string,
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(
      swiftOut: '',
      useFfi: true,
      nativeInteropTransport: NativeInteropTransport.objects,
    );
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('protocol Api: AnyObject {'));
    expect(code, contains('\nclass ApiInstanceTracker {'));
    expect(
      code,
      contains(
        'static func register(api: Api, registrar: FlutterPluginRegistrar, name: String = PigeonInternal.defaultInstanceName) {',
      ),
    );
    expect(code, contains('withExtendedLifetime(displaced) {}'));
    expect(
      code,
      contains(
        '@objc func echo(error errorArg: NSString, wrappedError: PigeonError) -> NSString? {',
      ),
    );
    expect(code, contains('let activeApi = try resolveApi()'));
    expect(code, contains('let res: String = try activeApi.echo(error: errorArg as String)'));
    expect(
      code,
      contains(
        'let res: String = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in',
      ),
    );
    expect(
      code,
      contains(
        r'activeApi.later(value: valueArg as String, completion: { continuation.resume(with: $0) })',
      ),
    );
    expect(code, contains(r'wrappedError.message = "\(Swift.type(of: error))"'));
  });

  test('ffi flutter api parameters do not shadow the error parameter', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'report',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  name: 'error',
                  type: const TypeDeclaration(baseName: 'String', isNullable: false),
                ),
              ],
              returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
            ),
          ],
        ),
      ],
      classes: <Class>[],
      enums: <Enum>[],
    );
    final sink = StringBuffer();
    const swiftOptions = InternalSwiftOptions(
      swiftOut: '',
      useFfi: true,
      nativeInteropTransport: NativeInteropTransport.objects,
    );
    const generator = SwiftGenerator();
    generator.generate(swiftOptions, root, sink, dartPackageName: DEFAULT_PACKAGE_NAME);
    final code = sink.toString();
    expect(code, contains('  static var registeredApi = [String: [Api]]()'));
    expect(
      code,
      contains(
        '@objc static func registerInstance(api: ApiBridge, engineId: Int64, affinityKey: Int64, name: String = PigeonInternal.defaultInstanceName)',
      ),
    );
    expect(
      code,
      contains('@objc func report(error errorArg: NSString?, error: PigeonError) -> NSString?'),
    );
    expect(code, contains('func report(error errorArg: String) throws -> String {'));
  });

  group('hybrid native interop transport', () {
    final dataClass = Class(
      name: 'Data',
      fields: <NamedType>[
        NamedType(
          name: 'value',
          type: const TypeDeclaration(baseName: 'int', isNullable: false),
        ),
      ],
    );
    final dataType = TypeDeclaration(
      baseName: 'Data',
      isNullable: true,
      associatedClass: dataClass,
    );
    const intType = TypeDeclaration(baseName: 'int', isNullable: false);
    const bytesType = TypeDeclaration(baseName: 'Uint8List', isNullable: false);

    List<Method> methods(ApiLocation location) => <Method>[
      Method(
        name: 'echoData',
        location: location,
        parameters: <Parameter>[
          Parameter(name: 'count', type: intType),
          Parameter(name: 'data', type: dataType),
        ],
        returnType: dataType,
      ),
      Method(
        name: 'echoBytes',
        location: location,
        parameters: <Parameter>[Parameter(name: 'bytes', type: bytesType)],
        returnType: bytesType,
      ),
      Method(
        name: 'echoAsyncData',
        location: location,
        isAsynchronous: true,
        parameters: <Parameter>[Parameter(name: 'data', type: dataType)],
        returnType: dataType,
      ),
    ];

    String generate({required bool hybrid}) {
      final root = Root(
        apis: <Api>[
          AstHostApi(name: 'HostApi', methods: methods(ApiLocation.host)),
          AstFlutterApi(name: 'FlutterApi', methods: methods(ApiLocation.flutter)),
        ],
        classes: <Class>[dataClass],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        InternalSwiftOptions(
          swiftOut: '',
          useFfi: true,
          fileSpecificClassNameComponent: 'Foo',
          nativeInteropTransport: hybrid
              ? NativeInteropTransport.hybrid
              : NativeInteropTransport.objects,
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      return sink.toString();
    }

    test('generates a Foundation-only private codec', () {
      final String code = generate(hybrid: true);
      expect(code, contains('private struct FooPigeonInteropWriter {'));
      expect(code, contains('private struct FooPigeonInteropReader {'));
      expect(code, contains('private enum FooPigeonInteropCodec {'));
      expect(code, contains('if let value = value as? Data {'));
      expect(code, contains('mutating func readData() -> Data {'));
      expect(code, contains('value: read(Int64.self)'));
      expect(code, contains('writeValue(value.value)'));
      expect(code, contains('if valueType == Foundation.Data.self {'));
      expect(code, contains('if let data = value as? Foundation.Data {'));
      expect(code, contains('if let array = value as? NSArray {'));
      expect(code, contains('if let dictionary = value as? NSDictionary {'));
    });

    test('host api setup exposes entry points', () {
      final String code = generate(hybrid: true);
      expect(
        code,
        contains(
          '@objc func echoData(count countArg: Int64, pigeonVar_args: NSData, wrappedError: PigeonError) -> NSData? {',
        ),
      );
      expect(code, contains('return FooPigeonInteropCodec.encodeOrNil(res)'));
      expect(
        code,
        contains(
          '@objc func echoBytes(bytes bytesArg: NSData, wrappedError: PigeonError) -> NSData? {',
        ),
      );
      expect(code, contains('FooPigeonInteropCodec.typedData(bytesArg, as: UInt8.self)'));
      expect(
        code,
        contains(
          '@objc func echoAsyncData(pigeonVar_args: NSData, wrappedError: PigeonError) async -> NSData? {',
        ),
      );
    });

    test('flutter api protocol takes and returns buffers', () {
      final String code = generate(hybrid: true);
      expect(
        code,
        contains(
          '@objc func echoData(count countArg: Int64, pigeonVar_args: NSData, error: PigeonError) -> NSData?',
        ),
      );
      expect(
        code,
        contains(
          r'api.echoData(count: countArg, pigeonVar_args: FooPigeonInteropCodec.encode { $0.writeByte(FooPigeonInteropCodec.typeList); $0.writeSize(1); $0.writeValue(dataArg) }, error: error)',
        ),
      );
    });

    test('codec writes lists and typed data by their declared types', () {
      final numbers = Class(
        name: 'Numbers',
        fields: <NamedType>[
          NamedType(
            name: 'ints',
            type: const TypeDeclaration(
              baseName: 'List',
              isNullable: false,
              typeArguments: <TypeDeclaration>[intType],
            ),
          ),
          NamedType(
            name: 'longs',
            type: const TypeDeclaration(baseName: 'Int64List', isNullable: true),
          ),
          NamedType(
            name: 'nestedInts',
            type: const TypeDeclaration(
              baseName: 'List',
              isNullable: false,
              typeArguments: <TypeDeclaration>[
                TypeDeclaration(
                  baseName: 'List',
                  isNullable: false,
                  typeArguments: <TypeDeclaration>[intType],
                ),
              ],
            ),
          ),
        ],
      );
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'Api',
            methods: <Method>[
              Method(
                name: 'echo',
                location: ApiLocation.host,
                parameters: <Parameter>[
                  Parameter(
                    name: 'numbers',
                    type: TypeDeclaration(
                      baseName: 'Numbers',
                      isNullable: false,
                      associatedClass: numbers,
                    ),
                  ),
                ],
                returnType: TypeDeclaration(
                  baseName: 'Numbers',
                  isNullable: false,
                  associatedClass: numbers,
                ),
              ),
            ],
          ),
        ],
        classes: <Class>[numbers],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(swiftOut: '', useFfi: true),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      // Swift represents both `List<int>` and `Int64List` as `[Int64]`.
      expect(code, contains('mutating func writeNumbers(_ value: Numbers)'));
      expect(
        code,
        contains('mutating func writeTypedData<T>(_ type: UInt8, _ array: [T], alignment: Int)'),
      );
      expect(
        code,
        contains('mutating func writeTypedData<T>(_ type: UInt8, _ array: [T]?, alignment: Int)'),
      );
      expect(code, contains('writeList(value.ints)'));
      expect(
        code,
        contains('writeTypedData(PigeonInteropCodec.typeInt64List, value.longs, alignment: 8)'),
      );
      expect(code, isNot(matches(RegExp(r'writeTypedData\(\d'))));
      expect(code, contains(r'writeList(value.nestedInts) { $0.writeList($1) }'));
      expect(code, contains('ints: read([Int64].self)'));
      expect(code, contains('longs: read([Int64]?.self)'));
    });

    test('codec encodes custom type tags >= 125 with extended 255 tag byte', () {
      final classes = List<Class>.generate(
        127,
        (int index) => Class(
          name: 'Class$index',
          fields: <NamedType>[NamedType(name: 'value', type: intType)],
        ),
      );
      final Class lastClass = classes.last;
      final lastClassType = TypeDeclaration(
        baseName: lastClass.name,
        isNullable: false,
        associatedClass: lastClass,
      );
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'Api',
            methods: <Method>[
              Method(
                name: 'echo',
                location: ApiLocation.host,
                parameters: <Parameter>[Parameter(name: 'item', type: lastClassType)],
                returnType: lastClassType,
              ),
            ],
          ),
        ],
        classes: classes,
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(swiftOut: '', useFfi: true),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('writeByte(255)'));
      expect(code, contains('writeValue(Int64(0))'));
      expect(code, contains('case 255:'));
      expect(code, contains('switch read(Int64.self) {'));
      expect(code, contains('return readClass126()'));
    });

    test('objects transport keeps the object graph bridges', () {
      final String code = generate(hybrid: false);
      expect(code, isNot(contains('PigeonInteropCodec')));
      expect(
        code,
        contains(
          '@objc func echoData(count countArg: Int64, data dataArg: DataBridge?, wrappedError: PigeonError) -> DataBridge? {',
        ),
      );
    });
  });

  group('HostApi Stream<T>', () {
    test(
      'generates non-throwing AsyncThrowingStream<T, Error> and @asyncCallback sink handlers',
      () {
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'SensorApi',
              methods: <Method>[
                Method(
                  name: 'readings',
                  location: ApiLocation.host,
                  isStream: true,
                  swiftFunction: 'readings(every:)',
                  parameters: <Parameter>[
                    Parameter(
                      name: 'intervalMs',
                      type: const TypeDeclaration(baseName: 'int', isNullable: false),
                    ),
                  ],
                  returnType: const TypeDeclaration(baseName: 'double', isNullable: false),
                ),
                Method(
                  name: 'rawEvents',
                  location: ApiLocation.host,
                  isStream: true,
                  isAsynchronousCallback: true,
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration(baseName: 'String', isNullable: true),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
          containsHostApi: true,
        );
        final sink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'Sensor.g.swift',
            fileSpecificClassNameComponent: 'Sensor',
          ),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(
          code,
          contains('func readings(every intervalMs: Int64) -> AsyncThrowingStream<Double, Error>'),
        );
        expect(
          code,
          contains('func rawEvents(sink: SensorPigeonEventSink<String?>) -> (() -> Void)?'),
        );
        expect(
          code,
          contains('private final class SensorPigeonStreamRegistry: @unchecked Sendable'),
        );
        expect(
          code,
          contains('private final class SensorPigeonStreamBox<Element>: @unchecked Sendable'),
        );
        expect(
          code,
          contains('private final class SensorPigeonStreamTaskHandle: @unchecked Sendable'),
        );
        expect(code, contains('NSMapTable<AnyObject, NSNumber>'));
        expect(code, contains('static let dataFrameKind: Int64 = 0'));
        expect(code, contains('static let errorFrameKind: Int64 = 1'));
        expect(code, contains('static let doneFrameKind: Int64 = 2'));
        expect(code, contains('class SensorPigeonEventSink<ReturnType>: @unchecked Sendable'));
        expect(code, contains('func setUpControlChannel('));
        expect(code, contains('func collectStream<Element>('));
        expect(code, contains('func listenCallback<Element>('));
        expect(
          code,
          contains('cancelAll(messenger: binaryMessenger, channelName: eventsChannelName)'),
        );
        expect(code, contains('let task = Task { @MainActor in'));
        expect(code, contains('taskHandle.attach(task)'));
        expect(code, contains('func sendOnMain(_ message: [Any?]) -> Bool'));
        expect(code, contains('guard !Task.isCancelled, channelBox.sendOnMain('));
        expect(code, contains('closeAfterSend: true'));
        expect(code, contains('token: UInt64'));
        expect(code, contains('guard action == "listen" else {'));
        expect(code, isNot(contains('isActive(')));
      },
    );

    test('AsyncThrowingStream-only HostApi omits PigeonEventSink and PigeonMessageBox', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'StreamOnlyApi',
            methods: <Method>[
              Method(
                name: 'ticks',
                location: ApiLocation.host,
                isStream: true,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
        containsHostApi: true,
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(
          swiftOut: 'StreamOnly.g.swift',
          fileSpecificClassNameComponent: 'StreamOnly',
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('StreamOnlyPigeonStreamBox'));
      expect(code, contains('StreamOnlyPigeonStreamTaskHandle'));
      expect(code, isNot(contains('PigeonEventSink')));
      expect(code, isNot(contains('PigeonMessageBox')));
      expect(code, isNot(contains('func send(_ message: [Any?]')));
    });

    test(
      '@asyncCallback-only HostApi omits PigeonStreamBox and supports @SwiftFunction and events name',
      () {
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'CallbackOnlyApi',
              methods: <Method>[
                Method(
                  name: 'events',
                  location: ApiLocation.host,
                  isStream: true,
                  isAsynchronousCallback: true,
                  swiftFunction: 'listenEvents(for:)',
                  parameters: <Parameter>[
                    Parameter(
                      name: 'topic',
                      type: const TypeDeclaration(baseName: 'String', isNullable: false),
                    ),
                  ],
                  returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
          containsHostApi: true,
        );
        final sink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'CallbackOnly.g.swift',
            fileSpecificClassNameComponent: 'CallbackOnly',
          ),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains('CallbackOnlyPigeonEventSink'));
        expect(code, contains('CallbackOnlyPigeonMessageBox'));
        expect(
          code,
          contains(
            'func listenEvents(for topic: String, sink: CallbackOnlyPigeonEventSink<String>) -> (() -> Void)?',
          ),
        );
        expect(code, contains('api.listenEvents(for: topicArg, sink: sink)'));
        expect(code, contains('streamRegistry.setUpCallbackChannel('));
        expect(code, contains('controlChannel.setMessageHandler { message, reply in'));
        expect(code, contains('self.listenCallback('));
        expect(code, isNot(contains('PigeonStreamBox')));
        expect(code, isNot(contains('PigeonStreamTaskHandle')));
        expect(code, isNot(contains('func sendOnMain(')));
      },
    );

    test(
      'nullable Map with enum key/value omits force-unwrap across Stream, HostApi, and FlutterApi',
      () {
        final colorEnum = Enum(
          name: 'Color',
          members: <EnumMember>[
            EnumMember(name: 'red'),
            EnumMember(name: 'blue'),
          ],
        );
        final nullableEnumMapType = TypeDeclaration(
          baseName: 'Map',
          isNullable: true,
          typeArguments: <TypeDeclaration>[
            TypeDeclaration(baseName: 'Color', isNullable: true, associatedEnum: colorEnum),
            const TypeDeclaration(baseName: 'String', isNullable: true),
          ],
        );
        final nonNullEnumMapType = TypeDeclaration(
          baseName: 'Map',
          isNullable: false,
          typeArguments: <TypeDeclaration>[
            TypeDeclaration(baseName: 'Color', isNullable: true, associatedEnum: colorEnum),
            const TypeDeclaration(baseName: 'String', isNullable: true),
          ],
        );
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'FilterHostApi',
              methods: <Method>[
                Method(
                  name: 'watch',
                  location: ApiLocation.host,
                  isStream: true,
                  parameters: <Parameter>[
                    Parameter(name: 'filter', type: nullableEnumMapType),
                    Parameter(name: 'requiredFilter', type: nonNullEnumMapType),
                  ],
                  returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                ),
                Method(
                  name: 'echoFilter',
                  location: ApiLocation.host,
                  parameters: <Parameter>[Parameter(name: 'filter', type: nullableEnumMapType)],
                  returnType: nullableEnumMapType,
                ),
              ],
            ),
            AstFlutterApi(
              name: 'FilterFlutterApi',
              methods: <Method>[
                Method(
                  name: 'echoFilter',
                  location: ApiLocation.flutter,
                  parameters: <Parameter>[Parameter(name: 'filter', type: nullableEnumMapType)],
                  returnType: nullableEnumMapType,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[colorEnum],
          containsHostApi: true,
          containsFlutterApi: true,
        );
        final sink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'Filter.g.swift',
            fileSpecificClassNameComponent: 'Filter',
          ),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(
          code,
          contains('return api.watch(filter: filterArg, requiredFilter: requiredFilterArg!)'),
        );
        expect(code, contains('let result = try api.echoFilter(filter: filterArg)'));
        expect(code, isNot(contains('filterArg!')));
        expect(code, contains('continuation.resume(returning: result)'));
        expect(code, isNot(contains('continuation.resume(returning: result!)')));
      },
    );

    test('generates multiple @HostApi protocols with colliding Stream method names', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'FirstStreamApi',
            methods: <Method>[
              Method(
                name: 'watch',
                location: ApiLocation.host,
                isStream: true,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
            ],
          ),
          AstHostApi(
            name: 'SecondStreamApi',
            methods: <Method>[
              Method(
                name: 'watch',
                location: ApiLocation.host,
                isStream: true,
                isAsynchronousCallback: true,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
        containsHostApi: true,
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(
          swiftOut: 'MultiStreams.g.swift',
          fileSpecificClassNameComponent: 'MultiStreams',
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('protocol FirstStreamApi {'));
      expect(code, contains('protocol SecondStreamApi {'));
      expect(code, contains('func watch() -> AsyncThrowingStream<Int64, Error>'));
      expect(
        code,
        contains('func watch(sink: MultiStreamsPigeonEventSink<String>) -> (() -> Void)?'),
      );
      expect(
        code,
        contains('final class MultiStreamsPigeonEventSink<ReturnType>: @unchecked Sendable'),
      );
      expect(code, contains('dev.flutter.pigeon.$DEFAULT_PACKAGE_NAME.FirstStreamApi.watch'));
      expect(code, contains('dev.flutter.pigeon.$DEFAULT_PACKAGE_NAME.SecondStreamApi.watch'));
      expect('class MultiStreamsPigeonStreamRegistry'.allMatches(code).length, 1);
      expect('class MultiStreamsPigeonEventSink'.allMatches(code).length, 1);
    });

    test('generates FFI AsyncThrowingStream and @asyncCallback stream entry points', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'StreamApi',
            methods: <Method>[
              Method(
                name: 'numbers',
                location: ApiLocation.host,
                parameters: <Parameter>[
                  Parameter(
                    name: 'count',
                    type: const TypeDeclaration(baseName: 'int', isNullable: false),
                  ),
                ],
                returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
                isStream: true,
              ),
              Method(
                name: 'events',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
                isStream: true,
                isAsynchronousCallback: true,
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(
          swiftOut: 'FfiStreams.g.swift',
          fileSpecificClassNameComponent: 'FfiStreams',
          useFfi: true,
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('@objc public class FfiStreamsPigeonStreamCancelHandle'));
      expect(code, contains('class FfiStreamsPigeonEventSink<ReturnType>'));
      expect(code, contains('func numbers(count: Int64) -> AsyncThrowingStream<Int64, Error>'));
      expect(
        code,
        contains('func events(sink: FfiStreamsPigeonEventSink<String>) -> (() -> Void)?'),
      );
      expect(code, contains('setup.pigeonStreamTracker.cancelAll()'));
      expect(code, contains('func startAsyncStream<Element, Payload>('));
      expect(code, contains('pigeonOnData: @escaping (Int64) -> Void'));
      expect(code, contains('pigeonOnData: @escaping (String?) -> Void'));
      expect(code, contains('"unregistered-instance"'));
      expect(
        code,
        contains('sink.attachOnClosed { [weak cancelHandle] in cancelHandle?.markFinished() }'),
      );
      expect(code, isNot(contains('handleRef')));
      expect(code, isNot(contains('FlutterBasicMessageChannel')));
    });

    test('generates FFI AsyncThrowingStream entry points for all direct payload kinds', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'DirectStreamApi',
            methods: <Method>[
              Method(
                name: 'doubles',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'double', isNullable: false),
                isStream: true,
              ),
              Method(
                name: 'bools',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'bool', isNullable: false),
                isStream: true,
              ),
              Method(
                name: 'nullableStrings',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'String', isNullable: true),
                isStream: true,
              ),
              Method(
                name: 'bytes',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'Uint8List', isNullable: false),
                isStream: true,
              ),
              Method(
                name: 'nullableBytes',
                location: ApiLocation.host,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'Uint8List', isNullable: true),
                isStream: true,
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(
          swiftOut: 'DirectStreams.g.swift',
          fileSpecificClassNameComponent: 'DirectStreams',
          useFfi: true,
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('pigeonOnData: @escaping (Double) -> Void'));
      expect(code, contains('pigeonOnData: @escaping (Bool) -> Void'));
      expect(code, contains('pigeonOnData: @escaping (String?) -> Void'));
      expect(code, contains('pigeonOnData: @escaping (NSData?) -> Void'));
      expect(code, contains('encode: { event in DirectStreamsPigeonInteropCodec.data(event) }'));
      expect(
        code,
        contains(r'encode: { event in event.map { DirectStreamsPigeonInteropCodec.data($0) } }'),
      );
    });

    test('FFI AsyncThrowingStream-only HostApi omits PigeonEventSink', () {
      final root = Root(
        apis: <Api>[
          AstHostApi(
            name: 'StreamOnlyFfiApi',
            methods: <Method>[
              Method(
                name: 'ticks',
                location: ApiLocation.host,
                isStream: true,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
            ],
          ),
        ],
        classes: <Class>[],
        enums: <Enum>[],
      );
      final sink = StringBuffer();
      const SwiftGenerator().generate(
        const InternalSwiftOptions(
          swiftOut: 'StreamOnlyFfi.g.swift',
          fileSpecificClassNameComponent: 'StreamOnlyFfi',
          useFfi: true,
        ),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      expect(code, contains('@objc public class StreamOnlyFfiPigeonStreamCancelHandle'));
      expect(code, contains('StreamOnlyFfiPigeonStreamBox'));
      expect(code, contains('StreamOnlyFfiPigeonStreamTaskHandle'));
      expect(code, contains('StreamOnlyFfiPigeonFfiStreamCallbacks'));
      expect(code, isNot(contains('PigeonEventSink')));
    });

    test(
      'FFI @asyncCallback-only HostApi omits PigeonStreamBox, TaskHandle, and FfiStreamCallbacks',
      () {
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'CallbackOnlyFfiApi',
              methods: <Method>[
                Method(
                  name: 'events',
                  location: ApiLocation.host,
                  isStream: true,
                  isAsynchronousCallback: true,
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'CallbackOnlyFfi.g.swift',
            fileSpecificClassNameComponent: 'CallbackOnlyFfi',
            useFfi: true,
          ),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains('class CallbackOnlyFfiPigeonEventSink<ReturnType>'));
        expect(code, isNot(contains('PigeonStreamBox')));
        expect(code, isNot(contains('PigeonStreamTaskHandle')));
        expect(code, isNot(contains('PigeonFfiStreamCallbacks')));
        expect(code, isNot(contains('func startAsyncStream<Element, Payload>(')));
      },
    );

    test(
      'FFI HostApi Stream<T> handles encoded parameters in hybrid mode and objects transport',
      () {
        final filterClass = Class(
          name: 'StreamFilter',
          fields: <NamedType>[
            NamedType(
              name: 'tag',
              type: const TypeDeclaration(baseName: 'String', isNullable: false),
            ),
          ],
        );
        final filterType = TypeDeclaration(
          baseName: 'StreamFilter',
          isNullable: false,
          associatedClass: filterClass,
        );
        final root = Root(
          apis: <Api>[
            AstHostApi(
              name: 'MixedStreamFfiApi',
              methods: <Method>[
                Method(
                  name: 'watch',
                  location: ApiLocation.host,
                  isStream: true,
                  parameters: <Parameter>[Parameter(name: 'filter', type: filterType)],
                  returnType: filterType,
                ),
              ],
            ),
          ],
          classes: <Class>[filterClass],
          enums: <Enum>[],
        );

        final hybridSink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'MixedFfi.g.swift',
            fileSpecificClassNameComponent: 'MixedFfi',
            useFfi: true,
          ),
          root,
          hybridSink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final hybridCode = hybridSink.toString();
        expect(hybridCode, contains('MixedFfiPigeonInteropReader(pigeonVar_args)'));
        expect(hybridCode, contains('reader.read(StreamFilter.self)'));

        final objectsSink = StringBuffer();
        const SwiftGenerator().generate(
          const InternalSwiftOptions(
            swiftOut: 'MixedFfiObj.g.swift',
            fileSpecificClassNameComponent: 'MixedFfiObj',
            useFfi: true,
            nativeInteropTransport: NativeInteropTransport.objects,
          ),
          root,
          objectsSink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final objectsCode = objectsSink.toString();
        expect(objectsCode, contains('enum MixedFfiObjPigeonInteropCodec'));
        expect(objectsCode, contains('filter: StreamFilter'));
      },
    );
  });

  test('Float32List generates deepEquals, deepHash, and FFI helpers', () {
    final root = Root(
      apis: <Api>[
        AstHostApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'echoFloat32',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  name: 'value',
                  type: const TypeDeclaration(baseName: 'Float32List', isNullable: false),
                ),
              ],
              returnType: const TypeDeclaration(baseName: 'Float32List', isNullable: false),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Float32Holder',
          fields: <NamedType>[
            NamedType(
              name: 'floats',
              type: const TypeDeclaration(baseName: 'Float32List', isNullable: false),
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );

    final sink = StringBuffer();
    const SwiftGenerator().generate(
      const InternalSwiftOptions(swiftOut: 'Messages.g.swift', useFfi: true),
      root,
      sink,
      dartPackageName: DEFAULT_PACKAGE_NAME,
    );
    final code = sink.toString();
    expect(code, contains('static func floatEquals(_ lhs: Float32, _ rhs: Float32) -> Bool'));
    expect(code, contains('static func floatHash(_ value: Float32, _ hasher: inout Hasher)'));
    expect(code, contains('case (let lhsArray, let rhsArray) as ([Float32], [Float32]):'));
    expect(code, contains('case (let lhs as Float32, let rhs as Float32):'));
    expect(
      code,
      stringContainsInOrder(<String>[
        'as ([Double], [Double])',
        'as ([Float32], [Float32])',
        'case (let lhs as Double, let rhs as Double)',
        'case (let lhs as Float32, let rhs as Float32)',
        'cleanValue as? Double',
        'cleanValue as? Float32',
        'cleanValue as? [Double]',
        'cleanValue as? [Float32]',
        'cleanValue as? [Any?]',
      ]),
    );
    expect(code, contains('static let typeFloat32List: UInt8 = 14'));
  });
}
