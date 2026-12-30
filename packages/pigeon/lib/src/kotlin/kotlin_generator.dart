// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:graphs/graphs.dart';

import '../ast.dart';
import '../functional.dart';
import '../generator.dart';
import '../generator_tools.dart';
import '../types/task_queue.dart';
import 'templates.dart';

/// Documentation open symbol.
const String _docCommentPrefix = '/**';

/// Documentation continuation symbol.
const String _docCommentContinuation = ' *';

/// Documentation close symbol.
const String _docCommentSuffix = ' */';

/// Documentation comment spec.
const DocumentCommentSpecification _docCommentSpec = DocumentCommentSpecification(
  _docCommentPrefix,
  closeCommentToken: _docCommentSuffix,
  blockContinuationToken: _docCommentContinuation,
);

const String _codecName = 'PigeonCodec';

const String _overflowClassName = '${classNamePrefix}CodecOverflow';

/// Kotlin file-level annotation for generated code.
const String kotlinGeneratedAnnotation = '@file:Generated("$defaultPluginPackageName")';

/// Options that control how Kotlin code will be generated.
class KotlinOptions {
  /// Creates a [KotlinOptions] object
  const KotlinOptions({
    this.package,
    this.copyrightHeader,
    this.useJni = false,
    this.appDirectory,
    this.configDirectory,
    this.errorClassName,
    this.includeErrorClass = true,
    this.fileSpecificClassNameComponent,
    this.useGeneratedAnnotation = false,
    this.includeJavaCompatibility = false,
    this.jniClassPaths,
  });

  /// The package where the generated class will live.
  final String? package;

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// Whether to use JNI when possible.
  final bool useJni;

  /// The directory that the app exists in.
  ///
  /// Defaults to './' if not specified.
  final String? appDirectory;

  /// The directory where generated configuration files for JNIgen will be written.
  final String? configDirectory;

  /// The name of the error class used for passing custom error parameters.
  final String? errorClassName;

  /// Whether to include the error class in generation.
  ///
  /// This should only ever be set to false if you have another generated
  /// Kotlin file in the same directory.
  ///
  /// With [useJni], the other file must also use the same [package] and
  /// [errorClassName], because the JNIgen bindings expect the error class at
  /// `<package>.<errorClassName>`.
  final bool includeErrorClass;

  /// A String to augment class names to avoid cross file collisions.
  final String? fileSpecificClassNameComponent;

  /// Determines if the `javax.annotation.Generated` is used in the output. This
  /// is false by default since that dependency isn't available in plugins by
  /// default.
  final bool useGeneratedAnnotation;

  /// Whether to include additional Java-compatible APIs in generated Kotlin.
  ///
  /// Defaults to false. Enables omitted-name overloads on public native
  /// interop registration and lookup methods.
  final bool includeJavaCompatibility;

  /// Paths to directories or JAR files containing compiled Kotlin/Java classes.
  /// Used for JNIgen to locate class definitions during summarization.
  final List<String>? jniClassPaths;

  /// Creates a [KotlinOptions] from a Map representation where:
  /// `x = KotlinOptions.fromMap(x.toMap())`.
  static KotlinOptions fromMap(Map<String, Object> map) {
    return KotlinOptions(
      package: map['package'] as String?,
      useJni: map['useJni'] as bool? ?? false,
      appDirectory: map['appDirectory'] as String?,
      configDirectory: map['configDirectory'] as String?,
      copyrightHeader: map['copyrightHeader'] as Iterable<String>?,
      errorClassName: map['errorClassName'] as String?,
      includeErrorClass: map['includeErrorClass'] as bool? ?? true,
      fileSpecificClassNameComponent: map['fileSpecificClassNameComponent'] as String?,
      useGeneratedAnnotation: map['useGeneratedAnnotation'] as bool? ?? false,
      includeJavaCompatibility: map['includeJavaCompatibility'] as bool? ?? false,
      jniClassPaths: (map['jniClassPaths'] as List<dynamic>?)?.cast<String>(),
    );
  }

  /// Converts a [KotlinOptions] to a Map representation where:
  /// `x = KotlinOptions.fromMap(x.toMap())`.
  Map<String, Object> toMap() {
    final result = <String, Object>{
      if (package != null) 'package': package!,
      if (useJni) 'useJni': useJni,
      if (appDirectory != null) 'appDirectory': appDirectory!,
      if (configDirectory != null) 'configDirectory': configDirectory!,
      if (copyrightHeader != null) 'copyrightHeader': copyrightHeader!,
      if (errorClassName != null) 'errorClassName': errorClassName!,
      'includeErrorClass': includeErrorClass,
      if (fileSpecificClassNameComponent != null)
        'fileSpecificClassNameComponent': fileSpecificClassNameComponent!,
      'useGeneratedAnnotation': useGeneratedAnnotation,
      'includeJavaCompatibility': includeJavaCompatibility,
      if (jniClassPaths != null) 'jniClassPaths': jniClassPaths!,
    };
    return result;
  }

  /// Overrides any non-null parameters from [options] into this to make a new
  /// [KotlinOptions].
  KotlinOptions merge(KotlinOptions options) {
    return KotlinOptions.fromMap(mergePigeonMaps(toMap(), options.toMap()));
  }
}

/// Options that control how Kotlin code will be generated.
class InternalKotlinOptions extends InternalOptions {
  /// Creates a [InternalKotlinOptions] object
  const InternalKotlinOptions({
    this.package,
    required this.kotlinOut,
    this.copyrightHeader,
    this.errorClassName,
    this.includeErrorClass = true,
    this.useJni = false,
    this.appDirectory,
    this.configDirectory,
    this.fileSpecificClassNameComponent,
    this.useGeneratedAnnotation = false,
    this.includeJavaCompatibility = false,
    this.jniClassPaths,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
  });

  /// Creates InternalKotlinOptions from KotlinOptions.
  InternalKotlinOptions.fromKotlinOptions(
    KotlinOptions options, {
    required this.kotlinOut,
    Iterable<String>? copyrightHeader,
    String? fileSpecificClassNameComponent,
    this.nativeInteropTransport = NativeInteropTransport.hybrid,
  }) : package = options.package,
       copyrightHeader = options.copyrightHeader ?? copyrightHeader,
       errorClassName = options.errorClassName,
       includeErrorClass = options.includeErrorClass,
       useJni = options.useJni,
       appDirectory = options.appDirectory,
       configDirectory = options.configDirectory,
       useGeneratedAnnotation = options.useGeneratedAnnotation,
       includeJavaCompatibility = options.includeJavaCompatibility,
       jniClassPaths = options.jniClassPaths,
       fileSpecificClassNameComponent = toUpperCamelCase(
         (options.useJni
                 ? fileSpecificClassNameComponent ?? options.fileSpecificClassNameComponent
                 : options.fileSpecificClassNameComponent ?? fileSpecificClassNameComponent) ??
             deduceClassNameComponent(kotlinOut),
       );

  /// The package where the generated class will live.
  final String? package;

  /// Path to the kotlin file that will be generated.
  final String kotlinOut;

  /// A copyright header that will get prepended to generated code.
  final Iterable<String>? copyrightHeader;

  /// The name of the error class used for passing custom error parameters.
  final String? errorClassName;

  /// Whether to include the error class in generation.
  ///
  /// This should only ever be set to false if you have another generated
  /// Kotlin file in the same directory.
  final bool includeErrorClass;

  /// Whether to use JNI for generating kotlin interop code.
  final bool useJni;

  /// The directory that the app exists in, this is required for JNI APIs.
  final String? appDirectory;

  /// The directory where generated configuration files for JNIgen will be written.
  final String? configDirectory;

  /// A String to augment class names to avoid cross file collisions.
  final String? fileSpecificClassNameComponent;

  /// Determines if the `javax.annotation.Generated` is used in the output. This
  /// is false by default since that dependency isn't available in plugins by
  /// default.
  final bool useGeneratedAnnotation;

  /// Whether to include additional Java-compatible APIs in generated Kotlin.
  ///
  /// Defaults to false. Enables omitted-name overloads on public native
  /// interop registration and lookup methods.
  final bool includeJavaCompatibility;

  /// Paths to directories or JAR files containing compiled Kotlin/Java classes.
  final List<String>? jniClassPaths;

  /// How native interop moves values between Dart and Kotlin.
  final NativeInteropTransport nativeInteropTransport;

  /// Whether JNI calls use the hybrid transport.
  bool get useJniHybrid => useJni && nativeInteropTransport == NativeInteropTransport.hybrid;
}

/// Options that control how Kotlin code will be generated for a specific
/// ProxyApi.
class KotlinProxyApiOptions {
  /// Construct a [KotlinProxyApiOptions].
  const KotlinProxyApiOptions({this.fullClassName, this.minAndroidApi});

  /// The name of the full runtime Kotlin class name (including the package).
  final String? fullClassName;

  /// The minimum Android api version.
  ///
  /// This adds the [RequiresApi](https://developer.android.com/reference/androidx/annotation/RequiresApi)
  /// annotations on top of any constructor, field, or method that references
  /// this element.
  final int? minAndroidApi;
}

/// Class that manages all Kotlin code generation.
class KotlinGenerator extends StructuredGenerator<InternalKotlinOptions> {
  /// Instantiates a Kotlin Generator.
  const KotlinGenerator();

  @override
  void writeFilePrologue(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (generatorOptions.copyrightHeader != null) {
      addLines(indent, generatorOptions.copyrightHeader!, linePrefix: '// ');
    }
    indent.writeln('// ${getGeneratedCodeWarning()}');
    indent.writeln('// $seeAlsoWarning');
    indent.writeln('@file:Suppress("UNCHECKED_CAST", "ArrayInDataClass")');
    if (generatorOptions.useGeneratedAnnotation) {
      indent.writeln(kotlinGeneratedAnnotation);
    }
  }

  @override
  void writeFileImports(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.newln();
    if (generatorOptions.package != null) {
      indent.writeln('package ${generatorOptions.package}');
    }
    indent.newln();
    final bool hasCallbackStreamHostApiMethods = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && method.isAsynchronousCallback),
    );
    final bool hasFlowHostApiMethods = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && !method.isAsynchronousCallback),
    );
    if (!generatorOptions.useJni && hasCallbackStreamHostApiMethods) {
      indent.writeln('import android.os.Handler');
      indent.writeln('import android.os.Looper');
    }
    indent.writeln('import android.util.Log');
    if (generatorOptions.useJni) {
      indent.writeln('import androidx.annotation.Keep');
    }
    if (_needsEngineKeys(generatorOptions, root)) {
      indent.writeln('import io.flutter.embedding.engine.FlutterEngine');
      indent.writeln('import io.flutter.embedding.engine.plugins.FlutterPlugin');
    }
    if (!generatorOptions.useJni || root.containsProxyApi) {
      indent.writeln('import io.flutter.plugin.common.BasicMessageChannel');
      indent.writeln('import io.flutter.plugin.common.BinaryMessenger');
      indent.writeln('import io.flutter.plugin.common.MessageCodec');
      indent.writeln('import io.flutter.plugin.common.StandardMessageCodec');
      indent.writeln('import java.io.ByteArrayOutputStream');
      indent.writeln('import java.nio.ByteBuffer');
    } else if (generatorOptions.useJniHybrid || root.containsHostStream) {
      indent.writeln('import io.flutter.plugin.common.StandardMessageCodec');
      indent.writeln('import java.io.ByteArrayOutputStream');
      indent.writeln('import java.nio.ByteBuffer');
    }
    if (generatorOptions.useGeneratedAnnotation) {
      indent.writeln('import javax.annotation.Generated');
    }
    if (hasCallbackStreamHostApiMethods || (generatorOptions.useJni && hasFlowHostApiMethods)) {
      indent.writeln('import java.util.concurrent.atomic.AtomicReference');
    }
    final bool hasSuspendHostApiMethods = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) => api.methods.any(
        (Method method) => method.isAsynchronous && !method.isAsynchronousCallback,
      ),
    );
    final bool hasSuspendFlutterApiMethods = root.apis.whereType<AstFlutterApi>().any(
      (AstFlutterApi api) => api.methods.any((Method method) => !method.isAsynchronousCallback),
    );
    final bool hasSuspendMethods = hasSuspendHostApiMethods || hasSuspendFlutterApiMethods;
    if (hasSuspendMethods || hasFlowHostApiMethods) {
      if (hasFlowHostApiMethods) {
        indent.writeln('import kotlinx.coroutines.CancellationException');
      }
      indent.writeln('import kotlinx.coroutines.CoroutineScope');
      if (hasFlowHostApiMethods) {
        indent.writeln('import kotlinx.coroutines.CoroutineStart');
      }
      indent.writeln('import kotlinx.coroutines.Dispatchers');
      if (generatorOptions.useJni && hasFlowHostApiMethods) {
        indent.writeln('import kotlinx.coroutines.Job');
      }
      if (hasFlowHostApiMethods) {
        indent.writeln('import kotlinx.coroutines.ensureActive');
        indent.writeln('import kotlinx.coroutines.flow.Flow');
      }
      indent.writeln('import kotlinx.coroutines.launch');
      if (hasSuspendMethods) {
        indent.writeln('import kotlinx.coroutines.suspendCancellableCoroutine');
        indent.writeln('import kotlin.coroutines.resume');
        indent.writeln('import kotlin.coroutines.resumeWithException');
      }
    }
  }

  /// Writes `@Keep` if generating for JNI.
  ///
  /// The generated Dart code reaches these types and their members by name
  /// through JNI. Flutter enables R8 for Android release builds by default,
  /// and without `@Keep` R8 can remove, rename, or merge them, which breaks
  /// those lookups at runtime.
  void _writeKeepAnnotationForJni(InternalKotlinOptions generatorOptions, Indent indent) {
    if (generatorOptions.useJni) {
      indent.writeln('@Keep');
    }
  }

  @override
  void writeConstants(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (root.constants.isEmpty) {
      return;
    }
    indent.newln();
    for (final Constant constant in root.constants) {
      addDocumentationComments(indent, constant.documentationComments, _docCommentSpec);
      final String kotlinType = _kotlinTypeForBuiltinDartType(constant.type) ?? 'Any';
      final String formattedValue = _formatKotlinValue(constant.type.baseName, constant.value);
      indent.writeln('const val ${constant.name}: $kotlinType = $formattedValue');
    }
  }

  String _formatKotlinValue(String type, Object value) => switch (type) {
    'String' => '"${escapeStringDoubleQuotes(value.toString()).replaceAll(r'$', r'\$')}"',
    // Kotlin reads `-9223372036854775808L` as the negation of a literal that is
    // out of range.
    'int' when value == -9223372036854775808 => 'Long.MIN_VALUE',
    'int' => '${value}L',
    _ => value.toString(),
  };

  @override
  void writeEnum(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Enum anEnum, {
    required String dartPackageName,
  }) {
    indent.newln();
    addDocumentationComments(indent, anEnum.documentationComments, _docCommentSpec);
    _writeKeepAnnotationForJni(generatorOptions, indent);
    indent.write('enum class ${anEnum.name}(val raw: Int) ');
    indent.addScoped('{', '}', () {
      enumerate(anEnum.members, (int index, EnumMember member) {
        addDocumentationComments(indent, member.documentationComments, _docCommentSpec);
        final String nameScreamingSnakeCase = toScreamingSnakeCase(member.name);
        indent.write('$nameScreamingSnakeCase($index)');
        if (index != anEnum.members.length - 1) {
          indent.addln(',');
        } else {
          indent.addln(';');
        }
      });

      indent.newln();
      _writeKeepAnnotationForJni(generatorOptions, indent);
      indent.write('companion object ');
      indent.addScoped('{', '}', () {
        // Raw values are declaration indices, so this indexes a cached copy of
        // `values()` instead of cloning and scanning the array on every call.
        indent.writeln('private val pigeonValues = values()');
        indent.newln();
        indent.write('fun ofRaw(raw: Int): ${anEnum.name}? ');
        indent.addScoped('{', '}', () {
          indent.writeln('return pigeonValues.getOrNull(raw)');
        });
      });
    });
  }

  @override
  void writeDataClass(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final generatedMessages = <String>[
      ' Generated class from Pigeon that represents data sent in messages.',
    ];
    if (classDefinition.isSealed) {
      generatedMessages.add(
        ' This class should not be extended by any user class outside of the generated file.',
      );
    }
    indent.newln();
    addDocumentationComments(
      indent,
      classDefinition.documentationComments,
      _docCommentSpec,
      generatorComments: generatedMessages,
    );
    _writeKeepAnnotationForJni(generatorOptions, indent);
    _writeDataClassSignature(indent, classDefinition);
    if (classDefinition.isSealed) {
      return;
    }
    indent.addScoped(' {', '}', () {
      writeClassDecode(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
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
      writeClassToString(
        generatorOptions,
        root,
        indent,
        classDefinition,
        dartPackageName: dartPackageName,
      );
    });
  }

  @override
  void writeClassEquality(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.writeScoped('override fun equals(other: Any?): Boolean {', '}', () {
      indent.writeScoped('if (other == null || other.javaClass != javaClass) {', '}', () {
        indent.writeln('return false');
      });
      indent.writeScoped('if (this === other) {', '}', () {
        indent.writeln('return true');
      });

      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
      if (fields.isEmpty) {
        indent.writeln('return true');
      } else {
        indent.writeln('val other = other as ${classDefinition.name}');
        final String utils = _getUtilsClassName(generatorOptions);
        final String comparisons = fields
            .map((NamedType field) => '$utils.deepEquals(this.${field.name}, other.${field.name})')
            .join(' && ');
        indent.writeln('return $comparisons');
      }
    });

    indent.newln();
    indent.writeScoped('override fun hashCode(): Int {', '}', () {
      final Iterable<NamedType> fields = getFieldsInSerializationOrder(classDefinition);
      final String utils = _getUtilsClassName(generatorOptions);
      indent.writeln('var result = javaClass.hashCode()');
      for (final field in fields) {
        indent.writeln('result = 31 * result + $utils.deepHash(this.${field.name})');
      }
      indent.writeln('return result');
    });
  }

  /// Writes the `toString` method for a class.
  void writeClassToString(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.writeScoped('override fun toString(): String {', '}', () {
      final Iterable<String> fieldStrings = classDefinition.fields.map((NamedType field) {
        final String name = field.name;
        if (field.type.baseName == 'Uint8List' ||
            field.type.baseName == 'Int32List' ||
            field.type.baseName == 'Int64List' ||
            field.type.baseName == 'Float64List') {
          final nullSafe = field.type.isNullable ? '?' : '';
          return '$name=\${$name$nullSafe.contentToString()}';
        }
        return '$name=\$$name';
      });
      indent.writeln('return "${classDefinition.name}(${fieldStrings.join(', ')})"');
    });
  }

  void _writeDataClassSignature(Indent indent, Class classDefinition, {bool private = false}) {
    final privateString = private ? 'private ' : '';
    final String classType;
    if (classDefinition.isSealed) {
      classType = 'sealed ';
    } else if (classDefinition.fields.isEmpty) {
      classType = '';
    } else {
      classType = 'data ';
    }
    final inheritance = classDefinition.superClass != null
        ? ' : ${classDefinition.superClassName}()'
        : '';
    indent.write('$privateString${classType}class ${classDefinition.name} ');
    if (classDefinition.isSealed) {
      return;
    }
    if (classDefinition.fields.isEmpty) {
      indent.add(inheritance);
    } else {
      indent.addScoped('(', ')$inheritance', () {
        for (final NamedType element in getFieldsInSerializationOrder(classDefinition)) {
          _writeClassField(indent, element);
          if (getFieldsInSerializationOrder(classDefinition).last != element) {
            indent.addln(',');
          } else {
            indent.newln();
          }
        }
      });
    }
  }

  @override
  void writeClassEncode(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    indent.write('fun toList(): List<Any?> ');
    indent.addScoped('{', '}', () {
      indent.write('return listOf');
      indent.addScoped('(', ')', () {
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          final String fieldName = field.name;
          indent.writeln('$fieldName,');
        }
      });
    });
  }

  @override
  void writeClassDecode(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    Class classDefinition, {
    required String dartPackageName,
  }) {
    final String className = classDefinition.name;

    indent.write('companion object ');
    indent.addScoped('{', '}', () {
      indent.write('fun fromList(${varNamePrefix}list: List<Any?>): $className ');

      indent.addScoped('{', '}', () {
        enumerate(getFieldsInSerializationOrder(classDefinition), (int index, NamedType field) {
          final listValue = '${varNamePrefix}list[$index]';
          indent.writeln('val ${field.name} = ${_cast(indent, listValue, type: field.type)}');
        });

        indent.write('return $className(');
        for (final NamedType field in getFieldsInSerializationOrder(classDefinition)) {
          final comma = getFieldsInSerializationOrder(classDefinition).last == field ? '' : ', ';
          indent.add('${field.name}$comma');
        }
        indent.addln(')');
      });
    });
  }

  void _writeClassField(Indent indent, NamedType field) {
    addDocumentationComments(indent, field.documentationComments, _docCommentSpec);
    indent.write('val ${field.name}: ${_nullSafeKotlinTypeForDartType(field.type)}');
    final String? defaultValue = _kotlinDefaultValue(field);
    if (defaultValue != null) {
      indent.add(' = $defaultValue');
    }
  }

  /// The Kotlin default value of a data class field, if it has one.
  String? _kotlinDefaultValue(NamedType field) => switch (field.literalDefaultValue) {
    EnumMember(:final String name) => '${field.type.baseName}.${toScreamingSnakeCase(name)}',
    null => field.type.isNullable ? 'null' : null,
    final Object value => _formatKotlinValue(field.type.baseName, value),
  };

  @override
  void writeApis(
    InternalKotlinOptions generatorOptions,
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

  @override
  void writeGeneralCodec(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    if (generatorOptions.useJni &&
        !generatorOptions.useJniHybrid &&
        !root.containsProxyApi &&
        !root.containsHostStream) {
      return;
    }
    final List<EnumeratedType> enumeratedTypes = getEnumeratedTypes(
      root,
      excludeSealedClasses: true,
    ).toList();

    void writeEncodeLogic(EnumeratedType customType) {
      final encodeString = customType.type == CustomTypes.customClass ? 'toList()' : 'raw.toLong()';
      final valueString = customType.enumeration < maximumCodecFieldKey
          ? 'value.$encodeString'
          : 'wrap.toList()';
      final int enumeration = customType.enumeration < maximumCodecFieldKey
          ? customType.enumeration
          : maximumCodecFieldKey;
      indent.writeScoped('is ${customType.name} -> {', '}', () {
        if (customType.enumeration >= maximumCodecFieldKey) {
          indent.writeln(
            'val wrap = ${generatorOptions.fileSpecificClassNameComponent}$_overflowClassName(type = ${customType.enumeration - maximumCodecFieldKey}, wrapped = value.$encodeString)',
          );
        }
        indent.writeln('stream.write($enumeration)');
        indent.writeln('writeValue(stream, $valueString)');
      });
    }

    void writeDecodeLogic(EnumeratedType customType) {
      indent.write('${customType.enumeration}.toByte() -> ');
      indent.addScoped('{', '}', () {
        if (customType.type == CustomTypes.customClass) {
          indent.write('(readValue(buffer) as? List<Any?>)?.let ');
          indent.addScoped('{', '}', () {
            indent.writeln('${customType.name}.fromList(it)');
          });
        } else if (customType.type == CustomTypes.customEnum) {
          indent.write('(readValue(buffer) as Long?)?.let ');
          indent.addScoped('{', '}', () {
            indent.writeln('${customType.name}.ofRaw(it.toInt())');
          });
        }
      });
    }

    final overflowClass = EnumeratedType(
      '${generatorOptions.fileSpecificClassNameComponent}$_overflowClassName',
      maximumCodecFieldKey,
      CustomTypes.customClass,
    );

    if (root.requiresOverflowClass) {
      _writeCodecOverflowUtilities(
        generatorOptions,
        root,
        indent,
        enumeratedTypes,
        dartPackageName: dartPackageName,
      );
    }

    indent.write(
      'private open class ${generatorOptions.fileSpecificClassNameComponent}$_codecName : StandardMessageCodec() ',
    );
    indent.addScoped('{', '}', () {
      indent.write('override fun readValueOfType(type: Byte, buffer: ByteBuffer): Any? ');
      indent.addScoped('{', '}', () {
        indent.write('return ');
        if (root.classes.isNotEmpty || root.enums.isNotEmpty) {
          indent.add('when (type) ');
          indent.addScoped('{', '}', () {
            for (final customType in enumeratedTypes) {
              if (customType.enumeration < maximumCodecFieldKey) {
                writeDecodeLogic(customType);
              }
            }
            if (root.requiresOverflowClass) {
              writeDecodeLogic(overflowClass);
            }
            indent.writeln('else -> super.readValueOfType(type, buffer)');
          });
        } else {
          indent.writeln('super.readValueOfType(type, buffer)');
        }
      });

      indent.write('override fun writeValue(stream: ByteArrayOutputStream, value: Any?) ');
      indent.writeScoped('{', '}', () {
        if (root.classes.isNotEmpty || root.enums.isNotEmpty) {
          indent.write('when (value) ');
          indent.addScoped('{', '}', () {
            enumeratedTypes.forEach(writeEncodeLogic);
            indent.writeln('else -> super.writeValue(stream, value)');
          });
        } else {
          indent.writeln('super.writeValue(stream, value)');
        }
      });
    });
    indent.newln();
    if (generatorOptions.useJniHybrid || (generatorOptions.useJni && root.containsHostStream)) {
      _writeInteropCodec(generatorOptions, indent);
    }
  }

  /// Writes the object that encodes and decodes the buffers of the hybrid
  /// native interop transport.
  void _writeInteropCodec(InternalKotlinOptions generatorOptions, Indent indent) {
    indent.format('''
/**
 * Encodes and decodes the buffers that native interop calls pass to and from
 * Dart, in the same format as the message codec.
 */
private object ${_interopCodecName(generatorOptions)} : ${generatorOptions.fileSpecificClassNameComponent}$_codecName() {
  fun encode(value: Any?): ByteArray {
    val stream = ByteArrayOutputStream()
    writeValue(stream, value)
    return stream.toByteArray()
  }

  fun encodeOrNull(value: Any?): ByteArray? {
    return if (value == null) null else encode(value)
  }

  fun decode(bytes: ByteArray): Any? {
    return decodeMessage(ByteBuffer.wrap(bytes))
  }

  fun decodeArguments(bytes: ByteArray): List<Any?> {
    return decode(bytes) as List<Any?>
  }
}
''');
    indent.newln();
  }

  void _writeCodecOverflowUtilities(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    List<EnumeratedType> types, {
    required String dartPackageName,
  }) {
    final overflowInt = NamedType(
      name: 'type',
      type: const TypeDeclaration(baseName: 'int', isNullable: false),
    );
    final overflowObject = NamedType(
      name: 'wrapped',
      type: const TypeDeclaration(baseName: 'Object', isNullable: true),
    );
    final overflowFields = <NamedType>[overflowInt, overflowObject];
    final overflowClass = Class(
      name: '${generatorOptions.fileSpecificClassNameComponent}$_overflowClassName',
      fields: overflowFields,
    );

    _writeDataClassSignature(indent, overflowClass, private: true);
    indent.addScoped(' {', '}', () {
      writeClassEncode(
        generatorOptions,
        root,
        indent,
        overflowClass,
        dartPackageName: dartPackageName,
      );

      indent.format('''
companion object {
  fun fromList(${varNamePrefix}list: List<Any?>): Any? {
    val wrapper = ${generatorOptions.fileSpecificClassNameComponent}$_overflowClassName(
      type = ${varNamePrefix}list[0] as Long,
      wrapped = ${varNamePrefix}list[1],
    );
    return wrapper.unwrap()
  }
}
''');

      indent.writeScoped('fun unwrap(): Any? {', '}', () {
        indent.format('''
if (wrapped == null) {
  return null
}
    ''');
        indent.writeScoped('when (type.toInt()) {', '}', () {
          for (int i = totalCustomCodecKeysAllowed; i < types.length; i++) {
            indent.writeScoped('${i - totalCustomCodecKeysAllowed} ->', '', () {
              if (types[i].type == CustomTypes.customClass) {
                indent.writeln('return ${types[i].name}.fromList(wrapped as List<Any?>)');
              } else if (types[i].type == CustomTypes.customEnum) {
                indent.writeln('return ${types[i].name}.ofRaw((wrapped as Long).toInt())');
              }
            });
          }
        });
        indent.writeln('return null');
      });
    });
  }

  /// Writes a KDoc comment containing the lines of [doc].
  void _writeKDoc(Indent indent, String doc) {
    addDocumentationComments(indent, doc.trim().split('\n'), _docCommentSpec);
  }

  void _writeNativeInteropHostRegisterDocs(Indent indent, {required String engineSource}) {
    _writeKDoc(indent, '''
Registers [api] under [name] (or the default instance when [name] is
omitted) for the engine of $engineSource.

The registration is tied to that engine: unregistering it for this engine
leaves other engines' registrations in place, and Dart code running on an
engine uses the instance registered for that engine when it is known.''');
  }

  void _writeNativeInteropHostUnregisterDocs(Indent indent, {required String engineSource}) {
    _writeKDoc(indent, '''
Removes [api] from the registrations under [name] (or the default instance
when [name] is omitted) for the engine of $engineSource, leaving other
registrations in place.

Instances are matched by identity. If [api] is not registered for that
engine but is registered for exactly one other engine, that registration is
removed. Does nothing if [api] is not registered, or is only registered for
several other engines.''');
  }

  void _writeJniFlutterApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    required String dartPackageName,
  }) {
    final bool hybrid = generatorOptions.useJniHybrid;
    final bridgeName = '${api.name}Bridge';
    final adapterName = '${api.name}BridgeAdapter';
    // In hybrid mode Dart registers a `<Api>Bridge`, which is wrapped in an
    // adapter so native code still sees `<Api>`. Registrations are matched by
    // the object Dart passed in.
    final String dartApiType = hybrid ? bridgeName : api.name;
    final registeredApi = hybrid ? '$adapterName(api)' : 'api';
    final matchesApi = hybrid ? '(it.api as? $adapterName)?.bridge === api' : 'it.api === api';
    final registrationName = '${api.name}Registration';
    final registered = 'registered${api.name}';
    final String engineKeys = _getEngineKeysClassName(generatorOptions);
    indent.writeln('/** A registered [${api.name}] and the keys of the engine it belongs to. */');
    indent.writeln(
      'class $registrationName(val api: ${api.name}, val engineId: Long, val affinityKey: Long)',
    );
    indent.newln();
    indent.writeln('/// Map that stores instances');
    indent.writeln(
      'val $registered: MutableMap<String, MutableList<$registrationName>> = mutableMapOf()',
    );
    indent.newln();
    indent.writeln('/// Class that stores instances');
    indent.writeln('@Keep');
    indent.writeScoped('class ${api.name}Registrar() {', '}', () {
      _writeKDoc(indent, '''
Registers [api] under [name] (or the default instance when [name] is omitted)
for the engine identified by [engineId] and [affinityKey].

Either key may be `Long.MIN_VALUE` when it is unknown. Registering an
instance that is already registered under [name] updates its keys and keeps
its position.

This is called by the generated Dart code and is not intended for direct use.''');
      indent.writeln('@Keep');
      indent.writeScoped(
        'fun registerInstance(api: $dartApiType, engineId: Long, affinityKey: Long, name: String = defaultInstanceName) {',
        '}',
        () {
          indent.writeScoped('kotlin.synchronized($registered) {', '}', () {
            indent.writeln('val list = $registered.getOrPut(name) { mutableListOf() }');
            indent.writeln(
              'val registration = $registrationName($registeredApi, engineId, affinityKey)',
            );
            indent.writeln('val index = list.indexOfFirst { $matchesApi }');
            indent.writeScoped('if (index >= 0) {', '}', () {
              indent.writeln('list[index] = registration');
            }, addTrailingNewline: false);
            indent.addScoped(' else {', '}', () {
              indent.writeln('list.add(registration)');
            });
          });
        },
      );
      indent.newln();
      _writeKDoc(indent, '''
Removes [api] from the registrations under [name] (or the default instance
when [name] is omitted), leaving other registrations in place.

Instances are matched by identity. Does nothing if [api] is not registered.

This is called by the generated Dart code and is not intended for direct use.''');
      indent.writeln('@Keep');
      indent.writeScoped(
        'fun unregisterInstance(api: $dartApiType, name: String = defaultInstanceName) {',
        '}',
        () {
          indent.writeScoped('kotlin.synchronized($registered) {', '}', () {
            indent.writeln('val list = $registered[name] ?: return');
            indent.writeln('list.removeAll { $matchesApi }');
            indent.writeScoped('if (list.isEmpty()) {', '}', () {
              indent.writeln('$registered.remove(name)');
            });
          });
        },
      );
      for (final (String paramName, String paramType, String source) in <(String, String, String)>[
        ('binding', 'FlutterPlugin.FlutterPluginBinding', 'the plugin binding [binding]'),
        ('engine', 'FlutterEngine', '[engine]'),
      ]) {
        indent.newln();
        _writeKDoc(indent, '''
Returns the instance registered under [name] (or the default instance when
[name] is omitted) by the Dart code running on the engine of $source.

When no instance is known to belong to that engine, falls back to the most
recent registration for [name]. Returns null if none is registered.''');
        indent.writeln('@Keep');
        if (generatorOptions.includeJavaCompatibility) {
          indent.writeln('@JvmOverloads');
        }
        indent.writeScoped(
          'fun getInstance($paramName: $paramType, name: String = defaultInstanceName): ${api.name}? {',
          '}',
          () {
            indent.writeln('return getInstanceWithKey($engineKeys.keyOf($paramName), name)');
          },
        );
      }
      indent.newln();
      indent.writeScoped(
        'private fun getInstanceWithKey(engineKey: Long, name: String): ${api.name}? {',
        '}',
        () {
          indent.format('''
kotlin.synchronized($registered) {
\tval list = $registered[name] ?: return null
\tif (engineKey != $engineKeys.NO_KEY) {
\t\t// Prefer the isolate running on the engine over isolates that only
\t\t// learned an affinity for it.
\t\tval match = list.lastOrNull { it.engineId == engineKey } ?: list.lastOrNull { it.affinityKey == engineKey }
\t\tif (match != null) {
\t\t\treturn match.api
\t\t}
\t}
\treturn list.lastOrNull()?.api
}''');
        },
      );
    });
    if (!hybrid) {
      indent.writeln('@Keep');
    }
    indent.writeScoped('interface ${api.name} {', '}', () {
      for (final Method method in api.methods) {
        _writeMethodDeclaration(
          indent,
          name: method.name,
          documentationComments: method.documentationComments,
          returnType: method.returnType,
          parameters: method.parameters,
          isAsynchronous: method.isAsynchronous,
          useJni: true,
        );
      }
    });
    if (!hybrid) {
      return;
    }

    indent.newln();
    addDocumentationComments(indent, <String>[
      ' The interface that Dart implements for [${api.name}].',
      '',
      ' Values that the native interop transport passes directly are their own',
      ' arguments and return values. All other arguments are encoded into one',
      ' buffer, and other return values are returned in one.',
    ], _docCommentSpec);
    indent.writeln('@Keep');
    indent.writeScoped('interface $bridgeName {', '}', () {
      for (final Method method in api.methods) {
        final suspend = method.isAsynchronous ? 'suspend ' : '';
        indent.writeln(
          '${suspend}fun ${method.name}(${_hybridEntryPointParameters(method.parameters)})${_hybridEntryPointReturnType(method.returnType)}',
        );
      }
    });

    indent.newln();
    final String codec = _interopCodecName(generatorOptions);
    indent.writeScoped(
      'private class $adapterName(val bridge: $bridgeName) : ${api.name} {',
      '}',
      () {
        for (final Method method in api.methods) {
          _writeMethodDeclaration(
            indent,
            name: method.name,
            returnType: method.returnType,
            parameters: method.parameters,
            isAsynchronous: method.isAsynchronous,
            isOverride: true,
            useJni: true,
          );
          indent.addScoped(' {', '}', () {
            final arguments = <String>[
              for (final (int index, Parameter parameter) in method.parameters.indexed)
                if (isNativeInteropDirectType(parameter.type))
                  _kotlinToHybridDirect(_getArgumentName(index, parameter), parameter.type),
            ];
            final List<Parameter> encodedParameters = nativeInteropEncodedParameters(
              method.parameters,
            );
            if (encodedParameters.isNotEmpty) {
              final String encodedNames = encodedParameters
                  .map(
                    (Parameter parameter) =>
                        _getArgumentName(method.parameters.indexOf(parameter), parameter),
                  )
                  .join(', ');
              arguments.add('$codec.encode(listOf<Any?>($encodedNames))');
            }
            final call = 'this.bridge.${method.name}(${arguments.join(', ')})';
            if (method.returnType.isVoid) {
              indent.writeln(call);
              return;
            }
            indent.writeln('val ${varNamePrefix}result = $call');
            if (nativeInteropReturnsBuffer(method.returnType)) {
              indent.writeln(
                'val ${varNamePrefix}decoded = if (${varNamePrefix}result == null) null else $codec.decode(${varNamePrefix}result)',
              );
              indent.writeln(
                'return ${_cast(indent, '${varNamePrefix}decoded', type: method.returnType)}',
              );
            } else {
              indent.writeln(
                'return ${_hybridDirectToKotlin('${varNamePrefix}result', method.returnType)}',
              );
            }
          });
        }
      },
    );
  }

  /// Writes the code for a flutter [Api], [api].
  /// Example:
  /// class Foo(private val binaryMessenger: BinaryMessenger) {
  ///   fun add(x: Int, y: Int, callback: (Int?) -> Unit) {...}
  /// }
  @override
  void writeFlutterApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    AstFlutterApi api, {
    required String dartPackageName,
  }) {
    const generatedMessages = <String>[
      ' Generated class from Pigeon that represents Flutter messages that can be called from Kotlin.',
    ];
    addDocumentationComments(
      indent,
      api.documentationComments,
      _docCommentSpec,
      generatorComments: generatedMessages,
    );
    if (generatorOptions.useJni) {
      _writeJniFlutterApi(generatorOptions, root, indent, api, dartPackageName: dartPackageName);
      return;
    }
    final String apiName = api.name;
    indent.write(
      'class $apiName(private val binaryMessenger: BinaryMessenger, private val messageChannelSuffix: String = "") ',
    );
    indent.addScoped('{', '}', () {
      indent.write('companion object ');
      indent.addScoped('{', '}', () {
        indent.writeln('/** The codec used by $apiName. */');
        indent.write('val codec: MessageCodec<Any?> by lazy ');
        indent.addScoped('{', '}', () {
          indent.writeln('${generatorOptions.fileSpecificClassNameComponent}$_codecName()');
        });
      });

      for (final Method method in api.methods) {
        _writeFlutterMethod(
          indent,
          generatorOptions: generatorOptions,
          name: method.name,
          parameters: method.parameters,
          returnType: method.returnType,
          channelName: makeChannelName(api, method, dartPackageName),
          documentationComments: method.documentationComments,
          dartPackageName: dartPackageName,
          isAsynchronousCallback: method.isAsynchronousCallback,
          onWriteBody:
              (
                Indent indent, {
                required InternalKotlinOptions generatorOptions,
                required List<Parameter> parameters,
                required TypeDeclaration returnType,
                required String channelName,
                required String errorClassName,
                required bool isAsynchronousCallback,
              }) {
                indent.writeln(
                  r'val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""',
                );
                _writeFlutterMethodMessageCall(
                  indent,
                  generatorOptions: generatorOptions,
                  parameters: parameters,
                  returnType: returnType,
                  channelName: '$channelName\$separatedMessageChannelSuffix',
                  errorClassName: errorClassName,
                  isAsynchronousCallback: isAsynchronousCallback,
                );
              },
        );
      }
    });
  }

  void _writeJniHostApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    indent.writeln(
      'val ${api.name}Instances: MutableMap<String, MutableList<${api.name}Registrar>> = mutableMapOf()',
    );
    indent.writeln('@Keep');
    indent.writeScoped('interface ${api.name} {', '}', () {
      for (final Method method in api.methods) {
        _writeMethodDeclaration(
          indent,
          name: method.name,
          documentationComments: method.documentationComments,
          returnType: method.returnType,
          parameters: method.parameters,
          isAsynchronous: method.isAsynchronous,
          isAsynchronousCallback: method.isAsynchronousCallback,
          isStream: method.isStream,
          classNamePrefix: generatorOptions.fileSpecificClassNameComponent ?? '',
          useJni: true,
        );
      }
    });

    final bool hybrid = generatorOptions.useJniHybrid;
    final bool apiHasStream = api.methods.any((Method m) => m.isStream);
    final registrarName = '${api.name}Registrar';
    final instances = '${api.name}Instances';
    final String engineKeys = _getEngineKeysClassName(generatorOptions);
    final String prefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    indent.writeln('@Keep');
    indent.writeScoped(
      'class $registrarName private constructor(private val engineKey: Long)${hybrid || apiHasStream ? '' : ' : ${api.name}'} {',
      '}',
      () {
        indent.writeln('@Volatile private var api: ${api.name}? = null');
        if (apiHasStream) {
          indent.writeln(
            'private val pigeonStreamTracker = ${prefix}PigeonStreamTracker("${api.name}") { this.api != null }',
          );
        }
        indent.newln();
        indent.writeln('constructor() : this($engineKeys.NO_KEY)');
        indent.newln();
        for (final (String paramName, String paramType, String source)
            in <(String, String, String)>[
              ('binding', 'FlutterPlugin.FlutterPluginBinding', 'the plugin binding [binding]'),
              ('engine', 'FlutterEngine', '[engine]'),
            ]) {
          _writeNativeInteropHostRegisterDocs(indent, engineSource: source);
          indent.writeln('@Keep');
          if (generatorOptions.includeJavaCompatibility) {
            indent.writeln('@JvmOverloads');
          }
          indent.writeScoped(
            'fun register(api: ${api.name}, $paramName: $paramType, name: String = defaultInstanceName) {',
            '}',
            () {
              indent.writeln('registerWithKey(api, $engineKeys.keyOf($paramName), name)');
            },
          );
          indent.newln();
        }
        for (final (String paramName, String paramType, String source)
            in <(String, String, String)>[
              ('binding', 'FlutterPlugin.FlutterPluginBinding', 'the plugin binding [binding]'),
              ('engine', 'FlutterEngine', '[engine]'),
            ]) {
          _writeNativeInteropHostUnregisterDocs(indent, engineSource: source);
          indent.writeln('@Keep');
          if (generatorOptions.includeJavaCompatibility) {
            indent.writeln('@JvmOverloads');
          }
          indent.writeScoped(
            'fun unregister(api: ${api.name}, $paramName: $paramType, name: String = defaultInstanceName) {',
            '}',
            () {
              indent.writeln('unregisterWithKey(api, $engineKeys.keyOf($paramName), name)');
            },
          );
          indent.newln();
        }
        // These are instance members rather than private companion members so
        // the public overloads above don't need synthetic accessors.
        indent.writeScoped(
          'private fun registerWithKey(api: ${api.name}, engineKey: Long, name: String) {',
          '}',
          () {
            indent.writeScoped('kotlin.synchronized($instances) {', '}', () {
              indent.writeln('val list = $instances.getOrPut(name) { mutableListOf() }');
              // Reuse the existing wrapper so Dart handles that already resolved
              // it keep working after the instance moves back to the top.
              indent.writeln(
                'val index = list.indexOfFirst { it.api === api && it.engineKey == engineKey }',
              );
              indent.writeScoped('if (index >= 0) {', '}', () {
                indent.writeln('list.add(list.removeAt(index))');
              }, addTrailingNewline: false);
              indent.addScoped(' else {', '}', () {
                indent.writeln('val wrapper = $registrarName(engineKey)');
                indent.writeln('wrapper.api = api');
                indent.writeln('list.add(wrapper)');
              });
            });
          },
        );
        indent.newln();
        indent.writeScoped(
          'private fun unregisterWithKey(api: ${api.name}, engineKey: Long, name: String) {',
          '}',
          () {
            if (apiHasStream) {
              indent.writeln('val removedEntries = mutableListOf<$registrarName>()');
            }
            indent.writeScoped('kotlin.synchronized($instances) {', '}', () {
              indent.writeln('val list = $instances[name] ?: return');
              // If no entry matches the key, e.g. because the engine key
              // could not be computed the same way, fall back to identity, but
              // only when a single engine holds [api] so that other engines'
              // registrations of a shared instance are never removed.
              indent.format('''
  val removeKey =
  \tif (list.any { it.api === api && it.engineKey == engineKey }) {
  \t\tengineKey
  \t} else {
  \t\tlist.filter { it.api === api }.map { it.engineKey }.distinct().singleOrNull() ?: return
  \t}''');
              indent.writeln('val iterator = list.iterator()');
              indent.writeScoped('while (iterator.hasNext()) {', '}', () {
                indent.writeln('val entry = iterator.next()');
                indent.writeScoped(
                  'if (entry.api === api && entry.engineKey == removeKey) {',
                  '}',
                  () {
                    indent.writeln('entry.api = null');
                    if (apiHasStream) {
                      indent.writeln('removedEntries.add(entry)');
                    }
                    indent.writeln('iterator.remove()');
                  },
                );
              });
              indent.writeScoped('if (list.isEmpty()) {', '}', () {
                indent.writeln('$instances.remove(name)');
              });
            });
            if (apiHasStream) {
              indent.writeScoped('for (entry in removedEntries) {', '}', () {
                indent.writeln('entry.pigeonStreamTracker.cancelAll()');
              });
            }
          },
        );
        indent.newln();
        indent.writeScoped('companion object {', '}', () {
          _writeKDoc(indent, '''
Returns the instance registered under [name] for the engine identified by
[engineId].

Falls back to the most recent instance registered for [affinityKey], then to
the most recent instance overall. Either key may be `Long.MIN_VALUE` when it
is unknown.

This is called by the generated Dart code and is not intended for direct use.''');
          indent.writeln('@JvmStatic');
          indent.writeln('@Keep');
          indent.writeScoped(
            'fun pigeonResolveInstance(engineId: Long, affinityKey: Long, name: String = defaultInstanceName): $registrarName? {',
            '}',
            () {
              indent.format('''
return kotlin.synchronized($instances) {
\tval list = $instances[name] ?: return null
\tval exact = if (engineId != $engineKeys.NO_KEY) list.lastOrNull { it.engineKey == engineId } else null
\tval affine = if (affinityKey != $engineKeys.NO_KEY) list.lastOrNull { it.engineKey == affinityKey } else null
\texact ?: affine ?: list.lastOrNull()
}''');
            },
          );
          indent.newln();
          _writeKDoc(indent, '''
Returns the engine key that [instance] was registered with, or
`Long.MIN_VALUE` if it is unknown.

This is called by the generated Dart code and is not intended for direct use.''');
          indent.writeln('@JvmStatic');
          indent.writeln('@Keep');
          indent.writeScoped('fun pigeonEngineKeyOf(instance: $registrarName): Long {', '}', () {
            indent.writeln('return instance.engineKey');
          });
        });
        indent.newln();

        for (final Method method in api.methods) {
          if (method.isStream) {
            _writeJniHostStreamEntryPoint(generatorOptions, indent, api, method);
            continue;
          }
          if (hybrid) {
            _writeJniHybridHostEntryPoint(generatorOptions, indent, api, method);
            continue;
          }
          _writeMethodDeclaration(
            indent,
            name: method.name,
            documentationComments: method.documentationComments,
            returnType: method.returnType,
            parameters: method.parameters,
            isAsynchronous: method.isAsynchronous,
            isOverride: !apiHasStream,
            useJni: true,
          );
          final String argNames = method.parameters.map((Parameter arg) => arg.name).join(', ');
          indent.addScoped(' {', '}', () {
            indent.writeScoped('this.api?.let {', '}', () {
              indent.writeScoped('try {', '}', () {
                indent.writeln('return it.${method.name}($argNames)');
              }, addTrailingNewline: false);
              indent.addScoped(' catch (e: Exception) {', '}', () {
                indent.writeln('throw e');
              });
            });

            indent.writeln(
              'throw ${_getErrorClassName(generatorOptions)}("unregistered-instance", "${api.name} has not been registered.")',
            );
          });
        }
      },
    );
  }

  /// Writes the JNI transport entry point for a streaming host API [method].
  void _writeJniHostStreamEntryPoint(
    InternalKotlinOptions generatorOptions,
    Indent indent,
    AstHostApi api,
    Method method,
  ) {
    final bool hybrid = generatorOptions.useJniHybrid;
    final String prefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    final String codec = _interopCodecName(generatorOptions);
    final String errorClassName = _getErrorClassName(generatorOptions);
    final NativeInteropStreamPayloadKind payloadKind = nativeInteropStreamPayloadKind(
      method.returnType,
    );
    final callbackType = '$prefix${payloadKind.jniCallbackInterfaceSuffix}';
    final onDataExpr = payloadKind == NativeInteropStreamPayloadKind.encoded
        ? '{ pigeonCallback.onData($codec.encode(it)) }'
        : '{ pigeonCallback.onData(it) }';
    final handleType = '${prefix}PigeonStreamCancelHandle';
    final String baseParams = hybrid
        ? _hybridEntryPointParameters(method.parameters)
        : method.parameters
              .map((Parameter p) => '${p.name}: ${_nullSafeKotlinTypeForDartType(p.type)}')
              .join(', ');
    final params = baseParams.isEmpty
        ? 'pigeonCallback: $callbackType'
        : '$baseParams, pigeonCallback: $callbackType';

    indent.writeln('@Keep');
    indent.writeScoped('fun ${method.name}($params): $handleType {', '}', () {
      indent.writeln(
        'val ${varNamePrefix}api = this.api ?: throw $errorClassName("unregistered-instance", "${api.name} has not been registered.")',
      );
      indent.writeScoped('try {', '}', () {
        final List<String> arguments = hybrid
            ? _writeJniHybridDecodeArguments(indent, method.parameters, codec)
            : <String>[for (final Parameter parameter in method.parameters) parameter.name];

        if (method.isAsynchronousCallback) {
          final String elementType = _nullSafeKotlinTypeForDartType(method.returnType);
          final callArgs = <String>[...arguments, '${varNamePrefix}sink'];
          indent.writeScoped(
            'return pigeonStreamTracker.startCallbackStream<$elementType>($onDataExpr, pigeonCallback::onError, pigeonCallback::onDone) { ${varNamePrefix}sink ->',
            '}',
            () {
              indent.writeln('${varNamePrefix}api.${method.name}(${callArgs.join(', ')})');
            },
          );
        } else {
          indent.writeln(
            'return pigeonStreamTracker.collectFlow($onDataExpr, pigeonCallback::onError, pigeonCallback::onDone) { ${varNamePrefix}api.${method.name}(${arguments.join(', ')}) }',
          );
        }
      }, addTrailingNewline: false);
      indent.addScoped(' catch (e: $errorClassName) {', '}', () {
        if (hybrid) {
          indent.writeScoped(
            'throw $errorClassName(e.code, e.message, $codec.encodeOrNull(e.details)).apply {',
            '}',
            () {
              indent.writeln('stackTrace = e.stackTrace');
            },
          );
        } else {
          indent.writeln('throw e');
        }
      });
    });
  }

  /// Decodes hybrid JNI parameters into local variables and returns the Kotlin
  /// argument expressions for invoking the host API implementation.
  List<String> _writeJniHybridDecodeArguments(
    Indent indent,
    List<Parameter> parameters,
    String codec,
  ) {
    final List<Parameter> encodedParameters = nativeInteropEncodedParameters(parameters);
    if (encodedParameters.isNotEmpty) {
      indent.writeln(
        'val ${varNamePrefix}decodedArgs = $codec.decodeArguments($nativeInteropArgsParameterName)',
      );
    }
    var encodedIndex = 0;
    final arguments = <String>[];
    for (final (int index, Parameter parameter) in parameters.indexed) {
      if (isNativeInteropDirectType(parameter.type)) {
        arguments.add(_hybridDirectToKotlin(_getArgumentName(index, parameter), parameter.type));
      } else {
        // Prefixed so that it can't shadow a directly passed parameter,
        // such as `itemsArg` alongside an encoded `items`.
        final argName = '${varNamePrefix}arg_${_getArgumentName(index, parameter)}';
        indent.writeln(
          'val $argName = ${_cast(indent, '${varNamePrefix}decodedArgs[$encodedIndex]', type: parameter.type)}',
        );
        encodedIndex++;
        arguments.add(argName);
      }
    }
    return arguments;
  }

  /// Writes the hybrid transport entry point for the host API [method].
  ///
  /// Direct values are passed as their own arguments and return values. All
  /// other arguments are decoded from one buffer, and other return values are
  /// encoded into one.
  void _writeJniHybridHostEntryPoint(
    InternalKotlinOptions generatorOptions,
    Indent indent,
    AstHostApi api,
    Method method,
  ) {
    final String codec = _interopCodecName(generatorOptions);
    final String errorClassName = _getErrorClassName(generatorOptions);
    final suspend = method.isAsynchronous ? 'suspend ' : '';
    indent.writeScoped(
      '${suspend}fun ${method.name}(${_hybridEntryPointParameters(method.parameters)})${_hybridEntryPointReturnType(method.returnType)} {',
      '}',
      () {
        indent.writeln(
          'val ${varNamePrefix}api = this.api ?: throw $errorClassName("unregistered-instance", "${api.name} has not been registered.")',
        );
        indent.writeScoped('try {', '}', () {
          final List<String> arguments = _writeJniHybridDecodeArguments(
            indent,
            method.parameters,
            codec,
          );
          final call = '${varNamePrefix}api.${method.name}(${arguments.join(', ')})';
          if (method.returnType.isVoid) {
            indent.writeln(call);
          } else if (nativeInteropReturnsBuffer(method.returnType)) {
            indent.writeln('return $codec.encodeOrNull($call)');
          } else {
            indent.writeln('return ${_kotlinToHybridDirect(call, method.returnType)}');
          }
        }, addTrailingNewline: false);
        // Error details are encoded here, so that Dart can decode them with the
        // same codec as every other value.
        indent.addScoped(' catch (e: $errorClassName) {', '}', () {
          indent.writeScoped(
            'throw $errorClassName(e.code, e.message, $codec.encodeOrNull(e.details)).apply {',
            '}',
            () {
              indent.writeln('stackTrace = e.stackTrace');
            },
          );
        });
      },
    );
  }

  /// Write the kotlin code that represents a host [Api], [api].
  /// Example:
  /// interface Foo {
  ///   Int add(x: Int, y: Int);
  ///   companion object {
  ///     fun setUp(binaryMessenger: BinaryMessenger, api: Api) {...}
  ///   }
  /// }
  ///
  @override
  void writeHostApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    AstHostApi api, {
    required String dartPackageName,
  }) {
    if (generatorOptions.useJni) {
      _writeJniHostApi(generatorOptions, root, indent, api, dartPackageName: dartPackageName);
      return;
    }
    final String apiName = api.name;

    const generatedMessages = <String>[
      ' Generated interface from Pigeon that represents a handler of messages from Flutter.',
    ];
    addDocumentationComments(
      indent,
      api.documentationComments,
      _docCommentSpec,
      generatorComments: generatedMessages,
    );

    indent.write('interface $apiName ');
    indent.addScoped('{', '}', () {
      for (final Method method in api.methods) {
        _writeMethodDeclaration(
          indent,
          name: method.name,
          documentationComments: method.documentationComments,
          returnType: method.returnType,
          parameters: method.parameters,
          isAsynchronous: method.isAsynchronous,
          isAsynchronousCallback: method.isAsynchronousCallback,
          isStream: method.isStream,
          classNamePrefix: generatorOptions.fileSpecificClassNameComponent ?? '',
        );
      }

      indent.newln();
      indent.write('companion object ');
      indent.addScoped('{', '}', () {
        final bool hasStreamMethods = api.methods.any((Method m) => m.isStream);
        if (hasStreamMethods) {
          indent.writeln(
            'private val streamRegistry = ${generatorOptions.fileSpecificClassNameComponent ?? ''}PigeonStreamRegistry()',
          );
          indent.newln();
        }
        indent.writeln('/** The codec used by $apiName. */');
        indent.write('val codec: MessageCodec<Any?> by lazy ');
        indent.addScoped('{', '}', () {
          indent.writeln('${generatorOptions.fileSpecificClassNameComponent}$_codecName()');
        });
        indent.writeln(
          '/** Sets up an instance of `$apiName` to handle messages through the `binaryMessenger`. */',
        );
        indent.writeln('@JvmOverloads');
        indent.write(
          'fun setUp(binaryMessenger: BinaryMessenger, api: $apiName?, messageChannelSuffix: String = "") ',
        );
        indent.addScoped('{', '}', () {
          indent.writeln(
            r'val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""',
          );
          String? serialBackgroundQueue;
          if (api.methods.any(
            (Method m) => !m.isStream && m.taskQueueType == TaskQueueType.serialBackgroundThread,
          )) {
            serialBackgroundQueue = 'taskQueue';
            indent.writeln(
              'val $serialBackgroundQueue = binaryMessenger.makeBackgroundTaskQueue()',
            );
          }
          for (final Method method in api.methods) {
            final channelName =
                '${makeChannelName(api, method, dartPackageName)}\$separatedMessageChannelSuffix';
            if (method.isStream) {
              _writeHostStreamMessageHandler(
                indent,
                name: method.name,
                channelName: channelName,
                parameters: method.parameters,
                returnType: method.returnType,
                isAsynchronousCallback: method.isAsynchronousCallback,
              );
            } else {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: method.name,
                channelName: channelName,
                taskQueueType: method.taskQueueType,
                parameters: method.parameters,
                returnType: method.returnType,
                isAsynchronous: method.isAsynchronous,
                isAsynchronousCallback: method.isAsynchronousCallback,
                serialBackgroundQueue: method.taskQueueType == TaskQueueType.serialBackgroundThread
                    ? serialBackgroundQueue
                    : null,
              );
            }
          }
        });
      });
    });
  }

  @override
  void writeInstanceManager(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.format(instanceManagerTemplate(generatorOptions));
    indent.newln();
  }

  @override
  void writeInstanceManagerApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    final instanceManagerApiName = '${kotlinInstanceManagerClassName(generatorOptions)}Api';

    addDocumentationComments(indent, <String>[
      ' Generated API for managing the Dart and native `InstanceManager`s.',
    ], _docCommentSpec);
    indent.writeScoped(
      'private class $instanceManagerApiName(val binaryMessenger: BinaryMessenger) {',
      '}',
      () {
        indent.writeScoped('companion object {', '}', () {
          addDocumentationComments(indent, <String>[
            ' The codec used by $instanceManagerApiName.',
          ], _docCommentSpec);
          indent.writeScoped('val codec: MessageCodec<Any?> by lazy {', '}', () {
            indent.writeln('${generatorOptions.fileSpecificClassNameComponent}$_codecName()');
          });
          indent.newln();

          addDocumentationComments(indent, <String>[
            ' Sets up an instance of `$instanceManagerApiName` to handle messages from the',
            ' `binaryMessenger`.',
          ], _docCommentSpec);
          indent.writeScoped(
            'fun setUpMessageHandlers(binaryMessenger: BinaryMessenger, instanceManager: ${kotlinInstanceManagerClassName(generatorOptions)}?) {',
            '}',
            () {
              const setHandlerCondition = 'instanceManager != null';
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: 'removeStrongReference',
                channelName: makeRemoveStrongReferenceChannelName(dartPackageName),
                taskQueueType: TaskQueueType.serial,
                parameters: <Parameter>[
                  Parameter(
                    name: 'identifier',
                    type: const TypeDeclaration(baseName: 'int', isNullable: false),
                  ),
                ],
                returnType: const TypeDeclaration.voidDeclaration(),
                setHandlerCondition: setHandlerCondition,
                onCreateCall: (List<String> safeArgNames, {required String apiVarName}) {
                  return 'instanceManager.remove<Any?>(${safeArgNames.single})';
                },
              );
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: 'clear',
                channelName: makeClearChannelName(dartPackageName),
                taskQueueType: TaskQueueType.serial,
                parameters: <Parameter>[],
                returnType: const TypeDeclaration.voidDeclaration(),
                setHandlerCondition: setHandlerCondition,
                onCreateCall: (List<String> safeArgNames, {required String apiVarName}) {
                  return 'instanceManager.clear()';
                },
              );
            },
          );
        });
        indent.newln();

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
          channelName: makeRemoveStrongReferenceChannelName(dartPackageName),
          dartPackageName: dartPackageName,
          isAsynchronousCallback: true,
        );
      },
    );
  }

  @override
  void writeProxyApiBaseCodec(InternalKotlinOptions generatorOptions, Root root, Indent indent) {
    final Iterable<AstProxyApi> allProxyApis = root.apis.whereType<AstProxyApi>();

    _writeProxyApiRegistrar(indent, generatorOptions: generatorOptions, allProxyApis: allProxyApis);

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

    indent.writeScoped(
      'private class ${proxyApiCodecName(generatorOptions)}(val registrar: ${proxyApiRegistrarName(generatorOptions)}) : '
          '${generatorOptions.fileSpecificClassNameComponent}$_codecName() {',
      '}',
      () {
        indent.format('''
          override fun readValueOfType(type: Byte, buffer: ByteBuffer): Any? {
            return when (type) {
              $proxyApiCodecInstanceManagerKey.toByte() -> {
                val identifier: Long = readValue(buffer) as Long
                val instance: Any? = registrar.instanceManager.getInstance(identifier)
                if (instance == null) {
                  Log.e(
                    "${proxyApiCodecName(const InternalKotlinOptions(kotlinOut: ''))}",
                    "Failed to find instance with identifier: \$identifier"
                  )
                }
                return instance
              }
              else -> super.readValueOfType(type, buffer)
            }
          }''');
        indent.newln();

        indent.writeScoped(
          'override fun writeValue(stream: ByteArrayOutputStream, value: Any?) {',
          '}',
          () {
            final nonProxyApiTypes = <String>[
              'Boolean',
              'ByteArray',
              'Double',
              'DoubleArray',
              'FloatArray',
              'Int',
              'IntArray',
              'List<*>',
              'Long',
              'LongArray',
              'Map<*, *>',
              'String',
              ...root.enums.map((Enum anEnum) => anEnum.name),
            ];
            final String isSupportedExpression = nonProxyApiTypes
                .map((String kotlinType) => 'value is $kotlinType')
                .followedBy(<String>['value == null'])
                .join(' || ');
            // Non ProxyApi types are checked first to handle the scenario
            // where a client wraps the `Object` class which all the
            // classes above extend.
            indent.writeScoped('if ($isSupportedExpression) {', '}', () {
              indent.writeln('super.writeValue(stream, value)');
              indent.writeln('return');
            });
            indent.newln();

            indent.format('''
              fun logNewInstanceFailure(apiName: String, value: Any, exception: Throwable?) {
                Log.w(
                  "${proxyApiCodecName(const InternalKotlinOptions(kotlinOut: ''))}",
                  "Failed to create new Dart proxy instance of \$apiName: \$value. \$exception"
                )
              }
              ''');

            enumerate(sortedApis, (int index, AstProxyApi api) {
              final String className = api.kotlinOptions?.fullClassName ?? api.name;

              final int? minApi = api.kotlinOptions?.minAndroidApi;
              final versionCheck = minApi != null
                  ? 'android.os.Build.VERSION.SDK_INT >= $minApi && '
                  : '';

              indent.format('''
                  ${index > 0 ? ' else ' : ''}if (${versionCheck}value is $className) {
                    registrar.get$hostProxyApiPrefix${api.name}().${classMemberNamePrefix}newInstance(value) {
                      if (it.isFailure) {
                        logNewInstanceFailure("${api.name}", value, it.exceptionOrNull())
                      }
                    }
                  }''');
            });
            indent.newln();

            indent.format('''
              when {
                registrar.instanceManager.containsInstance(value) -> {
                  stream.write($proxyApiCodecInstanceManagerKey)
                  writeValue(stream, registrar.instanceManager.getIdentifierForStrongReference(value))
                }
                else -> throw IllegalArgumentException("Unsupported value: '\$value' of type '\${value.javaClass.name}'")
              }''');
          },
        );
      },
    );
  }

  @override
  void writeProxyApi(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
    AstProxyApi api, {
    required String dartPackageName,
  }) {
    final kotlinApiName = '$hostProxyApiPrefix${api.name}';

    addDocumentationComments(indent, api.documentationComments, _docCommentSpec);
    indent.writeln('@Suppress("UNCHECKED_CAST")');
    // The API only needs to be abstract if there are methods to override.
    final classModifier = api.hasMethodsRequiringImplementation() ? 'abstract' : 'open';
    indent.writeScoped(
      '$classModifier class $kotlinApiName(open val pigeonRegistrar: ${proxyApiRegistrarName(generatorOptions)}) {',
      '}',
      () {
        final String fullKotlinClassName = api.kotlinOptions?.fullClassName ?? api.name;

        final apiAsTypeDeclaration = TypeDeclaration(
          baseName: api.name,
          isNullable: false,
          associatedProxyApi: api,
        );

        _writeProxyApiConstructorAbstractMethods(
          indent,
          api,
          apiAsTypeDeclaration: apiAsTypeDeclaration,
        );

        _writeProxyApiAttachedFieldAbstractMethods(
          indent,
          api,
          apiAsTypeDeclaration: apiAsTypeDeclaration,
        );

        if (api.hasCallbackConstructor()) {
          _writeProxyApiUnattachedFieldAbstractMethods(
            indent,
            api,
            apiAsTypeDeclaration: apiAsTypeDeclaration,
          );
        }

        _writeProxyApiHostMethodAbstractMethods(
          indent,
          api,
          apiAsTypeDeclaration: apiAsTypeDeclaration,
        );

        if (api.constructors.isNotEmpty ||
            api.attachedFields.isNotEmpty ||
            api.hostMethods.isNotEmpty) {
          indent.writeScoped('companion object {', '}', () {
            _writeProxyApiMessageHandlerMethod(
              indent,
              api,
              apiAsTypeDeclaration: apiAsTypeDeclaration,
              kotlinApiName: kotlinApiName,
              dartPackageName: dartPackageName,
              fullKotlinClassName: fullKotlinClassName,
              generatorOptions: generatorOptions,
            );
          });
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

        _writeProxyApiInheritedApiMethods(indent, api);
      },
    );
  }

  void _writeWrapResult(Indent indent) {
    indent.newln();
    indent.write('fun wrapResult(result: Any?): List<Any?> ');
    indent.addScoped('{', '}', () {
      indent.writeln('return listOf(result)');
    });
  }

  void _writeWrapError(InternalKotlinOptions generatorOptions, Indent indent) {
    indent.newln();
    indent.write('fun wrapError(exception: Throwable): List<Any?> ');
    indent.addScoped('{', '}', () {
      indent.write('return if (exception is ${_getErrorClassName(generatorOptions)}) ');
      indent.addScoped('{', '}', () {
        indent.writeScoped('listOf(', ')', () {
          indent.writeln('exception.code,');
          indent.writeln('exception.message,');
          indent.writeln('exception.details');
        });
      }, addTrailingNewline: false);
      indent.addScoped(' else {', '}', () {
        indent.writeScoped('listOf(', ')', () {
          indent.writeln('exception.javaClass.simpleName,');
          indent.writeln('exception.toString(),');
          indent.writeln(
            '"Cause: " + exception.cause + ", Stacktrace: " + Log.getStackTraceString(exception)',
          );
        });
      });
    });
  }

  void _writeErrorClass(InternalKotlinOptions generatorOptions, Indent indent) {
    indent.newln();
    indent.writeln('/**');
    indent.writeln(
      ' * Error class for passing custom error details to Flutter via a thrown PlatformException.',
    );
    indent.writeln(' * @property code The error code.');
    indent.writeln(' * @property message The error message.');
    indent.writeln(
      ' * @property details The error details. Must be a datatype supported by the api codec.',
    );
    indent.writeln(' */');
    _writeKeepAnnotationForJni(generatorOptions, indent);
    indent.write('class ${_getErrorClassName(generatorOptions)} ');
    indent.addScoped('(', ')', () {
      indent.writeln('val code: String,');
      indent.writeln('override val message: String? = null,');
      indent.writeln('val details: Any? = null');
    }, addTrailingNewline: false);
    indent.addln(' : RuntimeException()');
  }

  void _writeCreateConnectionError(InternalKotlinOptions generatorOptions, Indent indent) {
    final String errorClassName = _getErrorClassName(generatorOptions);
    indent.newln();
    indent.write('fun createConnectionError(channelName: String): $errorClassName ');
    indent.addScoped('{', '}', () {
      indent.write(
        'return $errorClassName("channel-error",  "Unable to establish connection on channel: \'\$channelName\'.", "")',
      );
    });
  }

  void _writeDeepEquals(InternalKotlinOptions generatorOptions, Indent indent) {
    indent.format('''
fun deepEquals(a: Any?, b: Any?): Boolean {
  if (a === b) {
    return true
  }
  if (a == null || b == null) {
    return false
  }
  if (a is ByteArray && b is ByteArray) {
    return a.contentEquals(b)
  }
  if (a is IntArray && b is IntArray) {
    return a.contentEquals(b)
  }
  if (a is LongArray && b is LongArray) {
    return a.contentEquals(b)
  }
  if (a is DoubleArray && b is DoubleArray) {
    if (a.size != b.size) return false
    for (i in a.indices) {
      if (!doubleEquals(a[i], b[i])) return false
    }
    return true
  }
  if (a is FloatArray && b is FloatArray) {
    if (a.size != b.size) return false
    for (i in a.indices) {
      if (!floatEquals(a[i], b[i])) return false
    }
    return true
  }
  if (a is Array<*> && b is Array<*>) {
    if (a.size != b.size) return false
    for (i in a.indices) {
      if (!deepEquals(a[i], b[i])) return false
    }
    return true
  }
  if (a is List<*> && b is List<*>) {
    if (a.size != b.size) return false
    val iterA = a.iterator()
    val iterB = b.iterator()
    while (iterA.hasNext() && iterB.hasNext()) {
      if (!deepEquals(iterA.next(), iterB.next())) return false
    }
    return true
  }
  if (a is Map<*, *> && b is Map<*, *>) {
    if (a.size != b.size) return false
    for (entry in a) {
      val key = entry.key
      var found = false
      for (bEntry in b) {
        if (deepEquals(key, bEntry.key)) {
          if (deepEquals(entry.value, bEntry.value)) {
            found = true
            break
          } else {
            return false
          }
        }
      }
      if (!found) return false
    }
    return true
  }
  if (a is Double && b is Double) {
    return doubleEquals(a, b)
  }
  if (a is Float && b is Float) {
    return floatEquals(a, b)
  }
  return a == b
}
''');
  }

  void _writeDeepHash(InternalKotlinOptions generatorOptions, Indent indent) {
    indent.format('''
fun deepHash(value: Any?): Int {
  return when (value) {
    null -> 0
    is ByteArray -> value.contentHashCode()
    is IntArray -> value.contentHashCode()
    is LongArray -> value.contentHashCode()
    is DoubleArray -> {
      var result = 1
      for (item in value) {
        result = 31 * result + doubleHash(item)
      }
      result
    }
    is FloatArray -> {
      var result = 1
      for (item in value) {
        result = 31 * result + floatHash(item)
      }
      result
    }
    is Array<*> -> {
      var result = 1
      for (item in value) {
        result = 31 * result + deepHash(item)
      }
      result
    }
    is List<*> -> {
      var result = 1
      for (item in value) {
        result = 31 * result + deepHash(item)
      }
      result
    }
    is Map<*, *> -> {
      var result = 0
      for (entry in value) {
        result += ((deepHash(entry.key) * 31) xor deepHash(entry.value))
      }
      result
    }
    is Double -> doubleHash(value)
    is Float -> floatHash(value)
    else -> value.hashCode()
  }
}
''');
  }

  void _writeNumberHelpers(Indent indent) {
    indent.format('''
fun doubleEquals(a: Double, b: Double): Boolean {
  // Normalize -0.0 to 0.0 and handle NaN equality.
  return (if (a == 0.0) 0.0 else a) == (if (b == 0.0) 0.0 else b) || (a.isNaN() && b.isNaN())
}

fun floatEquals(a: Float, b: Float): Boolean {
  // Normalize -0.0 to 0.0 and handle NaN equality.
  return (if (a == 0.0f) 0.0f else a) == (if (b == 0.0f) 0.0f else b) || (a.isNaN() && b.isNaN())
}

fun doubleHash(d: Double): Int {
  // Normalize -0.0 to 0.0 and handle NaN to ensure consistent hash codes.
  val normalized = if (d == 0.0) 0.0 else d
  val bits = java.lang.Double.doubleToLongBits(normalized)
  return (bits xor (bits ushr 32)).toInt()
}

fun floatHash(f: Float): Int {
  // Normalize -0.0 to 0.0 and handle NaN to ensure consistent hash codes.
  val normalized = if (f == 0.0f) 0.0f else f
  return java.lang.Float.floatToIntBits(normalized)
}
''');
  }

  @override
  void writeGeneralUtilities(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent, {
    required String dartPackageName,
  }) {
    indent.writeScoped('private object ${_getUtilsClassName(generatorOptions)} {', '}', () {
      if (root.containsFlutterApi || root.containsProxyApi) {
        _writeCreateConnectionError(generatorOptions, indent);
      }
      if (root.containsHostApi || root.containsProxyApi) {
        _writeWrapResult(indent);
        _writeWrapError(generatorOptions, indent);
      }
      if (root.classes.isNotEmpty) {
        _writeNumberHelpers(indent);
        _writeDeepEquals(generatorOptions, indent);
        _writeDeepHash(generatorOptions, indent);
      }
    });

    if (generatorOptions.includeErrorClass) {
      _writeErrorClass(generatorOptions, indent);
    }
    if (!generatorOptions.useJni && root.containsHostStream) {
      _writeChannelStreamUtilities(generatorOptions, root, indent);
    }
    if (generatorOptions.useJni && root.containsHostStream) {
      _writeJniStreamUtilities(generatorOptions, root, indent);
    }
    if (generatorOptions.useJni) {
      indent.writeln('private const val defaultInstanceName = "$defaultNativeInteropInstanceName"');
      if (_needsEngineKeys(generatorOptions, root)) {
        _writeEngineKeys(generatorOptions, indent);
      }
    }
  }

  /// Whether the file needs the engine key helper used to route native interop
  /// registrations to the Flutter engine they belong to.
  static bool _needsEngineKeys(InternalKotlinOptions generatorOptions, Root root) {
    return generatorOptions.useJni &&
        root.apis.any((Api api) => api is AstHostApi || api is AstFlutterApi);
  }

  /// Writes the file-private helper that computes engine keys.
  ///
  /// The key for an engine matches Dart's `PlatformDispatcher.instance.engineId`
  /// when the embedding exposes it. Otherwise each engine's messenger gets a
  /// process-unique negative key.
  void _writeEngineKeys(InternalKotlinOptions generatorOptions, Indent indent) {
    final String className = _getEngineKeysClassName(generatorOptions);
    indent.newln();
    indent.writeln(
      '/** Computes keys that identify the Flutter engine a registration belongs to. */',
    );
    // TODO(tarrinneal): Call FlutterPluginBinding.getEngineId() directly
    // instead of through reflection, and drop the messenger-based fallback,
    // once it is available on stable Flutter.
    // https://github.com/flutter/flutter/issues/195877
    indent.writeScoped('private object $className {', '}', () {
      indent.format('''
/** Sentinel meaning that no engine key is known. */
const val NO_KEY: Long = Long.MIN_VALUE

/** `FlutterPluginBinding.getEngineId`, which is missing on older Flutter versions. */
private val getEngineIdMethod: java.lang.reflect.Method? by lazy {
\ttry {
\t\tFlutterPlugin.FlutterPluginBinding::class.java.getMethod("getEngineId")
\t} catch (e: Exception) {
\t\tnull
\t}
}

/** Keys for engine messengers, used when an exact engine id is unavailable. */
private val messengerKeys = java.util.WeakHashMap<Any, Long>()

/**
 * Keys already computed for each binding, so `register` and `unregister` with
 * the same binding always agree even if [keyOf] for its engine later records
 * an exact key for the messenger.
 */
private val bindingKeys = java.util.WeakHashMap<FlutterPlugin.FlutterPluginBinding, Long>()

private var nextSyntheticKey: Long = -1L

/** Returns the key for the engine that [binding] belongs to. */
@Synchronized
fun keyOf(binding: FlutterPlugin.FlutterPluginBinding): Long {
\treturn bindingKeys.getOrPut(binding) { computeKey(binding) }
}

private fun computeKey(binding: FlutterPlugin.FlutterPluginBinding): Long {
\tval method = getEngineIdMethod
\tif (method != null) {
\t\ttry {
\t\t\t// Real engine ids are never 0, but an engine without one, or a test
\t\t\t// double, reports 0, which must not be shared between engines.
\t\t\tval engineId = method.invoke(binding) as Long
\t\t\tif (engineId != 0L) {
\t\t\t\treturn engineId
\t\t\t}
\t\t} catch (e: Exception) {
\t\t\t// Fall back to a messenger-based key.
\t\t}
\t}
\treturn keyOfMessenger(binding.binaryMessenger)
}

/** Returns the key for [engine]. */
@Synchronized
fun keyOf(engine: FlutterEngine): Long {
\tval key = engine.engineId
\tif (key == 0L) {
\t\t// Real engine ids are never 0, but an engine without one, or a test
\t\t// double, reports 0, which must not be shared between engines.
\t\treturn keyOfMessenger(engine.dartExecutor)
\t}
\t// Record the exact key so later lookups through a binding for this engine
\t// agree with it even when the binding cannot report the engine id.
\tmessengerKeys[engine.dartExecutor] = key
\treturn key
}

@Synchronized
private fun keyOfMessenger(messenger: Any): Long {
\treturn messengerKeys.getOrPut(messenger) { nextSyntheticKey-- }
}''');
    });
  }

  void _writeJniStreamUtilities(InternalKotlinOptions generatorOptions, Root root, Indent indent) {
    final String prefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    final String codec = _interopCodecName(generatorOptions);
    final String errorClassName = _getErrorClassName(generatorOptions);
    final bool hybrid = generatorOptions.useJniHybrid;
    for (final NativeInteropStreamPayloadKind kind in nativeInteropStreamPayloadKinds(root)) {
      final String onDataParam = switch (kind) {
        NativeInteropStreamPayloadKind.int64 => 'value: Long',
        NativeInteropStreamPayloadKind.float64 => 'value: Double',
        NativeInteropStreamPayloadKind.boolean => 'value: Boolean',
        NativeInteropStreamPayloadKind.string => 'value: String?',
        NativeInteropStreamPayloadKind.bytes => 'value: ByteArray?',
        NativeInteropStreamPayloadKind.encoded => 'encodedValue: ByteArray',
      };
      indent.newln();
      indent.format('''
/**
 * JNI bridge callback used by generated Dart code to receive stream events.
 * Not intended for direct use.
 */
@Keep
interface $prefix${kind.jniCallbackInterfaceSuffix} {
  fun onData($onDataParam)
  fun onError(code: String, message: String?, encodedDetails: ByteArray?)
  fun onDone()
}''');
    }
    indent.newln();
    indent.format('''
private class ${prefix}PigeonStreamCallbacks<T>(
    val onData: (T) -> Unit,
    val onError: (String, String?, ByteArray?) -> Unit,
    val onDone: () -> Unit,
)''');
    indent.newln();
    indent.format('''
/**
 * JNI handle returned to generated Dart code to cancel an active stream.
 * Not intended for direct use.
 */
@Keep''');
    indent.writeScoped(
      'class ${prefix}PigeonStreamCancelHandle internal constructor(onCancel: () -> Unit) {',
      '}',
      () {
        indent.writeln('private val stateLock = Any()');
        indent.writeln('private var finished = false');
        indent.writeln('@Volatile private var cancelled = false');
        indent.writeln('private var onCancel: (() -> Unit)? = onCancel');
        indent.newln();
        indent.writeln('internal val isCancelled: Boolean');
        indent.nest(2, () {
          indent.writeln('get() = cancelled');
        });
        indent.newln();
        indent.writeln('@Keep');
        indent.writeScoped('fun cancel() {', '}', () {
          indent.writeScoped('val action = kotlin.synchronized(stateLock) {', '}', () {
            indent.writeScoped('if (finished) {', '}', () {
              indent.writeln('null');
            }, addTrailingNewline: false);
            indent.addScoped(' else {', '}', () {
              indent.writeln('finished = true');
              indent.writeln('cancelled = true');
              indent.writeln('val current = onCancel');
              indent.writeln('onCancel = null');
              indent.writeln('current');
            });
          });
          indent.writeScoped('if (action != null) {', '}', () {
            if (hybrid) {
              indent.format('''
try {
  action()
} catch (e: $errorClassName) {
  throw $errorClassName(e.code, e.message, $codec.encodeOrNull(e.details)).apply {
    stackTrace = e.stackTrace
  }
}''');
            } else {
              indent.writeln('action()');
            }
          });
        });
        indent.newln();
        indent.writeScoped('internal fun markFinished() {', '}', () {
          indent.writeScoped('kotlin.synchronized(stateLock) {', '}', () {
            indent.writeln('finished = true');
            indent.writeln('onCancel = null');
          });
        });
      },
    );
    final bool hasFlowStream = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && !method.isAsynchronousCallback),
    );
    final bool hasCallbackStream = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && method.isAsynchronousCallback),
    );
    indent.newln();
    indent.writeScoped(
      'private class ${prefix}PigeonStreamTracker(private val apiName: String, private val isRegistered: () -> Boolean) {',
      '}',
      () {
        indent.writeln(
          'private val activeStreams: MutableSet<${prefix}PigeonStreamCancelHandle> = mutableSetOf()',
        );
        indent.writeln('private var closed: Boolean = false');
        indent.newln();
        indent.writeScoped(
          'private fun trackStream(cancelAction: () -> Unit): ${prefix}PigeonStreamCancelHandle {',
          '}',
          () {
            indent.writeln('lateinit var handle: ${prefix}PigeonStreamCancelHandle');
            indent.writeScoped('handle = ${prefix}PigeonStreamCancelHandle {', '}', () {
              indent.writeln('untrackStream(handle)');
              indent.writeln('cancelAction()');
            });
            indent.writeScoped('kotlin.synchronized(activeStreams) {', '}', () {
              indent.writeScoped('if (closed || !isRegistered()) {', '}', () {
                indent.writeln(
                  r'throw '
                  '$errorClassName("unregistered-instance", "\$apiName has not been registered.")',
                );
              });
              indent.writeln('activeStreams.add(handle)');
            });
            indent.writeln('return handle');
          },
        );
        indent.newln();
        indent.writeScoped(
          'private fun untrackStream(handle: ${prefix}PigeonStreamCancelHandle) {',
          '}',
          () {
            indent.writeScoped('kotlin.synchronized(activeStreams) {', '}', () {
              indent.writeln('activeStreams.remove(handle)');
            });
          },
        );
        indent.newln();
        indent.writeScoped(
          'private fun throwIfCancelled(handle: ${prefix}PigeonStreamCancelHandle) {',
          '}',
          () {
            indent.writeScoped('if (handle.isCancelled) {', '}', () {
              indent.writeln(
                r'throw '
                '$errorClassName("unregistered-instance", "\$apiName has not been registered.")',
              );
            });
          },
        );
        indent.newln();
        indent.writeScoped('fun cancelAll() {', '}', () {
          indent.writeScoped('val handles = kotlin.synchronized(activeStreams) {', '}', () {
            indent.writeln('closed = true');
            indent.writeln('val copy = activeStreams.toList()');
            indent.writeln('activeStreams.clear()');
            indent.writeln('copy');
          });
          indent.writeScoped('for (handle in handles) {', '}', () {
            indent.writeScoped('try {', '}', () {
              indent.writeln('handle.cancel()');
            }, addTrailingNewline: false);
            indent.addScoped(' catch (e: Throwable) {', '}', () {
              indent.writeScoped('try {', '}', () {
                indent.writeln('Log.e("PigeonStream", "Error cancelling stream handle", e)');
              }, addTrailingNewline: false);
              indent.addScoped(' catch (_: RuntimeException) {', '}', () {
                indent.writeln('// android.util.Log is unmocked in pure JVM unit tests.');
              });
            });
          });
        });
        if (hasFlowStream) {
          indent.newln();
          indent.writeScoped(
            'fun <T> collectFlow(onData: (T) -> Unit, onError: (String, String?, ByteArray?) -> Unit, onDone: () -> Unit, makeFlow: () -> Flow<T>): ${prefix}PigeonStreamCancelHandle {',
            '}',
            () {
              indent.writeln(
                'val callbacksRef = AtomicReference<${prefix}PigeonStreamCallbacks<T>?>(${prefix}PigeonStreamCallbacks(onData, onError, onDone))',
              );
              indent.writeln('val jobLock = Any()');
              indent.writeln('var job: Job? = null');
              indent.writeln('var cancelled = false');
              indent.writeScoped('val handle = trackStream {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeScoped('val toCancel = kotlin.synchronized(jobLock) {', '}', () {
                  indent.writeln('cancelled = true');
                  indent.writeln('val current = job');
                  indent.writeln('job = null');
                  indent.writeln('current');
                });
                indent.writeln('toCancel?.cancel()');
              });
              indent.writeScoped('if (handle.isCancelled) {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeln('throwIfCancelled(handle)');
              });
              indent.writeScoped('fun reportThrowable(e: Throwable) {', '}', () {
                indent.writeln('val callbacks = callbacksRef.getAndSet(null)');
                indent.writeScoped('if (callbacks != null) {', '}', () {
                  indent.writeln('handle.markFinished()');
                  indent.writeln('untrackStream(handle)');
                  indent.writeScoped('callbacks.onError(', ')', () {
                    indent.writeln('e.javaClass.simpleName,');
                    indent.writeln('e.toString(),');
                    indent.writeln(
                      '$codec.encodeOrNull("Cause: \${e.cause}, Stacktrace: \${e.stackTraceToString()}"),',
                    );
                  });
                });
              });
              indent.writeScoped('val flow = try {', '}', () {
                indent.writeln('makeFlow()');
              }, addTrailingNewline: false);
              indent.addScoped(' catch (e: Throwable) {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeln('handle.markFinished()');
                indent.writeln('untrackStream(handle)');
                indent.writeln('throw e');
              });
              indent.writeScoped('if (handle.isCancelled) {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeln('untrackStream(handle)');
                indent.writeln('throwIfCancelled(handle)');
              });
              // LAZY ensures `job` is attached (or cancelled if unregister raced) before collecting.
              indent.writeScoped(
                'val createdJob = CoroutineScope(Dispatchers.Default).launch(start = CoroutineStart.LAZY) {',
                '}',
                () {
                  indent.writeScoped('try {', '}', () {
                    indent.writeScoped('flow.collect { value ->', '}', () {
                      indent.writeln('ensureActive()');
                      indent.writeln('callbacksRef.get()?.onData?.invoke(value)');
                    });
                    indent.writeln('val callbacks = callbacksRef.getAndSet(null)');
                    indent.writeScoped('if (callbacks != null) {', '}', () {
                      indent.writeln('handle.markFinished()');
                      indent.writeln('untrackStream(handle)');
                      indent.writeln('callbacks.onDone()');
                    });
                  }, addTrailingNewline: false);
                  indent.addScoped(' catch (e: CancellationException) {', '}', () {
                    indent.writeln('reportThrowable(e)');
                    indent.writeln('throw e');
                  }, addTrailingNewline: false);
                  indent.addScoped(' catch (e: $errorClassName) {', '}', () {
                    indent.writeln('val callbacks = callbacksRef.getAndSet(null)');
                    indent.writeScoped('if (callbacks != null) {', '}', () {
                      indent.writeln('handle.markFinished()');
                      indent.writeln('untrackStream(handle)');
                      indent.writeln('var encodeError: Throwable? = null');
                      indent.writeScoped('val encodedDetails = try {', '}', () {
                        indent.writeln('$codec.encodeOrNull(e.details)');
                      }, addTrailingNewline: false);
                      indent.addScoped(' catch (err: Throwable) {', '}', () {
                        indent.writeln('encodeError = err');
                        indent.writeln('null');
                      });
                      indent.writeln('val err = encodeError');
                      indent.writeScoped('if (err != null) {', '}', () {
                        indent.writeln(
                          'callbacks.onError(err.javaClass.simpleName, err.toString(), null)',
                        );
                      }, addTrailingNewline: false);
                      indent.addScoped(' else {', '}', () {
                        indent.writeln('callbacks.onError(e.code, e.message, encodedDetails)');
                      });
                    });
                  }, addTrailingNewline: false);
                  indent.addScoped(' catch (e: Throwable) {', '}', () {
                    indent.writeln('reportThrowable(e)');
                  });
                },
              );
              indent.writeScoped('val shouldStart = kotlin.synchronized(jobLock) {', '}', () {
                indent.writeScoped('if (cancelled) {', '}', () {
                  indent.writeln('false');
                }, addTrailingNewline: false);
                indent.addScoped(' else {', '}', () {
                  indent.writeln('job = createdJob');
                  indent.writeln('true');
                });
              });
              indent.writeScoped('if (shouldStart) {', '}', () {
                indent.writeln('createdJob.start()');
              }, addTrailingNewline: false);
              indent.addScoped(' else {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeln('createdJob.cancel()');
                indent.writeln(
                  r'throw '
                  '$errorClassName("unregistered-instance", "\$apiName has not been registered.")',
                );
              });
              indent.writeScoped('if (handle.isCancelled) {', '}', () {
                indent.writeln('callbacksRef.set(null)');
                indent.writeln('throwIfCancelled(handle)');
              });
              indent.writeln('return handle');
            },
          );
        }
        if (hasCallbackStream) {
          indent.newln();
          indent.writeScoped(
            'fun <T> startCallbackStream(onData: (T) -> Unit, onError: (String, String?, ByteArray?) -> Unit, onDone: () -> Unit, start: (${prefix}PigeonEventSink<T>) -> AutoCloseable?): ${prefix}PigeonStreamCancelHandle {',
            '}',
            () {
              indent.writeln('val sink = ${prefix}PigeonEventSink<T>(onData, onError, onDone)');
              indent.writeln('val handle = trackStream { sink.close() }');
              indent.writeln('throwIfCancelled(handle)');
              indent.writeScoped('sink.attachOnClosed {', '}', () {
                indent.writeln('handle.markFinished()');
                indent.writeln('untrackStream(handle)');
              });
              indent.writeScoped('try {', '}', () {
                indent.writeln('val closeable = start(sink)');
                indent.writeln('sink.attachCloseable(closeable)');
                indent.writeln('throwIfCancelled(handle)');
                indent.writeln('return handle');
              }, addTrailingNewline: false);
              indent.addScoped(' catch (e: Throwable) {', '}', () {
                indent.writeln('sink.close()');
                indent.writeln('handle.markFinished()');
                indent.writeln('untrackStream(handle)');
                indent.writeln('throw e');
              });
            },
          );
        }
      },
    );
    if (!hasCallbackStream) {
      return;
    }
    indent.newln();
    indent.format('''
/**
 * Sink used by `@asyncCallback` streaming `@HostApi` methods to push values,
 * errors, or completion back to Dart over JNI.
 */
class ${prefix}PigeonEventSink<T> internal constructor(
    onData: (T) -> Unit,
    onError: (String, String?, ByteArray?) -> Unit,
    onDone: () -> Unit,
) {
  private val callbacksRef = AtomicReference<${prefix}PigeonStreamCallbacks<T>?>(${prefix}PigeonStreamCallbacks(onData, onError, onDone))
  private val cancelLock = Any()
  @Volatile private var terminated = false
  private var onClosed: (() -> Unit)? = null
  private var closeable: AutoCloseable? = null

  internal fun attachOnClosed(onClosed: () -> Unit) {
    kotlin.synchronized(cancelLock) {
      if (!terminated) {
        this.onClosed = onClosed
      }
    }
  }

  private fun invokeCloseSafely(handle: AutoCloseable?) {
    if (handle == null) return
    try {
      handle.close()
    } catch (exception: Throwable) {
      // Guard Log.e against non-Robolectric JVM unit tests where android.util.Log is unmocked.
      try {
        Log.e("${prefix}PigeonEventSink", "Failed to close stream sink handle", exception)
      } catch (_: RuntimeException) {}
    }
  }

  internal fun attachCloseable(handle: AutoCloseable?) {
    if (handle == null) return
    val shouldClose =
        kotlin.synchronized(cancelLock) {
          if (terminated) {
            true
          } else {
            closeable = handle
            false
          }
        }
    if (shouldClose) {
      invokeCloseSafely(handle)
    }
  }

  fun success(value: T) {
    if (terminated) return
    val callbacks = callbacksRef.get() ?: return
    callbacks.onData(value)
  }

  fun error(code: String, message: String? = null, details: Any? = null) {
    terminate { callbacks ->
      var encodeError: Throwable? = null
      val encodedDetails =
          try {
            $codec.encodeOrNull(details)
          } catch (err: Throwable) {
            encodeError = err
            null
          }
      val err = encodeError
      if (err != null) {
        callbacks.onError(err.javaClass.simpleName, err.toString(), null)
      } else {
        callbacks.onError(code, message, encodedDetails)
      }
    }
  }

  fun endOfStream() {
    terminate { callbacks -> callbacks.onDone() }
  }

  private inline fun terminate(send: (${prefix}PigeonStreamCallbacks<T>) -> Unit) {
    var callbacks: ${prefix}PigeonStreamCallbacks<T>? = null
    var closedHook: (() -> Unit)? = null
    var toClose: AutoCloseable? = null
    kotlin.synchronized(cancelLock) {
      if (terminated) return
      terminated = true
      callbacks = callbacksRef.getAndSet(null)
      closedHook = onClosed
      onClosed = null
      toClose = closeable
      closeable = null
    }
    closedHook?.invoke()
    try {
      callbacks?.let(send)
    } finally {
      invokeCloseSafely(toClose)
    }
  }

  internal fun close() {
    val toClose =
        kotlin.synchronized(cancelLock) {
          if (terminated) return
          terminated = true
          callbacksRef.set(null)
          onClosed = null
          val current = closeable
          closeable = null
          current
        }
    toClose?.close()
  }
}
''');
  }

  void _writeChannelStreamUtilities(
    InternalKotlinOptions generatorOptions,
    Root root,
    Indent indent,
  ) {
    final String prefix = generatorOptions.fileSpecificClassNameComponent ?? '';
    final String utilsClass = _getUtilsClassName(generatorOptions);
    final String errorClassName = _getErrorClassName(generatorOptions);
    final bool hasFlowStreams = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && !method.isAsynchronousCallback),
    );
    final bool hasCallbackStreams = root.apis.whereType<AstHostApi>().any(
      (AstHostApi api) =>
          api.methods.any((Method method) => method.isStream && method.isAsynchronousCallback),
    );
    indent.newln();
    indent.writeScoped('private class ${prefix}PigeonStreamRegistry {', '}', () {
      indent.format('''
companion object {
  const val DATA_FRAME_KIND = ${streamDataFrameKind}L
  const val ERROR_FRAME_KIND = ${streamErrorFrameKind}L
  const val DONE_FRAME_KIND = ${streamDoneFrameKind}L
}

private class Entry(val onCancel: () -> Unit)

private val subscriptions =
    java.util.IdentityHashMap<BinaryMessenger, MutableMap<String, MutableMap<Long, Entry>>>()

private fun invokeCancelSafely(action: (() -> Unit)?) {
  if (action == null) return
  try {
    action.invoke()
  } catch (exception: Throwable) {
    // Guard Log.e against non-Robolectric JVM unit tests where android.util.Log is unmocked.
    try {
      Log.e("${prefix}PigeonStreamRegistry", "Failed to cancel stream subscription", exception)
    } catch (_: RuntimeException) {}
  }
}

fun register(
    messenger: BinaryMessenger,
    channelName: String,
    subscriptionId: Long,
    onCancel: () -> Unit,
): Any {
  val entry = Entry(onCancel)
  val previous =
      kotlin.synchronized(subscriptions) {
        val messengerMap = subscriptions.getOrPut(messenger) { mutableMapOf() }
        val channelMap = messengerMap.getOrPut(channelName) { mutableMapOf() }
        channelMap.put(subscriptionId, entry)
      }
  invokeCancelSafely(previous?.onCancel)
  return entry
}

fun remove(
    messenger: BinaryMessenger,
    channelName: String,
    subscriptionId: Long,
    token: Any,
): Boolean {
  return kotlin.synchronized(subscriptions) {
    val messengerMap = subscriptions[messenger] ?: return@synchronized false
    val channelMap = messengerMap[channelName] ?: return@synchronized false
    if (channelMap[subscriptionId] !== token) {
      return@synchronized false
    }
    channelMap.remove(subscriptionId)
    if (channelMap.isEmpty()) {
      messengerMap.remove(channelName)
      if (messengerMap.isEmpty()) {
        subscriptions.remove(messenger)
      }
    }
    true
  }
}

fun cancel(messenger: BinaryMessenger, channelName: String, subscriptionId: Long) {
  val previous =
      kotlin.synchronized(subscriptions) {
        val messengerMap = subscriptions[messenger] ?: return@synchronized null
        val channelMap = messengerMap[channelName] ?: return@synchronized null
        val entry = channelMap.remove(subscriptionId)
        if (channelMap.isEmpty()) {
          messengerMap.remove(channelName)
          if (messengerMap.isEmpty()) {
            subscriptions.remove(messenger)
          }
        }
        entry
      }
  previous?.onCancel?.invoke()
}

fun cancelAll(messenger: BinaryMessenger, channelName: String) {
  val entries =
      kotlin.synchronized(subscriptions) {
        val messengerMap = subscriptions[messenger] ?: return@synchronized emptyList()
        val removed = messengerMap.remove(channelName)?.values?.toList().orEmpty()
        if (messengerMap.isEmpty()) {
          subscriptions.remove(messenger)
        }
        removed
      }
  for (entry in entries) {
    invokeCancelSafely(entry.onCancel)
  }
}

private fun setUpControlChannel(
    binaryMessenger: BinaryMessenger,
    channelName: String,
    codec: MessageCodec<Any?>,
    onListen: ((
        eventsChannel: BasicMessageChannel<Any?>,
        eventsChannelName: String,
        subscriptionId: Long,
        request: List<Any?>,
    ) -> Unit)?,
) {
  val eventsChannelName = "\$channelName.events"
  val controlChannel = BasicMessageChannel<Any?>(binaryMessenger, channelName, codec)
  cancelAll(binaryMessenger, eventsChannelName)
  if (onListen == null) {
    controlChannel.setMessageHandler(null)
    return
  }
  val eventsChannel = BasicMessageChannel<Any?>(binaryMessenger, eventsChannelName, codec)
  controlChannel.setMessageHandler { message, reply ->
    val request = message as List<Any?>
    val action = request[0] as String
    val subscriptionId = (request[1] as Number).toLong()
    if (action == "cancel") {
      val wrapped: List<Any?> =
          try {
            cancel(binaryMessenger, eventsChannelName, subscriptionId)
            listOf(null)
          } catch (exception: Throwable) {
            $utilsClass.wrapError(exception)
          }
      reply.reply(wrapped)
      return@setMessageHandler
    }
    if (action != "listen") {
      reply.reply(
          $utilsClass.wrapError(
              $errorClassName(
                  "invalid-action", "Unknown stream control action: \$action", null)))
      return@setMessageHandler
    }
    try {
      onListen(eventsChannel, eventsChannelName, subscriptionId, request)
      reply.reply(listOf(null))
    } catch (exception: Throwable) {
      reply.reply($utilsClass.wrapError(exception))
    }
  }
}''');
      if (hasFlowStreams) {
        indent.newln();
        indent.format('''
fun <T> setUpFlowChannel(
    binaryMessenger: BinaryMessenger,
    channelName: String,
    codec: MessageCodec<Any?>,
    flowProvider: ((List<Any?>) -> Flow<T>)?,
) {
  setUpControlChannel(
      binaryMessenger,
      channelName,
      codec,
      flowProvider?.let { provider ->
        { eventsChannel, eventsChannelName, subscriptionId, request ->
          collectFlow(binaryMessenger, eventsChannel, eventsChannelName, subscriptionId) {
            provider(request)
          }
        }
      },
  )
}

private fun <T> collectFlow(
    binaryMessenger: BinaryMessenger,
    eventsChannel: BasicMessageChannel<Any?>,
    eventsChannelName: String,
    subscriptionId: Long,
    flowProvider: () -> Flow<T>,
) {
  val flow = flowProvider()
  lateinit var registrationToken: Any
  // CoroutineStart.LAZY ensures register completes before immediate/unconfined Flow collection,
  // and completion or cancellation calls remove.
  val job =
      CoroutineScope(Dispatchers.Main).launch(start = CoroutineStart.LAZY) {
        try {
          flow.collect { event ->
            ensureActive()
            eventsChannel.send(listOf(subscriptionId, DATA_FRAME_KIND, event))
          }
          if (remove(binaryMessenger, eventsChannelName, subscriptionId, registrationToken)) {
            eventsChannel.send(listOf(subscriptionId, DONE_FRAME_KIND))
          }
        } catch (e: CancellationException) {
          if (remove(binaryMessenger, eventsChannelName, subscriptionId, registrationToken)) {
            eventsChannel.send(listOf(subscriptionId, ERROR_FRAME_KIND) + $utilsClass.wrapError(e))
          }
          throw e
        } catch (exception: Throwable) {
          if (remove(binaryMessenger, eventsChannelName, subscriptionId, registrationToken)) {
            eventsChannel.send(
                listOf(subscriptionId, ERROR_FRAME_KIND) + $utilsClass.wrapError(exception))
          }
        }
      }
  registrationToken =
      register(binaryMessenger, eventsChannelName, subscriptionId) { job.cancel() }
  job.start()
}''');
      }
      if (hasCallbackStreams) {
        indent.newln();
        indent.format('''
fun <T> setUpCallbackChannel(
    binaryMessenger: BinaryMessenger,
    channelName: String,
    codec: MessageCodec<Any?>,
    starter: ((List<Any?>, ${prefix}PigeonEventSink<T>) -> AutoCloseable?)?,
) {
  setUpControlChannel(
      binaryMessenger,
      channelName,
      codec,
      starter?.let { handler ->
        { eventsChannel, eventsChannelName, subscriptionId, request ->
          listenCallback<T>(binaryMessenger, eventsChannel, eventsChannelName, subscriptionId) { sink ->
            handler(request, sink)
          }
        }
      },
  )
}

private fun <T> listenCallback(
    binaryMessenger: BinaryMessenger,
    eventsChannel: BasicMessageChannel<Any?>,
    eventsChannelName: String,
    subscriptionId: Long,
    starter: (${prefix}PigeonEventSink<T>) -> AutoCloseable?,
) {
  val sink = ${prefix}PigeonEventSink<T>(subscriptionId, eventsChannel)
  val registrationToken =
      register(binaryMessenger, eventsChannelName, subscriptionId) { sink.close() }
  sink.attachOnClosed { remove(binaryMessenger, eventsChannelName, subscriptionId, registrationToken) }
  try {
    val closeable = starter(sink)
    sink.attachCloseable(closeable)
  } catch (exception: Throwable) {
    sink.close()
    remove(binaryMessenger, eventsChannelName, subscriptionId, registrationToken)
    throw exception
  }
}''');
      }
    });
    if (hasCallbackStreams) {
      indent.newln();
      indent.format('''
/** Sink passed to `@asyncCallback` stream methods to emit typed events, errors, or completion. */
class ${prefix}PigeonEventSink<T>
internal constructor(
    private val subscriptionId: Long,
    channel: BasicMessageChannel<Any?>,
) {
  private val channelRef = AtomicReference<BasicMessageChannel<Any?>?>(channel)
  private var onClosed: (() -> Unit)? = null
  private val cancelLock = Any()
  private var closeable: AutoCloseable? = null
  @Volatile private var terminated = false
  // Catch RuntimeException around Looper.getMainLooper() so non-Robolectric JVM unit tests work.
  private val mainLooper: Looper? =
      try {
        Looper.getMainLooper()
      } catch (_: RuntimeException) {
        null
      }
  private val mainHandler: Handler? by
      lazy(LazyThreadSafetyMode.PUBLICATION) { mainLooper?.let { Handler(it) } }

  internal fun attachOnClosed(onClosed: () -> Unit) {
    kotlin.synchronized(cancelLock) {
      if (!terminated) {
        this.onClosed = onClosed
      }
    }
  }

  private fun invokeCloseSafely(handle: AutoCloseable?) {
    if (handle == null) return
    try {
      handle.close()
    } catch (exception: Throwable) {
      // Guard Log.e against non-Robolectric JVM unit tests where android.util.Log is unmocked.
      try {
        Log.e("${prefix}PigeonEventSink", "Failed to close stream sink handle", exception)
      } catch (_: RuntimeException) {}
    }
  }

  internal fun attachCloseable(handle: AutoCloseable?) {
    if (handle == null) return
    val shouldClose =
        kotlin.synchronized(cancelLock) {
          if (terminated) {
            true
          } else {
            closeable = handle
            false
          }
        }
    if (shouldClose) {
      invokeCloseSafely(handle)
    }
  }

  fun success(value: T) {
    if (terminated) return
    val ch = channelRef.get() ?: return
    dispatchToMain {
      if (channelRef.get() != null) {
        ch.send(listOf(subscriptionId, ${prefix}PigeonStreamRegistry.DATA_FRAME_KIND, value))
      }
    }
  }

  fun error(code: String, message: String? = null, details: Any? = null) {
    terminate(
        listOf(
            subscriptionId,
            ${prefix}PigeonStreamRegistry.ERROR_FRAME_KIND,
            code,
            message,
            details,
        ))
  }

  fun endOfStream() {
    terminate(listOf(subscriptionId, ${prefix}PigeonStreamRegistry.DONE_FRAME_KIND))
  }

  private fun terminate(frame: List<Any?>) {
    var closedCallback: (() -> Unit)? = null
    var toClose: AutoCloseable? = null
    kotlin.synchronized(cancelLock) {
      if (terminated) return
      terminated = true
      closedCallback = onClosed
      onClosed = null
      toClose = closeable
      closeable = null
    }
    try {
      val ch = channelRef.get()
      if (ch != null) {
        val posted = dispatchToMain {
          try {
            if (channelRef.getAndSet(null) != null) {
              ch.send(frame)
            }
          } finally {
            closedCallback?.invoke()
          }
        }
        if (!posted) {
          channelRef.set(null)
          closedCallback?.invoke()
        }
      } else {
        closedCallback?.invoke()
      }
    } finally {
      invokeCloseSafely(toClose)
    }
  }

  internal fun close() {
    val toClose =
        kotlin.synchronized(cancelLock) {
          onClosed = null
          if (terminated) {
            null
          } else {
            terminated = true
            val current = closeable
            closeable = null
            current
          }
        }
    channelRef.set(null)
    toClose?.close()
  }

  private inline fun dispatchToMain(crossinline action: () -> Unit): Boolean {
    if (mainLooper == null || Looper.myLooper() == mainLooper) {
      action()
      return true
    }
    return mainHandler?.post { action() } == true
  }
}''');
    }
  }

  static void _writeMethodDeclaration(
    Indent indent, {
    required String name,
    required TypeDeclaration returnType,
    required List<Parameter> parameters,
    List<String> documentationComments = const <String>[],
    int? minApiRequirement,
    bool isAsynchronous = false,
    bool isAsynchronousCallback = false,
    bool isStream = false,
    String classNamePrefix = '',
    bool isOpen = false,
    bool isAbstract = false,
    bool isOverride = false,
    bool useJni = false,
    String Function(int index, NamedType type) getArgumentName = _getArgumentName,
  }) {
    final bool useSuspend = isAsynchronous && !isAsynchronousCallback;
    final argSignature = <String>[];
    if (parameters.isNotEmpty) {
      final Iterable<String> argTypes = parameters.map(
        (NamedType e) => _nullSafeKotlinTypeForDartType(e.type),
      );
      final Iterable<String> argNames = indexMap(parameters, getArgumentName);
      argSignature.addAll(
        map2(argTypes, argNames, (String argType, String argName) {
          return '$argName: $argType';
        }),
      );
    }

    final String returnTypeString = returnType.isVoid
        ? ''
        : _nullSafeKotlinTypeForDartType(returnType);

    final resultType = returnType.isVoid ? 'Unit' : returnTypeString;
    addDocumentationComments(indent, documentationComments, _docCommentSpec);

    if (minApiRequirement != null) {
      indent.writeln('@androidx.annotation.RequiresApi(api = $minApiRequirement)');
    }

    final openKeyword = isOpen ? 'open ' : '';
    final abstractKeyword = isAbstract
        ? 'abstract '
        : isOverride
        ? 'override '
        : '';

    if (isStream) {
      if (isAsynchronousCallback) {
        argSignature.add('sink: ${classNamePrefix}PigeonEventSink<$returnTypeString>');
        indent.writeln(
          '$openKeyword${abstractKeyword}fun $name(${argSignature.join(', ')}): AutoCloseable?',
        );
      } else {
        indent.writeln(
          '$openKeyword${abstractKeyword}fun $name(${argSignature.join(', ')}): Flow<$returnTypeString>',
        );
      }
    } else if (isAsynchronous && !useSuspend) {
      argSignature.add('callback: (Result<$resultType>) -> Unit');
      indent.writeln('$openKeyword${abstractKeyword}fun $name(${argSignature.join(', ')})');
    } else {
      final suspendKeyword = isAsynchronous && useSuspend ? 'suspend ' : '';
      if (returnType.isVoid) {
        indent.writeln(
          '$openKeyword$abstractKeyword${suspendKeyword}fun $name(${argSignature.join(', ')})',
        );
      } else {
        indent.writeln(
          '$openKeyword$abstractKeyword${suspendKeyword}fun $name(${argSignature.join(', ')}): $returnTypeString',
        );
      }
    }
  }

  void _writeHostStreamMessageHandler(
    Indent indent, {
    required String name,
    required String channelName,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    required bool isAsynchronousCallback,
  }) {
    final String returnTypeString = _nullSafeKotlinTypeForDartType(returnType);
    final requestParam = parameters.isEmpty ? '_' : 'request';
    final setUpCall = isAsynchronousCallback
        ? 'streamRegistry.setUpCallbackChannel<$returnTypeString>('
        : 'streamRegistry.setUpFlowChannel(';
    final lambdaHeader = isAsynchronousCallback
        ? 'if (api == null) null else { $requestParam, sink ->'
        : 'if (api == null) null else { $requestParam ->';
    indent.writeScoped(setUpCall, ')', () {
      indent.writeln('binaryMessenger,');
      indent.writeln('"$channelName",');
      indent.writeln('codec,');
      indent.writeScoped(lambdaHeader, '},', () {
        final methodArguments = <String>[];
        enumerate(parameters, (int index, NamedType arg) {
          final String argName = _getSafeArgumentName(index, arg);
          final argIndex = 'request[${index + 2}]';
          indent.writeln('val $argName = ${_castForceUnwrap(argIndex, arg.type, indent)}');
          methodArguments.add(argName);
        });
        if (isAsynchronousCallback) {
          methodArguments.add('sink');
        }
        indent.writeln('api.$name(${methodArguments.join(', ')})');
      });
    });
  }

  void _writeHostMethodMessageHandler(
    Indent indent, {
    required InternalKotlinOptions generatorOptions,
    required String name,
    required String channelName,
    required TaskQueueType taskQueueType,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    String setHandlerCondition = 'api != null',
    bool isAsynchronous = false,
    bool isAsynchronousCallback = false,
    String? serialBackgroundQueue,
    String Function(List<String> safeArgNames, {required String apiVarName})? onCreateCall,
  }) {
    indent.write('run ');
    indent.addScoped('{', '}', () {
      indent.write(
        'val channel = BasicMessageChannel<Any?>(binaryMessenger, "$channelName", codec',
      );

      if (serialBackgroundQueue != null) {
        indent.addln(', $serialBackgroundQueue)');
      } else {
        indent.addln(')');
      }

      indent.write('if ($setHandlerCondition) ');
      indent.addScoped('{', '}', () {
        final messageVarName = parameters.isNotEmpty ? 'message' : '_';

        indent.write('channel.setMessageHandler ');
        indent.addScoped('{ $messageVarName, reply ->', '}', () {
          final methodArguments = <String>[];
          if (parameters.isNotEmpty) {
            indent.writeln('val args = message as List<Any?>');
            enumerate(parameters, (int index, NamedType arg) {
              final String argName = _getSafeArgumentName(index, arg);
              final argIndex = 'args[$index]';
              indent.writeln('val $argName = ${_castForceUnwrap(argIndex, arg.type, indent)}');
              methodArguments.add(argName);
            });
          }
          final String call = onCreateCall != null
              ? onCreateCall(methodArguments, apiVarName: 'api')
              : 'api.$name(${methodArguments.join(', ')})';

          if (isAsynchronous && !isAsynchronousCallback) {
            final scope = serialBackgroundQueue != null
                ? 'CoroutineScope(Dispatchers.Unconfined)'
                : 'CoroutineScope(Dispatchers.Main)';
            indent.writeScoped('$scope.launch {', '}', () {
              indent.writeScoped('val wrapped: List<Any?> = try {', '}', () {
                if (returnType.isVoid) {
                  indent.writeln(call);
                  indent.writeln('listOf(null)');
                } else {
                  indent.writeln('listOf($call)');
                }
              }, addTrailingNewline: false);
              indent.add(' catch (exception: Throwable) ');
              indent.addScoped('{', '}', () {
                indent.writeln('${_getUtilsClassName(generatorOptions)}.wrapError(exception)');
              });
              indent.writeln('reply.reply(wrapped)');
            });
          } else if (isAsynchronous) {
            final String resultType = returnType.isVoid
                ? 'Unit'
                : _nullSafeKotlinTypeForDartType(returnType);
            indent.write(methodArguments.isNotEmpty ? '$call ' : 'api.$name');
            indent.addScoped('{ result: Result<$resultType> ->', '}', () {
              indent.writeln('val error = result.exceptionOrNull()');
              indent.writeScoped('if (error != null) {', '}', () {
                indent.writeln(
                  'reply.reply(${_getUtilsClassName(generatorOptions)}.wrapError(error))',
                );
              }, addTrailingNewline: false);
              indent.addScoped(' else {', '}', () {
                if (returnType.isVoid) {
                  indent.writeln(
                    'reply.reply(${_getUtilsClassName(generatorOptions)}.wrapResult(null))',
                  );
                } else {
                  indent.writeln('val data = result.getOrNull()');
                  indent.writeln(
                    'reply.reply(${_getUtilsClassName(generatorOptions)}.wrapResult(data))',
                  );
                }
              });
            });
          } else {
            indent.writeScoped('val wrapped: List<Any?> = try {', '}', () {
              if (returnType.isVoid) {
                indent.writeln(call);
                indent.writeln('listOf(null)');
              } else {
                indent.writeln('listOf($call)');
              }
            }, addTrailingNewline: false);
            indent.add(' catch (exception: Throwable) ');
            indent.addScoped('{', '}', () {
              indent.writeln('${_getUtilsClassName(generatorOptions)}.wrapError(exception)');
            });
            indent.writeln('reply.reply(wrapped)');
          }
        });
      }, addTrailingNewline: false);
      indent.addScoped(' else {', '}', () {
        indent.writeln('channel.setMessageHandler(null)');
      });
    });
  }

  void _writeFlutterMethod(
    Indent indent, {
    required InternalKotlinOptions generatorOptions,
    required String name,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    required String channelName,
    required String dartPackageName,
    bool isAsynchronous = true,
    bool isAsynchronousCallback = false,
    List<String> documentationComments = const <String>[],
    int? minApiRequirement,
    void Function(
          Indent indent, {
          required InternalKotlinOptions generatorOptions,
          required List<Parameter> parameters,
          required TypeDeclaration returnType,
          required String channelName,
          required String errorClassName,
          required bool isAsynchronousCallback,
        })
        onWriteBody =
        _writeFlutterMethodMessageCall,
  }) {
    _writeMethodDeclaration(
      indent,
      name: name,
      returnType: returnType,
      parameters: parameters,
      documentationComments: documentationComments,
      isAsynchronous: isAsynchronous,
      isAsynchronousCallback: isAsynchronousCallback,
      minApiRequirement: minApiRequirement,
      getArgumentName: _getSafeArgumentName,
    );

    final String errorClassName = _getErrorClassName(generatorOptions);
    indent.addScoped('{', '}', () {
      onWriteBody(
        indent,
        generatorOptions: generatorOptions,
        parameters: parameters,
        returnType: returnType,
        channelName: channelName,
        errorClassName: errorClassName,
        isAsynchronousCallback: isAsynchronousCallback,
      );
    });
  }

  static void _writeFlutterMethodMessageCall(
    Indent indent, {
    required InternalKotlinOptions generatorOptions,
    required List<Parameter> parameters,
    required TypeDeclaration returnType,
    required String channelName,
    required String errorClassName,
    bool isAsynchronousCallback = false,
  }) {
    String sendArgument;

    if (parameters.isEmpty) {
      sendArgument = 'null';
    } else {
      final Iterable<String> enumSafeArgNames = indexMap(
        parameters,
        (int count, NamedType type) => _getEnumSafeArgumentExpression(count, type),
      );
      sendArgument = 'listOf(${enumSafeArgNames.join(', ')})';
    }

    String resumeSuccess(String valStr) => isAsynchronousCallback
        ? 'callback(Result.success($valStr))'
        : 'continuation.resume($valStr)';
    String resumeError(String errorExpr) => isAsynchronousCallback
        ? 'callback(Result.failure($errorExpr))'
        : 'continuation.resumeWithException($errorExpr)';

    void sendBlock() {
      const channel = 'channel';
      indent.writeln('val channelName = "$channelName"');
      indent.writeln(
        'val $channel = BasicMessageChannel<Any?>(binaryMessenger, channelName, codec)',
      );
      indent.writeScoped('$channel.send($sendArgument) {', '}', () {
        indent.writeScoped('if (it is List<*>) {', '} ', () {
          indent.writeScoped('if (it.size > 1) {', '} ', () {
            indent.writeln(
              resumeError('$errorClassName(it[0] as String, it[1] as String, it[2] as String?)'),
            );
          }, addTrailingNewline: false);
          if (!returnType.isNullable && !returnType.isVoid) {
            indent.addScoped('else if (it[0] == null) {', '} ', () {
              indent.writeln(
                resumeError(
                  '$errorClassName("null-error", "Flutter api returned null value for non-null return value.", "")',
                ),
              );
            }, addTrailingNewline: false);
          }
          indent.addScoped('else {', '}', () {
            if (returnType.isVoid) {
              indent.writeln(resumeSuccess('Unit'));
            } else {
              indent.writeln('val output = ${_cast(indent, 'it[0]', type: returnType)}');

              indent.writeln(resumeSuccess('output'));
            }
          });
        }, addTrailingNewline: false);
        indent.addScoped('else {', '} ', () {
          indent.writeln(
            resumeError(
              '${_getUtilsClassName(generatorOptions)}.createConnectionError(channelName)',
            ),
          );
        });
      });
    }

    if (isAsynchronousCallback) {
      sendBlock();
    } else {
      indent.writeScoped('return suspendCancellableCoroutine { continuation ->', '}', () {
        sendBlock();
      });
    }
  }

  void _writeProxyApiRegistrar(
    Indent indent, {
    required InternalKotlinOptions generatorOptions,
    required Iterable<AstProxyApi> allProxyApis,
  }) {
    final String registrarName = proxyApiRegistrarName(generatorOptions);
    final String instanceManagerName = kotlinInstanceManagerClassName(generatorOptions);
    final instanceManagerApiName = '${instanceManagerName}Api';

    addDocumentationComments(indent, <String>[
      ' Provides implementations for each ProxyApi implementation and provides access to resources',
      ' needed by any implementation.',
    ], _docCommentSpec);
    indent.writeScoped(
      'abstract class $registrarName(val binaryMessenger: BinaryMessenger) {',
      '}',
      () {
        addDocumentationComments(indent, <String>[
          ' Whether APIs should ignore calling to Dart.',
        ], _docCommentSpec);
        indent.writeln('public var ignoreCallsToDart = false');
        indent.format('''
          val instanceManager: $instanceManagerName
          private var _codec: MessageCodec<Any?>? = null
          val codec: MessageCodec<Any?>
            get() {
              if (_codec == null) {
                _codec = ${proxyApiCodecName(generatorOptions)}(this)
              }
              return _codec!!
            }

          init {
            val api = $instanceManagerApiName(binaryMessenger)
            instanceManager = $instanceManagerName.create(
              object : $instanceManagerName.PigeonFinalizationListener {
                override fun onFinalize(identifier: Long) {
                  api.removeStrongReference(identifier) {
                    if (it.isFailure) {
                      Log.e(
                        "${proxyApiClassNamePrefix}ProxyApiRegistrar",
                        "Failed to remove Dart strong reference with identifier: \$identifier"
                      )
                    }
                  }
                }
              }
            )
          }''');
        for (final api in allProxyApis) {
          _writeMethodDeclaration(
            indent,
            name: 'get$hostProxyApiPrefix${api.name}',
            isAbstract: api.hasAnyHostMessageCalls() || api.unattachedFields.isNotEmpty,
            isOpen: !api.hasAnyHostMessageCalls() && api.unattachedFields.isEmpty,
            documentationComments: <String>[
              ' An implementation of [$hostProxyApiPrefix${api.name}] used to add a new Dart instance of',
              ' `${api.name}` to the Dart `InstanceManager`.',
            ],
            returnType: TypeDeclaration(
              baseName: '$hostProxyApiPrefix${api.name}',
              isNullable: false,
            ),
            parameters: <Parameter>[],
          );

          // Use the default API implementation if this API does not have any
          // methods to implement.
          if (!api.hasMethodsRequiringImplementation()) {
            indent.writeScoped('{', '}', () {
              indent.writeln('return $hostProxyApiPrefix${api.name}(this)');
            });
          }
          indent.newln();
        }

        indent.writeScoped('fun setUp() {', '}', () {
          indent.writeln(
            '$instanceManagerApiName.setUpMessageHandlers(binaryMessenger, instanceManager)',
          );
          for (final api in allProxyApis) {
            final bool hasHostMessageCalls =
                api.constructors.isNotEmpty ||
                api.attachedFields.isNotEmpty ||
                api.hostMethods.isNotEmpty;
            if (hasHostMessageCalls) {
              indent.writeln(
                '$hostProxyApiPrefix${api.name}.setUpMessageHandlers(binaryMessenger, get$hostProxyApiPrefix${api.name}())',
              );
            }
          }
        });

        indent.writeScoped('fun tearDown() {', '}', () {
          indent.writeln('$instanceManagerApiName.setUpMessageHandlers(binaryMessenger, null)');
          for (final api in allProxyApis) {
            if (api.hasAnyHostMessageCalls()) {
              indent.writeln(
                '$hostProxyApiPrefix${api.name}.setUpMessageHandlers(binaryMessenger, null)',
              );
            }
          }
        });
      },
    );
  }

  // Writes the abstract method that instantiates a new instance of the Kotlin
  // class.
  void _writeProxyApiConstructorAbstractMethods(
    Indent indent,
    AstProxyApi api, {
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final Constructor constructor in api.constructors) {
      _writeMethodDeclaration(
        indent,
        name: constructor.name.isNotEmpty
            ? constructor.name
            : '${classMemberNamePrefix}defaultConstructor',
        returnType: apiAsTypeDeclaration,
        documentationComments: constructor.documentationComments,
        minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
          apiAsTypeDeclaration,
          ...constructor.parameters.map((Parameter parameter) => parameter.type),
        ])?.version,
        isAbstract: true,
        parameters: <Parameter>[
          ...api.unattachedFields.map((ApiField field) {
            return Parameter(name: field.name, type: field.type);
          }),
          ...constructor.parameters,
        ],
      );
      indent.newln();
    }
  }

  // Writes the abstract method that handles instantiating an attached field.
  void _writeProxyApiAttachedFieldAbstractMethods(
    Indent indent,
    AstProxyApi api, {
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final ApiField field in api.attachedFields) {
      _writeMethodDeclaration(
        indent,
        name: field.name,
        documentationComments: field.documentationComments,
        returnType: field.type,
        isAbstract: true,
        minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
          apiAsTypeDeclaration,
          field.type,
        ])?.version,
        parameters: <Parameter>[
          if (!field.isStatic)
            Parameter(name: '${classMemberNamePrefix}instance', type: apiAsTypeDeclaration),
        ],
      );
      indent.newln();
    }
  }

  // Writes the abstract method that handles accessing an unattached field.
  void _writeProxyApiUnattachedFieldAbstractMethods(
    Indent indent,
    AstProxyApi api, {
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final ApiField field in api.unattachedFields) {
      _writeMethodDeclaration(
        indent,
        name: field.name,
        documentationComments: field.documentationComments,
        returnType: field.type,
        isAbstract: true,
        minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
          apiAsTypeDeclaration,
          field.type,
        ])?.version,
        parameters: <Parameter>[
          Parameter(name: '${classMemberNamePrefix}instance', type: apiAsTypeDeclaration),
        ],
      );
      indent.newln();
    }
  }

  // Writes the abstract method that handles making a call from for a host
  // method.
  void _writeProxyApiHostMethodAbstractMethods(
    Indent indent,
    AstProxyApi api, {
    required TypeDeclaration apiAsTypeDeclaration,
  }) {
    for (final Method method in api.hostMethods) {
      _writeMethodDeclaration(
        indent,
        name: method.name,
        returnType: method.returnType,
        documentationComments: method.documentationComments,
        isAsynchronous: method.isAsynchronous,
        isAsynchronousCallback: true,
        isAbstract: true,
        minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
          if (!method.isStatic) apiAsTypeDeclaration,
          method.returnType,
          ...method.parameters.map((Parameter p) => p.type),
        ])?.version,
        parameters: <Parameter>[
          if (!method.isStatic)
            Parameter(name: '${classMemberNamePrefix}instance', type: apiAsTypeDeclaration),
          ...method.parameters,
        ],
      );
      indent.newln();
    }
  }

  // Writes the `..setUpMessageHandler` method to ensure incoming messages are
  // handled by the correct abstract host methods.
  void _writeProxyApiMessageHandlerMethod(
    Indent indent,
    AstProxyApi api, {
    required TypeDeclaration apiAsTypeDeclaration,
    required String kotlinApiName,
    required String dartPackageName,
    required String fullKotlinClassName,
    required InternalKotlinOptions generatorOptions,
  }) {
    indent.writeln('@Suppress("LocalVariableName")');
    indent.writeScoped(
      'fun setUpMessageHandlers(binaryMessenger: BinaryMessenger, api: $kotlinApiName?) {',
      '}',
      () {
        indent.writeln(
          'val codec = api?.pigeonRegistrar?.codec ?: ${generatorOptions.fileSpecificClassNameComponent}$_codecName()',
        );
        void writeWithApiCheckIfNecessary(
          List<TypeDeclaration> types, {
          required String channelName,
          required void Function() onWrite,
        }) {
          final ({TypeDeclaration type, int version})? typeWithRequirement =
              _findAndroidHighestApiRequirement(types);
          if (typeWithRequirement != null) {
            final int apiRequirement = typeWithRequirement.version;
            indent.writeScoped(
              'if (android.os.Build.VERSION.SDK_INT >= $apiRequirement) {',
              '}',
              onWrite,
              addTrailingNewline: false,
            );
            indent.writeScoped(' else {', '}', () {
              final String className =
                  typeWithRequirement.type.associatedProxyApi!.kotlinOptions?.fullClassName ??
                  typeWithRequirement.type.baseName;
              indent.format('''
                val channel = BasicMessageChannel<Any?>(
                  binaryMessenger,
                  "$channelName",
                  codec
                )
                if (api != null) {
                  channel.setMessageHandler { _, reply ->
                    reply.reply(${_getUtilsClassName(generatorOptions)}.wrapError(UnsupportedOperationException(
                      "Call references class `$className`, which requires api version $apiRequirement."
                    )))
                  }
                } else {
                  channel.setMessageHandler(null)
                }''');
            });
          } else {
            onWrite();
          }
        }

        for (final Constructor constructor in api.constructors) {
          final String name = constructor.name.isNotEmpty
              ? constructor.name
              : '${classMemberNamePrefix}defaultConstructor';
          final String channelName = makeChannelNameWithStrings(
            apiName: api.name,
            methodName: name,
            dartPackageName: dartPackageName,
          );
          writeWithApiCheckIfNecessary(
            <TypeDeclaration>[
              apiAsTypeDeclaration,
              ...api.unattachedFields.map((ApiField f) => f.type),
              ...constructor.parameters.map((Parameter p) => p.type),
            ],
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: name,
                channelName: channelName,
                taskQueueType: TaskQueueType.serial,
                returnType: const TypeDeclaration.voidDeclaration(),
                onCreateCall: (List<String> methodParameters, {required String apiVarName}) {
                  return '$apiVarName.pigeonRegistrar.instanceManager.addDartCreatedInstance('
                      '$apiVarName.$name(${methodParameters.skip(1).join(',')}), ${methodParameters.first})';
                },
                parameters: <Parameter>[
                  Parameter(
                    name: '${classMemberNamePrefix}identifier',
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
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: field.name,
                channelName: channelName,
                taskQueueType: TaskQueueType.serial,
                returnType: const TypeDeclaration.voidDeclaration(),
                onCreateCall: (List<String> methodParameters, {required String apiVarName}) {
                  final String param = methodParameters.length > 1 ? methodParameters.first : '';
                  return '$apiVarName.pigeonRegistrar.instanceManager.addDartCreatedInstance('
                      '$apiVarName.${field.name}($param), ${methodParameters.last})';
                },
                parameters: <Parameter>[
                  if (!field.isStatic)
                    Parameter(name: '${classMemberNamePrefix}instance', type: apiAsTypeDeclaration),
                  Parameter(
                    name: '${classMemberNamePrefix}identifier',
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
              if (!method.isStatic) apiAsTypeDeclaration,
              method.returnType,
              ...method.parameters.map((Parameter p) => p.type),
            ],
            channelName: channelName,
            onWrite: () {
              _writeHostMethodMessageHandler(
                indent,
                generatorOptions: generatorOptions,
                name: method.name,
                channelName: makeChannelName(api, method, dartPackageName),
                taskQueueType: method.taskQueueType,
                returnType: method.returnType,
                isAsynchronous: method.isAsynchronous,
                isAsynchronousCallback: true,
                parameters: <Parameter>[
                  if (!method.isStatic)
                    Parameter(
                      name: '${classMemberNamePrefix}instance',
                      type: TypeDeclaration(
                        baseName: fullKotlinClassName,
                        isNullable: false,
                        associatedProxyApi: api,
                      ),
                    ),
                  ...method.parameters,
                ],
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
    required InternalKotlinOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
    required String newInstanceMethodName,
    required String dartPackageName,
  }) {
    indent.writeln('@Suppress("LocalVariableName", "FunctionName")');
    _writeFlutterMethod(
      indent,
      generatorOptions: generatorOptions,
      name: newInstanceMethodName,
      returnType: const TypeDeclaration.voidDeclaration(),
      isAsynchronousCallback: true,
      documentationComments: <String>[
        ' Creates a Dart instance of ${api.name} and attaches it to [${classMemberNamePrefix}instanceArg].',
      ],
      channelName: makeChannelNameWithStrings(
        apiName: api.name,
        methodName: newInstanceMethodName,
        dartPackageName: dartPackageName,
      ),
      minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
        apiAsTypeDeclaration,
        ...api.unattachedFields.map((ApiField field) => field.type),
      ])?.version,
      dartPackageName: dartPackageName,
      parameters: <Parameter>[
        Parameter(
          name: '${classMemberNamePrefix}instance',
          type: TypeDeclaration(baseName: api.name, isNullable: false, associatedProxyApi: api),
        ),
      ],
      onWriteBody:
          (
            Indent indent, {
            required InternalKotlinOptions generatorOptions,
            required List<Parameter> parameters,
            required TypeDeclaration returnType,
            required String channelName,
            required String errorClassName,
            required bool isAsynchronousCallback,
          }) {
            indent.writeScoped('if (pigeonRegistrar.ignoreCallsToDart) {', '}', () {
              indent.format(
                '''
              callback(
                  Result.failure(
                      $errorClassName("ignore-calls-error", "Calls to Dart are being ignored.", "")))''',
              );
            }, addTrailingNewline: false);
            indent.writeScoped(
              ' else if (pigeonRegistrar.instanceManager.containsInstance(${classMemberNamePrefix}instanceArg)) {',
              '}',
              () {
                indent.writeln('callback(Result.success(Unit))');
              },
              addTrailingNewline: false,
            );
            indent.writeScoped(' else {', '}', () {
              if (api.hasCallbackConstructor()) {
                indent.writeln(
                  'val ${classMemberNamePrefix}identifierArg = pigeonRegistrar.instanceManager.addHostCreatedInstance(${classMemberNamePrefix}instanceArg)',
                );
                enumerate(api.unattachedFields, (int index, ApiField field) {
                  final String argName = _getSafeArgumentName(index, field);
                  indent.writeln(
                    'val $argName = ${field.name}(${classMemberNamePrefix}instanceArg)',
                  );
                });

                indent.writeln('val binaryMessenger = pigeonRegistrar.binaryMessenger');
                indent.writeln('val codec = pigeonRegistrar.codec');
                _writeFlutterMethodMessageCall(
                  indent,
                  generatorOptions: generatorOptions,
                  returnType: returnType,
                  channelName: channelName,
                  errorClassName: errorClassName,
                  isAsynchronousCallback: true,
                  parameters: <Parameter>[
                    Parameter(
                      name: '${classMemberNamePrefix}identifier',
                      type: const TypeDeclaration(baseName: 'int', isNullable: false),
                    ),
                    ...api.unattachedFields.map((ApiField field) {
                      return Parameter(name: field.name, type: field.type);
                    }),
                  ],
                );
              } else {
                indent.format(
                  '''
              callback(
                  Result.failure(
                      $errorClassName("new-instance-error", "Attempting to create a new Dart instance of ${api.name}, but the class has a nonnull callback method.", "")))''',
                );
              }
            });
          },
    );
    indent.newln();
  }

  // Writes the Flutter methods that call back to Dart.
  void _writeProxyApiFlutterMethods(
    Indent indent,
    AstProxyApi api, {
    required InternalKotlinOptions generatorOptions,
    required TypeDeclaration apiAsTypeDeclaration,
    required String dartPackageName,
  }) {
    for (final Method method in api.flutterMethods) {
      _writeFlutterMethod(
        indent,
        generatorOptions: generatorOptions,
        name: method.name,
        returnType: method.returnType,
        channelName: makeChannelName(api, method, dartPackageName),
        dartPackageName: dartPackageName,
        isAsynchronousCallback: true,
        documentationComments: method.documentationComments,
        minApiRequirement: _findAndroidHighestApiRequirement(<TypeDeclaration>[
          apiAsTypeDeclaration,
          method.returnType,
          ...method.parameters.map((Parameter parameter) => parameter.type),
        ])?.version,
        parameters: <Parameter>[
          Parameter(
            name: '${classMemberNamePrefix}instance',
            type: TypeDeclaration(baseName: api.name, isNullable: false, associatedProxyApi: api),
          ),
          ...method.parameters,
        ],
        onWriteBody:
            (
              Indent indent, {
              required InternalKotlinOptions generatorOptions,
              required List<Parameter> parameters,
              required TypeDeclaration returnType,
              required String channelName,
              required String errorClassName,
              required bool isAsynchronousCallback,
            }) {
              indent.writeScoped('if (pigeonRegistrar.ignoreCallsToDart) {', '}', () {
                indent.format('''
                callback(
                    Result.failure(
                        $errorClassName("ignore-calls-error", "Calls to Dart are being ignored.", "")))
                return''');
              }, addTrailingNewline: false);
              indent.writeScoped(
                ' else if (!pigeonRegistrar.instanceManager.containsInstance(${classMemberNamePrefix}instanceArg)) {',
                '}',
                () {
                  indent.format('''
                callback(
                    Result.failure(
                        $errorClassName("missing-instance-error", "Callback to `${api.name}.${method.name}` failed because native instance was not in the instance manager.", "")))
                return''');
                },
              );
              indent.writeln('val binaryMessenger = pigeonRegistrar.binaryMessenger');
              indent.writeln('val codec = pigeonRegistrar.codec');
              _writeFlutterMethodMessageCall(
                indent,
                generatorOptions: generatorOptions,
                returnType: returnType,
                channelName: channelName,
                errorClassName: errorClassName,
                isAsynchronousCallback: true,
                parameters: parameters,
              );
            },
      );
      indent.newln();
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
      indent.writeln('@Suppress("FunctionName")');
      final apiName = '$hostProxyApiPrefix$name';
      _writeMethodDeclaration(
        indent,
        name: '${classMemberNamePrefix}get$apiName',
        documentationComments: <String>[
          ' An implementation of [$apiName] used to access callback methods',
        ],
        returnType: TypeDeclaration(baseName: apiName, isNullable: false),
        parameters: <Parameter>[],
      );

      indent.writeScoped('{', '}', () {
        indent.writeln('return pigeonRegistrar.get$apiName()');
      });
      indent.newln();
    }
  }
}

({TypeDeclaration type, int version})? _findAndroidHighestApiRequirement(
  Iterable<TypeDeclaration> types,
) {
  return findHighestApiRequirement(
    types,
    onGetApiRequirement: (TypeDeclaration type) {
      return type.associatedProxyApi?.kotlinOptions?.minAndroidApi;
    },
    onCompare: (int first, int second) => first.compareTo(second),
  );
}

String _getErrorClassName(InternalKotlinOptions generatorOptions) =>
    generatorOptions.errorClassName ?? 'FlutterError';

/// Calculates the name of the private utils class that will be generated for
/// the file.
String _getUtilsClassName(InternalKotlinOptions options) {
  return toUpperCamelCase('${options.fileSpecificClassNameComponent ?? ''}PigeonUtils');
}

/// Calculates the name of the private engine key helper generated for the file.
///
/// Private top-level Kotlin classes still compile to package-level JVM classes,
/// so the name must be file-specific to avoid clashes between generated files.
String _getEngineKeysClassName(InternalKotlinOptions options) {
  return toUpperCamelCase('${options.fileSpecificClassNameComponent ?? ''}PigeonEngineKeys');
}

String _getArgumentName(int count, NamedType argument) =>
    argument.name.isEmpty ? 'arg$count' : argument.name;

/// Returns an argument name that can be used in a context where it is possible to collide
/// and append `.index` to enums.
String _getEnumSafeArgumentExpression(int count, NamedType argument) {
  return '${_getArgumentName(count, argument)}Arg';
}

/// Returns an argument name that can be used in a context where it is possible to collide.
String _getSafeArgumentName(int count, NamedType argument) =>
    '${_getArgumentName(count, argument)}Arg';

String _castForceUnwrap(String value, TypeDeclaration type, Indent indent) {
  return _cast(indent, value, type: type);
}

/// Converts a [List] of [TypeDeclaration]s to a comma separated [String] to be
/// used in Kotlin code.
String _flattenTypeArguments(List<TypeDeclaration> args) {
  return args.map(_kotlinTypeForDartType).join(', ');
}

String _kotlinTypeForBuiltinGenericDartType(TypeDeclaration type) {
  if (type.typeArguments.isEmpty) {
    switch (type.baseName) {
      case 'List':
        return 'List<Any?>';
      case 'Map':
        return 'Map<Any, Any?>';
      default:
        return 'Any';
    }
  } else {
    switch (type.baseName) {
      case 'List':
        return 'List<${_nullSafeKotlinTypeForDartType(type.typeArguments.first)}>';
      case 'Map':
        return 'Map<${_nullSafeKotlinTypeForDartType(type.typeArguments.first)}, ${_nullSafeKotlinTypeForDartType(type.typeArguments.last)}>';
      default:
        return '${type.baseName}<${_flattenTypeArguments(type.typeArguments)}>';
    }
  }
}

String? _kotlinTypeForBuiltinDartType(TypeDeclaration type) {
  const kotlinTypeForDartTypeMap = <String, String>{
    'void': 'Void',
    'bool': 'Boolean',
    'String': 'String',
    'int': 'Long',
    'double': 'Double',
    'Uint8List': 'ByteArray',
    'Int32List': 'IntArray',
    'Int64List': 'LongArray',
    'Float32List': 'FloatArray',
    'Float64List': 'DoubleArray',
    'Object': 'Any',
  };
  if (kotlinTypeForDartTypeMap.containsKey(type.baseName)) {
    return kotlinTypeForDartTypeMap[type.baseName];
  } else if (type.baseName == 'List' || type.baseName == 'Map') {
    return _kotlinTypeForBuiltinGenericDartType(type);
  } else {
    return null;
  }
}

String? _kotlinTypeForProxyApiType(TypeDeclaration type) {
  if (type.isProxyApi) {
    return type.associatedProxyApi!.kotlinOptions?.fullClassName ?? type.associatedProxyApi!.name;
  }

  return null;
}

String _kotlinTypeForDartType(TypeDeclaration type) {
  return _kotlinTypeForBuiltinDartType(type) ?? _kotlinTypeForProxyApiType(type) ?? type.baseName;
}

String _nullSafeKotlinTypeForDartType(TypeDeclaration type) {
  final nullSafe = type.isNullable ? '?' : '';
  return '${_kotlinTypeForDartType(type)}$nullSafe';
}

/// Returns an expression to cast [variable] to [kotlinType].
String _cast(Indent indent, String variable, {required TypeDeclaration type}) {
  // Special-case Any, since no-op casts cause warnings.
  final String typeString = _kotlinTypeForDartType(type);
  if (type.isNullable && typeString == 'Any') {
    return variable;
  }
  return '$variable as ${_nullSafeKotlinTypeForDartType(type)}';
}

/// The name of the object that encodes and decodes the buffers of the hybrid
/// native interop transport.
String _interopCodecName(InternalKotlinOptions options) =>
    '${options.fileSpecificClassNameComponent ?? ''}PigeonInteropCodec';

/// The Kotlin type of a value of [type] that the hybrid native interop
/// transport passes directly.
///
/// Enums are passed as their raw index, with [nativeInteropNullEnumIndex] for
/// null.
String _hybridDirectKotlinType(TypeDeclaration type) =>
    type.isEnum ? 'Long' : _nullSafeKotlinTypeForDartType(type);

/// Converts [value], a direct value of [type] passed by the hybrid native
/// interop transport, to the type the API uses.
String _hybridDirectToKotlin(String value, TypeDeclaration type) {
  if (!type.isEnum) {
    return value;
  }
  final ofRaw = '${type.baseName}.ofRaw($value.toInt())';
  return type.isNullable
      ? 'if ($value == ${nativeInteropNullEnumIndex}L) null else $ofRaw'
      : '$ofRaw!!';
}

/// Converts [value] of [type] to the direct value that the hybrid native
/// interop transport passes.
String _kotlinToHybridDirect(String value, TypeDeclaration type) {
  if (!type.isEnum) {
    return value;
  }
  return type.isNullable
      ? '($value?.raw?.toLong() ?: ${nativeInteropNullEnumIndex}L)'
      : '$value.raw.toLong()';
}

/// The parameter list of the hybrid native interop entry point for
/// [parameters].
String _hybridEntryPointParameters(List<Parameter> parameters) {
  final signature = <String>[
    for (final (int index, Parameter parameter) in parameters.indexed)
      if (isNativeInteropDirectType(parameter.type))
        '${_getArgumentName(index, parameter)}: ${_hybridDirectKotlinType(parameter.type)}',
    if (nativeInteropEncodedParameters(parameters).isNotEmpty)
      '$nativeInteropArgsParameterName: ByteArray',
  ];
  return signature.join(', ');
}

/// The return type suffix of the hybrid native interop entry point for
/// [returnType], including the leading `: `, or an empty string for `void`.
String _hybridEntryPointReturnType(TypeDeclaration returnType) {
  if (returnType.isVoid) {
    return '';
  }
  return nativeInteropReturnsBuffer(returnType)
      ? ': ByteArray?'
      : ': ${_hybridDirectKotlinType(returnType)}';
}
