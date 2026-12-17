// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/src/ast.dart';
import 'package:pigeon/src/generator_tools.dart';
import 'package:test/test.dart';

bool _equalSet<T>(Set<T> x, Set<T> y) {
  if (x.length != y.length) {
    return false;
  }
  for (final object in x) {
    if (!y.contains(object)) {
      return false;
    }
  }
  return true;
}

bool _equalMaps(Map<String, Object> x, Map<String, Object> y) {
  if (!_equalSet(x.keys.toSet(), y.keys.toSet())) {
    return false;
  }
  for (final String key in x.keys) {
    final Object xValue = x[key]!;
    if (xValue is Map<String, Object>) {
      if (!_equalMaps(xValue, (y[key] as Map<String, Object>?)!)) {
        return false;
      }
    } else {
      if (xValue != y[key]) {
        return false;
      }
    }
  }
  return true;
}

final Class emptyClass = Class(
  name: 'className',
  fields: <NamedType>[
    NamedType(
      name: 'namedTypeName',
      type: const TypeDeclaration(baseName: 'baseName', isNullable: false),
    ),
  ],
);

void main() {
  test('test merge maps', () {
    final source = <String, Object>{
      '1': '1',
      '2': <String, Object>{'1': '1', '3': '3'},
      '3': '3', // not modified
    };
    final modification = <String, Object>{
      '1': '2', // modify
      '2': <String, Object>{
        '2': '2', // added
      },
    };
    final expected = <String, Object>{
      '1': '2',
      '2': <String, Object>{'1': '1', '2': '2', '3': '3'},
      '3': '3',
    };
    expect(_equalMaps(expected, mergePigeonMaps(source, modification)), isTrue);
  });

  test('get codec types from all classes and enums', () {
    final root = Root(
      classes: <Class>[
        Class(
          name: 'name',
          fields: <NamedType>[
            NamedType(
              name: 'name',
              type: const TypeDeclaration(baseName: 'name', isNullable: true),
            ),
          ],
        ),
      ],
      apis: <Api>[],
      enums: <Enum>[
        Enum(
          name: 'enum',
          members: <EnumMember>[EnumMember(name: 'enumMember')],
        ),
      ],
    );
    final List<EnumeratedType> types = getEnumeratedTypes(root).toList();
    expect(types.length, 2);
  });

  test('getEnumeratedTypes:ed type arguments', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api',
          methods: <Method>[
            Method(
              name: 'foo',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: TypeDeclaration(
                    isNullable: false,
                    baseName: 'List',
                    typeArguments: <TypeDeclaration>[
                      TypeDeclaration(
                        baseName: 'Foo',
                        isNullable: true,
                        associatedClass: emptyClass,
                      ),
                    ],
                  ),
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Foo',
          fields: <NamedType>[
            NamedType(
              name: 'bar',
              type: TypeDeclaration(baseName: 'Bar', isNullable: true, associatedClass: emptyClass),
            ),
          ],
        ),
        Class(
          name: 'Bar',
          fields: <NamedType>[
            NamedType(
              name: 'value',
              type: const TypeDeclaration(baseName: 'int', isNullable: true),
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final List<EnumeratedType> classes = getEnumeratedTypes(root).toList();
    expect(classes.length, 2);
    expect(classes.where((EnumeratedType element) => element.name == 'Foo').length, 1);
    expect(classes.where((EnumeratedType element) => element.name == 'Bar').length, 1);
  });

  test('getEnumeratedTypes: Object', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api1',
          methods: <Method>[
            Method(
              name: 'foo',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: const TypeDeclaration(
                    isNullable: false,
                    baseName: 'List',
                    typeArguments: <TypeDeclaration>[
                      TypeDeclaration(baseName: 'Object', isNullable: true),
                    ],
                  ),
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Foo',
          fields: <NamedType>[
            NamedType(
              name: 'bar',
              type: const TypeDeclaration(baseName: 'int', isNullable: true),
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final List<EnumeratedType> classes = getEnumeratedTypes(root).toList();
    expect(classes.length, 1);
    expect(classes.where((EnumeratedType element) => element.name == 'Foo').length, 1);
  });

  test('getEnumeratedTypes:ue entries', () {
    final root = Root(
      apis: <Api>[
        AstFlutterApi(
          name: 'Api1',
          methods: <Method>[
            Method(
              name: 'foo',
              location: ApiLocation.flutter,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: TypeDeclaration(
                    isNullable: false,
                    baseName: 'Foo',
                    associatedClass: emptyClass,
                  ),
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
        AstHostApi(
          name: 'Api2',
          methods: <Method>[
            Method(
              name: 'foo',
              location: ApiLocation.host,
              parameters: <Parameter>[
                Parameter(
                  name: 'x',
                  type: TypeDeclaration(
                    isNullable: false,
                    baseName: 'Foo',
                    associatedClass: emptyClass,
                  ),
                ),
              ],
              returnType: const TypeDeclaration.voidDeclaration(),
            ),
          ],
        ),
      ],
      classes: <Class>[
        Class(
          name: 'Foo',
          fields: <NamedType>[
            NamedType(
              name: 'bar',
              type: const TypeDeclaration(baseName: 'int', isNullable: true),
            ),
          ],
        ),
      ],
      enums: <Enum>[],
    );
    final List<EnumeratedType> classes = getEnumeratedTypes(root).toList();
    expect(classes.length, 1);
    expect(classes.where((EnumeratedType element) => element.name == 'Foo').length, 1);
  });

  test('deduces package name successfully', () {
    final String? dartPackageName = deducePackageName('./pigeons/core_tests.dart');

    expect(dartPackageName, 'pigeon');
  });

  test('recursiveGetSuperClassApisChain', () {
    final superClassOfSuperClassApi = AstProxyApi(
      name: 'Api3',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );
    final superClassApi = AstProxyApi(
      name: 'Api2',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
      superClass: TypeDeclaration(
        baseName: 'Api3',
        isNullable: false,
        associatedProxyApi: superClassOfSuperClassApi,
      ),
    );
    final api = AstProxyApi(
      name: 'Api',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
      superClass: TypeDeclaration(
        baseName: 'Api2',
        isNullable: false,
        associatedProxyApi: superClassApi,
      ),
    );

    expect(
      api.allSuperClasses().toList(),
      containsAllInOrder(<AstProxyApi>[superClassApi, superClassOfSuperClassApi]),
    );
  });

  test('recursiveFindAllInterfacesApis', () {
    final interfaceOfInterfaceApi2 = AstProxyApi(
      name: 'Api5',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );
    final interfaceOfInterfaceApi = AstProxyApi(
      name: 'Api4',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );
    final interfaceApi2 = AstProxyApi(
      name: 'Api3',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
      interfaces: <TypeDeclaration>{
        TypeDeclaration(
          baseName: 'Api5',
          isNullable: false,
          associatedProxyApi: interfaceOfInterfaceApi2,
        ),
      },
    );
    final interfaceApi = AstProxyApi(
      name: 'Api2',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
      interfaces: <TypeDeclaration>{
        TypeDeclaration(
          baseName: 'Api4',
          isNullable: false,
          associatedProxyApi: interfaceOfInterfaceApi,
        ),
        TypeDeclaration(
          baseName: 'Api5',
          isNullable: false,
          associatedProxyApi: interfaceOfInterfaceApi2,
        ),
      },
    );
    final api = AstProxyApi(
      name: 'Api',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
      interfaces: <TypeDeclaration>{
        TypeDeclaration(baseName: 'Api2', isNullable: false, associatedProxyApi: interfaceApi),
        TypeDeclaration(baseName: 'Api3', isNullable: false, associatedProxyApi: interfaceApi2),
      },
    );

    expect(
      api.apisOfInterfaces(),
      containsAll(<AstProxyApi>[
        interfaceApi,
        interfaceApi2,
        interfaceOfInterfaceApi,
        interfaceOfInterfaceApi2,
      ]),
    );
  });

  test('recursiveFindAllInterfacesApis throws error if api recursively implements itself', () {
    final a = AstProxyApi(
      name: 'A',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );
    final b = AstProxyApi(
      name: 'B',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );
    final c = AstProxyApi(
      name: 'C',
      methods: <Method>[],
      constructors: <Constructor>[],
      fields: <ApiField>[],
    );

    a.interfaces = <TypeDeclaration>{
      TypeDeclaration(baseName: 'B', isNullable: false, associatedProxyApi: b),
    };
    b.interfaces = <TypeDeclaration>{
      TypeDeclaration(baseName: 'C', isNullable: false, associatedProxyApi: c),
    };
    c.interfaces = <TypeDeclaration>{
      TypeDeclaration(baseName: 'A', isNullable: false, associatedProxyApi: a),
    };

    expect(() => a.apisOfInterfaces(), throwsArgumentError);
  });

  test('findHighestApiRequirement', () {
    final typeWithoutMinApi = TypeDeclaration(
      baseName: 'TypeWithoutMinApi',
      isNullable: false,
      associatedProxyApi: AstProxyApi(
        name: 'TypeWithoutMinApi',
        methods: <Method>[],
        constructors: <Constructor>[],
        fields: <ApiField>[],
      ),
    );

    final typeWithMinApi = TypeDeclaration(
      baseName: 'TypeWithMinApi',
      isNullable: false,
      associatedProxyApi: AstProxyApi(
        name: 'TypeWithMinApi',
        methods: <Method>[],
        constructors: <Constructor>[],
        fields: <ApiField>[],
      ),
    );

    final typeWithHighestMinApi = TypeDeclaration(
      baseName: 'TypeWithHighestMinApi',
      isNullable: false,
      associatedProxyApi: AstProxyApi(
        name: 'TypeWithHighestMinApi',
        methods: <Method>[],
        constructors: <Constructor>[],
        fields: <ApiField>[],
      ),
    );

    final ({TypeDeclaration type, int version})? result = findHighestApiRequirement(
      <TypeDeclaration>[typeWithoutMinApi, typeWithMinApi, typeWithHighestMinApi],
      onGetApiRequirement: (TypeDeclaration type) {
        if (type == typeWithMinApi) {
          return 1;
        } else if (type == typeWithHighestMinApi) {
          return 2;
        }

        return null;
      },
      onCompare: (int one, int two) => one.compareTo(two),
    );

    expect(result?.type, typeWithHighestMinApi);
    expect(result?.version, 2);
  });

  test('Indent.format trims indentation', () {
    final indent = Indent();

    indent.format('''
      void myMethod() {

        print('hello');
      }''');

    expect(indent.toString(), '''
void myMethod() {

  print('hello');
}
''');
  });

  group('Indent.scoped', () {
    test('scopes when mode is scoped (default)', () {
      final indent = Indent();

      indent
          .scoped('MainActor.assumeIsolated {', () {
            indent.writeln('doWork()');
          })
          .end('}');

      expect(indent.toString(), '''
MainActor.assumeIsolated {
  doWork()
}
''');
    });

    test('executes body directly when mode is bodyOnly', () {
      final indent = Indent();

      indent
          .scoped('MainActor.assumeIsolated {', () {
            indent.writeln('doWork()');
          }, mode: .bodyOnly)
          .end('}');

      expect(indent.toString(), 'doWork()\n');
    });

    test('writes chained #if / #else / #endif branches when scoped', () {
      final indent = Indent();

      indent.writeScoped('func example() {', '}', () {
        indent
            .scoped('#if compiler(>=6.2)', () => indent.writeln('nonisolated class Foo {}'))
            .chained('#else', () => indent.writeln('class Foo {}'))
            .end('#endif');
      });

      expect(indent.toString(), '''
func example() {
  #if compiler(>=6.2)
    nonisolated class Foo {}
  #else
    class Foo {}
  #endif
}
''');
    });

    test('skips first branch and emits fallback bodyOnly when disabled', () {
      final indent = Indent();

      indent.writeScoped('func example() {', '}', () {
        indent
            .scoped(
              '#if compiler(>=6.2)',
              () => indent.writeln('nonisolated class Foo {}'),
              mode: .skip,
            )
            .chained('#else', () => indent.writeln('class Foo {}'), mode: .bodyOnly)
            .end('#endif');
      });

      expect(indent.toString(), '''
func example() {
  class Foo {}
}
''');
    });

    test('supports multiple chained branches', () {
      final indent = Indent();

      indent
          .scoped('if (a) {', () => indent.writeln('doA()'))
          .chained('} else if (b) {', () => indent.writeln('doB()'))
          .chained('} else {', () => indent.writeln('doC()'))
          .end('}');

      expect(indent.toString(), '''
if (a) {
  doA()
} else if (b) {
  doB()
} else {
  doC()
}
''');
    });

    test('omits trailing newline when addTrailingNewline is false', () {
      final indent = Indent();

      indent.scoped('if (a) {', () => indent.writeln('doA()')).end('}', addTrailingNewline: false);

      expect(indent.toString(), 'if (a) {\n  doA()\n}');
    });

    test('supports mid-line opening with addLeadingIndentation: false', () {
      final indent = Indent();

      indent.writeScoped('func outer() {', '}', () {
        indent.write('class Foo ');
        indent
            .scoped('{', () => indent.writeln('let x = 1'), addLeadingIndentation: false)
            .end('}');
      });

      expect(indent.toString(), '''
func outer() {
  class Foo {
    let x = 1
  }
}
''');
    });

    test('indents subsequent chained branches when addLeadingIndentation is false', () {
      final indent = Indent();

      indent.writeScoped('func outer() {', '}', () {
        indent.write('if (a) ');
        indent
            .scoped('{', () => indent.writeln('doA()'), addLeadingIndentation: false)
            .chained('} else {', () => indent.writeln('doB()'))
            .end('}');
      });

      expect(indent.toString(), '''
func outer() {
  if (a) {
    doA()
  } else {
    doB()
  }
}
''');
    });

    test(
      'omits leading indentation on first emitted branch after skip when addLeadingIndentation is false',
      () {
        final indent = Indent();

        indent.writeScoped('func outer() {', '}', () {
          indent.write('if (b) ');
          indent
              .scoped(
                'unused {',
                () => indent.writeln('skipped()'),
                mode: .skip,
                addLeadingIndentation: false,
              )
              .chained('{', () => indent.writeln('doB()'))
              .end('}');
        });

        expect(indent.toString(), '''
func outer() {
  if (b) {
    doB()
  }
}
''');
      },
    );

    test('skips opening line when begin is null', () {
      final indent = Indent();

      indent.writeScoped('func outer() {', '}', () {
        indent.scoped(null, () => indent.writeln('body()')).end('}');
      });

      expect(indent.toString(), '''
func outer() {
    body()
  }
}
''');
    });

    test('skips middle branch when mode is skip', () {
      final indent = Indent();

      indent
          .scoped('if (a) {', () => indent.writeln('doA()'))
          .chained('} else if (b) {', () => indent.writeln('skipped()'), mode: .skip)
          .chained('} else {', () => indent.writeln('doC()'))
          .end('}');

      expect(indent.toString(), '''
if (a) {
  doA()
} else {
  doC()
}
''');
    });

    test('stops chain mid-way and preserves closing delimiter on stopChain', () {
      final indent = Indent();

      indent
          .scoped('try {', () => indent.writeln('work()'))
          .chained('} catch (e) {', () => indent.writeln('handle(e)'))
          .chained('} finally {', () => indent.writeln('stopped()'), mode: .stopChain)
          .chained('} after {', () => indent.writeln('neverReached()'))
          .end('}');

      expect(indent.toString(), '''
try {
  work()
} catch (e) {
  handle(e)
}
''');
    });

    test('inherits nestCount from Indent.scoped and allows per-branch override', () {
      final indent = Indent();

      indent
          .scoped('switch (x) {', () => indent.writeln('case 1:'), nestCount: 2)
          .chained('case 2:', () => indent.writeln('break'))
          .chained('default:', () => indent.writeln('return'), nestCount: 1)
          .end('}');

      expect(indent.toString(), '''
switch (x) {
    case 1:
case 2:
    break
default:
  return
}
''');
    });

    test('stopChain on first branch emits nothing', () {
      final indent = Indent();

      indent
          .scoped('if (a) {', () => indent.writeln('doA()'), mode: .stopChain)
          .chained('} else {', () => indent.writeln('doB()'))
          .end('}');

      expect(indent.toString(), '');
    });

    test('omits closing delimiter when end is empty or null', () {
      final indentEmpty = Indent();
      indentEmpty.writeScoped('func outer() {', '}', () {
        indentEmpty.scoped('#if DEBUG', () => indentEmpty.writeln('log()')).end('');
      });
      expect(indentEmpty.toString(), '''
func outer() {
  #if DEBUG
    log()
}
''');

      final indentNull = Indent();
      indentNull.writeScoped('func outer() {', '}', () {
        indentNull.scoped('#if DEBUG', () => indentNull.writeln('log()')).end(null);
      });
      expect(indentNull.toString(), '''
func outer() {
  #if DEBUG
    log()
}
''');
    });

    test('emits closing delimiter when mixing bodyOnly and scoped branches', () {
      final indent = Indent();

      indent
          .scoped('prelude', () => indent.writeln('setup()'), mode: .bodyOnly)
          .chained('if (a) {', () => indent.writeln('doA()'))
          .chained('cleanup', () => indent.writeln('teardown()'), mode: .bodyOnly)
          .end('}');

      expect(indent.toString(), '''
setup()
if (a) {
  doA()
teardown()
}
''');
    });

    test('supports nested Indent.scoped calls', () {
      final indent = Indent();

      indent
          .scoped('func outer() {', () {
            indent.scoped('if (a) {', () => indent.writeln('doA()')).end('}');
          })
          .end('}');

      expect(indent.toString(), '''
func outer() {
  if (a) {
    doA()
  }
}
''');
    });

    test('emits branches eagerly so loop-mutated state is read per iteration', () {
      final indent = Indent();
      var nonSerializedCount = 0;

      ScopeBuilder scope = indent.scoped('if (value is int) {', () {
        indent.writeln('writeInt(value);');
      });
      for (final name in <String>['First', 'Sealed', 'Second']) {
        if (name == 'Sealed') {
          nonSerializedCount += 1;
          continue;
        }
        scope = scope.chained('} else if (value is $name) {', () {
          indent.writeln('writeTag($nonSerializedCount);');
        });
      }
      scope.end('}');

      expect(indent.toString(), '''
if (value is int) {
  writeInt(value);
} else if (value is First) {
  writeTag(0);
} else if (value is Second) {
  writeTag(1);
}
''');
    });

    test(
      'preserves leading indentation on scoped branch after bodyOnly with addLeadingIndentation false',
      () {
        final indent = Indent();

        indent.writeScoped('func outer() {', '}', () {
          indent.write('let x = ');
          indent
              .scoped(
                'unused {',
                () => indent.addln('1'),
                mode: .bodyOnly,
                addLeadingIndentation: false,
              )
              .chained('if (a) {', () => indent.writeln('doA()'))
              .end('}');
        });

        expect(indent.toString(), '''
func outer() {
  let x = 1
  if (a) {
    doA()
  }
}
''');
      },
    );

    test('emits bare newline without trailing spaces when begin is empty', () {
      final indent = Indent();

      indent.writeScoped('func outer() {', '}', () {
        indent.scoped('', () => indent.writeln('doA()')).end('}');
      });

      expect(indent.toString(), 'func outer() {\n\n    doA()\n  }\n}\n');
    });
  });

  group('compareTypeDeclarationGenericness', () {
    const object = TypeDeclaration(baseName: 'Object', isNullable: false);
    const nullableObject = TypeDeclaration(baseName: 'Object', isNullable: true);
    const listObject = TypeDeclaration(
      baseName: 'List',
      isNullable: false,
      typeArguments: <TypeDeclaration>[object],
    );
    const untypedList = TypeDeclaration(baseName: 'List', isNullable: false);

    const string = TypeDeclaration(baseName: 'String', isNullable: false);
    const listString = TypeDeclaration(
      baseName: 'List',
      isNullable: false,
      typeArguments: <TypeDeclaration>[string],
    );
    const mapObjectObject = TypeDeclaration(
      baseName: 'Map',
      isNullable: false,
      typeArguments: <TypeDeclaration>[object, object],
    );
    const untypedMap = TypeDeclaration(baseName: 'Map', isNullable: false);

    const listListObject = TypeDeclaration(
      baseName: 'List',
      isNullable: false,
      typeArguments: <TypeDeclaration>[listObject],
    );

    const listListNullableObject = TypeDeclaration(
      baseName: 'List',
      isNullable: false,
      typeArguments: <TypeDeclaration>[
        TypeDeclaration(
          baseName: 'List',
          isNullable: false,
          typeArguments: <TypeDeclaration>[nullableObject],
        ),
      ],
    );

    test('Object? is more generic than List<Object>', () {
      expect(compareTypeDeclarationGenericness(nullableObject, listObject), 1);
    });

    test('Object is less generic than Object?', () {
      expect(compareTypeDeclarationGenericness(object, nullableObject), -1);
    });

    test('Untyped List defaults to List<Object?> which is more generic than List<Object>', () {
      expect(compareTypeDeclarationGenericness(untypedList, listObject), 1);
    });

    test('List<Object> is more generic than List<String>', () {
      expect(compareTypeDeclarationGenericness(listObject, listString), 1);
    });

    test('Map<Object, Object> is more generic than List<Object>', () {
      expect(compareTypeDeclarationGenericness(mapObjectObject, listObject), 1);
    });

    test(
      'Untyped Map defaults to Map<Object?, Object?> which is more generic than Map<Object, Object>',
      () {
        expect(compareTypeDeclarationGenericness(untypedMap, mapObjectObject), 1);
      },
    );

    test('List<List<Object?>> is more generic than List<List<Object>>', () {
      expect(compareTypeDeclarationGenericness(listListNullableObject, listListObject), 1);
    });
  });

  group('isPrimitiveType', () {
    test('returns true for int, double, bool', () {
      expect(isPrimitiveType(const TypeDeclaration(baseName: 'int', isNullable: false)), isTrue);
      expect(isPrimitiveType(const TypeDeclaration(baseName: 'double', isNullable: false)), isTrue);
      expect(isPrimitiveType(const TypeDeclaration(baseName: 'bool', isNullable: false)), isTrue);
    });

    test('returns false for other types', () {
      expect(
        isPrimitiveType(const TypeDeclaration(baseName: 'String', isNullable: false)),
        isFalse,
      );
      expect(isPrimitiveType(const TypeDeclaration(baseName: 'List', isNullable: false)), isFalse);
      expect(
        isPrimitiveType(const TypeDeclaration(baseName: 'Object', isNullable: false)),
        isFalse,
      );
    });
  });

  group('symbols', () {
    test('getNullabilitySymbol', () {
      expect(getNullabilitySymbol(true), '?');
      expect(getNullabilitySymbol(false), '');
    });

    test('getForceNonNullSymbol', () {
      expect(getForceNonNullSymbol(true), '!');
      expect(getForceNonNullSymbol(false), '');
    });
  });

  group('compareTypeDeclarationGenericness', () {
    test('non-nullable is more specific than nullable', () {
      const nonNullInt = TypeDeclaration(baseName: 'int', isNullable: false);
      const nullInt = TypeDeclaration(baseName: 'int', isNullable: true);
      expect(compareTypeDeclarationGenericness(nonNullInt, nullInt), lessThan(0));
      expect(compareTypeDeclarationGenericness(nullInt, nonNullInt), greaterThan(0));
      expect(compareTypeDeclarationGenericness(nonNullInt, nonNullInt), equals(0));
    });

    test('specific type is more specific than Object', () {
      const intType = TypeDeclaration(baseName: 'int', isNullable: false);
      const objectType = TypeDeclaration(baseName: 'Object', isNullable: true);
      expect(compareTypeDeclarationGenericness(intType, objectType), lessThan(0));
    });

    test('typed list is more specific than untyped list', () {
      const typedList = TypeDeclaration(
        baseName: 'List',
        isNullable: false,
        typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'int', isNullable: false)],
      );
      const untypedList = TypeDeclaration(baseName: 'List', isNullable: false);
      expect(compareTypeDeclarationGenericness(typedList, untypedList), lessThan(0));
    });

    test('typed map is more specific than untyped map', () {
      const typedMap = TypeDeclaration(
        baseName: 'Map',
        isNullable: false,
        typeArguments: <TypeDeclaration>[
          TypeDeclaration(baseName: 'String', isNullable: false),
          TypeDeclaration(baseName: 'int', isNullable: false),
        ],
      );
      const untypedMap = TypeDeclaration(baseName: 'Map', isNullable: false);
      expect(compareTypeDeclarationGenericness(typedMap, untypedMap), lessThan(0));
    });

    test('nested generics are ordered correctly', () {
      const nestedTypedList = TypeDeclaration(
        baseName: 'List',
        isNullable: false,
        typeArguments: <TypeDeclaration>[
          TypeDeclaration(
            baseName: 'List',
            isNullable: false,
            typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'int', isNullable: false)],
          ),
        ],
      );
      const nestedObjectList = TypeDeclaration(
        baseName: 'List',
        isNullable: false,
        typeArguments: <TypeDeclaration>[
          TypeDeclaration(
            baseName: 'List',
            isNullable: false,
            typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'Object', isNullable: true)],
          ),
        ],
      );
      const nestedUntypedList = TypeDeclaration(
        baseName: 'List',
        isNullable: false,
        typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'List', isNullable: false)],
      );
      expect(compareTypeDeclarationGenericness(nestedTypedList, nestedObjectList), lessThan(0));
      expect(compareTypeDeclarationGenericness(nestedTypedList, nestedUntypedList), lessThan(0));

      const nestedTypedMap = TypeDeclaration(
        baseName: 'Map',
        isNullable: false,
        typeArguments: <TypeDeclaration>[
          TypeDeclaration(baseName: 'String', isNullable: false),
          TypeDeclaration(
            baseName: 'List',
            isNullable: false,
            typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'int', isNullable: false)],
          ),
        ],
      );
      const nestedObjectMap = TypeDeclaration(
        baseName: 'Map',
        isNullable: false,
        typeArguments: <TypeDeclaration>[
          TypeDeclaration(baseName: 'String', isNullable: false),
          TypeDeclaration(
            baseName: 'List',
            isNullable: false,
            typeArguments: <TypeDeclaration>[TypeDeclaration(baseName: 'Object', isNullable: true)],
          ),
        ],
      );
      expect(compareTypeDeclarationGenericness(nestedTypedMap, nestedObjectMap), lessThan(0));
    });
  });

  group('makeRelative', () {
    test('computes relative path correctly from root', () {
      expect(makeRelative('lib/src/messages.g.dart', '.'), equals('lib/src/messages.g.dart'));
    });

    test('computes relative path correctly with empty fromPath', () {
      expect(makeRelative('lib/src/messages.g.dart', ''), equals('lib/src/messages.g.dart'));
    });

    test('computes relative path across directories', () {
      expect(
        makeRelative('lib/src/messages.g.dart', 'tool/pigeon'),
        equals('../../lib/src/messages.g.dart'),
      );
    });
  });

  group('isWithinOrEquals', () {
    test('returns true for exact match and child paths', () {
      expect(isWithinOrEquals('app', 'app'), isTrue);
      expect(isWithinOrEquals('app', 'app/lib/messages.g.dart'), isTrue);
    });

    test('returns false when child only shares a string prefix with parent', () {
      expect(isWithinOrEquals('app', 'app_bindings/lib/messages.g.dart'), isFalse);
      expect(isWithinOrEquals('app', 'app_bindings'), isFalse);
    });

    test('normalizes trailing slashes, relative segments, and Windows separators', () {
      expect(isWithinOrEquals('app/', 'app'), isTrue);
      expect(isWithinOrEquals('app/', 'app/lib/'), isTrue);
      expect(isWithinOrEquals('./app', 'app/lib'), isTrue);
      expect(isWithinOrEquals(r'app\sub', r'app\sub\file.dart'), isTrue);
      expect(isWithinOrEquals(r'app\sub', r'app\sub_other\file.dart'), isFalse);
    });
  });
  test('deduceClassNameComponent extracts class name component', () {
    expect(deduceClassNameComponent('ios/Classes/messages.g.swift'), 'messages');
    expect(deduceClassNameComponent('Foo.swift'), 'Foo');
    expect(deduceClassNameComponent(''), '');
    expect(deduceClassNameComponent(null), '');
  });
}
