// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/src/ast.dart';
import 'package:pigeon/src/swift/swift_generator.dart';
import 'package:test/test.dart';

const String DEFAULT_PACKAGE_NAME = 'test_package';

void main() {
  group('ProxyApi', () {
    test('one api', () {
      final root = Root(
        apis: <Api>[
          AstProxyApi(
            name: 'Api',
            swiftOptions: const SwiftProxyApiOptions(name: 'MyLibraryApi', import: 'MyLibrary'),
            constructors: <Constructor>[
              Constructor(
                name: 'name',
                parameters: <Parameter>[
                  Parameter(
                    type: const TypeDeclaration(baseName: 'Input', isNullable: false),
                    name: 'input',
                  ),
                ],
              ),
            ],
            fields: <ApiField>[
              ApiField(
                name: 'someField',
                type: const TypeDeclaration(baseName: 'int', isNullable: false),
              ),
            ],
            methods: <Method>[
              Method(
                name: 'doSomething',
                location: ApiLocation.host,
                parameters: <Parameter>[
                  Parameter(
                    type: const TypeDeclaration(baseName: 'Input', isNullable: false),
                    name: 'input',
                  ),
                ],
                returnType: const TypeDeclaration(baseName: 'String', isNullable: false),
              ),
              Method(
                name: 'doSomethingElse',
                location: ApiLocation.flutter,
                isRequired: false,
                parameters: <Parameter>[
                  Parameter(
                    type: const TypeDeclaration(baseName: 'Input', isNullable: false),
                    name: 'input',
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
      const generator = SwiftGenerator();
      generator.generate(
        const InternalSwiftOptions(fileSpecificClassNameComponent: 'MyFile', swiftOut: ''),
        root,
        sink,
        dartPackageName: DEFAULT_PACKAGE_NAME,
      );
      final code = sink.toString();
      final String collapsedCode = _collapseNewlineAndIndentation(code);

      // import
      expect(code, contains('import MyLibrary'));

      // Instance Manager
      expect(code, contains(r'final class MyFilePigeonInstanceManager'));
      expect(code, contains(r'private class MyFilePigeonInstanceManagerApi'));

      // ProxyApi Delegate
      expect(code, contains(r'protocol MyFilePigeonProxyApiDelegate'));
      expect(
        collapsedCode,
        contains(r'func pigeonApiApi(_ registrar: MyFilePigeonProxyApiRegistrar) -> PigeonApiApi'),
      );

      // API registrar
      expect(code, contains('open class MyFilePigeonProxyApiRegistrar'));

      // ReaderWriter
      expect(
        code,
        contains(
          'private class MyFilePigeonInternalProxyApiCodecReaderWriter: FlutterStandardReaderWriter',
        ),
      );

      // Delegate and class
      expect(code, contains('protocol PigeonApiDelegateApi'));
      expect(code, contains('protocol PigeonApiProtocolApi'));
      expect(code, contains(r'class PigeonApiApi: PigeonApiProtocolApi'));

      // Constructors
      expect(
        collapsedCode,
        contains(
          r'func name(pigeonApi: PigeonApiApi, someField: Int64, input: Input) throws -> MyLibraryApi',
        ),
      );
      expect(
        collapsedCode,
        contains(
          r'func pigeonNewInstance(pigeonInstance: MyLibraryApi, completion: @escaping @Sendable @MainActor (Result<Void, PigeonError>) -> Void) ',
        ),
      );

      // Field
      expect(
        code,
        contains(
          'func someField(pigeonApi: PigeonApiApi, pigeonInstance: MyLibraryApi) throws -> Int64',
        ),
      );

      // Dart -> Host method
      expect(
        collapsedCode,
        contains(
          'func doSomething(pigeonApi: PigeonApiApi, pigeonInstance: MyLibraryApi, input: Input) throws -> String',
        ),
      );

      // Host -> Dart method
      expect(
        code,
        contains(
          r'static func setUpMessageHandlers(binaryMessenger: FlutterBinaryMessenger, api: PigeonApiApi?)',
        ),
      );
      expect(
        code,
        contains(
          'func doSomethingElse(pigeonInstance pigeonInstanceArg: MyLibraryApi, input inputArg: Input, completion: @escaping @Sendable @MainActor (Result<String, PigeonError>) -> Void)',
        ),
      );
    });

    group('imports', () {
      test('add check if every class does not support iOS', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              swiftOptions: const SwiftProxyApiOptions(import: 'MyImport', supportsIos: false),
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();

        expect(code, contains('#if !os(iOS)\nimport MyImport\n#endif'));
      });

      test('add check if every class does not support macOS', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              swiftOptions: const SwiftProxyApiOptions(import: 'MyImport', supportsMacos: false),
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();

        expect(code, contains('#if !os(macOS)\nimport MyImport\n#endif'));
      });

      test('add check if for multiple unsupported platforms', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              swiftOptions: const SwiftProxyApiOptions(
                import: 'MyImport',
                supportsIos: false,
                supportsMacos: false,
              ),
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();

        expect(code, contains('#if !os(iOS) || !os(macOS)\nimport MyImport\n#endif'));
      });

      test('do not add check if at least one class is supported', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              swiftOptions: const SwiftProxyApiOptions(import: 'MyImport', supportsIos: false),
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
            AstProxyApi(
              name: 'Api2',
              swiftOptions: const SwiftProxyApiOptions(import: 'MyImport'),
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();

        expect(code, isNot(contains('#if !os(iOS)\nimport MyImport')));
      });
    });

    group('inheritance', () {
      test('extends', () {
        final api2 = AstProxyApi(
          name: 'Api2',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
              superClass: TypeDeclaration(
                baseName: api2.name,
                isNullable: false,
                associatedProxyApi: api2,
              ),
            ),
            api2,
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains('var pigeonApiApi2: PigeonApiApi2'));
      });

      test('implements', () {
        final api2 = AstProxyApi(
          name: 'Api2',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
              interfaces: <TypeDeclaration>{
                TypeDeclaration(baseName: api2.name, isNullable: false, associatedProxyApi: api2),
              },
            ),
            api2,
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains('var pigeonApiApi2: PigeonApiApi2'));
      });

      test('implements 2 ProxyApis', () {
        final api2 = AstProxyApi(
          name: 'Api2',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final api3 = AstProxyApi(
          name: 'Api3',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
              interfaces: <TypeDeclaration>{
                TypeDeclaration(baseName: api2.name, isNullable: false, associatedProxyApi: api2),
                TypeDeclaration(baseName: api3.name, isNullable: false, associatedProxyApi: api3),
              },
            ),
            api2,
            api3,
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains('var pigeonApiApi2: PigeonApiApi2'));
        expect(code, contains('var pigeonApiApi3: PigeonApiApi3'));
      });
    });

    group('Constructors', () {
      test('empty name and no params constructor', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[Constructor(name: '', parameters: <Parameter>[])],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(code, contains('class PigeonApiApi: PigeonApiProtocolApi '));
        expect(
          collapsedCode,
          contains('func pigeonDefaultConstructor(pigeonApi: PigeonApiApi) throws -> Api'),
        );
        expect(
          collapsedCode,
          contains(
            r'let pigeonDefaultConstructorChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.test_package.Api.pigeon_defaultConstructor", binaryMessenger: binaryMessenger, codec: codec)',
          ),
        );
        expect(
          collapsedCode,
          contains(r'api.pigeonRegistrar.instanceManager.addDartCreatedInstance('),
        );
      });

      test('named constructor', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[
                Constructor(name: 'myConstructorName', parameters: <Parameter>[]),
              ],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(
          collapsedCode,
          contains('func myConstructorName(pigeonApi: PigeonApiApi) throws -> Api'),
        );
        expect(
          collapsedCode,
          contains(
            r'let myConstructorNameChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.test_package.Api.myConstructorName", binaryMessenger: binaryMessenger, codec: codec)',
          ),
        );
      });

      test('multiple params constructor', () {
        final anEnum = Enum(
          name: 'AnEnum',
          members: <EnumMember>[EnumMember(name: 'one')],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[
                Constructor(
                  name: 'name',
                  parameters: <Parameter>[
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                      name: 'validType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: false,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'enumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'Api2'),
                      name: 'proxyApiType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'int'),
                      name: 'nullableValidType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: true,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'nullableEnumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'Api2'),
                      name: 'nullableProxyApiType',
                    ),
                  ],
                ),
              ],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
            AstProxyApi(
              name: 'Api2',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[anEnum],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(code, contains('class PigeonApiApi: PigeonApiProtocolApi '));
        expect(
          collapsedCode,
          contains(
            'func name(pigeonApi: PigeonApiApi, validType: Int64, enumType: AnEnum, proxyApiType: Api2, nullableValidType: Int64?, nullableEnumType: AnEnum?, nullableProxyApiType: Api2?) throws -> Api',
          ),
        );
        expect(
          collapsedCode,
          contains(
            r'api.pigeonRegistrar.instanceManager.addDartCreatedInstance( '
            r'try api.pigeonDelegate.name(pigeonApi: api, validType: validTypeArg, enumType: enumTypeArg, proxyApiType: '
            r'proxyApiTypeArg, nullableValidType: nullableValidTypeArg, nullableEnumType: nullableEnumTypeArg, '
            r'nullableProxyApiType: nullableProxyApiTypeArg)',
          ),
        );
      });

      test('host platform constructor calls new instance error for required callbacks', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'aCallbackMethod',
                  returnType: const TypeDeclaration.voidDeclaration(),
                  parameters: <Parameter>[],
                  location: ApiLocation.flutter,
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(errorClassName: 'TestError', swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);

        expect(
          collapsedCode,
          contains(r'completion( .failure( TestError( code: "new-instance-error"'),
        );
      });
    });

    group('Fields', () {
      test('constructor with fields', () {
        final anEnum = Enum(
          name: 'AnEnum',
          members: <EnumMember>[EnumMember(name: 'one')],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[Constructor(name: 'name', parameters: <Parameter>[])],
              fields: <ApiField>[
                ApiField(
                  type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                  name: 'validType',
                ),
                ApiField(
                  type: TypeDeclaration(
                    isNullable: false,
                    baseName: 'AnEnum',
                    associatedEnum: anEnum,
                  ),
                  name: 'enumType',
                ),
                ApiField(
                  type: const TypeDeclaration(isNullable: false, baseName: 'Api2'),
                  name: 'proxyApiType',
                ),
                ApiField(
                  type: const TypeDeclaration(isNullable: true, baseName: 'int'),
                  name: 'nullableValidType',
                ),
                ApiField(
                  type: TypeDeclaration(
                    isNullable: true,
                    baseName: 'AnEnum',
                    associatedEnum: anEnum,
                  ),
                  name: 'nullableEnumType',
                ),
                ApiField(
                  type: const TypeDeclaration(isNullable: true, baseName: 'Api2'),
                  name: 'nullableProxyApiType',
                ),
              ],
              methods: <Method>[],
            ),
            AstProxyApi(
              name: 'Api2',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[anEnum],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(
          collapsedCode,
          contains(
            'func name(pigeonApi: '
            'PigeonApiApi, validType: Int64, enumType: AnEnum, proxyApiType: Api2, nullableValidType: Int64?, nullableEnumType: AnEnum?, '
            'nullableProxyApiType: Api2?) throws -> Api @MainActor func validType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Int64 ',
          ),
        );
        expect(
          collapsedCode,
          contains(
            r'api.pigeonRegistrar.instanceManager.addDartCreatedInstance( try api.pigeonDelegate.name(pigeonApi: api, '
            r'validType: validTypeArg, enumType: enumTypeArg, proxyApiType: proxyApiTypeArg, nullableValidType: nullableValidTypeArg, '
            r'nullableEnumType: nullableEnumTypeArg, nullableProxyApiType: nullableProxyApiTypeArg)',
          ),
        );
        expect(
          collapsedCode,
          contains(
            'channel.sendMessage([pigeonIdentifierArg, validTypeArg, enumTypeArg, '
            'proxyApiTypeArg, nullableValidTypeArg, nullableEnumTypeArg, nullableProxyApiTypeArg] as [Any?])',
          ),
        );
        expect(
          code,
          contains(r'func validType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Int64'),
        );
        expect(
          code,
          contains(r'func enumType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> AnEnum'),
        );
        expect(
          code,
          contains(
            r'func proxyApiType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Api2',
          ),
        );
        expect(
          code,
          contains(
            r'func nullableValidType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Int64?',
          ),
        );
        expect(
          code,
          contains(
            r'func nullableEnumType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> AnEnum?',
          ),
        );
        expect(
          code,
          contains(
            r'func nullableProxyApiType(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Api2?',
          ),
        );
      });

      test('attached field', () {
        final api2 = AstProxyApi(
          name: 'Api2',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[
                ApiField(
                  name: 'aField',
                  isAttached: true,
                  type: TypeDeclaration(
                    baseName: 'Api2',
                    isNullable: false,
                    associatedProxyApi: api2,
                  ),
                ),
              ],
              methods: <Method>[],
            ),
            api2,
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(
          code,
          contains(r'func aField(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Api2'),
        );
        expect(
          code,
          contains(
            r'api.pigeonRegistrar.instanceManager.addDartCreatedInstance(try api.pigeonDelegate.aField(pigeonApi: api, pigeonInstance: pigeonInstanceArg), withIdentifier: pigeonIdentifierArg)',
          ),
        );
      });

      test('static attached field', () {
        final api2 = AstProxyApi(
          name: 'Api2',
          constructors: <Constructor>[],
          fields: <ApiField>[],
          methods: <Method>[],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[
                ApiField(
                  name: 'aField',
                  isStatic: true,
                  isAttached: true,
                  type: TypeDeclaration(
                    baseName: 'Api2',
                    isNullable: false,
                    associatedProxyApi: api2,
                  ),
                ),
              ],
              methods: <Method>[],
            ),
            api2,
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        expect(code, contains(r'func aField(pigeonApi: PigeonApiApi) throws -> Api2'));
        expect(
          code,
          contains(
            r'api.pigeonRegistrar.instanceManager.addDartCreatedInstance(try api.pigeonDelegate.aField(pigeonApi: api), withIdentifier: pigeonIdentifierArg)',
          ),
        );
      });
    });

    group('Host methods', () {
      test('multiple params method', () {
        final anEnum = Enum(
          name: 'AnEnum',
          members: <EnumMember>[EnumMember(name: 'one')],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'doSomething',
                  location: ApiLocation.host,
                  parameters: <Parameter>[
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                      name: 'validType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: false,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'enumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'Api2'),
                      name: 'proxyApiType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'int'),
                      name: 'nullableValidType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: true,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'nullableEnumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'Api2'),
                      name: 'nullableProxyApiType',
                    ),
                  ],
                  returnType: const TypeDeclaration.voidDeclaration(),
                ),
              ],
            ),
            AstProxyApi(
              name: 'Api2',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[anEnum],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(
          collapsedCode,
          contains(
            'func doSomething(pigeonApi: '
            'PigeonApiApi, pigeonInstance: Api, validType: Int64, enumType: AnEnum, proxyApiType: Api2, nullableValidType: Int64?, '
            'nullableEnumType: AnEnum?, nullableProxyApiType: Api2?) throws',
          ),
        );
        expect(
          collapsedCode,
          contains(
            r'try api.pigeonDelegate.doSomething(pigeonApi: '
            r'api, pigeonInstance: pigeonInstanceArg, validType: validTypeArg, enumType: enumTypeArg, proxyApiType: '
            r'proxyApiTypeArg, nullableValidType: nullableValidTypeArg, nullableEnumType: nullableEnumTypeArg, nullableProxyApiType: '
            r'nullableProxyApiTypeArg)',
          ),
        );
      });

      test('static method', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'doSomething',
                  location: ApiLocation.host,
                  isStatic: true,
                  parameters: <Parameter>[],
                  returnType: const TypeDeclaration.voidDeclaration(),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(collapsedCode, contains('func doSomething(pigeonApi: PigeonApiApi) throws'));
        expect(collapsedCode, contains(r'try api.pigeonDelegate.doSomething(pigeonApi: api)'));
      });
    });

    group('Flutter methods', () {
      test('multiple params flutter method', () {
        final anEnum = Enum(
          name: 'AnEnum',
          members: <EnumMember>[EnumMember(name: 'one')],
        );
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'doSomething',
                  location: ApiLocation.flutter,
                  parameters: <Parameter>[
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                      name: 'validType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: false,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'enumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: false, baseName: 'Api2'),
                      name: 'proxyApiType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'int'),
                      name: 'nullableValidType',
                    ),
                    Parameter(
                      type: TypeDeclaration(
                        isNullable: true,
                        baseName: 'AnEnum',
                        associatedEnum: anEnum,
                      ),
                      name: 'nullableEnumType',
                    ),
                    Parameter(
                      type: const TypeDeclaration(isNullable: true, baseName: 'Api2'),
                      name: 'nullableProxyApiType',
                    ),
                  ],
                  returnType: const TypeDeclaration.voidDeclaration(),
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[anEnum],
        );
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        final code = sink.toString();
        final String collapsedCode = _collapseNewlineAndIndentation(code);
        expect(
          collapsedCode,
          contains(
            'func doSomething(pigeonInstance pigeonInstanceArg: Api, validType validTypeArg: Int64, enumType '
            'enumTypeArg: AnEnum, proxyApiType proxyApiTypeArg: Api2, nullableValidType nullableValidTypeArg: Int64?, nullableEnumType '
            'nullableEnumTypeArg: AnEnum?, nullableProxyApiType nullableProxyApiTypeArg: Api2?, '
            'completion: @escaping @Sendable @MainActor (Result<Void, PigeonError>) -> Void)',
          ),
        );
        expect(
          collapsedCode,
          contains(
            r'channel.sendMessage([pigeonInstanceArg, validTypeArg, '
            r'enumTypeArg, proxyApiTypeArg, nullableValidTypeArg, '
            r'nullableEnumTypeArg, nullableProxyApiTypeArg] as [Any?])',
          ),
        );
      });
    });

    group('Swift strict concurrency', () {
      test('adds @MainActor to delegate and flutter methods', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[
                Constructor(name: 'aConstructor', parameters: <Parameter>[]),
              ],
              fields: <ApiField>[
                ApiField(
                  name: 'aField',
                  type: const TypeDeclaration(isNullable: false, baseName: 'int'),
                ),
              ],
              methods: <Method>[
                Method(
                  name: 'doHostWork',
                  location: ApiLocation.host,
                  returnType: const TypeDeclaration.voidDeclaration(),
                  parameters: <Parameter>[],
                ),
                Method(
                  name: 'doFlutterWork',
                  location: ApiLocation.flutter,
                  isRequired: false,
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
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );

        final code = sink.toString();
        expect(
          code,
          contains(
            '@MainActor func aConstructor(pigeonApi: PigeonApiApi, aField: Int64) throws -> Api',
          ),
        );
        expect(
          code,
          contains(
            '@MainActor func aField(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws -> Int64',
          ),
        );
        expect(
          code,
          contains(
            '@MainActor func doHostWork(pigeonApi: PigeonApiApi, pigeonInstance: Api) throws',
          ),
        );
        expect(
          code,
          contains(
            '@MainActor func doFlutterWork(pigeonInstance pigeonInstanceArg: Api, completion: @escaping @Sendable @MainActor (Result<Void, PigeonError>) -> Void)',
          ),
        );
        expect(
          code,
          contains(
            '@MainActor func pigeonNewInstance(pigeonInstance: Api, completion: @escaping @Sendable @MainActor (Result<Void, PigeonError>) -> Void)',
          ),
        );
      });

      Root rootWithAsyncHostMethod() {
        return Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'doAsyncHostWork',
                  location: ApiLocation.host,
                  isAsynchronous: true,
                  returnType: const TypeDeclaration.voidDeclaration(),
                  parameters: <Parameter>[],
                ),
              ],
            ),
          ],
          classes: <Class>[],
          enums: <Enum>[],
        );
      }

      test('async host method handlers box FlutterReply and reply on the main thread', () {
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          rootWithAsyncHostMethod(),
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );

        final code = sink.toString();
        expect(code, contains('private struct PigeonInternalSendableReply: @unchecked Sendable {'));
        expect(code, contains('func onMainThread(_ result: Any?) {'));
        // Only the async ProxyApi handler is boxed; the synchronous
        // InstanceManager handlers call `reply` directly.
        expect(
          RegExp(r'let reply = PigeonInternalSendableReply\(reply\)').allMatches(code).length,
          1,
        );
        // The completion can be called from any thread, but encoding a
        // ProxyApi result may need to send a new instance to Dart first.
        expect(code, contains('reply.onMainThread(wrapResult(nil))'));
        expect(code, contains('reply.onMainThread(wrapError(error))'));
        expect(code, isNot(contains('@Sendable (Any?) -> Void')));
      });

      test('async host method handlers reply directly when strictConcurrency is false', () {
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: '', strictConcurrency: false),
          rootWithAsyncHostMethod(),
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );

        final code = sink.toString();
        expect(code, contains('reply(wrapResult(nil))'));
        expect(code, isNot(contains('PigeonInternalSendableReply')));
        expect(code, isNot(contains('onMainThread')));
      });

      test('codec writer boxes instance and registrar to avoid Sendable warnings', () {
        final sink = StringBuffer();
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          rootWithAsyncHostMethod(),
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );

        final code = sink.toString();
        expect(
          code,
          contains('private struct PigeonInternalSendableBox<Value>: @unchecked Sendable {'),
        );
        expect(code, contains('let boxedInstance = PigeonInternalSendableBox(instance)'));
        expect(code, contains('let boxedRegistrar = PigeonInternalSendableBox(pigeonRegistrar)'));
        expect(code, isNot(contains('nonisolated(unsafe) let pigeonRegistrar')));
        // Only `InstanceManager.addDartCreatedInstance` (whose parameter is `AnyObject`)
        // uses a direct `nonisolated(unsafe) let instance = instance` binding.
        expect(RegExp(r'nonisolated\(unsafe\) let instance = instance').allMatches(code).length, 1);

        final optOutSink = StringBuffer();
        generator.generate(
          const InternalSwiftOptions(swiftOut: '', strictConcurrency: false),
          rootWithAsyncHostMethod(),
          optOutSink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );
        expect(optOutSink.toString(), isNot(contains('PigeonInternalSendableBox')));
      });

      test('empty open class delegate declares an explicit initializer', () {
        final root = Root(
          apis: <Api>[
            AstProxyApi(
              name: 'Api',
              constructors: <Constructor>[],
              fields: <ApiField>[],
              methods: <Method>[
                Method(
                  name: 'doFlutterWork',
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
        const generator = SwiftGenerator();
        generator.generate(
          const InternalSwiftOptions(swiftOut: ''),
          root,
          sink,
          dartPackageName: DEFAULT_PACKAGE_NAME,
        );

        final code = sink.toString();
        expect(
          code,
          contains(
            'open class PigeonApiDelegateApi {\n'
            '  // Without an explicit initializer, `-default-isolation MainActor`\n'
            '  // synthesizes a `nonisolated` `init()` on this base class that\n'
            '  // clashes with the `@MainActor` `init()` synthesized on subclasses.\n'
            '  init() {}\n'
            '}',
          ),
        );
      });
    });
  });
}

/// Replaces a new line and the indentation with a single white space
///
/// This
///
/// ```dart
/// void method(
///   int param1,
///   int param2,
/// )
/// ```
///
/// converts to
///
/// ```dart
/// void method( int param1, int param2, )
/// ```
String _collapseNewlineAndIndentation(String string) {
  final result = StringBuffer();
  for (final String line in string.split('\n')) {
    result.write('${line.trimLeft()} ');
  }
  return result.toString().trim();
}
