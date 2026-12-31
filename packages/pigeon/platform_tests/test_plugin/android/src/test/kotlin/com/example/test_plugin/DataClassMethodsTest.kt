// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.example.test_plugin

import io.flutter.plugin.common.BinaryMessenger
import io.mockk.every
import io.mockk.mockk
import java.nio.ByteBuffer
import java.util.ArrayList
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test

internal class DataClassMethodsTest {

  @Test
  fun testNullValues() = runTest {
    val everything = AllNullableTypes()
    val binaryMessenger = mockk<BinaryMessenger>()
    val api = FlutterIntegrationCoreApi(binaryMessenger)

    every { binaryMessenger.send(any(), any(), any()) } answers
        {
          val codec = FlutterIntegrationCoreApi.codec
          val message = arg<ByteBuffer>(1)
          val reply = arg<BinaryMessenger.BinaryReply>(2)
          message.position(0)
          val args = codec.decodeMessage(message) as ArrayList<*>
          val replyData = codec.encodeMessage(args)
          replyData?.position(0)
          reply.reply(replyData)
        }

    val res = api.echoAllNullableTypes(everything)
    assertEquals(everything, res)
  }

  @Test
  fun testRoundtripNullValues() {
    val everything = AllNullableTypes()
    val codec = FlutterIntegrationCoreApi.codec
    val encoded = codec.encodeMessage(everything)
    encoded?.rewind()
    val decoded = codec.decodeMessage(encoded)
    assertEquals(everything, decoded)
  }

  fun getFullyPopulatedAllNullableTypes(): AllNullableTypes {
    val stringList = listOf("string", "another one")

    return AllNullableTypes(
        aNullableBool = false,
        aNullableInt = 1234L,
        aNullableDouble = 2.0,
        aNullableString = "hello",
        aNullableByteArray = byteArrayOf(1, 2, 3, 4),
        aNullable4ByteArray = intArrayOf(1, 2, 3, 4),
        aNullable8ByteArray = longArrayOf(1, 2, 3, 4),
        aNullableFloat32Array = floatArrayOf(0.5f, 0.25f, 1.5f, 1.25f),
        aNullableFloatArray = doubleArrayOf(0.5, 0.25, 1.5, 1.25),
        aNullableEnum = AnEnum.TWO,
        anotherNullableEnum = AnotherEnum.JUST_IN_CASE,
        aNullableObject = 0,
        list = listOf(1, 2, 3),
        stringList = stringList,
        boolList = listOf(true, false),
        enumList = listOf(AnEnum.ONE, AnEnum.TWO),
        intList = listOf(1, 2),
        doubleList = listOf(1.1, 2.2),
        objectList = listOf(1, 2, 3),
        listList = listOf(stringList, stringList.toList()),
        mapList = listOf(mapOf("hello" to 1234), mapOf("hello" to 1234)),
        map = mapOf("hello" to 1234),
        stringMap = mapOf("hello" to "you"),
        intMap = mapOf(1L to 0L),
        objectMap = mapOf("hello" to 1234),
        enumMap =
            mapOf(AnEnum.ONE to AnEnum.FORTY_TWO, AnEnum.TWO to AnEnum.FOUR_HUNDRED_TWENTY_TWO),
        listMap = mapOf(1L to stringList),
        mapMap = mapOf(1L to mapOf()))
  }

  @Test
  fun testHasValues() = runTest {
    val everything = getFullyPopulatedAllNullableTypes()
    val binaryMessenger = mockk<BinaryMessenger>()
    val api = FlutterIntegrationCoreApi(binaryMessenger)

    every { binaryMessenger.send(any(), any(), any()) } answers
        {
          val codec = FlutterIntegrationCoreApi.codec
          val message = arg<ByteBuffer>(1)
          val reply = arg<BinaryMessenger.BinaryReply>(2)
          message.position(0)
          val args = codec.decodeMessage(message) as ArrayList<*>
          val replyData = codec.encodeMessage(args)
          replyData?.position(0)
          reply.reply(replyData)
        }

    val res = api.echoAllNullableTypes(everything)
    assertEquals(everything, res)
  }

  @Test
  fun testRoundtripHasValues() {
    val everything = getFullyPopulatedAllNullableTypes()
    val codec = FlutterIntegrationCoreApi.codec
    val encoded = codec.encodeMessage(everything)
    encoded?.rewind()
    val decoded = codec.decodeMessage(encoded)
    assertEquals(everything, decoded)
  }

  private val correctList = listOf<Any?>("a", 2, "three")
  private val matchingList = correctList.toMutableList()
  private val differentList = listOf<Any?>("a", 2, "three", 4.0)

  private val correctMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "c" to "three")
  private val matchingMap = correctMap.toMap()
  private val differentKeyMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "d" to "three")
  private val differentValueMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "c" to "five")

  private val correctListInMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "c" to correctList)
  private val matchingListInMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "c" to matchingList)
  private val differentListInMap = mapOf<Any, Any?>("a" to 1, "b" to 2, "c" to differentList)

  private val correctMapInList = listOf<Any?>("a", 2, correctMap)
  private val matchingMapInList = listOf<Any?>("a", 2, matchingMap)
  private val differentKeyMapInList = listOf<Any?>("a", 2, differentKeyMap)
  private val differentValueMapInList = listOf<Any?>("a", 2, differentValueMap)

  @Test
  fun `equality method correctly checks deep equality`() {
    val generic = AllNullableTypes(list = correctList, map = correctMap)
    val identical = generic.copy()
    assertEquals(generic, identical)
  }

  @Test
  fun `equality method correctly identifies non-matching classes`() {
    val generic = AllNullableTypes(list = correctList, map = correctMap)
    val allNull = AllNullableTypes()
    assertNotEquals(allNull, generic)
  }

  @Test
  fun `equality method correctly identifies non-matching lists in classes`() {
    val withList = AllNullableTypes(list = correctList)
    val withDifferentList = AllNullableTypes(list = differentList)
    assertNotEquals(withList, withDifferentList)
  }

  @Test
  fun `equality method correctly identifies matching -but unique- lists in classes`() {
    val withList = AllNullableTypes(list = correctList)
    val withDifferentList = AllNullableTypes(list = matchingList)
    assertEquals(withList, withDifferentList)
  }

  @Test
  fun `equality method correctly identifies non-matching keys in maps in classes`() {
    val withMap = AllNullableTypes(map = correctMap)
    val withDifferentMap = AllNullableTypes(map = differentKeyMap)
    assertNotEquals(withMap, withDifferentMap)
  }

  @Test
  fun `equality method correctly identifies non-matching values in maps in classes`() {
    val withMap = AllNullableTypes(map = correctMap)
    val withDifferentMap = AllNullableTypes(map = differentValueMap)
    assertNotEquals(withMap, withDifferentMap)
  }

  @Test
  fun `equality method correctly identifies matching -but unique- maps in classes`() {
    val withMap = AllNullableTypes(map = correctMap)
    val withDifferentMap = AllNullableTypes(map = matchingMap)
    assertEquals(withMap, withDifferentMap)
  }

  @Test
  fun `equality method correctly identifies non-matching lists nested in maps in classes`() {
    val withListInMap = AllNullableTypes(map = correctListInMap)
    val withDifferentListInMap = AllNullableTypes(map = differentListInMap)
    assertNotEquals(withListInMap, withDifferentListInMap)
  }

  @Test
  fun `equality method correctly identifies matching -but unique- lists nested in maps in classes`() {
    val withListInMap = AllNullableTypes(map = correctListInMap)
    val withDifferentListInMap = AllNullableTypes(map = matchingListInMap)
    assertEquals(withListInMap, withDifferentListInMap)
  }

  @Test
  fun `equality method correctly identifies non-matching keys in maps nested in lists in classes`() {
    val withMapInList = AllNullableTypes(list = correctMapInList)
    val withDifferentMapInList = AllNullableTypes(list = differentKeyMapInList)
    assertNotEquals(withMapInList, withDifferentMapInList)
  }

  @Test
  fun `equality method correctly identifies non-matching values in maps nested in lists in classes`() {
    val withMapInList = AllNullableTypes(list = correctMapInList)
    val withDifferentMapInList = AllNullableTypes(list = differentValueMapInList)
    assertNotEquals(withMapInList, withDifferentMapInList)
  }

  @Test
  fun `equality method correctly identifies matching -but unique- maps nested in lists in classes`() {
    val withMapInList = AllNullableTypes(list = correctMapInList)
    val withDifferentMapInList = AllNullableTypes(list = matchingMapInList)
    assertEquals(withMapInList, withDifferentMapInList)
  }

  @Test
  fun `equality method correctly identifies NaN matches`() {
    val withNaN = AllNullableTypes(aNullableDouble = Double.NaN)
    val withAnotherNaN = AllNullableTypes(aNullableDouble = Double.NaN)
    assertEquals(withNaN, withAnotherNaN)
    assertEquals(withNaN.hashCode(), withAnotherNaN.hashCode())
  }

  @Test
  fun `cross-type equality returns false`() {
    val a = AllNullableTypes(aNullableInt = 1)
    val b = AllNullableTypesWithoutRecursion(aNullableInt = 1)
    assertNotEquals(a, b)
    assertNotEquals(b, a)
  }

  @Test
  fun `byteArray equality`() {
    val a = AllNullableTypes(aNullableByteArray = byteArrayOf(1, 2, 3))
    val b = AllNullableTypes(aNullableByteArray = byteArrayOf(1, 2, 3))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `zero equality`() {
    val a = AllNullableTypes(aNullableDouble = 0.0)
    val b = AllNullableTypes(aNullableDouble = -0.0)
    // In many platforms, 0.0 and -0.0 are treated as equal.
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `zero map key equality`() {
    val a = AllNullableTypes(map = mapOf(0.0 to "a"))
    val b = AllNullableTypes(map = mapOf(-0.0 to "a"))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `nested NaN equality`() {
    val a = AllNullableTypes(doubleList = listOf(Double.NaN))
    val b = AllNullableTypes(doubleList = listOf(Double.NaN))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `nested zero list equality`() {
    val a = AllNullableTypes(doubleList = listOf(0.0))
    val b = AllNullableTypes(doubleList = listOf(-0.0))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `nested zero array equality`() {
    val a = AllNullableTypes(aNullableFloatArray = doubleArrayOf(0.0))
    val b = AllNullableTypes(aNullableFloatArray = doubleArrayOf(-0.0))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `nested zero float32 array equality`() {
    val a = AllNullableTypes(aNullableFloat32Array = floatArrayOf(0.0f, Float.NaN))
    val b = AllNullableTypes(aNullableFloat32Array = floatArrayOf(-0.0f, Float.NaN))
    assertEquals(a, b)
    assertEquals(a.hashCode(), b.hashCode())
  }

  @Test
  fun `toString full output serialization`() {
    // On the JVM/Android, LinkedHashMap and standard Collection string formatting
    // are deterministic, preserving insertion order. Thus, exact string snapshotting
    // provides safe, complete, and robust validation across all 31 fields.
    val everything = getFullyPopulatedAllNullableTypes()
    assertEquals(
        "AllNullableTypes(aNullableBool=false, aNullableInt=1234, aNullableInt64=null, aNullableDouble=2.0, aNullableByteArray=[1, 2, 3, 4], aNullable4ByteArray=[1, 2, 3, 4], aNullable8ByteArray=[1, 2, 3, 4], aNullableFloat32Array=[0.5, 0.25, 1.5, 1.25], aNullableFloatArray=[0.5, 0.25, 1.5, 1.25], aNullableEnum=TWO, anotherNullableEnum=JUST_IN_CASE, aNullableString=hello, aNullableObject=0, allNullableTypes=null, list=[1, 2, 3], stringList=[string, another one], intList=[1, 2], doubleList=[1.1, 2.2], boolList=[true, false], enumList=[ONE, TWO], objectList=[1, 2, 3], listList=[[string, another one], [string, another one]], mapList=[{hello=1234}, {hello=1234}], recursiveClassList=null, map={hello=1234}, stringMap={hello=you}, intMap={1=0}, enumMap={ONE=FORTY_TWO, TWO=FOUR_HUNDRED_TWENTY_TWO}, objectMap={hello=1234}, listMap={1=[string, another one]}, mapMap={1={}}, recursiveClassMap=null)",
        everything.toString())
  }

  @Test
  fun testConstants() {
    assertEquals("stringConstantValue", aStringConstant)
    assertEquals("string\\'\\\"\\\$ConstantValue", aStringConstantWithEscapes)
    assertEquals(42L, anIntConstant)
    assertEquals(3.14, aDoubleConstant, 0.0)
    assertEquals(true, aBoolConstant)
  }

  @Test
  fun testDefaultValues() {
    val allTypes =
        AllTypes(
            aByteArray = byteArrayOf(),
            a4ByteArray = intArrayOf(),
            a8ByteArray = longArrayOf(),
            aFloat32Array = floatArrayOf(),
            aFloatArray = doubleArrayOf(),
            anObject = 0,
            list = listOf(),
            stringList = listOf(),
            intList = listOf(),
            doubleList = listOf(),
            boolList = listOf(),
            enumList = listOf(),
            objectList = listOf(),
            listList = listOf(),
            mapList = listOf(),
            map = mapOf(),
            stringMap = mapOf(),
            intMap = mapOf(),
            enumMap = mapOf(),
            objectMap = mapOf(),
            listMap = mapOf(),
            mapMap = mapOf())
    assertEquals(false, allTypes.aBool)
    assertEquals(0L, allTypes.anInt)
    assertEquals(0L, allTypes.anInt64)
    assertEquals(0.0, allTypes.aDouble, 0.0)
    assertEquals(AnEnum.ONE, allTypes.anEnum)
    assertEquals(AnotherEnum.JUST_IN_CASE, allTypes.anotherEnum)
    assertEquals("", allTypes.aString)
  }
}
