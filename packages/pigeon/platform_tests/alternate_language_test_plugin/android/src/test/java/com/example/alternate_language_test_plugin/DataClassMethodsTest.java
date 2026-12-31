// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.example.alternate_language_test_plugin;

import static org.junit.Assert.*;
import static org.mockito.Mockito.*;

import com.example.alternate_language_test_plugin.CoreTests.AllNullableTypes;
import com.example.alternate_language_test_plugin.CoreTests.AllTypes;
import com.example.alternate_language_test_plugin.CoreTests.FlutterIntegrationCoreApi;
import io.flutter.plugin.common.BinaryMessenger;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.junit.Test;

public class DataClassMethodsTest {

  void compareAllTypes(AllTypes firstTypes, AllTypes secondTypes) {
    assertEquals(firstTypes == null, secondTypes == null);
    if (firstTypes == null || secondTypes == null) {
      return;
    }
    // Check all the fields individually to ensure that everything is as expected.
    assertEquals(firstTypes.getABool(), secondTypes.getABool());
    assertEquals(firstTypes.getAnInt(), secondTypes.getAnInt());
    assertEquals(firstTypes.getAnInt64(), secondTypes.getAnInt64());
    assertEquals(firstTypes.getADouble(), secondTypes.getADouble());
    assertArrayEquals(firstTypes.getAByteArray(), secondTypes.getAByteArray());
    assertArrayEquals(firstTypes.getA4ByteArray(), secondTypes.getA4ByteArray());
    assertArrayEquals(firstTypes.getA8ByteArray(), secondTypes.getA8ByteArray());
    assertTrue(floatArraysEqual(firstTypes.getAFloat32Array(), secondTypes.getAFloat32Array()));
    assertTrue(floatArraysEqual(firstTypes.getAFloatArray(), secondTypes.getAFloatArray()));
    assertEquals(firstTypes.getAnEnum(), secondTypes.getAnEnum());
    assertEquals(firstTypes.getAnotherEnum(), secondTypes.getAnotherEnum());
    assertEquals(firstTypes.getAnObject(), secondTypes.getAnObject());
    assertArrayEquals(firstTypes.getList().toArray(), secondTypes.getList().toArray());
    assertArrayEquals(firstTypes.getStringList().toArray(), secondTypes.getStringList().toArray());
    assertArrayEquals(firstTypes.getBoolList().toArray(), secondTypes.getBoolList().toArray());
    assertArrayEquals(firstTypes.getDoubleList().toArray(), secondTypes.getDoubleList().toArray());
    assertArrayEquals(firstTypes.getIntList().toArray(), secondTypes.getIntList().toArray());
    assertArrayEquals(
        firstTypes.getMap().keySet().toArray(), secondTypes.getMap().keySet().toArray());
    assertArrayEquals(
        firstTypes.getMap().values().toArray(), secondTypes.getMap().values().toArray());

    // Also check that the implementation of equality works.
    assertEquals(firstTypes, secondTypes);
    assertEquals(firstTypes.hashCode(), secondTypes.hashCode());
  }

  void compareAllNullableTypes(AllNullableTypes firstTypes, AllNullableTypes secondTypes) {
    assertEquals(firstTypes == null, secondTypes == null);
    if (firstTypes == null || secondTypes == null) {
      return;
    }
    // Check all the fields individually to ensure that everything is as expected.
    assertEquals(firstTypes.getANullableBool(), secondTypes.getANullableBool());
    assertEquals(firstTypes.getANullableInt(), secondTypes.getANullableInt());
    assertEquals(firstTypes.getANullableDouble(), secondTypes.getANullableDouble());
    assertEquals(firstTypes.getANullableString(), secondTypes.getANullableString());
    assertArrayEquals(firstTypes.getANullableByteArray(), secondTypes.getANullableByteArray());
    assertArrayEquals(firstTypes.getANullable4ByteArray(), secondTypes.getANullable4ByteArray());
    assertArrayEquals(firstTypes.getANullable8ByteArray(), secondTypes.getANullable8ByteArray());
    assertTrue(
        floatArraysEqual(
            firstTypes.getANullableFloat32Array(), secondTypes.getANullableFloat32Array()));
    assertTrue(
        floatArraysEqual(
            firstTypes.getANullableFloatArray(), secondTypes.getANullableFloatArray()));
    assertEquals(firstTypes.getANullableObject(), secondTypes.getANullableObject());
    assertArrayEquals(firstTypes.getList().toArray(), secondTypes.getList().toArray());
    assertArrayEquals(firstTypes.getStringList().toArray(), secondTypes.getStringList().toArray());
    assertArrayEquals(firstTypes.getBoolList().toArray(), secondTypes.getBoolList().toArray());
    assertArrayEquals(firstTypes.getDoubleList().toArray(), secondTypes.getDoubleList().toArray());
    assertArrayEquals(firstTypes.getIntList().toArray(), secondTypes.getIntList().toArray());
    assertArrayEquals(firstTypes.getListList().toArray(), secondTypes.getListList().toArray());
    assertArrayEquals(
        firstTypes.getMap().keySet().toArray(), secondTypes.getMap().keySet().toArray());
    assertArrayEquals(
        firstTypes.getMap().values().toArray(), secondTypes.getMap().values().toArray());
    assertArrayEquals(
        firstTypes.getStringMap().keySet().toArray(),
        secondTypes.getStringMap().keySet().toArray());
    assertArrayEquals(
        firstTypes.getStringMap().values().toArray(),
        secondTypes.getStringMap().values().toArray());
    assertArrayEquals(
        firstTypes.getIntMap().keySet().toArray(), secondTypes.getIntMap().keySet().toArray());
    assertArrayEquals(
        firstTypes.getIntMap().values().toArray(), secondTypes.getIntMap().values().toArray());

    // Also check that the implementation of equality works.
    assertEquals(firstTypes, secondTypes);
    assertEquals(firstTypes.hashCode(), secondTypes.hashCode());
  }

  @Test
  public void nullValues() {
    AllNullableTypes everything = new AllNullableTypes();
    BinaryMessenger binaryMessenger = mock(BinaryMessenger.class);
    doAnswer(
            invocation -> {
              ByteBuffer message = invocation.getArgument(1);
              BinaryMessenger.BinaryReply reply = invocation.getArgument(2);
              message.position(0);
              @SuppressWarnings("unchecked")
              ArrayList<Object> args =
                  (ArrayList<Object>) FlutterIntegrationCoreApi.getCodec().decodeMessage(message);
              ByteBuffer replyData = FlutterIntegrationCoreApi.getCodec().encodeMessage(args);
              replyData.position(0);
              reply.reply(replyData);
              return null;
            })
        .when(binaryMessenger)
        .send(anyString(), any(), any());
    FlutterIntegrationCoreApi api = new FlutterIntegrationCoreApi(binaryMessenger);
    boolean[] didCall = {false};
    api.echoAllNullableTypes(
        everything,
        new CoreTests.NullableResult<AllNullableTypes>() {
          public void success(AllNullableTypes result) {
            didCall[0] = true;
            assertNull(everything.getANullableBool());
            assertNull(everything.getANullableInt());
            assertNull(everything.getANullableDouble());
            assertNull(everything.getANullableString());
            assertNull(everything.getANullableByteArray());
            assertNull(everything.getANullable4ByteArray());
            assertNull(everything.getANullable8ByteArray());
            assertNull(everything.getANullableFloat32Array());
            assertNull(everything.getANullableFloatArray());
            assertNull(everything.getList());
            assertNull(everything.getDoubleList());
            assertNull(everything.getIntList());
            assertNull(everything.getStringList());
            assertNull(everything.getBoolList());
            assertNull(everything.getListList());
            assertNull(everything.getMap());
            assertNull(everything.getStringMap());
            assertNull(everything.getIntMap());
          }

          public void error(Throwable error) {
            assertEquals(error, null);
          }
        });
    assertTrue(didCall[0]);
  }

  private static <K, J> HashMap<K, J> makeMap(K key, J value) {
    HashMap<K, J> result = new HashMap<K, J>();
    result.put(key, value);
    return result;
  }

  private static boolean floatArraysEqual(float[] x, float[] y) {
    if (x.length != y.length) {
      return false;
    }
    for (int i = 0; i < x.length; ++i) {
      if (x[i] != y[i]) {
        return false;
      }
    }
    return true;
  }

  private static boolean floatArraysEqual(double[] x, double[] y) {
    if (x.length != y.length) {
      return false;
    }
    for (int i = 0; i < x.length; ++i) {
      if (x[i] != y[i]) {
        return false;
      }
    }
    return true;
  }

  @Test
  public void hasValues() {
    // Not inline due to warnings about an ambiguous varargs call when inline.
    final List<Object> genericList = Arrays.asList(new Object[] {"hello", 1, true, false, null});
    final List<List<Object>> listList = new ArrayList<>(Arrays.asList());
    final List<Map<Object, Object>> mapList = new ArrayList<>(Arrays.asList());
    final Map<Long, List<Object>> listMap = new HashMap<Long, List<Object>>();
    final Map<Long, Map<Object, Object>> mapMap = new HashMap<Long, Map<Object, Object>>();
    listList.add(genericList);
    mapList.add(makeMap("hello", 1234));
    listMap.put(1L, genericList);
    mapMap.put(1L, makeMap("hello", 1234));
    AllTypes allEverything =
        new AllTypes.Builder()
            .setABool(false)
            .setAnInt(1234L)
            .setAnInt64(4321L)
            .setADouble(2.0)
            .setAString("hello")
            .setAByteArray(new byte[] {1, 2, 3, 4})
            .setA4ByteArray(new int[] {1, 2, 3, 4})
            .setA8ByteArray(new long[] {1, 2, 3, 4})
            .setAFloat32Array(new float[] {0.5f, 0.25f, 1.5f, 1.25f})
            .setAFloatArray(new double[] {0.5, 0.25, 1.5, 1.25})
            .setAnEnum(CoreTests.AnEnum.ONE)
            .setAnotherEnum(CoreTests.AnotherEnum.JUST_IN_CASE)
            .setAnObject(0)
            .setList(genericList)
            .setBoolList(Arrays.asList(new Boolean[] {true, false}))
            .setDoubleList(Arrays.asList(new Double[] {0.5, 0.25, 1.5, 1.25}))
            .setIntList(Arrays.asList(new Long[] {1l, 2l, 3l, 4l}))
            .setStringList(Arrays.asList(new String[] {"string", "another one"}))
            .setObjectList(genericList)
            .setEnumList(
                Arrays.asList(
                    new CoreTests.AnEnum[] {CoreTests.AnEnum.ONE, CoreTests.AnEnum.FORTY_TWO}))
            .setListList(listList)
            .setMapList(mapList)
            .setMap(makeMap("hello", 1234))
            .setIntMap(makeMap(1L, 0L))
            .setStringMap(makeMap("hello", "you"))
            .setObjectMap(makeMap("E", 4321))
            .setEnumMap(makeMap(CoreTests.AnEnum.ONE, CoreTests.AnEnum.FOUR_HUNDRED_TWENTY_TWO))
            .setListMap(listMap)
            .setMapMap(mapMap)
            .build();

    AllNullableTypes everything =
        new AllNullableTypes.Builder()
            .setANullableBool(false)
            .setANullableInt(1234L)
            .setANullableDouble(2.0)
            .setANullableString("hello")
            .setANullableByteArray(new byte[] {1, 2, 3, 4})
            .setANullable4ByteArray(new int[] {1, 2, 3, 4})
            .setANullable8ByteArray(new long[] {1, 2, 3, 4})
            .setANullableFloat32Array(new float[] {0.5f, 0.25f, 1.5f, 1.25f})
            .setANullableFloatArray(new double[] {0.5, 0.25, 1.5, 1.25})
            .setANullableObject(0)
            .setList(Arrays.asList(genericList))
            .setBoolList(Arrays.asList(new Boolean[] {true, false}))
            .setDoubleList(Arrays.asList(new Double[] {0.5, 0.25, 1.5, 1.25}))
            .setIntList(Arrays.asList(new Long[] {1l, 2l, 3l, 4l}))
            .setStringList(Arrays.asList(new String[] {"string", "another one"}))
            .setListList(listList)
            .setMap(makeMap("hello", 1234))
            .setStringMap(makeMap("hello", "you"))
            .setIntMap(makeMap(2L, -2L))
            .build();

    BinaryMessenger binaryMessenger = mock(BinaryMessenger.class);
    doAnswer(
            invocation -> {
              ByteBuffer message = invocation.getArgument(1);
              BinaryMessenger.BinaryReply reply = invocation.getArgument(2);
              message.position(0);
              @SuppressWarnings("unchecked")
              ArrayList<Object> args =
                  (ArrayList<Object>) FlutterIntegrationCoreApi.getCodec().decodeMessage(message);
              ByteBuffer replyData = FlutterIntegrationCoreApi.getCodec().encodeMessage(args);
              replyData.position(0);
              reply.reply(replyData);
              return null;
            })
        .when(binaryMessenger)
        .send(anyString(), any(), any());
    FlutterIntegrationCoreApi api = new FlutterIntegrationCoreApi(binaryMessenger);
    boolean[] didCall = {false};
    api.echoAllNullableTypes(
        everything,
        new CoreTests.NullableResult<AllNullableTypes>() {
          public void success(AllNullableTypes result) {
            didCall[0] = true;
            compareAllNullableTypes(everything, result);
          }

          public void error(Throwable error) {
            assertEquals(error, null);
          }
        });
    assertTrue(didCall[0]);
  }

  @Test
  public void testToStringFullOutput() {
    final List<Object> genericList = Arrays.asList(new Object[] {"hello", 1, true, false, null});
    final List<List<Object>> listList = new ArrayList<>(Arrays.asList());
    final List<Map<Object, Object>> mapList = new ArrayList<>(Arrays.asList());
    final Map<Long, List<Object>> listMap = new HashMap<Long, List<Object>>();
    final Map<Long, Map<Object, Object>> mapMap = new HashMap<Long, Map<Object, Object>>();
    listList.add(genericList);
    mapList.add(makeMap("hello", 1234));
    listMap.put(1L, genericList);
    mapMap.put(1L, makeMap("hello", 1234));
    AllTypes allEverything =
        new AllTypes.Builder()
            .setABool(false)
            .setAnInt(1234L)
            .setAnInt64(4321L)
            .setADouble(2.0)
            .setAString("hello")
            .setAByteArray(new byte[] {1, 2, 3, 4})
            .setA4ByteArray(new int[] {1, 2, 3, 4})
            .setA8ByteArray(new long[] {1, 2, 3, 4})
            .setAFloat32Array(new float[] {0.5f, 0.25f, 1.5f, 1.25f})
            .setAFloatArray(new double[] {0.5, 0.25, 1.5, 1.25})
            .setAnEnum(CoreTests.AnEnum.ONE)
            .setAnotherEnum(CoreTests.AnotherEnum.JUST_IN_CASE)
            .setAnObject(0)
            .setList(genericList)
            .setBoolList(Arrays.asList(new Boolean[] {true, false}))
            .setDoubleList(Arrays.asList(new Double[] {0.5, 0.25, 1.5, 1.25}))
            .setIntList(Arrays.asList(new Long[] {1l, 2l, 3l, 4l}))
            .setStringList(Arrays.asList(new String[] {"string", "another one"}))
            .setObjectList(genericList)
            .setEnumList(
                Arrays.asList(
                    new CoreTests.AnEnum[] {CoreTests.AnEnum.ONE, CoreTests.AnEnum.FORTY_TWO}))
            .setListList(listList)
            .setMapList(mapList)
            .setMap(makeMap("hello", 1234))
            .setIntMap(makeMap(1L, 0L))
            .setStringMap(makeMap("hello", "you"))
            .setObjectMap(makeMap("E", 4321))
            .setEnumMap(makeMap(CoreTests.AnEnum.ONE, CoreTests.AnEnum.FOUR_HUNDRED_TWENTY_TWO))
            .setListMap(listMap)
            .setMapMap(mapMap)
            .build();
    assertEquals(
        "AllTypes{aBool=false, anInt=1234, anInt64=4321, aDouble=2.0, aByteArray=[1, 2, 3, 4],"
            + " a4ByteArray=[1, 2, 3, 4], a8ByteArray=[1, 2, 3, 4], aFloat32Array=[0.5, 0.25, 1.5,"
            + " 1.25], aFloatArray=[0.5, 0.25, 1.5, 1.25], anEnum=ONE,"
            + " anotherEnum=JUST_IN_CASE, aString=hello, anObject=0,"
            + " list=[hello, 1, true, false, null], stringList=[string, another one], intList=[1,"
            + " 2, 3, 4], doubleList=[0.5, 0.25, 1.5, 1.25], boolList=[true, false], enumList=[ONE,"
            + " FORTY_TWO], objectList=[hello, 1, true, false, null], listList=[[hello, 1, true,"
            + " false, null]], mapList=[{hello=1234}], map={hello=1234}, stringMap={hello=you},"
            + " intMap={1=0}, enumMap={ONE=FOUR_HUNDRED_TWENTY_TWO}, objectMap={E=4321},"
            + " listMap={1=[hello, 1, true, false, null]}, mapMap={1={hello=1234}}}",
        allEverything.toString());
  }

  @Test
  public void equalityWithNaN() {
    AllNullableTypes withNaN =
        new AllNullableTypes.Builder().setANullableDouble(Double.NaN).build();
    AllNullableTypes withAnotherNaN =
        new AllNullableTypes.Builder().setANullableDouble(Double.NaN).build();
    assertEquals(withNaN, withAnotherNaN);
    assertEquals(withNaN.hashCode(), withAnotherNaN.hashCode());
  }

  @Test
  public void crossTypeEquality() {
    AllNullableTypes a = new AllNullableTypes.Builder().setANullableInt(1L).build();
    CoreTests.AllNullableTypesWithoutRecursion b =
        new CoreTests.AllNullableTypesWithoutRecursion.Builder().setANullableInt(1L).build();
    assertNotEquals(a, b);
    assertNotEquals(b, a);
  }

  @Test
  public void zeroEquality() {
    AllNullableTypes a = new AllNullableTypes.Builder().setANullableDouble(0.0).build();
    AllNullableTypes b = new AllNullableTypes.Builder().setANullableDouble(-0.0).build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void nestedByteArrayEquality() {
    byte[] data = new byte[] {1, 2, 3};
    List<Object> list1 = new ArrayList<>();
    list1.add(data);
    AllNullableTypes a = new AllNullableTypes.Builder().setList(list1).build();

    List<Object> list2 = new ArrayList<>();
    list2.add(new byte[] {1, 2, 3});
    AllNullableTypes b = new AllNullableTypes.Builder().setList(list2).build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void nestedZeroListEquality() {
    List<Double> list1 = new ArrayList<>();
    list1.add(0.0);
    AllNullableTypes a = new AllNullableTypes.Builder().setDoubleList(list1).build();

    List<Double> list2 = new ArrayList<>();
    list2.add(-0.0);
    AllNullableTypes b = new AllNullableTypes.Builder().setDoubleList(list2).build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void zeroMapKeyEquality() {
    Map<Object, Object> map1 = new HashMap<>();
    map1.put(0.0, "a");
    AllNullableTypes a = new AllNullableTypes.Builder().setMap(map1).build();

    Map<Object, Object> map2 = new HashMap<>();
    map2.put(-0.0, "a");
    AllNullableTypes b = new AllNullableTypes.Builder().setMap(map2).build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void nestedZeroArrayEquality() {
    AllNullableTypes a =
        new AllNullableTypes.Builder().setANullableFloatArray(new double[] {0.0}).build();
    AllNullableTypes b =
        new AllNullableTypes.Builder().setANullableFloatArray(new double[] {-0.0}).build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void nestedZeroFloat32ArrayEquality() {
    AllNullableTypes a =
        new AllNullableTypes.Builder()
            .setANullableFloat32Array(new float[] {0.0f, Float.NaN})
            .build();
    AllNullableTypes b =
        new AllNullableTypes.Builder()
            .setANullableFloat32Array(new float[] {-0.0f, Float.NaN})
            .build();

    assertEquals(a, b);
    assertEquals(a.hashCode(), b.hashCode());
  }

  @Test
  public void testConstants() {
    assertEquals("stringConstantValue", CoreTests.aStringConstant);
    assertEquals("string\\'\\\"\\$ConstantValue", CoreTests.aStringConstantWithEscapes);
    assertEquals(42L, CoreTests.anIntConstant);
    assertEquals(3.14, CoreTests.aDoubleConstant, 0.0001);
    assertTrue(CoreTests.aBoolConstant);
  }
}
