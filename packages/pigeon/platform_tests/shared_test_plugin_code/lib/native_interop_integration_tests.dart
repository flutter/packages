// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: unused_local_variable

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'native_interop_test_types.dart';
import 'src/generated/native_interop_tests.gen.dart';
import 'src/generated/native_interop_tests.native_interop.gen.dart';

/// Possible host languages that test can target.
enum TargetGenerator {
  /// The Windows C++ generator.
  cpp,

  /// The Linux GObject generator.
  gobject,

  /// The Android Java generator.
  java,

  /// The Android Kotlin generator.
  kotlin,

  /// The iOS Objective-C generator.
  objc,

  /// The iOS or macOS Swift generator.
  swift,
}

/// Host languages that support generating Proxy APIs.
const Set<TargetGenerator> proxyApiSupportedLanguages = <TargetGenerator>{
  TargetGenerator.kotlin,
  TargetGenerator.swift,
};

/// Sets up and runs the integration tests.
void runPigeonNativeInteropIntegrationTests(TargetGenerator targetGenerator) {
  if (targetGenerator != TargetGenerator.kotlin && targetGenerator != TargetGenerator.swift) {
    return;
  }

  group('FFI/JNIHost sync API tests', () {
    testWidgets('basic void->void call works', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      try {
        api!.noop();
      } catch (e) {
        fail(e.toString());
      }
    });

    testWidgets('all datatypes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllTypes echoObject = api!.echoAllTypes(genericNativeInteropAllTypes);
      expect(echoObject, genericNativeInteropAllTypes);
    });

    testWidgets('lists and typed data keep their types', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllTypes echoObject = api!.echoAllTypes(genericNativeInteropAllTypes);
      // Swift represents both `List<int>` and `Int64List` as `[Int64]`, so this
      // checks that each still crosses as the type that it was declared as.
      expect(echoObject.intList, isNot(isA<Int64List>()));
      expect(echoObject.doubleList, isNot(isA<Float64List>()));
      expect(echoObject.a8ByteArray, isA<Int64List>());
      expect(echoObject.aFloat32Array, isA<Float32List>());
      expect(echoObject.aFloatArray, isA<Float64List>());
    });

    testWidgets('all nullable datatypes serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllNullableTypes? echoObject = api!.echoAllNullableTypes(
        recursiveNativeInteropAllNullableTypes,
      );

      expect(echoObject, recursiveNativeInteropAllNullableTypes);
    });

    testWidgets('all null datatypes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final allTypesNull = NativeInteropAllNullableTypes();

      final NativeInteropAllNullableTypes? echoNullFilledClass = api!.echoAllNullableTypes(
        allTypesNull,
      );
      expect(allTypesNull, echoNullFilledClass);
    });

    testWidgets('Classes with list of null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final listTypes = NativeInteropAllNullableTypes(list: <String?>['String', null]);

      final NativeInteropAllNullableTypes? echoNullFilledClass = api!.echoAllNullableTypes(
        listTypes,
      );

      expect(listTypes, echoNullFilledClass);
    });

    testWidgets('Classes with map of null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final listTypes = NativeInteropAllNullableTypes(
        map: <String?, String?>{'String': 'string', 'null': null},
      );

      final NativeInteropAllNullableTypes? echoNullFilledClass = api!.echoAllNullableTypes(
        listTypes,
      );

      expect(listTypes, echoNullFilledClass);
    });

    testWidgets('all nullable datatypes without recursion serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllNullableTypesWithoutRecursion? echoObject = api!
          .echoAllNullableTypesWithoutRecursion(
            genericNativeInteropAllNullableTypesWithoutRecursion,
          );

      expect(echoObject, genericNativeInteropAllNullableTypesWithoutRecursion);
    });

    testWidgets('all null datatypes without recursion serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final allTypesNull = NativeInteropAllNullableTypesWithoutRecursion();

      final NativeInteropAllNullableTypesWithoutRecursion? echoNullFilledClass = api!
          .echoAllNullableTypesWithoutRecursion(allTypesNull);
      expect(allTypesNull, echoNullFilledClass);
    });

    testWidgets('Classes without recursion with list of null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final listTypes = NativeInteropAllNullableTypesWithoutRecursion(
        list: <String?>['String', null],
      );

      final NativeInteropAllNullableTypesWithoutRecursion? echoNullFilledClass = api!
          .echoAllNullableTypesWithoutRecursion(listTypes);

      expect(listTypes, echoNullFilledClass);
    });

    testWidgets('Classes without recursion with map of null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final listTypes = NativeInteropAllNullableTypesWithoutRecursion(
        map: <String?, String?>{'String': 'string', 'null': null},
      );

      final NativeInteropAllNullableTypesWithoutRecursion? echoNullFilledClass = api!
          .echoAllNullableTypesWithoutRecursion(listTypes);

      expect(listTypes, echoNullFilledClass);
    });

    testWidgets('errors are returned correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(() => api!.throwError(), throwsA(isA<PlatformException>()));
    });

    testWidgets('errors are returned from void methods correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(() => api!.throwErrorFromVoid(), throwsA(isA<PlatformException>()));
    });

    testWidgets('flutter errors are returned correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      expect(
        () => api!.throwFlutterError(),
        throwsA(
          (dynamic e) =>
              e is PlatformException &&
              e.code == 'code' &&
              e.message == 'message' &&
              e.details == 'details',
        ),
      );
    });

    testWidgets('nested objects can be sent correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final NativeInteropAllClassesWrapper classWrapper = classWrapperMaker();
      final String? receivedString = api!.extractNestedNullableString(classWrapper);
      expect(receivedString, classWrapper.allNullableTypes.aNullableString);
    });

    testWidgets('nested objects can be received correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentString = 'Some string';
      final NativeInteropAllClassesWrapper receivedObject = api!.createNestedNullableString(
        sentString,
      );
      expect(receivedObject.allNullableTypes.aNullableString, sentString);
    });

    testWidgets('nested classes can serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final NativeInteropAllClassesWrapper classWrapper = classWrapperMaker();
      final NativeInteropAllClassesWrapper receivedClassWrapper = api!.echoClassWrapper(
        classWrapper,
      );

      expect(classWrapper, receivedClassWrapper);
    });

    testWidgets('nested null classes can serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final NativeInteropAllClassesWrapper classWrapper = classWrapperMaker();

      classWrapper.allTypes = null;

      final NativeInteropAllClassesWrapper receivedClassWrapper = api!.echoClassWrapper(
        classWrapper,
      );
      expect(classWrapper, receivedClassWrapper);
    });

    testWidgets('sealed classes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final NativeInteropSealedClass sealedClass in sealedClasses) {
        expect(api!.echoSealedClass(sealedClass), sealedClass);
      }
    });

    testWidgets('nullable sealed classes serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final NativeInteropSealedClass sealedClass in sealedClasses) {
        expect(api!.echoNullableSealedClass(sealedClass), sealedClass);
      }
      expect(api!.echoNullableSealedClass(null), isNull);
    });

    testWidgets('sealed classes in lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(api!.echoSealedClassList(sealedClasses), sealedClasses);
    });

    testWidgets('sealed classes in class fields serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final NativeInteropSealedClassWrapper wrapper = sealedClassWrapperMaker();

      expect(api!.echoSealedClassWrapper(wrapper), wrapper);

      wrapper.nullableSealedClass = null;
      expect(api.echoSealedClassWrapper(wrapper), wrapper);
    });

    testWidgets('Arguments of multiple types serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const aNullableString = 'this is a String';
      const aNullableBool = false;
      const int aNullableInt = regularInt;

      final NativeInteropAllNullableTypesWithoutRecursion echoObject = api!
          .sendMultipleNullableTypesWithoutRecursion(aNullableBool, aNullableInt, aNullableString);
      expect(echoObject.aNullableInt, aNullableInt);
      expect(echoObject.aNullableBool, aNullableBool);
      expect(echoObject.aNullableString, aNullableString);
    });

    testWidgets('Arguments of multiple null types serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllNullableTypes echoNullFilledClass = api!.sendMultipleNullableTypes(
        null,
        null,
        null,
      );
      expect(echoNullFilledClass.aNullableInt, null);
      expect(echoNullFilledClass.aNullableBool, null);
      expect(echoNullFilledClass.aNullableString, null);
    });

    testWidgets(
      'Arguments of multiple types serialize and deserialize correctly (WithoutRecursion)',
      (WidgetTester _) async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
        const aNullableString = 'this is a String';
        const aNullableBool = false;
        const int aNullableInt = regularInt;

        final NativeInteropAllNullableTypesWithoutRecursion echoObject = api!
            .sendMultipleNullableTypesWithoutRecursion(
              aNullableBool,
              aNullableInt,
              aNullableString,
            );
        expect(echoObject.aNullableInt, aNullableInt);
        expect(echoObject.aNullableBool, aNullableBool);
        expect(echoObject.aNullableString, aNullableString);
      },
    );

    testWidgets(
      'Arguments of multiple null types serialize and deserialize correctly (WithoutRecursion)',
      (WidgetTester _) async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

        final NativeInteropAllNullableTypesWithoutRecursion echoNullFilledClass = api!
            .sendMultipleNullableTypesWithoutRecursion(null, null, null);
        expect(echoNullFilledClass.aNullableInt, null);
        expect(echoNullFilledClass.aNullableBool, null);
        expect(echoNullFilledClass.aNullableString, null);
      },
    );

    testWidgets('Int serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const int sentInt = regularInt;
      final int receivedInt = api!.echoInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Int64 serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = biggerThanBigInt;
      final int receivedInt = api!.echoInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Doubles serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentDouble = 2.0694;
      final double receivedDouble = api!.echoDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('booleans serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final sentBool in <bool>[true, false]) {
        final bool receivedBool = api!.echoBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('strings serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const sentString = 'default';
      final String receivedString = api!.echoString(sentString);
      expect(receivedString, sentString);
    });

    testWidgets('Uint8List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List receivedUint8List = api!.echoUint8List(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('Int32List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentInt32List = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List receivedInt32List = api!.echoInt32List(sentInt32List);
      expect(receivedInt32List, sentInt32List);
    });

    testWidgets('Int64List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentInt64List = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List receivedInt64List = api!.echoInt64List(sentInt64List);
      expect(receivedInt64List, sentInt64List);
    });

    testWidgets('Float32List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentFloat32List = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List receivedFloat32List = api!.echoFloat32List(sentFloat32List);
      expect(receivedFloat32List, sentFloat32List);
    });

    testWidgets('Float64List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentFloat64List = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List receivedFloat64List = api!.echoFloat64List(sentFloat64List);
      expect(receivedFloat64List, sentFloat64List);
    });

    testWidgets('strings as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const Object sentString = "I'm a computer";
      final Object receivedString = api!.echoObject(sentString);
      expect(receivedString, sentString);
    });

    testWidgets('integers as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const Object sentInt = regularInt;
      final Object receivedInt = api!.echoObject(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('booleans as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const Object sentBool = true;
      final Object receivedBool = api!.echoObject(sentBool);
      expect(receivedBool, sentBool);
    });

    testWidgets('double as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const Object sentDouble = 2.0694;
      final Object receivedDouble = api!.echoObject(sentDouble);
      expect(receivedDouble, sentDouble);

      const Object sentWholeDouble = 3.0;
      final Object receivedWholeDouble = api.echoObject(sentWholeDouble);
      expect(receivedWholeDouble, isA<double>());
      expect(receivedWholeDouble, sentWholeDouble);
    });

    testWidgets('Uint8List as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object sentUint8List = Uint8List.fromList(<int>[1, 2, 3]);
      final Object receivedUint8List = api!.echoObject(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('Int32List as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object sentInt32List = Int32List.fromList(<int>[1, 2, 3]);
      final Object receivedInt32List = api!.echoObject(sentInt32List);
      expect(receivedInt32List, sentInt32List);
    });

    testWidgets('Int64List as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object sentInt64List = Int64List.fromList(<int>[1, 2, 3]);
      final Object receivedInt64List = api!.echoObject(sentInt64List);
      expect(receivedInt64List, sentInt64List);
    });

    testWidgets('class as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object receivedClass = api!.echoObject(
        genericNativeInteropAllNullableTypesWithoutRecursion,
      );
      expect(receivedClass, genericNativeInteropAllNullableTypesWithoutRecursion);
    });

    testWidgets('Float32List as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object sentFloat32List = Float32List.fromList(<double>[1.0, 2.0, 3.0]);
      final Object receivedFloat32List = api!.echoObject(sentFloat32List);
      expect(receivedFloat32List, sentFloat32List);
    });

    testWidgets('List as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object receivedList = api!.echoObject(list);
      expect(receivedList, list);
    });

    testWidgets('Map as generic Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object receivedMap = api!.echoObject(map);
      expect(receivedMap, map);
    });

    testWidgets('lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?> echoObject = api!.echoList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('string lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<String?> echoObject = api!.echoStringList(stringList);
      expect(listEquals(echoObject, stringList), true);
    });

    testWidgets('int lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<int?> echoObject = api!.echoIntList(intList);
      expect(listEquals(echoObject, intList), true);
    });

    testWidgets('double lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<double?> echoObject = api!.echoDoubleList(doubleList);
      expect(listEquals(echoObject, doubleList), true);
    });

    testWidgets('bool lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<bool?> echoObject = api!.echoBoolList(boolList);
      expect(listEquals(echoObject, boolList), true);
    });

    testWidgets('enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum?> echoObject = api!.echoEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('class lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes?> echoObject = api!.echoClassList(
        allNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('NonNull enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum> echoObject = api!.echoNonNullEnumList(nonNullEnumList);
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('NonNull class lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes> echoObject = api!.echoNonNullClassList(
        nonNullNativeInteropAllNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes value) in echoObject.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<Object?, Object?> echoObject = api!.echoMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String?, String?> echoObject = api!.echoStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, int?> echoObject = api!.echoIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?> echoObject = api!.echoEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('class maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, NativeInteropAllNullableTypes?> echoObject = api!.echoClassMap(
        allNullableTypesMap,
      );
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('NonNull string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String, String> echoObject = api!.echoNonNullStringMap(nonNullStringMap);
      expect(mapEquals(echoObject, nonNullStringMap), true);
    });

    testWidgets('NonNull int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int, int> echoObject = api!.echoNonNullIntMap(nonNullIntMap);
      expect(mapEquals(echoObject, nonNullIntMap), true);
    });

    testWidgets('NonNull enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum, NativeInteropAnEnum> echoObject = api!.echoNonNullEnumMap(
        nonNullEnumMap,
      );
      expect(mapEquals(echoObject, nonNullEnumMap), true);
    });

    testWidgets('NonNull class maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int, NativeInteropAllNullableTypes> echoObject = api!.echoNonNullClassMap(
        nonNullNativeInteropAllNullableTypesMap,
      );
      for (final MapEntry<int, NativeInteropAllNullableTypes> entry in echoObject.entries) {
        expect(entry.value, nonNullNativeInteropAllNullableTypesMap[entry.key]);
      }
    });

    testWidgets('enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.two;
      final NativeInteropAnEnum receivedEnum = api!.echoEnum(sentEnum);
      expect(receivedEnum, sentEnum);
    });

    testWidgets('enums serialize and deserialize correctly (again)', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum receivedEnum = api!.echoAnotherEnum(sentEnum);
      expect(receivedEnum, sentEnum);
    });

    testWidgets('multi word enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fortyTwo;
      final NativeInteropAnEnum receivedEnum = api!.echoEnum(sentEnum);
      expect(receivedEnum, sentEnum);
    });

    testWidgets('required named parameter', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      // This number corresponds with the default value of this method.
      const int sentInt = regularInt;
      final int receivedInt = api!.echoRequiredInt(anInt: sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('optional default parameter no arg', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      // This number corresponds with the default value of this method.
      const sentDouble = 3.14;
      final double receivedDouble = api!.echoOptionalDefaultDouble();
      expect(receivedDouble, sentDouble);
    });

    testWidgets('optional default parameter with arg', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentDouble = 3.15;
      final double receivedDouble = api!.echoOptionalDefaultDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('named default parameter no arg', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      // This string corresponds with the default value of this method.
      const sentString = 'default';
      final String receivedString = api!.echoNamedDefaultString();
      expect(receivedString, sentString);
    });

    testWidgets('named default parameter with arg', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      // This string corresponds with the default value of this method.
      const sentString = 'notDefault';
      final String receivedString = api!.echoNamedDefaultString(aString: sentString);
      expect(receivedString, sentString);
    });

    testWidgets('Nullable Int serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = regularInt;
      final int? receivedInt = api!.echoNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Nullable Int64 serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = biggerThanBigInt;
      final int? receivedInt = api!.echoNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Null Ints serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final int? receivedNullInt = api!.echoNullableInt(null);
      expect(receivedNullInt, null);
    });

    testWidgets('Nullable Doubles serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentDouble = 2.0694;
      final double? receivedDouble = api!.echoNullableDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('Null Doubles serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final double? receivedNullDouble = api!.echoNullableDouble(null);
      expect(receivedNullDouble, null);
    });

    testWidgets('Nullable booleans serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final sentBool in <bool?>[true, false]) {
        final bool? receivedBool = api!.echoNullableBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('Null booleans serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const bool? sentBool = null;
      final bool? receivedBool = api!.echoNullableBool(sentBool);
      expect(receivedBool, sentBool);
    });

    testWidgets('Nullable strings serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const sentString = "I'm a computer";
      final String? receivedString = api!.echoNullableString(sentString);
      expect(receivedString, sentString);
    });

    testWidgets('Null strings serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final String? receivedNullString = api!.echoNullableString(null);
      expect(receivedNullString, null);
    });

    testWidgets('Nullable Uint8List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List? receivedUint8List = api!.echoNullableUint8List(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('Null Uint8List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Uint8List? receivedNullUint8List = api!.echoNullableUint8List(null);
      expect(receivedNullUint8List, null);
    });

    testWidgets('generic nullable Objects serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const Object sentString = "I'm a computer";
      final Object? receivedString = api!.echoNullableObject(sentString);
      expect(receivedString, sentString);

      // Echo each primitive number/boolean type as well to test boxed number handling.
      const Object sentInt = regularInt;
      final Object? receivedInt = api.echoNullableObject(sentInt);
      expect(receivedInt, sentInt);

      const Object sentBool = true;
      final Object? receivedBool = api.echoNullableObject(sentBool);
      expect(receivedBool, sentBool);

      const Object sentDouble = 2.0694;
      final Object? receivedDouble = api.echoNullableObject(sentDouble);
      expect(receivedDouble, sentDouble);

      const Object sentWholeDouble = 3.0;
      final Object? receivedWholeDouble = api.echoNullableObject(sentWholeDouble);
      expect(receivedWholeDouble, isA<double>());
      expect(receivedWholeDouble, sentWholeDouble);
    });

    testWidgets('Null generic Objects serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Object? receivedNullObject = api!.echoNullableObject(null);
      expect(receivedNullObject, null);
    });

    testWidgets(
      'generic nullable Foundation and collection Objects serialize and deserialize correctly',
      (WidgetTester _) async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

        final Object sentBytes = Uint8List.fromList(<int>[1, 2, 3, 255]);
        final Object? receivedBytes = api!.echoNullableObject(sentBytes);
        expect(receivedBytes, sentBytes);

        final Object sentList = <Object?>[
          'string',
          regularInt,
          true,
          false,
          2.0694,
          null,
          Uint8List.fromList(<int>[4, 5, 6]),
          <Object?>['nested', null, regularInt],
          <Object?, Object?>{'nestedKey': 'value', 7: null},
        ];
        final Object? receivedList = api.echoNullableObject(sentList);
        expect(receivedList, sentList);

        final Object sentMap = <Object?, Object?>{
          'string': 'value',
          'int': regularInt,
          'bool': true,
          'double': 2.0694,
          'null': null,
          'bytes': Uint8List.fromList(<int>[7, 8]),
          'list': <Object?>['a', null, 1],
          'map': <Object?, Object?>{'inner': null, 2: false},
          42: 'intKey',
        };
        final Object? receivedMap = api.echoNullableObject(sentMap);
        expect(receivedMap, sentMap);
      },
    );

    testWidgets('nullable lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?>? echoObject = api!.echoNullableList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('nullable enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum?>? echoObject = api!.echoNullableEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('nullable lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes?>? echoObject = api!.echoNullableClassList(
        allNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('nullable NonNull enum lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum?>? echoObject = api!.echoNullableNonNullEnumList(
        nonNullEnumList,
      );
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('nullable NonNull lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes?>? echoObject = api!.echoNullableClassList(
        nonNullNativeInteropAllNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('nullable maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<Object?, Object?>? echoObject = api!.echoNullableMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('nullable string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String?, String?>? echoObject = api!.echoNullableStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('nullable int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, int?>? echoObject = api!.echoNullableIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('nullable enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = api!.echoNullableEnumMap(
        enumMap,
      );
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('nullable class maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = api!.echoNullableClassMap(
        allNullableTypesMap,
      );
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('nullable NonNull string maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String?, String?>? echoObject = api!.echoNullableNonNullStringMap(nonNullStringMap);
      expect(mapEquals(echoObject, nonNullStringMap), true);
    });

    testWidgets('nullable NonNull int maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, int?>? echoObject = api!.echoNullableNonNullIntMap(nonNullIntMap);
      expect(mapEquals(echoObject, nonNullIntMap), true);
    });

    testWidgets('nullable NonNull enum maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = api!
          .echoNullableNonNullEnumMap(nonNullEnumMap);
      expect(mapEquals(echoObject, nonNullEnumMap), true);
    });

    testWidgets('nullable NonNull class maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = api!
          .echoNullableNonNullClassMap(nonNullNativeInteropAllNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, nonNullNativeInteropAllNullableTypesMap[entry.key]);
      }
    });

    testWidgets('nullable enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum? echoEnum = api!.echoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable enums serialize and deserialize correctly (again)', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum? echoEnum = api!.echoAnotherNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('multi word nullable enums serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fourHundredTwentyTwo;
      final NativeInteropAnEnum? echoEnum = api!.echoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?>? echoObject = api!.echoNullableList(null);
      expect(listEquals(echoObject, null), true);
    });

    testWidgets('null maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<Object?, Object?>? echoObject = api!.echoNullableMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<String?, String?>? echoObject = api!.echoNullableStringMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<int?, int?>? echoObject = api!.echoNullableIntMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum? sentEnum = null;
      final NativeInteropAnEnum? echoEnum = api!.echoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null enums serialize and deserialize correctly (again)', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum? sentEnum = null;
      final NativeInteropAnotherEnum? echoEnum = api!.echoAnotherNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null classes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllNullableTypesWithoutRecursion? echoObject = api!
          .echoAllNullableTypesWithoutRecursion(null);

      expect(echoObject, isNull);
    });

    testWidgets('null Int32List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Int32List? receivedInt32List = api!.echoNullableInt32List(null);
      expect(receivedInt32List, isNull);
    });

    testWidgets('null Int64List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Int64List? receivedInt64List = api!.echoNullableInt64List(null);
      expect(receivedInt64List, isNull);
    });

    testWidgets('null Float32List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Float32List? receivedFloat32List = api!.echoNullableFloat32List(null);
      expect(receivedFloat32List, isNull);
    });

    testWidgets('null Float64List serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Float64List? receivedFloat64List = api!.echoNullableFloat64List(null);
      expect(receivedFloat64List, isNull);
    });

    testWidgets('optional nullable parameter', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = regularInt;
      final int? receivedInt = api!.echoOptionalNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Null optional nullable parameter', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final int? receivedNullInt = api!.echoOptionalNullableInt();
      expect(receivedNullInt, null);
    });

    testWidgets('named nullable parameter', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const sentString = "I'm a computer";
      final String? receivedString = api!.echoNamedNullableString(aNullableString: sentString);
      expect(receivedString, sentString);
    });

    testWidgets('Null named nullable parameter', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final String? receivedNullString = api!.echoNamedNullableString();
      expect(receivedNullString, null);
    });
  });

  group('Host async API tests', () {
    testWidgets('basic void->void call works', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(api!.noopAsync(), completes);
    });

    testWidgets('sealed classes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final NativeInteropSealedClass sealedClass in sealedClasses) {
        expect(await api!.echoAsyncSealedClass(sealedClass), sealedClass);
      }
    });

    testWidgets('async errors are returned from non void methods correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(() async {
        await api!.throwAsyncError();
      }, throwsA(isA<PlatformException>()));
    });

    testWidgets('async errors are returned from void methods correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      expect(() async {
        await api!.throwAsyncErrorFromVoid();
      }, throwsA(isA<PlatformException>()));
    });

    testWidgets('async flutter errors are returned from non void methods correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      expect(
        () async {
          await api!.throwAsyncFlutterError();
        },
        throwsA(
          isA<PlatformException>()
              .having((PlatformException e) => e.code, 'code', 'code')
              .having((PlatformException e) => e.message, 'message', 'message')
              .having((PlatformException e) => e.details, 'details', 'details'),
        ),
      );
    });

    testWidgets('all datatypes async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllTypes echoObject = await api!.echoAsyncNativeInteropAllTypes(
        genericNativeInteropAllTypes,
      );

      expect(echoObject, genericNativeInteropAllTypes);
    });

    testWidgets('all nullable async datatypes serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final NativeInteropAllNullableTypes? echoObject = await api!
          .echoAsyncNullableNativeInteropAllNullableTypes(recursiveNativeInteropAllNullableTypes);

      expect(echoObject, recursiveNativeInteropAllNullableTypes);
    });

    testWidgets('all null datatypes async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final allTypesNull = NativeInteropAllNullableTypes();

      final NativeInteropAllNullableTypes? echoNullFilledClass = await api!
          .echoAsyncNullableNativeInteropAllNullableTypes(allTypesNull);
      expect(echoNullFilledClass, allTypesNull);
    });

    testWidgets(
      'all nullable async datatypes without recursion serialize and deserialize correctly',
      (WidgetTester _) async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

        final NativeInteropAllNullableTypesWithoutRecursion? echoObject = await api!
            .echoAsyncNullableNativeInteropAllNullableTypesWithoutRecursion(
              genericNativeInteropAllNullableTypesWithoutRecursion,
            );

        expect(echoObject, genericNativeInteropAllNullableTypesWithoutRecursion);
      },
    );

    testWidgets('all null datatypes without recursion async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final allTypesNull = NativeInteropAllNullableTypesWithoutRecursion();

      final NativeInteropAllNullableTypesWithoutRecursion? echoNullFilledClass = await api!
          .echoAsyncNullableNativeInteropAllNullableTypesWithoutRecursion(allTypesNull);
      expect(echoNullFilledClass, allTypesNull);
    });

    testWidgets('Int async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = regularInt;
      final int receivedInt = await api!.echoAsyncInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Int64 async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = biggerThanBigInt;
      final int receivedInt = await api!.echoAsyncInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Doubles async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentDouble = 2.0694;
      final double receivedDouble = await api!.echoAsyncDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('booleans async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final sentBool in <bool>[true, false]) {
        final bool receivedBool = await api!.echoAsyncBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('strings async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentObject = 'Hello, asynchronously!';

      final String echoObject = await api!.echoAsyncString(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Uint8List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List receivedUint8List = await api!.echoAsyncUint8List(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('Int32List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentInt32List = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List receivedInt32List = await api!.echoAsyncInt32List(sentInt32List);
      expect(receivedInt32List, sentInt32List);
    });

    testWidgets('Int64List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentInt64List = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List receivedInt64List = await api!.echoAsyncInt64List(sentInt64List);
      expect(receivedInt64List, sentInt64List);
    });

    testWidgets('Float32List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentFloat32List = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List receivedFloat32List = await api!.echoAsyncFloat32List(sentFloat32List);
      expect(receivedFloat32List, sentFloat32List);
    });

    testWidgets('Float64List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final sentFloat64List = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List receivedFloat64List = await api!.echoAsyncFloat64List(sentFloat64List);
      expect(receivedFloat64List, sentFloat64List);
    });

    testWidgets('generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const Object sentString = "I'm a computer";
      final Object receivedString = await api!.echoAsyncObject(sentString);
      expect(receivedString, sentString);

      // Echo a second type as well to ensure the handling is generic.
      const Object sentInt = regularInt;
      final Object receivedInt = await api.echoAsyncObject(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?> echoObject = await api!.echoAsyncList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum?> echoObject = await api!.echoAsyncEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('class lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes?> echoObject = await api!.echoAsyncClassList(
        allNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<Object?, Object?> echoObject = await api!.echoAsyncMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String?, String?> echoObject = await api!.echoAsyncStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, int?> echoObject = await api!.echoAsyncIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?> echoObject = await api!
          .echoAsyncEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('class maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, NativeInteropAllNullableTypes?> echoObject = await api!.echoAsyncClassMap(
        allNullableTypesMap,
      );
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum echoEnum = await api!.echoAsyncEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('enums serialize and deserialize correctly (again)', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum echoEnum = await api!.echoAnotherAsyncEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('multi word enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fourHundredTwentyTwo;
      final NativeInteropAnEnum echoEnum = await api!.echoAsyncEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable Int async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = regularInt;
      final int? receivedInt = await api!.echoAsyncNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('nullable Int64 async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const int sentInt = biggerThanBigInt;
      final int? receivedInt = await api!.echoAsyncNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('nullable Doubles async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentDouble = 2.0694;
      final double? receivedDouble = await api!.echoAsyncNullableDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('nullable booleans async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      for (final sentBool in <bool>[true, false]) {
        final bool? receivedBool = await api!.echoAsyncNullableBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('nullable strings async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const sentObject = 'Hello, asynchronously!';

      final String? echoObject = await api!.echoAsyncNullableString(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('nullable Uint8List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List? receivedUint8List = await api!.echoAsyncNullableUint8List(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('nullable generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const Object sentString = "I'm a computer";
      final Object? receivedString = await api!.echoAsyncNullableObject(sentString);
      expect(receivedString, sentString);

      // Echo a second type as well to ensure the handling is generic.
      const Object sentInt = regularInt;
      final Object? receivedInt = await api.echoAsyncNullableObject(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('nullable lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?>? echoObject = await api!.echoAsyncNullableList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('nullable enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAnEnum?>? echoObject = await api!.echoAsyncNullableEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('nullable class lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<NativeInteropAllNullableTypes?>? echoObject = await api!
          .echoAsyncNullableClassList(allNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('nullable maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<Object?, Object?>? echoObject = await api!.echoAsyncNullableMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('nullable string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<String?, String?>? echoObject = await api!.echoAsyncNullableStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('nullable int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, int?>? echoObject = await api!.echoAsyncNullableIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('nullable enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = await api!
          .echoAsyncNullableEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('nullable class maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = await api!
          .echoAsyncNullableClassMap(allNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('nullable enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum? echoEnum = await api!.echoAsyncNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable enums serialize and deserialize correctly (again)', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum? echoEnum = await api!.echoAnotherAsyncNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fortyTwo;
      final NativeInteropAnEnum? echoEnum = await api!.echoAsyncNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null Ints async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final int? receivedInt = await api!.echoAsyncNullableInt(null);
      expect(receivedInt, null);
    });

    testWidgets('null Doubles async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final double? receivedDouble = await api!.echoAsyncNullableDouble(null);
      expect(receivedDouble, null);
    });

    testWidgets('null booleans async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final bool? receivedBool = await api!.echoAsyncNullableBool(null);
      expect(receivedBool, null);
    });

    testWidgets('null strings async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final String? echoObject = await api!.echoAsyncNullableString(null);
      expect(echoObject, null);
    });

    testWidgets('null Uint8List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Uint8List? receivedUint8List = await api!.echoAsyncNullableUint8List(null);
      expect(receivedUint8List, null);
    });

    testWidgets('null generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Object? receivedString = await api!.echoAsyncNullableObject(null);
      expect(receivedString, null);
    });

    testWidgets('null lists serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final List<Object?>? echoObject = await api!.echoAsyncNullableList(null);
      expect(listEquals(echoObject, null), true);
    });

    testWidgets('null maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<Object?, Object?>? echoObject = await api!.echoAsyncNullableMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null string maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<String?, String?>? echoObject = await api!.echoAsyncNullableStringMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null int maps serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      final Map<int?, int?>? echoObject = await api!.echoAsyncNullableIntMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnEnum? sentEnum = null;
      final NativeInteropAnEnum? echoEnum = await api!.echoAsyncNullableEnum(null);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null enums serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();

      const NativeInteropAnotherEnum? sentEnum = null;
      final NativeInteropAnotherEnum? echoEnum = await api!.echoAnotherAsyncNullableEnum(null);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null Int32List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Int32List? receivedInt32List = await api!.echoAsyncNullableInt32List(null);
      expect(receivedInt32List, isNull);
    });

    testWidgets('null Int64List async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Int64List? receivedInt64List = await api!.echoAsyncNullableInt64List(null);
      expect(receivedInt64List, isNull);
    });

    testWidgets('null Float32List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Float32List? receivedFloat32List = await api!.echoAsyncNullableFloat32List(null);
      expect(receivedFloat32List, isNull);
    });

    testWidgets('null Float64List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final Float64List? receivedFloat64List = await api!.echoAsyncNullableFloat64List(null);
      expect(receivedFloat64List, isNull);
    });
  });

  group('Host API with suffix', () {
    testWidgets('multiple instances will have different instance names', (WidgetTester _) async {
      expect(
        () => NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance(
          channelName: 'suffixWithNoHost',
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance(
          channelName: 'suffixWithoutHost',
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi(
          messageChannelSuffix: 'suffixWithNoHost',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (ArgumentError e) => e.message,
            'message',
            contains('suffixWithNoHost'),
          ),
        ),
      );
      expect(
        () => NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi(
          messageChannelSuffix: 'suffixWithoutHost',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (ArgumentError e) => e.message,
            'message',
            contains('suffixWithoutHost'),
          ),
        ),
      );
    });
  });

  group('Flutter Api', () {
    final registrar = NativeInteropFlutterIntegrationCoreApiRegistrar();

    final NativeInteropFlutterIntegrationCoreApi flutterApi = registrar.register(
      NativeInteropFlutterIntegrationCoreApiImpl(),
    );
    final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
        NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
    api!;

    testWidgets('basic void->void call works', (WidgetTester _) async {
      api.callFlutterNoop();
    });

    testWidgets('flutter errors are returned correctly', (WidgetTester _) async {
      expect(
        () async => api.callFlutterThrowFlutterErrorAsync(),
        throwsA(
          (dynamic e) => e is PlatformException, // jni doesn't support custom errors yet
        ),
      );
    });

    testWidgets('errors are returned from non void methods correctly', (WidgetTester _) async {
      expect(() => api.callFlutterThrowError(), throwsA(isA<PlatformException>()));
    });

    testWidgets('errors are returned from void methods correctly', (WidgetTester _) async {
      expect(() => api.callFlutterThrowErrorFromVoid(), throwsA(isA<PlatformException>()));
    });

    testWidgets('all datatypes serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropAllTypes echoObject = api.callFlutterEchoNativeInteropAllTypes(
        genericNativeInteropAllTypes,
      );

      expect(echoObject, genericNativeInteropAllTypes);
    });

    testWidgets('sealed classes serialize and deserialize correctly', (WidgetTester _) async {
      for (final NativeInteropSealedClass sealedClass in sealedClasses) {
        expect(api.callFlutterEchoSealedClass(sealedClass), sealedClass);
      }
    });

    testWidgets('all nullable datatypes serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypes? echoObject = api
          .callFlutterEchoNativeInteropAllNullableTypes(recursiveNativeInteropAllNullableTypes);

      expect(echoObject, recursiveNativeInteropAllNullableTypes);
    });

    testWidgets('all nullable datatypes without recursion serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypesWithoutRecursion? echoObject = api
          .callFlutterEchoNativeInteropAllNullableTypesWithoutRecursion(
            genericNativeInteropAllNullableTypesWithoutRecursion,
          );

      expect(echoObject, genericNativeInteropAllNullableTypesWithoutRecursion);
    });

    testWidgets('Arguments of multiple types serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const aNullableString = 'this is a String';
      const aNullableBool = false;
      const int aNullableInt = regularInt;

      final NativeInteropAllNullableTypes compositeObject = api
          .callFlutterSendMultipleNullableTypes(aNullableBool, aNullableInt, aNullableString);
      expect(compositeObject.aNullableInt, aNullableInt);
      expect(compositeObject.aNullableBool, aNullableBool);
      expect(compositeObject.aNullableString, aNullableString);
    });

    testWidgets('Arguments of multiple null types serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypes compositeObject = api
          .callFlutterSendMultipleNullableTypes(null, null, null);
      expect(compositeObject.aNullableInt, null);
      expect(compositeObject.aNullableBool, null);
      expect(compositeObject.aNullableString, null);
    });

    testWidgets(
      'Arguments of multiple types serialize and deserialize correctly (WithoutRecursion)',
      (WidgetTester _) async {
        const aNullableString = 'this is a String';
        const aNullableBool = false;
        const int aNullableInt = regularInt;

        final NativeInteropAllNullableTypesWithoutRecursion compositeObject = api
            .callFlutterSendMultipleNullableTypesWithoutRecursion(
              aNullableBool,
              aNullableInt,
              aNullableString,
            );
        expect(compositeObject.aNullableInt, aNullableInt);
        expect(compositeObject.aNullableBool, aNullableBool);
        expect(compositeObject.aNullableString, aNullableString);
      },
    );

    testWidgets(
      'Arguments of multiple null types serialize and deserialize correctly (WithoutRecursion)',
      (WidgetTester _) async {
        final NativeInteropAllNullableTypesWithoutRecursion compositeObject = api
            .callFlutterSendMultipleNullableTypesWithoutRecursion(null, null, null);
        expect(compositeObject.aNullableInt, null);
        expect(compositeObject.aNullableBool, null);
        expect(compositeObject.aNullableString, null);
      },
    );

    testWidgets('booleans serialize and deserialize correctly', (WidgetTester _) async {
      for (final sentObject in <bool>[true, false]) {
        final bool echoObject = api.callFlutterEchoBool(sentObject);
        expect(echoObject, sentObject);
      }
    });

    testWidgets('ints serialize and deserialize correctly', (WidgetTester _) async {
      const int sentObject = regularInt;
      final int echoObject = api.callFlutterEchoInt(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('doubles serialize and deserialize correctly', (WidgetTester _) async {
      const sentObject = 2.0694;
      final double echoObject = api.callFlutterEchoDouble(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('strings serialize and deserialize correctly', (WidgetTester _) async {
      const sentObject = 'Hello Dart!';
      final String echoObject = api.callFlutterEchoString(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Uint8Lists serialize and deserialize correctly', (WidgetTester _) async {
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentObject = Uint8List.fromList(data);
      final Uint8List echoObject = api.callFlutterEchoUint8List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Int32Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List echoObject = api.callFlutterEchoInt32List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Int64Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List echoObject = api.callFlutterEchoInt64List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Float32Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List echoObject = api.callFlutterEchoFloat32List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('Float64Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List echoObject = api.callFlutterEchoFloat64List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?> echoObject = api.callFlutterEchoList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAnEnum?> echoObject = api.callFlutterEchoEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('class lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAllNullableTypes?> echoObject = api.callFlutterEchoClassList(
        allNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('NonNull enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAnEnum> echoObject = api.callFlutterEchoNonNullEnumList(
        nonNullEnumList,
      );
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('NonNull class lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAllNullableTypes> echoObject = api.callFlutterEchoNonNullClassList(
        nonNullNativeInteropAllNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?> echoObject = api.callFlutterEchoMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('string maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<String?, String?> echoObject = api.callFlutterEchoStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('int maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, int?> echoObject = api.callFlutterEchoIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?> echoObject = api.callFlutterEchoEnumMap(
        enumMap,
      );
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('class maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, NativeInteropAllNullableTypes?> echoObject = api.callFlutterEchoClassMap(
        allNullableTypesMap,
      );
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('NonNull string maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<String, String> echoObject = api.callFlutterEchoNonNullStringMap(nonNullStringMap);
      expect(mapEquals(echoObject, nonNullStringMap), true);
    });

    testWidgets('NonNull int maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int, int> echoObject = api.callFlutterEchoNonNullIntMap(nonNullIntMap);
      expect(mapEquals(echoObject, nonNullIntMap), true);
    });

    testWidgets('NonNull enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<NativeInteropAnEnum, NativeInteropAnEnum> echoObject = api
          .callFlutterEchoNonNullEnumMap(nonNullEnumMap);
      expect(mapEquals(echoObject, nonNullEnumMap), true);
    });

    testWidgets('NonNull class maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int, NativeInteropAllNullableTypes> echoObject = api.callFlutterEchoNonNullClassMap(
        nonNullNativeInteropAllNullableTypesMap,
      );
      for (final MapEntry<int, NativeInteropAllNullableTypes> entry in echoObject.entries) {
        expect(entry.value, nonNullNativeInteropAllNullableTypesMap[entry.key]);
      }
    });

    testWidgets('enums serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum echoEnum = api.callFlutterEchoEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('enums serialize and deserialize correctly (again)', (WidgetTester _) async {
      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum echoEnum = api.callFlutterEchoNativeInteropAnotherEnum(
        sentEnum,
      );
      expect(echoEnum, sentEnum);
    });

    testWidgets('multi word enums serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fortyTwo;
      final NativeInteropAnEnum echoEnum = api.callFlutterEchoEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable booleans serialize and deserialize correctly', (WidgetTester _) async {
      for (final sentObject in <bool?>[true, false]) {
        final bool? echoObject = api.callFlutterEchoNullableBool(sentObject);
        expect(echoObject, sentObject);
      }
    });

    testWidgets('null booleans serialize and deserialize correctly', (WidgetTester _) async {
      const bool? sentObject = null;
      final bool? echoObject = api.callFlutterEchoNullableBool(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('nullable ints serialize and deserialize correctly', (WidgetTester _) async {
      const int sentObject = regularInt;
      final int? echoObject = api.callFlutterEchoNullableInt(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('nullable big ints serialize and deserialize correctly', (WidgetTester _) async {
      const int sentObject = biggerThanBigInt;
      final int? echoObject = api.callFlutterEchoNullableInt(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null ints serialize and deserialize correctly', (WidgetTester _) async {
      final int? echoObject = api.callFlutterEchoNullableInt(null);
      expect(echoObject, null);
    });

    testWidgets('nullable doubles serialize and deserialize correctly', (WidgetTester _) async {
      const sentObject = 2.0694;
      final double? echoObject = api.callFlutterEchoNullableDouble(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null doubles serialize and deserialize correctly', (WidgetTester _) async {
      final double? echoObject = api.callFlutterEchoNullableDouble(null);
      expect(echoObject, null);
    });

    testWidgets('nullable strings serialize and deserialize correctly', (WidgetTester _) async {
      const sentObject = "I'm a computer";
      final String? echoObject = api.callFlutterEchoNullableString(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null strings serialize and deserialize correctly', (WidgetTester _) async {
      final String? echoObject = api.callFlutterEchoNullableString(null);
      expect(echoObject, null);
    });

    testWidgets('nullable Uint8Lists serialize and deserialize correctly', (WidgetTester _) async {
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentObject = Uint8List.fromList(data);
      final Uint8List? echoObject = api.callFlutterEchoNullableUint8List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null Uint8Lists serialize and deserialize correctly', (WidgetTester _) async {
      final Uint8List? echoObject = api.callFlutterEchoNullableUint8List(null);
      expect(echoObject, null);
    });

    testWidgets('nullable Int32Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List? echoObject = api.callFlutterEchoNullableInt32List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null Int32Lists serialize and deserialize correctly', (WidgetTester _) async {
      final Int32List? echoObject = api.callFlutterEchoNullableInt32List(null);
      expect(echoObject, null);
    });

    testWidgets('nullable Int64Lists serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List? echoObject = api.callFlutterEchoNullableInt64List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null Int64Lists serialize and deserialize correctly', (WidgetTester _) async {
      final Int64List? echoObject = api.callFlutterEchoNullableInt64List(null);
      expect(echoObject, null);
    });

    testWidgets('nullable Float32Lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List? echoObject = api.callFlutterEchoNullableFloat32List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('nullable Float64Lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List? echoObject = api.callFlutterEchoNullableFloat64List(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('null Float32Lists serialize and deserialize correctly', (WidgetTester _) async {
      final Float32List? echoObject = api.callFlutterEchoNullableFloat32List(null);
      expect(echoObject, null);
    });

    testWidgets('null Float64Lists serialize and deserialize correctly', (WidgetTester _) async {
      final Float64List? echoObject = api.callFlutterEchoNullableFloat64List(null);
      expect(echoObject, null);
    });

    testWidgets('nullable lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?>? echoObject = api.callFlutterEchoNullableList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('nullable enum lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAnEnum?>? echoObject = api.callFlutterEchoNullableEnumList(enumList);
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('nullable class lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAllNullableTypes?>? echoObject = api.callFlutterEchoNullableClassList(
        allNullableTypesList,
      );
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('nullable NonNull enum lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAnEnum?>? echoObject = api.callFlutterEchoNullableNonNullEnumList(
        nonNullEnumList,
      );
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('nullable NonNull class lists serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAllNullableTypes?>? echoObject = api
          .callFlutterEchoNullableNonNullClassList(nonNullNativeInteropAllNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('null lists serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?>? echoObject = api.callFlutterEchoNullableList(null);
      expect(listEquals(echoObject, null), true);
    });

    testWidgets('nullable maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?>? echoObject = api.callFlutterEchoNullableMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('null maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?>? echoObject = api.callFlutterEchoNullableMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('nullable string maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<String?, String?>? echoObject = api.callFlutterEchoNullableStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('nullable int maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, int?>? echoObject = api.callFlutterEchoNullableIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('nullable enum maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = api
          .callFlutterEchoNullableEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('nullable class maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = api
          .callFlutterEchoNullableClassMap(allNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('nullable NonNull string maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<String?, String?>? echoObject = api.callFlutterEchoNullableNonNullStringMap(
        nonNullStringMap,
      );
      expect(mapEquals(echoObject, nonNullStringMap), true);
    });

    testWidgets('nullable NonNull int maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<int?, int?>? echoObject = api.callFlutterEchoNullableNonNullIntMap(nonNullIntMap);
      expect(mapEquals(echoObject, nonNullIntMap), true);
    });

    testWidgets('nullable NonNull enum maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = api
          .callFlutterEchoNullableNonNullEnumMap(nonNullEnumMap);
      expect(mapEquals(echoObject, nonNullEnumMap), true);
    });

    testWidgets('nullable NonNull class maps serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = api
          .callFlutterEchoNullableNonNullClassMap(nonNullNativeInteropAllNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, nonNullNativeInteropAllNullableTypesMap[entry.key]);
      }
    });

    testWidgets('null maps serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, int?>? echoObject = api.callFlutterEchoNullableIntMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('nullable enums serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum? echoEnum = api.callFlutterEchoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable enums serialize and deserialize correctly (again)', (
      WidgetTester _,
    ) async {
      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum? echoEnum = api.callFlutterEchoAnotherNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('multi word nullable enums serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.fourHundredTwentyTwo;
      final NativeInteropAnEnum? echoEnum = api.callFlutterEchoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null enums serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum? sentEnum = null;
      final NativeInteropAnEnum? echoEnum = api.callFlutterEchoNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null enums serialize and deserialize correctly (again)', (WidgetTester _) async {
      const NativeInteropAnotherEnum? sentEnum = null;
      final NativeInteropAnotherEnum? echoEnum = api.callFlutterEchoAnotherNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('async method works', (WidgetTester _) async {
      expect(api.callFlutterNoopAsync(), completes);
    });

    testWidgets('echo string', (WidgetTester _) async {
      const aString = 'this is a string';
      final String echoString = await api.callFlutterEchoAsyncString(aString);
      expect(echoString, aString);
    });

    testWidgets('all datatypes async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropAllTypes echoObject = await api.callFlutterEchoAsyncNativeInteropAllTypes(
        genericNativeInteropAllTypes,
      );
      expect(echoObject, genericNativeInteropAllTypes);
    });

    testWidgets('all nullable async datatypes serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypes? echoObject = await api
          .callFlutterEchoAsyncNullableNativeInteropAllNullableTypes(
            recursiveNativeInteropAllNullableTypes,
          );
      expect(echoObject, recursiveNativeInteropAllNullableTypes);
    });

    testWidgets('Int async serialize and deserialize correctly', (WidgetTester _) async {
      const int sentInt = regularInt;
      final int receivedInt = await api.callFlutterEchoAsyncInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('Doubles async serialize and deserialize correctly', (WidgetTester _) async {
      const sentDouble = 2.0694;
      final double receivedDouble = await api.callFlutterEchoAsyncDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('booleans async serialize and deserialize correctly', (WidgetTester _) async {
      for (final sentBool in <bool>[true, false]) {
        final bool receivedBool = await api.callFlutterEchoAsyncBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('Uint8List async serialize and deserialize correctly', (WidgetTester _) async {
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List receivedUint8List = await api.callFlutterEchoAsyncUint8List(sentUint8List);
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('Int32List async serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List receivedObject = await api.callFlutterEchoAsyncInt32List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('Int64List async serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List receivedObject = await api.callFlutterEchoAsyncInt64List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('Float32List async serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List receivedObject = await api.callFlutterEchoAsyncFloat32List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('Float64List async serialize and deserialize correctly', (WidgetTester _) async {
      final sentObject = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List receivedObject = await api.callFlutterEchoAsyncFloat64List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('Float32List async nullable serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Float32List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float32List? receivedObject = await api.callFlutterEchoAsyncNullableFloat32List(
        sentObject,
      );
      expect(receivedObject, sentObject);
    });

    testWidgets('Float64List async nullable serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Float64List.fromList(<double>[1.1, 2.2, 3.3]);
      final Float64List? receivedObject = await api.callFlutterEchoAsyncNullableFloat64List(
        sentObject,
      );
      expect(receivedObject, sentObject);
    });

    testWidgets('Float32List async null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Float32List? receivedObject = await api.callFlutterEchoAsyncNullableFloat32List(null);
      expect(receivedObject, null);
    });

    testWidgets('Float64List async null serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Float64List? receivedObject = await api.callFlutterEchoAsyncNullableFloat64List(null);
      expect(receivedObject, null);
    });

    testWidgets('generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const Object sentString = "I'm a computer";
      final Object receivedString = await api.callFlutterEchoAsyncObject(sentString);
      expect(receivedString, sentString);
    });

    testWidgets('lists async serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?> echoObject = await api.callFlutterEchoAsyncList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('enum lists async serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAnEnum?> echoObject = await api.callFlutterEchoAsyncEnumList(
        enumList,
      );
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('class lists async serialize and deserialize correctly', (WidgetTester _) async {
      final List<NativeInteropAllNullableTypes?> echoObject = await api
          .callFlutterEchoAsyncClassList(allNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('NonNull enum lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAnEnum> echoObject = await api.callFlutterEchoAsyncNonNullEnumList(
        nonNullEnumList,
      );
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('NonNull class lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAllNullableTypes> echoObject = await api
          .callFlutterEchoAsyncNonNullClassList(nonNullNativeInteropAllNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?> echoObject = await api.callFlutterEchoAsyncMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('string maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<String?, String?> echoObject = await api.callFlutterEchoAsyncStringMap(stringMap);
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('int maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, int?> echoObject = await api.callFlutterEchoAsyncIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('enum maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?> echoObject = await api
          .callFlutterEchoAsyncEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('class maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, NativeInteropAllNullableTypes?> echoObject = await api
          .callFlutterEchoAsyncClassMap(allNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('enums async serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum echoEnum = await api.callFlutterEchoAsyncEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('nullable Int async serialize and deserialize correctly', (WidgetTester _) async {
      const int sentInt = regularInt;
      final int? receivedInt = await api.callFlutterEchoAsyncNullableInt(sentInt);
      expect(receivedInt, sentInt);
    });

    testWidgets('nullable Doubles async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const sentDouble = 2.0694;
      final double? receivedDouble = await api.callFlutterEchoAsyncNullableDouble(sentDouble);
      expect(receivedDouble, sentDouble);
    });

    testWidgets('nullable booleans async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      for (final sentBool in <bool>[true, false]) {
        final bool? receivedBool = await api.callFlutterEchoAsyncNullableBool(sentBool);
        expect(receivedBool, sentBool);
      }
    });

    testWidgets('nullable strings async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const sentObject = 'Hello, asynchronously!';
      final String? echoObject = await api.callFlutterEchoAsyncNullableString(sentObject);
      expect(echoObject, sentObject);
    });

    testWidgets('nullable Uint8List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final data = <int>[102, 111, 114, 116, 121, 45, 116, 119, 111, 0];
      final sentUint8List = Uint8List.fromList(data);
      final Uint8List? receivedUint8List = await api.callFlutterEchoAsyncNullableUint8List(
        sentUint8List,
      );
      expect(receivedUint8List, sentUint8List);
    });

    testWidgets('nullable generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const Object sentString = "I'm a computer";
      final Object? receivedString = await api.callFlutterEchoAsyncNullableObject(sentString);
      expect(receivedString, sentString);
    });

    testWidgets('nullable lists async serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?>? echoObject = await api.callFlutterEchoAsyncNullableList(list);
      expect(listEquals(echoObject, list), true);
    });

    testWidgets('nullable enum lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAnEnum?>? echoObject = await api.callFlutterEchoAsyncNullableEnumList(
        enumList,
      );
      expect(listEquals(echoObject, enumList), true);
    });

    testWidgets('nullable class lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAllNullableTypes?>? echoObject = await api
          .callFlutterEchoAsyncNullableClassList(allNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, allNullableTypesList[index]);
      }
    });

    testWidgets('nullable maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?>? echoObject = await api.callFlutterEchoAsyncNullableMap(map);
      expect(mapEquals(echoObject, map), true);
    });

    testWidgets('nullable string maps async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<String?, String?>? echoObject = await api.callFlutterEchoAsyncNullableStringMap(
        stringMap,
      );
      expect(mapEquals(echoObject, stringMap), true);
    });

    testWidgets('nullable int maps async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<int?, int?>? echoObject = await api.callFlutterEchoAsyncNullableIntMap(intMap);
      expect(mapEquals(echoObject, intMap), true);
    });

    testWidgets('nullable enum maps async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoObject = await api
          .callFlutterEchoAsyncNullableEnumMap(enumMap);
      expect(mapEquals(echoObject, enumMap), true);
    });

    testWidgets('nullable class maps async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<int?, NativeInteropAllNullableTypes?>? echoObject = await api
          .callFlutterEchoAsyncNullableClassMap(allNullableTypesMap);
      for (final MapEntry<int?, NativeInteropAllNullableTypes?> entry in echoObject!.entries) {
        expect(entry.value, allNullableTypesMap[entry.key]);
      }
    });

    testWidgets('nullable enums async serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnEnum sentEnum = NativeInteropAnEnum.three;
      final NativeInteropAnEnum? echoEnum = await api.callFlutterEchoAsyncNullableEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('null Ints async serialize and deserialize correctly', (WidgetTester _) async {
      final int? receivedInt = await api.callFlutterEchoAsyncNullableInt(null);
      expect(receivedInt, null);
    });

    testWidgets('null Doubles async serialize and deserialize correctly', (WidgetTester _) async {
      final double? receivedDouble = await api.callFlutterEchoAsyncNullableDouble(null);
      expect(receivedDouble, null);
    });

    testWidgets('null booleans async serialize and deserialize correctly', (WidgetTester _) async {
      final bool? receivedBool = await api.callFlutterEchoAsyncNullableBool(null);
      expect(receivedBool, null);
    });

    testWidgets('null strings async serialize and deserialize correctly', (WidgetTester _) async {
      final String? echoObject = await api.callFlutterEchoAsyncNullableString(null);
      expect(echoObject, null);
    });

    testWidgets('null Uint8List async serialize and deserialize correctly', (WidgetTester _) async {
      final Uint8List? receivedUint8List = await api.callFlutterEchoAsyncNullableUint8List(null);
      expect(receivedUint8List, null);
    });

    testWidgets('nullable Int32List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Int32List.fromList(<int>[1, 2, 3]);
      final Int32List? receivedObject = await api.callFlutterEchoAsyncNullableInt32List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('null Int32List async serialize and deserialize correctly', (WidgetTester _) async {
      final Int32List? receivedObject = await api.callFlutterEchoAsyncNullableInt32List(null);
      expect(receivedObject, null);
    });

    testWidgets('nullable Int64List async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final sentObject = Int64List.fromList(<int>[1, 2, 3]);
      final Int64List? receivedObject = await api.callFlutterEchoAsyncNullableInt64List(sentObject);
      expect(receivedObject, sentObject);
    });

    testWidgets('null Int64List async serialize and deserialize correctly', (WidgetTester _) async {
      final Int64List? receivedObject = await api.callFlutterEchoAsyncNullableInt64List(null);
      expect(receivedObject, null);
    });

    testWidgets('null generic Objects async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Object? receivedString = await api.callFlutterEchoAsyncNullableObject(null);
      expect(receivedString, null);
    });

    testWidgets('null lists async serialize and deserialize correctly', (WidgetTester _) async {
      final List<Object?>? echoObject = await api.callFlutterEchoAsyncNullableList(null);
      expect(listEquals(echoObject, null), true);
    });

    testWidgets('null maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<Object?, Object?>? echoObject = await api.callFlutterEchoAsyncNullableMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null string maps async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final Map<String?, String?>? echoObject = await api.callFlutterEchoAsyncNullableStringMap(
        null,
      );
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('null int maps async serialize and deserialize correctly', (WidgetTester _) async {
      final Map<int?, int?>? echoObject = await api.callFlutterEchoAsyncNullableIntMap(null);
      expect(mapEquals(echoObject, null), true);
    });

    testWidgets('nullable NonNull enum lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAnEnum>? echoObject = await api
          .callFlutterEchoAsyncNullableNonNullEnumList(nonNullEnumList);
      expect(listEquals(echoObject, nonNullEnumList), true);
    });

    testWidgets('nullable NonNull class lists async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final List<NativeInteropAllNullableTypes>? echoObject = await api
          .callFlutterEchoAsyncNullableNonNullClassList(nonNullNativeInteropAllNullableTypesList);
      for (final (int index, NativeInteropAllNullableTypes? value) in echoObject!.indexed) {
        expect(value, nonNullNativeInteropAllNullableTypesList[index]);
      }
    });

    testWidgets('null enums async serialize and deserialize correctly', (WidgetTester _) async {
      final NativeInteropAnEnum? echoEnum = await api.callFlutterEchoAsyncNullableEnum(null);
      expect(echoEnum, null);
    });

    testWidgets('another enum async serialize and deserialize correctly', (WidgetTester _) async {
      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum echoEnum = await api.callFlutterEchoAnotherAsyncEnum(sentEnum);
      expect(echoEnum, sentEnum);
    });

    testWidgets('another nullable enum async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      const NativeInteropAnotherEnum sentEnum = NativeInteropAnotherEnum.justInCase;
      final NativeInteropAnotherEnum? echoEnum = await api.callFlutterEchoAnotherAsyncNullableEnum(
        sentEnum,
      );
      expect(echoEnum, sentEnum);
    });

    testWidgets('another null enum async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAnotherEnum? echoEnum = await api.callFlutterEchoAnotherAsyncNullableEnum(
        null,
      );
      expect(echoEnum, null);
    });

    testWidgets('NativeInteropAllTypes async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllTypes echoObject = await api.callFlutterEchoAsyncNativeInteropAllTypes(
        genericNativeInteropAllTypes,
      );
      expect(echoObject, genericNativeInteropAllTypes);
    });

    testWidgets('NativeInteropAllNullableTypes async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypes? echoObject = await api
          .callFlutterEchoAsyncNullableNativeInteropAllNullableTypes(
            genericNativeInteropAllNullableTypes,
          );
      expect(echoObject, genericNativeInteropAllNullableTypes);
    });

    testWidgets('null NativeInteropAllNullableTypes async serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final NativeInteropAllNullableTypes? echoObject = await api
          .callFlutterEchoAsyncNullableNativeInteropAllNullableTypes(null);
      expect(echoObject, null);
    });

    testWidgets(
      'NativeInteropAllNullableTypesWithoutRecursion async serialize and deserialize correctly',
      (WidgetTester _) async {
        final NativeInteropAllNullableTypesWithoutRecursion? echoObject = await api
            .callFlutterEchoAsyncNullableNativeInteropAllNullableTypesWithoutRecursion(
              genericNativeInteropAllNullableTypesWithoutRecursion,
            );
        expect(echoObject, genericNativeInteropAllNullableTypesWithoutRecursion);
      },
    );

    testWidgets(
      'null NativeInteropAllNullableTypesWithoutRecursion async serialize and deserialize correctly',
      (WidgetTester _) async {
        final NativeInteropAllNullableTypesWithoutRecursion? echoObject = await api
            .callFlutterEchoAsyncNullableNativeInteropAllNullableTypesWithoutRecursion(null);
        expect(echoObject, null);
      },
    );
  });

  group('Deregistration tests', () {
    testWidgets('registrations use the exact engine id when the platform exposes it', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance()!;
      final int registeredKey = api.registeredEngineKey();
      if (api.pluginEngineIdentifierIsAvailable()) {
        // Also covers minified release builds, where the generated code's lookup of the
        // engine identifier must survive R8 renaming.
        expect(registeredKey, PlatformDispatcher.instance.engineId);
      } else {
        // Synthetic keys are negative so they can never collide with real engine ids.
        expect(registeredKey, isNegative);
      }
    });
    testWidgets('host API deregistration works natively', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final bool success = api!.testDeregisterHostApi();
      expect(success, true);
      // Verify the primary engine's registration is still intact after secondary engine
      // registrations are created and deregistered on the host.
      final primaryEngineApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
      await primaryEngineApi.noop();
    });

    testWidgets('flutter API deregistration works natively', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final bool success = api!.testDeregisterFlutterApi();
      expect(success, true);
    });

    testWidgets('calling a deregistered Host API fails as expected', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const instanceName = 'deregisteredHostInstanceTest';
      api!.registerAndImmediatelyDeregisterHostApi(instanceName);

      expect(
        () => NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance(
          channelName: instanceName,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi(
          messageChannelSuffix: instanceName,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    testWidgets(
      'calling a cached Host API handle after deregistration throws unregistered-instance PlatformException',
      (WidgetTester _) async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop primaryApi =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance()!;
        const instanceName = 'detachedCachedHostHandleTest';

        primaryApi.registerNamedHostApi(instanceName);
        addTearDown(() {
          primaryApi.deregisterNamedHostApi(instanceName);
        });

        final NativeInteropHostIntegrationCoreApiForNativeInterop cachedDirectApi =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance(
              channelName: instanceName,
            )!;
        final cachedWrappedApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi(
          messageChannelSuffix: instanceName,
        );

        // Calls succeed while the host instance is registered.
        cachedDirectApi.noop();
        await cachedWrappedApi.noop();
        await cachedWrappedApi.noopAsync();

        // Deregister the host instance while holding the cached Dart handles.
        primaryApi.deregisterNamedHostApi(instanceName);

        Matcher isUnregisteredInstanceException() => isA<PlatformException>().having(
          (PlatformException e) => e.code,
          'code',
          'unregistered-instance',
        );

        expect(() => cachedDirectApi.noop(), throwsA(isUnregisteredInstanceException()));
        await expectLater(cachedDirectApi.noopAsync(), throwsA(isUnregisteredInstanceException()));
        await expectLater(cachedWrappedApi.noop(), throwsA(isUnregisteredInstanceException()));
        await expectLater(cachedWrappedApi.noopAsync(), throwsA(isUnregisteredInstanceException()));
      },
    );

    testWidgets('calling a deregistered Flutter API fails on native lookup', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      const instanceName = 'deregisteredFlutterInstanceTest';
      final impl = NativeInteropFlutterIntegrationCoreApiImpl();
      NativeInteropFlutterIntegrationCoreApiRegistrar().register(impl, name: instanceName);
      NativeInteropFlutterIntegrationCoreApiRegistrar().unregister(impl, name: instanceName);
      final bool success = api!.testCallDeregisteredFlutterApi(instanceName);
      expect(success, true);
    });

    testWidgets('createWithNativeInteropApi resolves registered instance', (WidgetTester _) async {
      final api = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
      await api.noop();
    });

    testWidgets('createWithNativeInteropApi throws for unregistered suffix', (
      WidgetTester _,
    ) async {
      expect(
        () => NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi(
          messageChannelSuffix: 'unregisteredSuffix',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    testWidgets(
      'secondary engine execution and teardown preserves primary engine Native Interop APIs',
      (WidgetTester _) async {
        final baseImpl = _NativeInteropReservedNamesFlutterApiImpl();
        NativeInteropReservedNamesFlutterApiRegistrar().register(baseImpl);
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(baseImpl));
        final primaryApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
        final primaryReservedApi = NativeInteropReservedNamesHostApi.createWithNativeInteropApi();
        final String primaryLabel =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance()!.engineLabel();

        // Bind a background isolate to the primary engine before secondary engines attach. While
        // a secondary engine is registered, it resolves a fresh handle, which has to come back to
        // the primary engine's instance (by affinity) rather than the most recent registration.
        // On macOS under `flutter test`, `testSecondaryEngineDartExecution` exercises secondary
        // engine attach/detach synchronously on `@MainActor` without a live secondary isolate,
        // so the readiness handshake is skipped there.
        final readyPort = ReceivePort();
        final resultPort = ReceivePort();
        final expectSecondaryWindow = defaultTargetPlatform != TargetPlatform.macOS;
        await Isolate.spawn<(SendPort, SendPort, bool)>((args) async {
          final (SendPort ready, SendPort result, bool waitForSecondary) = args;
          final isolateApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
          final goPort = ReceivePort();
          ready.send(goPort.sendPort);
          await goPort.first;
          goPort.close();
          var sawSecondary = false;
          if (waitForSecondary) {
            for (var i = 0; i < 1200 && !sawSecondary; i++) {
              sawSecondary = await isolateApi.isSecondaryEngineRegistrationReady();
              if (!sawSecondary) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
              }
            }
          }
          final String label = NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance()!
              .engineLabel();
          if (waitForSecondary && sawSecondary) {
            await isolateApi.notifyConcurrentIsolateResolved();
          }
          result.send((
            await isolateApi.echoString('from_concurrent_isolate'),
            sawSecondary,
            label,
          ));
        }, (readyPort.sendPort, resultPort.sendPort, expectSecondaryWindow));
        final goSendPort = await readyPort.first as SendPort;
        readyPort.close();

        goSendPort.send(null);
        final bool secondarySucceeded = await primaryApi.testSecondaryEngineDartExecution();
        expect(secondarySucceeded, true);
        final (String echo, bool sawSecondary, String isolateLabel) =
            await resultPort.first as (String, bool, String);
        resultPort.close();
        expect(echo, 'from_concurrent_isolate');
        if (expectSecondaryWindow) {
          expect(sawSecondary, true);
        }
        expect(isolateLabel, primaryLabel);

        // Verify existing clients, freshly created clients, and a newly spawned isolate in the
        // primary engine all continue working after secondary engines are torn down.
        expect(await primaryApi.echoString('from_primary_engine'), 'from_primary_engine');
        expect(await primaryReservedApi.type(), 'type');
        expect(await primaryReservedApi.callFlutterRelease('primary'), 'primary');
        expect(await primaryApi.callFlutterEchoAsyncString('primary_async'), 'primary_async');
        final freshPrimaryApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
        expect(await freshPrimaryApi.echoString('fresh_primary_engine'), 'fresh_primary_engine');
        final String postTeardownIsolateEcho = await Isolate.run(() async {
          final postApi = NativeInteropHostIntegrationCoreApi.createWithNativeInteropApi();
          return postApi.echoString('post_teardown_isolate');
        });
        expect(postTeardownIsolateEcho, 'post_teardown_isolate');
      },
    );

    testWidgets(
      'FlutterApiRegistrar keeps default name distinct from empty string and preserves stack',
      (WidgetTester _) async {
        final baseImpl = _NativeInteropReservedNamesFlutterApiImpl();
        NativeInteropReservedNamesFlutterApiRegistrar().register(baseImpl);
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(baseImpl));
        final NativeInteropReservedNamesHostApiForNativeInterop hostApi =
            NativeInteropReservedNamesHostApiForNativeInterop.getInstance()!;
        expect(hostApi.callFlutterRelease('ping'), 'ping');

        final impl1 = _PrefixedReservedNamesFlutterApiImpl('impl1');
        final impl2 = _PrefixedReservedNamesFlutterApiImpl('impl2');
        final emptyNameImpl = _PrefixedReservedNamesFlutterApiImpl('emptyName');
        final neverRegistered = _PrefixedReservedNamesFlutterApiImpl('never');

        // Registering under an explicit empty string (`name: ''`) must not overwrite the default
        // registration, and unregistering it must leave the default intact.
        NativeInteropReservedNamesFlutterApiRegistrar().register(emptyNameImpl, name: '');
        expect(hostApi.callFlutterRelease('ping'), 'ping');
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(emptyNameImpl, name: '');
        expect(hostApi.callFlutterRelease('ping'), 'ping');

        NativeInteropReservedNamesFlutterApiRegistrar().register(impl1);
        expect(hostApi.callFlutterRelease('ping'), 'impl1:ping');
        NativeInteropReservedNamesFlutterApiRegistrar().register(impl2);
        expect(hostApi.callFlutterRelease('ping'), 'impl2:ping');

        // Re-registering impl1 deduplicates and moves it to the top of the stack; a single
        // unregister(impl1) then removes it completely and restores impl2.
        NativeInteropReservedNamesFlutterApiRegistrar().register(impl1);
        expect(hostApi.callFlutterRelease('ping'), 'impl1:ping');
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(impl1);
        expect(hostApi.callFlutterRelease('ping'), 'impl2:ping');

        // Duplicate unregister(impl1) and unregister of a never-registered instance are no-ops.
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(impl1);
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(neverRegistered);
        expect(hostApi.callFlutterRelease('ping'), 'impl2:ping');

        // Re-register impl2 over impl1 and unregister impl1 out-of-order while impl2 stays active.
        NativeInteropReservedNamesFlutterApiRegistrar().register(impl1);
        NativeInteropReservedNamesFlutterApiRegistrar().register(impl2);
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(impl1);
        expect(hostApi.callFlutterRelease('ping'), 'impl2:ping');

        // Unregistering impl2 restores baseImpl underneath.
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(impl2);
        expect(hostApi.callFlutterRelease('ping'), 'ping');
      },
    );

    testWidgets(
      'FlutterApi.setUp replaces per-isolate instance and setUp(null) deregisters without popping underlying stack',
      (WidgetTester _) async {
        final baseImpl = _NativeInteropReservedNamesFlutterApiImpl();
        NativeInteropReservedNamesFlutterApiRegistrar().register(baseImpl);
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(baseImpl));
        final NativeInteropReservedNamesHostApiForNativeInterop hostApi =
            NativeInteropReservedNamesHostApiForNativeInterop.getInstance()!;
        expect(hostApi.callFlutterRelease('ping'), 'ping');

        final setup1 = _PrefixedReservedNamesFlutterApiImpl('setup1');
        NativeInteropReservedNamesFlutterApi.setUp(setup1);
        expect(hostApi.callFlutterRelease('ping'), 'setup1:ping');

        // Calling setUp with the exact same instance twice in a row must not corrupt its handle.
        NativeInteropReservedNamesFlutterApi.setUp(setup1);
        expect(hostApi.callFlutterRelease('ping'), 'setup1:ping');

        // Calling setUp again in the same isolate replaces setup1 rather than leaking it on the stack.
        NativeInteropReservedNamesFlutterApi.setUp(_PrefixedReservedNamesFlutterApiImpl('setup2'));
        expect(hostApi.callFlutterRelease('ping'), 'setup2:ping');

        // setUp(null) deregisters setup2 on native and restores the underlying Registrar instance.
        NativeInteropReservedNamesFlutterApi.setUp(null);
        expect(hostApi.callFlutterRelease('ping'), 'ping');

        // A redundant setUp(null) is a no-op and must not pop the underlying Registrar instance.
        NativeInteropReservedNamesFlutterApi.setUp(null);
        expect(hostApi.callFlutterRelease('ping'), 'ping');
      },
    );

    testWidgets(
      'FlutterApi.setUp(null) still deregisters an instance re-registered through the Registrar',
      (WidgetTester _) async {
        final baseImpl = _NativeInteropReservedNamesFlutterApiImpl();
        NativeInteropReservedNamesFlutterApiRegistrar().register(baseImpl);
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(baseImpl));
        final NativeInteropReservedNamesHostApiForNativeInterop hostApi =
            NativeInteropReservedNamesHostApiForNativeInterop.getInstance()!;

        final setup = _PrefixedReservedNamesFlutterApiImpl('setup');
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(setup));
        NativeInteropReservedNamesFlutterApi.setUp(setup);
        expect(hostApi.callFlutterRelease('ping'), 'setup:ping');

        // Re-registering the setUp instance through the Registrar moves it to the top, but it
        // must stay tracked as the setUp instance.
        NativeInteropReservedNamesFlutterApiRegistrar().register(setup);
        expect(hostApi.callFlutterRelease('ping'), 'setup:ping');

        NativeInteropReservedNamesFlutterApi.setUp(null);
        expect(hostApi.callFlutterRelease('ping'), 'ping');
      },
    );

    testWidgets(
      'FlutterApi.setUp(null) deregisters the setUp instance when it is not top of the stack',
      (WidgetTester _) async {
        final baseImpl = _NativeInteropReservedNamesFlutterApiImpl();
        NativeInteropReservedNamesFlutterApiRegistrar().register(baseImpl);
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(baseImpl));
        final NativeInteropReservedNamesHostApiForNativeInterop hostApi =
            NativeInteropReservedNamesHostApiForNativeInterop.getInstance()!;

        final setup = _PrefixedReservedNamesFlutterApiImpl('setup');
        final registered = _PrefixedReservedNamesFlutterApiImpl('registered');
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(setup));
        addTearDown(() => NativeInteropReservedNamesFlutterApiRegistrar().unregister(registered));
        NativeInteropReservedNamesFlutterApi.setUp(setup);
        NativeInteropReservedNamesFlutterApiRegistrar().register(registered);
        expect(hostApi.callFlutterRelease('ping'), 'registered:ping');

        // setUp(null) removes the buried setUp instance and leaves the Registrar one on top.
        NativeInteropReservedNamesFlutterApi.setUp(null);
        expect(hostApi.callFlutterRelease('ping'), 'registered:ping');

        // With setup gone, unregistering the top instance falls back to baseImpl.
        NativeInteropReservedNamesFlutterApiRegistrar().unregister(registered);
        expect(hostApi.callFlutterRelease('ping'), 'ping');
      },
    );
  });

  group('JavaBean property getter and setter tests', () {
    testWidgets('getters and setters work correctly', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      expect(api!.isGetter(), true);
      api.setSetter(42);
      expect(api.getGetter(), 42);
      api.setSetter(100);
      expect(api.getGetter(), 100);
    });
  });

  group('Reserved name tests', () {
    NativeInteropReservedNamesFlutterApiRegistrar().register(
      _NativeInteropReservedNamesFlutterApiImpl(),
    );
    final NativeInteropReservedNamesHostApiForNativeInterop? api =
        NativeInteropReservedNamesHostApiForNativeInterop.getInstance();
    api!;

    testWidgets('host methods with reserved names are called correctly', (WidgetTester _) async {
      expect(api.release('release'), 'release');
      expect(api.use(42), 42);
      expect(api.type(), 'type');
      // `JObject.isNull` is false, so this also checks that it isn't called
      // instead.
      expect(api.isNull(), true);
      expect(api.isNullable(), true);
      expect(api.isOpen(), true);
      api.setReference('reference');
      expect(api.getReference(), 'reference');
      expect(api.getDefault(), 'default');
      expect(await api.getValueAsync(), 'value');
      expect(api.register('register'), 'register');
      expect(api.unregister('unregister'), 'unregister');
      expect(api.getGetInstance(), 'getInstance');
    });

    testWidgets('fields with reserved names serialize and deserialize correctly', (
      WidgetTester _,
    ) async {
      final names = NativeInteropReservedNames(
        type: 'type',
        use: 'use',
        reference: 'reference',
        releasedBy: 'releasedBy',
        fromReference: 'fromReference',
        jClass: 'jClass',
        isInstanceOf: 'isInstanceOf',
        isNull: 'isNull',
        // `JObject.isReleased` is false, so this also checks that it isn't
        // read instead.
        isReleased: true,
        equals: 'equals',
        isEnabled: true,
        isMaybe: true,
        isCount: 42,
        getValue: 'getValue',
      );
      expect(api.echoReservedNames(names), names);
    });

    testWidgets('flutter methods with reserved names are called correctly', (WidgetTester _) async {
      expect(api.callFlutterRelease('release'), 'release');
      expect(api.callFlutterType(), 'type');
      expect(api.callFlutterImplementIn('implementIn'), 'implementIn');
      expect(api.callFlutterIsNull(), true);
      expect(api.callFlutterGetReference(), 'reference');
      expect(api.callFlutterRegister('register'), 'register');
      expect(api.callFlutterDartApi(), 'dartApi');
    });
  });

  group('Threading tests', () {
    testWidgets('default calls land on main thread', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final bool isMainThread = api!.isMainThread();
      expect(isMainThread, true);
    });

    testWidgets('native concurrency with @async runs on a background thread (Option A)', (
      WidgetTester _,
    ) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final bool isBackground = await api!.asyncIsBackgroundThread();
      expect(isBackground, true);
    });

    testWidgets('calls back to flutter can be made on background thread', (WidgetTester _) async {
      final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
          NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
      final bool success = await api!.callFlutterNoopOnBackgroundThread();
      expect(success, true);
    });

    testWidgets('host calls can be made synchronously from a background isolate', (
      WidgetTester _,
    ) async {
      final (
        bool isMainThread,
        int echoedInt,
        NativeInteropAllTypes echoedTypes,
      ) = await Isolate.run(() {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
        api!.noop();
        final bool isMainThread = api.isMainThread();
        final int echo = api.echoInt(42);
        final NativeInteropAllTypes allTypes = api.echoAllTypes(genericNativeInteropAllTypes);
        return (isMainThread, echo, allTypes);
      });
      expect(isMainThread, false);
      expect(echoedInt, 42);
      expect(echoedTypes, genericNativeInteropAllTypes);
    });

    testWidgets('host async calls can be made from a background isolate', (WidgetTester _) async {
      final int echoedAsync = await Isolate.run(() async {
        final NativeInteropHostIntegrationCoreApiForNativeInterop? api =
            NativeInteropHostIntegrationCoreApiForNativeInterop.getInstance();
        return api!.echoAsyncInt(100);
      });
      expect(echoedAsync, 100);
    });
  });

  group('Sealed classes', () {
    NativeInteropSealedClassFlutterApi.setUp(_NativeInteropSealedClassFlutterApiImpl());
    final NativeInteropSealedClassHostApiForNativeInterop api =
        NativeInteropSealedClassHostApiForNativeInterop.getInstance()!;
    final circle = NativeInteropCircle(radius: 2.5);
    final square = NativeInteropSquare(side: 4, label: 'square');

    testWidgets('host api echoes each subclass', (WidgetTester _) async {
      expect(api.echoShape(circle), circle);
      expect(api.echoShape(square), square);
      expect(api.echoNullableShape(square), square);
      expect(api.echoNullableShape(null), isNull);
    });

    testWidgets('host api echoes collections of subclasses', (WidgetTester _) async {
      expect(api.echoShapeList(<NativeInteropShape>[circle, square]), <NativeInteropShape>[
        circle,
        square,
      ]);
      expect(
        api.echoShapeMap(<String, NativeInteropShape>{'circle': circle, 'square': square}),
        <String, NativeInteropShape>{'circle': circle, 'square': square},
      );
    });

    testWidgets('async host api echoes a subclass', (WidgetTester _) async {
      expect(await api.echoAsyncShape(square), square);
    });

    testWidgets('flutter api echoes a subclass', (WidgetTester _) async {
      expect(api.callFlutterEchoShape(circle), circle);
      expect(api.callFlutterEchoShape(square), square);
    });
  });

  group('Host Stream<T> API tests', () {
    Future<int> waitForCancelledCount(NativeInteropStreamHostApiForNativeInterop api) async {
      for (var attempt = 0; attempt < 100; attempt++) {
        final int count = api.getCancelledStreamCount();
        if (count >= 1) {
          return count;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return api.getCancelledStreamCount();
    }

    testWidgets('streams typed values concurrently via native interop', (WidgetTester _) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      final List<List<int>> results = await Future.wait<List<int>>(<Future<List<int>>>[
        api.streamNumbers(count: 3, start: 10).toList(),
        api.streamNumbers(count: 4, start: 100).toList(),
      ]);
      expect(results[0], <int>[10, 11, 12]);
      expect(results[1], <int>[100, 101, 102, 103]);
    });

    testWidgets('streams nullable ints and sealed classes via native interop', (
      WidgetTester _,
    ) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      expect(await api.streamNullableInts().toList(), <int?>[1, null, 2]);
      expect(await api.streamDoubles().toList(), <double>[1.5, -2.25]);
      expect(await api.streamBools().toList(), <bool>[true, false]);
      expect(await api.streamNullableStrings().toList(), <String?>['alpha', null, 'beta']);
      expect(await api.streamBytes().toList(), <Uint8List>[
        Uint8List.fromList(<int>[1, 2, 3]),
        Uint8List(0),
      ]);
      expect(await api.streamNullableBytes().toList(), <Uint8List?>[
        Uint8List.fromList(<int>[4, 5]),
        null,
        Uint8List.fromList(<int>[6]),
      ]);
      expect(await api.streamShapes().toList(), <NativeInteropShape>[
        NativeInteropCircle(radius: 3.5),
        NativeInteropSquare(side: 4.0, label: 'square'),
      ]);
      final filter = NativeInteropSquare(side: 7.0, label: 'filtered');
      expect(await api.streamShapesWithFilter(filter).toList(), <NativeInteropShape>[filter]);
    });

    testWidgets('propagates custom PlatformException from native interop stream', (
      WidgetTester _,
    ) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      final received = <int>[];
      Object? caughtError;
      final done = Completer<void>();
      api
          .streamError(true)
          .listen(received.add, onError: (Object e) => caughtError = e, onDone: done.complete);
      await done.future;
      expect(received, <int>[1]);
      expect(
        caughtError,
        isA<PlatformException>()
            .having((PlatformException e) => e.code, 'code', 'error_code')
            .having((PlatformException e) => e.message, 'message', 'error_message')
            .having((PlatformException e) => e.details, 'details', 'error_details'),
      );
    });

    testWidgets('propagates non-custom exception from native interop stream', (
      WidgetTester _,
    ) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      final received = <int>[];
      Object? caughtError;
      final done = Completer<void>();
      api
          .streamError(false)
          .listen(received.add, onError: (Object e) => caughtError = e, onDone: done.complete);
      await done.future;
      expect(received, <int>[1]);
      expect(caughtError, isA<PlatformException>());
    });

    testWidgets('cancels native interop stream on mid-stream take', (WidgetTester _) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      api.resetCancelledStreamCount();
      final List<int> partial = await api.streamNumbers(count: 500, start: 1).take(2).toList();
      expect(partial, <int>[1, 2]);
      expect(await waitForCancelledCount(api), greaterThanOrEqualTo(1));
    });

    testWidgets('streams and cancels @asyncCallback native interop stream', (WidgetTester _) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      api.resetCancelledStreamCount();
      expect(await api.streamViaCallback('item', 3).toList(), <String>[
        'item:0',
        'item:1',
        'item:2',
      ]);
      expect(await waitForCancelledCount(api), 1);
      api.resetCancelledStreamCount();
      expect(await api.streamViaCallback('cut', 200).take(2).toList(), <String>['cut:0', 'cut:1']);
      expect(await waitForCancelledCount(api), greaterThanOrEqualTo(1));
    });

    testWidgets('propagates error from @asyncCallback native interop stream', (
      WidgetTester _,
    ) async {
      final NativeInteropStreamHostApiForNativeInterop api =
          NativeInteropStreamHostApiForNativeInterop.getInstance()!;
      Object? caughtError;
      final done = Completer<void>();
      api
          .streamViaCallback('error', 1)
          .listen((_) {}, onError: (Object e) => caughtError = e, onDone: done.complete);
      await done.future;
      expect(
        caughtError,
        isA<PlatformException>()
            .having((PlatformException e) => e.code, 'code', 'callback_error')
            .having((PlatformException e) => e.message, 'message', 'callback_message')
            .having((PlatformException e) => e.details, 'details', 'callback_details'),
      );
    });
  });

  group('Object-graph conversions', () {
    testWidgets('enums and data classes round-trip through native object bindings', (
      WidgetTester _,
    ) async {
      if (targetGenerator == TargetGenerator.kotlin) {
        expect(
          PigeonInternalNativeInteropAnEnumNativeInterop.fromJni(
            NativeInteropAnEnum.fortyTwo.toJni(),
          ),
          NativeInteropAnEnum.fortyTwo,
        );
        expect(
          PigeonInternalNativeInteropAllTypesNativeInterop.fromJni(
            genericNativeInteropAllTypes.toJni(),
          ),
          genericNativeInteropAllTypes,
        );
        expect(
          PigeonInternalNativeInteropAllNullableTypesNativeInterop.fromJni(
            recursiveNativeInteropAllNullableTypes.toJni(),
          ),
          recursiveNativeInteropAllNullableTypes,
        );
      } else if (targetGenerator == TargetGenerator.swift) {
        expect(
          PigeonInternalNativeInteropAnEnumNativeInterop.fromNSNumber(
            NativeInteropAnEnum.fortyTwo.toNSNumber(),
          ),
          NativeInteropAnEnum.fortyTwo,
        );
        expect(
          PigeonInternalNativeInteropAllTypesNativeInterop.fromFfi(
            genericNativeInteropAllTypes.toFfi(),
          ),
          genericNativeInteropAllTypes,
        );
        expect(
          PigeonInternalNativeInteropAllNullableTypesNativeInterop.fromFfi(
            recursiveNativeInteropAllNullableTypes.toFfi(),
          ),
          recursiveNativeInteropAllNullableTypes,
        );
      }
    });
  });
}

class _NativeInteropSealedClassFlutterApiImpl extends NativeInteropSealedClassFlutterApi {
  @override
  NativeInteropShape echoShape(NativeInteropShape shape) => shape;
}

/// Implementation of the Flutter API for Native Interop.
class NativeInteropFlutterIntegrationCoreApiImpl extends NativeInteropFlutterIntegrationCoreApi {
  @override
  String echoString(String value) {
    return value;
  }

  @override
  void noop() {
    return;
  }

  @override
  Object? throwFlutterError() {
    throw PlatformException(code: 'code', message: 'message', details: 'details');
  }

  @override
  int echoInt(int anInt) {
    return anInt;
  }

  @override
  bool echoBool(bool aBool) {
    return aBool;
  }

  @override
  Int32List echoInt32List(Int32List list) {
    return list;
  }

  @override
  Int64List echoInt64List(Int64List list) {
    return list;
  }

  @override
  Float32List echoFloat32List(Float32List list) {
    return list;
  }

  @override
  Float64List echoFloat64List(Float64List list) {
    return list;
  }

  @override
  NativeInteropAnotherEnum? echoAnotherNullableEnum(NativeInteropAnotherEnum? anotherEnum) {
    return anotherEnum;
  }

  @override
  Future<String> echoAsyncString(String aString) async {
    return aString;
  }

  @override
  Future<bool> echoAsyncBool(bool aBool) async {
    return aBool;
  }

  @override
  Future<int> echoAsyncInt(int anInt) async {
    return anInt;
  }

  @override
  Future<double> echoAsyncDouble(double aDouble) async {
    return aDouble;
  }

  @override
  Future<NativeInteropAllTypes> echoAsyncNativeInteropAllTypes(
    NativeInteropAllTypes everything,
  ) async {
    return everything;
  }

  @override
  Future<NativeInteropAllNullableTypes?> echoAsyncNullableNativeInteropAllNullableTypes(
    NativeInteropAllNullableTypes? everything,
  ) async {
    return everything;
  }

  @override
  Future<NativeInteropAllNullableTypesWithoutRecursion?>
  echoAsyncNullableNativeInteropAllNullableTypesWithoutRecursion(
    NativeInteropAllNullableTypesWithoutRecursion? everything,
  ) async {
    return everything;
  }

  @override
  Future<Uint8List> echoAsyncUint8List(Uint8List list) async {
    return list;
  }

  @override
  Future<Int32List> echoAsyncInt32List(Int32List list) async {
    return list;
  }

  @override
  Future<Int64List> echoAsyncInt64List(Int64List list) async {
    return list;
  }

  @override
  Future<Float32List> echoAsyncFloat32List(Float32List list) async {
    return list;
  }

  @override
  Future<Float64List> echoAsyncFloat64List(Float64List list) async {
    return list;
  }

  @override
  Future<Object> echoAsyncObject(Object anObject) async {
    return anObject;
  }

  @override
  Future<List<Object?>> echoAsyncList(List<Object?> list) async {
    return list;
  }

  @override
  Future<List<NativeInteropAnEnum?>> echoAsyncEnumList(List<NativeInteropAnEnum?> enumList) async {
    return enumList;
  }

  @override
  Future<List<NativeInteropAllNullableTypes?>> echoAsyncClassList(
    List<NativeInteropAllNullableTypes?> classList,
  ) async {
    return classList;
  }

  @override
  Future<List<NativeInteropAnEnum>> echoAsyncNonNullEnumList(
    List<NativeInteropAnEnum> enumList,
  ) async {
    return enumList;
  }

  @override
  Future<List<NativeInteropAllNullableTypes>> echoAsyncNonNullClassList(
    List<NativeInteropAllNullableTypes> classList,
  ) async {
    return classList;
  }

  @override
  Future<Map<Object?, Object?>> echoAsyncMap(Map<Object?, Object?> map) async {
    return map;
  }

  @override
  Future<Map<String?, String?>> echoAsyncStringMap(Map<String?, String?> stringMap) async {
    return stringMap;
  }

  @override
  Future<Map<int?, int?>> echoAsyncIntMap(Map<int?, int?> intMap) async {
    return intMap;
  }

  @override
  Future<Map<NativeInteropAnEnum?, NativeInteropAnEnum?>> echoAsyncEnumMap(
    Map<NativeInteropAnEnum?, NativeInteropAnEnum?> enumMap,
  ) async {
    return enumMap;
  }

  @override
  Future<Map<int?, NativeInteropAllNullableTypes?>> echoAsyncClassMap(
    Map<int?, NativeInteropAllNullableTypes?> classMap,
  ) async {
    return classMap;
  }

  @override
  Future<NativeInteropAnEnum> echoAsyncEnum(NativeInteropAnEnum anEnum) async {
    return anEnum;
  }

  @override
  Future<NativeInteropAnotherEnum> echoAnotherAsyncEnum(
    NativeInteropAnotherEnum anotherEnum,
  ) async {
    return anotherEnum;
  }

  @override
  Future<bool?> echoAsyncNullableBool(bool? aBool) async {
    return aBool;
  }

  @override
  Future<int?> echoAsyncNullableInt(int? anInt) async {
    return anInt;
  }

  @override
  Future<double?> echoAsyncNullableDouble(double? aDouble) async {
    return aDouble;
  }

  @override
  Future<String?> echoAsyncNullableString(String? aString) async {
    return aString;
  }

  @override
  Future<Uint8List?> echoAsyncNullableUint8List(Uint8List? list) async {
    return list;
  }

  @override
  Future<Int32List?> echoAsyncNullableInt32List(Int32List? list) async {
    return list;
  }

  @override
  Future<Int64List?> echoAsyncNullableInt64List(Int64List? list) async {
    return list;
  }

  @override
  Future<Float32List?> echoAsyncNullableFloat32List(Float32List? list) async {
    return list;
  }

  @override
  Future<Float64List?> echoAsyncNullableFloat64List(Float64List? list) async {
    return list;
  }

  @override
  Future<Object?> echoAsyncNullableObject(Object? anObject) async {
    return anObject;
  }

  @override
  Future<List<Object?>?> echoAsyncNullableList(List<Object?>? list) async {
    return list;
  }

  @override
  Future<List<NativeInteropAnEnum?>?> echoAsyncNullableEnumList(
    List<NativeInteropAnEnum?>? enumList,
  ) async {
    return enumList;
  }

  @override
  Future<List<NativeInteropAllNullableTypes?>?> echoAsyncNullableClassList(
    List<NativeInteropAllNullableTypes?>? classList,
  ) async {
    return classList;
  }

  @override
  Future<List<NativeInteropAnEnum>?> echoAsyncNullableNonNullEnumList(
    List<NativeInteropAnEnum>? enumList,
  ) async {
    return enumList;
  }

  @override
  Future<List<NativeInteropAllNullableTypes>?> echoAsyncNullableNonNullClassList(
    List<NativeInteropAllNullableTypes>? classList,
  ) async {
    return classList;
  }

  @override
  Future<Map<Object?, Object?>?> echoAsyncNullableMap(Map<Object?, Object?>? map) async {
    return map;
  }

  @override
  Future<Map<String?, String?>?> echoAsyncNullableStringMap(
    Map<String?, String?>? stringMap,
  ) async {
    return stringMap;
  }

  @override
  Future<Map<int?, int?>?> echoAsyncNullableIntMap(Map<int?, int?>? intMap) async {
    return intMap;
  }

  @override
  Future<Map<NativeInteropAnEnum?, NativeInteropAnEnum?>?> echoAsyncNullableEnumMap(
    Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? enumMap,
  ) async {
    return enumMap;
  }

  @override
  Future<Map<int?, NativeInteropAllNullableTypes?>?> echoAsyncNullableClassMap(
    Map<int?, NativeInteropAllNullableTypes?>? classMap,
  ) async {
    return classMap;
  }

  @override
  Future<NativeInteropAnEnum?> echoAsyncNullableEnum(NativeInteropAnEnum? anEnum) async {
    return anEnum;
  }

  @override
  Future<NativeInteropAnotherEnum?> echoAnotherAsyncNullableEnum(
    NativeInteropAnotherEnum? anotherEnum,
  ) async {
    return anotherEnum;
  }

  @override
  List<NativeInteropAllNullableTypes?> echoClassList(
    List<NativeInteropAllNullableTypes?> classList,
  ) {
    return classList;
  }

  @override
  Map<int?, NativeInteropAllNullableTypes?> echoClassMap(
    Map<int?, NativeInteropAllNullableTypes?> classMap,
  ) {
    return classMap;
  }

  @override
  double echoDouble(double aDouble) {
    return aDouble;
  }

  @override
  NativeInteropAnEnum echoEnum(NativeInteropAnEnum anEnum) {
    return anEnum;
  }

  @override
  List<NativeInteropAnEnum?> echoEnumList(List<NativeInteropAnEnum?> enumList) {
    return enumList;
  }

  @override
  Map<NativeInteropAnEnum?, NativeInteropAnEnum?> echoEnumMap(
    Map<NativeInteropAnEnum?, NativeInteropAnEnum?> enumMap,
  ) {
    return enumMap;
  }

  @override
  Map<int?, int?> echoIntMap(Map<int?, int?> intMap) {
    return intMap;
  }

  @override
  NativeInteropAllNullableTypes? echoNativeInteropAllNullableTypes(
    NativeInteropAllNullableTypes? everything,
  ) {
    return everything;
  }

  @override
  NativeInteropSealedClass echoNativeInteropSealedClass(NativeInteropSealedClass sealedClass) {
    return sealedClass;
  }

  @override
  NativeInteropAllNullableTypesWithoutRecursion? echoNativeInteropAllNullableTypesWithoutRecursion(
    NativeInteropAllNullableTypesWithoutRecursion? everything,
  ) {
    return everything;
  }

  @override
  NativeInteropAllTypes echoNativeInteropAllTypes(NativeInteropAllTypes everything) {
    return everything;
  }

  @override
  NativeInteropAnotherEnum echoNativeInteropAnotherEnum(NativeInteropAnotherEnum anotherEnum) {
    return anotherEnum;
  }

  @override
  List<Object?> echoList(List<Object?> list) {
    return list;
  }

  @override
  Map<Object?, Object?> echoMap(Map<Object?, Object?> map) {
    return map;
  }

  @override
  List<NativeInteropAllNullableTypes> echoNonNullClassList(
    List<NativeInteropAllNullableTypes> classList,
  ) {
    return classList;
  }

  @override
  Map<int, NativeInteropAllNullableTypes> echoNonNullClassMap(
    Map<int, NativeInteropAllNullableTypes> classMap,
  ) {
    return classMap;
  }

  @override
  List<NativeInteropAnEnum> echoNonNullEnumList(List<NativeInteropAnEnum> enumList) {
    return enumList;
  }

  @override
  Map<NativeInteropAnEnum, NativeInteropAnEnum> echoNonNullEnumMap(
    Map<NativeInteropAnEnum, NativeInteropAnEnum> enumMap,
  ) {
    return enumMap;
  }

  @override
  Map<int, int> echoNonNullIntMap(Map<int, int> intMap) {
    return intMap;
  }

  @override
  Map<String, String> echoNonNullStringMap(Map<String, String> stringMap) {
    return stringMap;
  }

  @override
  bool? echoNullableBool(bool? aBool) {
    return aBool;
  }

  @override
  List<NativeInteropAllNullableTypes?>? echoNullableClassList(
    List<NativeInteropAllNullableTypes?>? classList,
  ) {
    return classList;
  }

  @override
  Map<int?, NativeInteropAllNullableTypes?>? echoNullableClassMap(
    Map<int?, NativeInteropAllNullableTypes?>? classMap,
  ) {
    return classMap;
  }

  @override
  double? echoNullableDouble(double? aDouble) {
    return aDouble;
  }

  @override
  NativeInteropAnEnum? echoNullableEnum(NativeInteropAnEnum? anEnum) {
    return anEnum;
  }

  @override
  List<NativeInteropAnEnum?>? echoNullableEnumList(List<NativeInteropAnEnum?>? enumList) {
    return enumList;
  }

  @override
  Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? echoNullableEnumMap(
    Map<NativeInteropAnEnum?, NativeInteropAnEnum?>? enumMap,
  ) {
    return enumMap;
  }

  @override
  int? echoNullableInt(int? anInt) {
    return anInt;
  }

  @override
  Map<int?, int?>? echoNullableIntMap(Map<int?, int?>? intMap) {
    return intMap;
  }

  @override
  List<Object?>? echoNullableList(List<Object?>? list) {
    return list;
  }

  @override
  Map<Object?, Object?>? echoNullableMap(Map<Object?, Object?>? map) {
    return map;
  }

  @override
  List<NativeInteropAllNullableTypes>? echoNullableNonNullClassList(
    List<NativeInteropAllNullableTypes>? classList,
  ) {
    return classList;
  }

  @override
  Map<int, NativeInteropAllNullableTypes>? echoNullableNonNullClassMap(
    Map<int, NativeInteropAllNullableTypes>? classMap,
  ) {
    return classMap;
  }

  @override
  Int32List? echoNullableInt32List(Int32List? list) {
    return list;
  }

  @override
  Int64List? echoNullableInt64List(Int64List? list) {
    return list;
  }

  @override
  Float32List? echoNullableFloat32List(Float32List? list) {
    return list;
  }

  @override
  Float64List? echoNullableFloat64List(Float64List? list) {
    return list;
  }

  @override
  List<NativeInteropAnEnum>? echoNullableNonNullEnumList(List<NativeInteropAnEnum>? enumList) {
    return enumList;
  }

  @override
  Map<NativeInteropAnEnum, NativeInteropAnEnum>? echoNullableNonNullEnumMap(
    Map<NativeInteropAnEnum, NativeInteropAnEnum>? enumMap,
  ) {
    return enumMap;
  }

  @override
  Map<int, int>? echoNullableNonNullIntMap(Map<int, int>? intMap) {
    return intMap;
  }

  @override
  Map<String, String>? echoNullableNonNullStringMap(Map<String, String>? stringMap) {
    return stringMap;
  }

  @override
  String? echoNullableString(String? aString) {
    return aString;
  }

  @override
  Map<String?, String?>? echoNullableStringMap(Map<String?, String?>? stringMap) {
    return stringMap;
  }

  @override
  Uint8List? echoNullableUint8List(Uint8List? list) {
    return list;
  }

  @override
  Map<String?, String?> echoStringMap(Map<String?, String?> stringMap) {
    return stringMap;
  }

  @override
  Uint8List echoUint8List(Uint8List list) {
    return list;
  }

  @override
  Future<void> noopAsync() async {
    return;
  }

  @override
  NativeInteropAllNullableTypes sendMultipleNullableTypes(
    bool? aNullableBool,
    int? aNullableInt,
    String? aNullableString,
  ) {
    return NativeInteropAllNullableTypes(
      aNullableBool: aNullableBool,
      aNullableInt: aNullableInt,
      aNullableString: aNullableString,
    );
  }

  @override
  NativeInteropAllNullableTypesWithoutRecursion sendMultipleNullableTypesWithoutRecursion(
    bool? aNullableBool,
    int? aNullableInt,
    String? aNullableString,
  ) {
    return NativeInteropAllNullableTypesWithoutRecursion(
      aNullableBool: aNullableBool,
      aNullableInt: aNullableInt,
      aNullableString: aNullableString,
    );
  }

  @override
  Object? throwError() {
    throw PlatformException(code: 'code', message: 'message', details: 'details');
  }

  @override
  Future<Object?> throwFlutterErrorAsync() {
    throw PlatformException(code: 'code', message: 'message', details: 'details');
  }

  @override
  void throwErrorFromVoid() {
    throw PlatformException(code: 'code', message: 'message', details: 'details');
  }
}

class _NativeInteropReservedNamesFlutterApiImpl extends NativeInteropReservedNamesFlutterApi {
  @override
  String release(String value) => value;

  @override
  String type() => 'type';

  @override
  String implementIn(String value) => value;

  @override
  bool isNull() => true;

  @override
  String getReference() => 'reference';

  @override
  String register(String value) => value;

  @override
  String dartApi() => 'dartApi';
}

class _PrefixedReservedNamesFlutterApiImpl extends NativeInteropReservedNamesFlutterApi {
  _PrefixedReservedNamesFlutterApiImpl(this.prefix);

  final String prefix;

  @override
  String release(String value) => '$prefix:$value';

  @override
  String type() => '$prefix:type';

  @override
  String implementIn(String value) => '$prefix:$value';

  @override
  bool isNull() => true;

  @override
  String getReference() => '$prefix:reference';

  @override
  String register(String value) => '$prefix:$value';

  @override
  String dartApi() => '$prefix:dartApi';
}
