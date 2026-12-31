// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import Testing

@testable import test_plugin

@MainActor
struct DataClassMethodsTests {

  private let everythingFull = AllNullableTypes(
    aNullableBool: true,
    aNullableInt: 1,
    aNullableDouble: 2.0,
    aNullableByteArray: FlutterStandardTypedData(bytes: "1234".data(using: .utf8)!),
    aNullable4ByteArray: FlutterStandardTypedData(int32: "1234".data(using: .utf8)!),
    aNullable8ByteArray: FlutterStandardTypedData(int64: "12345678".data(using: .utf8)!),
    aNullableFloat32Array: FlutterStandardTypedData(float32: "1234".data(using: .utf8)!),
    aNullableFloatArray: FlutterStandardTypedData(float64: "12345678".data(using: .utf8)!),
    aNullableString: "123",
    list: ["string", 2],
    stringList: ["string", "another one", nil],
    intList: [1, 2],
    doubleList: [1.1, 2.2],
    boolList: [true, false],
    objectList: ["string", 2],
    listList: [[true], [false]],
    mapList: [["hello": 1234], ["hello": 1234]],
    map: ["hello": 1234, "null": nil],
    stringMap: ["hello": "you"],
    intMap: [1: 0],
    objectMap: ["hello": 1234],
    listMap: [1234: ["string", 2]],
    mapMap: [1234: ["hello": 1234]]
  )

  @Test
  func float32EqualityAndHashing() {
    let values: [(Any, Any)] = [
      (Float32.nan, -Float32.nan),
      (Float32.zero, -Float32.zero),
      ([Float32.nan, 0], [-Float32.nan, -0.0]),
    ]
    for (left, right) in values {
      let lhs = AllNullableTypes(aNullableObject: left)
      let rhs = AllNullableTypes(aNullableObject: right)
      #expect(lhs == rhs)
      #expect(lhs.hashValue == rhs.hashValue)
    }
  }

  @Test
  func numberPrecision() {
    let first = NSNumber(value: 16_777_216)
    let second = NSNumber(value: 16_777_217)
    #expect(AllNullableTypes(aNullableObject: first) != AllNullableTypes(aNullableObject: second))
    #expect(AllNullableTypes(aNullableObject: [first]) != AllNullableTypes(aNullableObject: [second]))
  }

  @Test
  func allNull() async throws {
    let everything = AllNullableTypes()
    let binaryMessenger = EchoBinaryMessenger(codec: CoreTestsPigeonCodec.shared)
    let api = FlutterIntegrationCoreApi(binaryMessenger: binaryMessenger)

    let res = try await api.echoNullable(everything)
    #expect(everything == res)
  }

  @Test
  func allEquals() async throws {
    let everything = everythingFull

    let binaryMessenger = EchoBinaryMessenger(codec: CoreTestsPigeonCodec.shared)
    let api = FlutterIntegrationCoreApi(binaryMessenger: binaryMessenger)

    let res = try await api.echoNullable(everything)
    #expect(everything == res)
  }

  // We validate individual field outputs rather than asserting against a single exact expected string
  // because `AllNullableTypes` contains Swift `Dictionary` properties. Swift hash maps serialize
  // key-value pairs in a non-deterministic order across test executions, which would cause
  // flaky CI failures if compared to a fixed canonical string.
  @Test
  func descriptionFullOutput() {
    let desc = everythingFull.description
    #expect(desc.hasPrefix("AllNullableTypes("))
    #expect(desc.hasSuffix(")"))

    let expectedFields = [
      "aNullableBool:",
      "aNullableInt:",
      "aNullableInt64:",
      "aNullableDouble:",
      "aNullableByteArray:",
      "aNullable4ByteArray:",
      "aNullable8ByteArray:",
      "aNullableFloat32Array:",
      "aNullableFloatArray:",
      "aNullableEnum:",
      "anotherNullableEnum:",
      "aNullableString:",
      "aNullableObject:",
      "allNullableTypes:",
      "list:",
      "stringList:",
      "intList:",
      "doubleList:",
      "boolList:",
      "enumList:",
      "objectList:",
      "listList:",
      "mapList:",
      "recursiveClassList:",
      "map:",
      "stringMap:",
      "intMap:",
      "enumMap:",
      "objectMap:",
      "listMap:",
      "mapMap:",
      "recursiveClassMap:",
    ]

    for field in expectedFields {
      #expect(desc.contains(field))
    }

    #expect(desc.contains("aNullableBool: Optional(true)"))
    #expect(desc.contains("aNullableInt: Optional(1)"))
    #expect(desc.contains("aNullableDouble: Optional(2.0)"))
    #expect(desc.contains("aNullableString: Optional(\"123\")"))
    #expect(desc.contains("list: Optional(["))
    #expect(desc.contains("stringList: Optional(["))
    #expect(desc.contains("stringMap: Optional(["))
  }

  private let correctList: [Any?] = ["a", 2, "three"]
  private let matchingList: [Any?] = ["a", 2, "three"]
  private let differentList: [Any?] = ["a", 2, "three", 4.0]

  private let correctMap: [AnyHashable: Any?] = ["a": 1, "b": 2, "c": "three"]
  private let matchingMap: [AnyHashable: Any?] = ["a": 1, "b": 2, "c": "three"]
  private let differentKeyMap: [AnyHashable: Any?] = ["a": 1, "b": 2, "d": "three"]
  private let differentValueMap: [AnyHashable: Any?] = ["a": 1, "b": 2, "c": "five"]

  private var correctListInMap: [AnyHashable: Any?] { ["a": 1, "b": 2, "c": correctList] }
  private var matchingListInMap: [AnyHashable: Any?] { ["a": 1, "b": 2, "c": matchingList] }
  private var differentListInMap: [AnyHashable: Any?] { ["a": 1, "b": 2, "c": differentList] }

  private var correctMapInList: [Any?] { ["a", 2, correctMap] }
  private var matchingMapInList: [Any?] { ["a", 2, matchingMap] }
  private var differentKeyMapInList: [Any?] { ["a", 2, differentKeyMap] }
  private var differentValueMapInList: [Any?] { ["a", 2, differentValueMap] }

  @Test
  func equalityMethodCorrectlyChecksDeepEquality() {
    let generic = AllNullableTypes(list: correctList, map: correctMap)
    let identical = generic
    #expect(generic == identical, "Identical copies should be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingClasses() {
    let generic = AllNullableTypes(list: correctList, map: correctMap)
    let allNull = AllNullableTypes()
    #expect(
      allNull != generic, "Instance with nil properties should not equal instance with values")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingListsInClasses() {
    let withList = AllNullableTypes(list: correctList)
    let withDifferentList = AllNullableTypes(list: differentList)
    #expect(
      withList != withDifferentList, "Instances with different lists should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesMatchingButUniqueListsInClasses() {
    let withList = AllNullableTypes(list: correctList)
    let withMatchingList = AllNullableTypes(list: matchingList)
    #expect(withList == withMatchingList, "Instances with equivalent lists should be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingKeysInMapsInClasses() {
    let withMap = AllNullableTypes(map: correctMap)
    let withDifferentMap = AllNullableTypes(map: differentKeyMap)
    #expect(
      withMap != withDifferentMap, "Instances with different map keys should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingValuesInMapsInClasses() {
    let withMap = AllNullableTypes(map: correctMap)
    let withDifferentMap = AllNullableTypes(map: differentValueMap)
    #expect(
      withMap != withDifferentMap, "Instances with different map values should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesMatchingButUniqueMapsInClasses() {
    let withMap = AllNullableTypes(map: correctMap)
    let withMatchingMap = AllNullableTypes(map: matchingMap)
    #expect(withMap == withMatchingMap, "Instances with equivalent maps should be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingListsNestedInMapsInClasses() {
    let withListInMap = AllNullableTypes(map: correctListInMap)
    let withDifferentListInMap = AllNullableTypes(map: differentListInMap)
    #expect(
      withListInMap != withDifferentListInMap,
      "Instances with different nested lists in maps should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesMatchingButUniqueListsNestedInMapsInClasses() {
    let withListInMap = AllNullableTypes(map: correctListInMap)
    let withMatchingListInMap = AllNullableTypes(map: matchingListInMap)
    #expect(
      withListInMap == withMatchingListInMap,
      "Instances with equivalent nested lists in maps should be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingKeysInMapsNestedInListsInClasses() {
    let withMapInList = AllNullableTypes(list: correctMapInList)
    let withDifferentMapInList = AllNullableTypes(list: differentKeyMapInList)
    #expect(
      withMapInList != withDifferentMapInList,
      "Instances with different nested map keys in lists should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesNonMatchingValuesInMapsNestedInListsInClasses() {
    let withMapInList = AllNullableTypes(list: correctMapInList)
    let withDifferentMapInList = AllNullableTypes(list: differentValueMapInList)
    #expect(
      withMapInList != withDifferentMapInList,
      "Instances with different nested map values in lists should not be equal")
  }

  @Test
  func equalityMethodCorrectlyIdentifiesMatchingButUniqueMapsNestedInListsInClasses() {
    let withMapInList = AllNullableTypes(list: correctMapInList)
    let withMatchingMapInList = AllNullableTypes(list: matchingMapInList)
    #expect(
      withMapInList == withMatchingMapInList,
      "Instances with equivalent nested maps in lists should be equal")
  }

  @Test
  func equalityWithNaN() throws {
    let list = [Double.nan]
    let map: [Int64: Double?] = [1: Double.nan]
    let a = AllNullableTypes(
      aNullableDouble: Double.nan,
      doubleList: list,
      recursiveClassList: [AllNullableTypes(aNullableDouble: Double.nan)],
      map: map
    )
    let b = AllNullableTypes(
      aNullableDouble: Double.nan,
      doubleList: list,
      recursiveClassList: [AllNullableTypes(aNullableDouble: Double.nan)],
      map: map
    )
    #expect(a == b)
  }

  @Test
  func hashWithNaN() throws {
    let a = AllNullableTypes(aNullableDouble: Double.nan)
    let b = AllNullableTypes(aNullableDouble: Double.nan)

    var hasherA = Hasher()
    a.hash(into: &hasherA)
    let hashA = hasherA.finalize()

    var hasherB = Hasher()
    b.hash(into: &hasherB)
    let hashB = hasherB.finalize()

    #expect(hashA == hashB)
  }

  @Test
  func structEquality() {
    let a = AllNullableTypesWithoutRecursion(aNullableInt: 1)
    let b = AllNullableTypesWithoutRecursion(aNullableInt: 1)
    let c = AllNullableTypesWithoutRecursion(aNullableInt: 2)
    #expect(a == b)
    #expect(a != c)
  }

  @Test
  func crossTypeEquality() {
    let a = AllNullableTypes(aNullableInt: 1)
    let b = AllNullableTypesWithoutRecursion(aNullableInt: 1)
    // They are different types, so they shouldn't be equal even if we cast to Any
    let anyA: Any = a
    let anyB: Any = b
    #expect(!(anyA as? AllNullableTypesWithoutRecursion == b))
    #expect(!(anyB as? AllNullableTypes == a))
  }

  @Test
  func typedDataEquality() {
    let data1 = "1234".data(using: .utf8)!
    let data2 = "1234".data(using: .utf8)!
    // Ensure they are different instances in memory if possible,
    // though Data in Swift is a value type.
    // FlutterStandardTypedData is a class.
    let a = AllNullableTypes(aNullableByteArray: FlutterStandardTypedData(bytes: data1))
    let c = a
    c.aNullableByteArray = FlutterStandardTypedData(bytes: data2)

    #expect(a == c)
  }

  @Test
  func signedZeroEquality() {
    let a = AllNullableTypes(aNullableDouble: 0.0)
    let b = AllNullableTypes(aNullableDouble: -0.0)
    #expect(a == b)

    var hasherA = Hasher()
    a.hash(into: &hasherA)
    let hashA = hasherA.finalize()

    var hasherB = Hasher()
    b.hash(into: &hasherB)
    let hashB = hasherB.finalize()

    #expect(hashA == hashB)
  }

  @Test
  func nestedZeroListEquality() {
    let a = AllNullableTypes(doubleList: [0.0])
    let b = AllNullableTypes(doubleList: [-0.0])
    #expect(a == b)

    var hasherA = Hasher()
    a.hash(into: &hasherA)
    let hashA = hasherA.finalize()

    var hasherB = Hasher()
    b.hash(into: &hasherB)
    let hashB = hasherB.finalize()

    #expect(hashA == hashB)
  }

  @Test
  func zeroMapKeyEquality() {
    let a = AllNullableTypes(map: [0.0: "a"])
    let b = AllNullableTypes(map: [-0.0: "a"])
    #expect(a == b)

    var hasherA = Hasher()
    a.hash(into: &hasherA)
    let hashA = hasherA.finalize()

    var hasherB = Hasher()
    b.hash(into: &hasherB)
    let hashB = hasherB.finalize()

    #expect(hashA == hashB)
  }

  @Test
  func zeroMapValueEquality() {
    let a = AllNullableTypes(map: ["a": 0.0])
    let b = AllNullableTypes(map: ["a": -0.0])
    #expect(a == b)

    var hasherA = Hasher()
    a.hash(into: &hasherA)
    let hashA = hasherA.finalize()

    var hasherB = Hasher()
    b.hash(into: &hasherB)
    let hashB = hasherB.finalize()

    #expect(hashA == hashB)
  }

  @Test
  func testConstants() {
    #expect(aStringConstant == "stringConstantValue")
    #expect(aStringConstantWithEscapes == "string\\'\\\"\\$ConstantValue")
    #expect(anIntConstant == 42)
    #expect(aDoubleConstant == 3.14)
    #expect(aBoolConstant == true)
  }

  @Test
  func testDefaultValues() {
    let allTypes = AllTypes(
      aByteArray: FlutterStandardTypedData(bytes: Data()),
      a4ByteArray: FlutterStandardTypedData(int32: Data()),
      a8ByteArray: FlutterStandardTypedData(int64: Data()),
      aFloat32Array: FlutterStandardTypedData(float32: Data()),
      aFloatArray: FlutterStandardTypedData(float64: Data()),
      anObject: 0,
      list: [],
      stringList: [],
      intList: [],
      doubleList: [],
      boolList: [],
      enumList: [],
      objectList: [],
      listList: [],
      mapList: [],
      map: [:],
      stringMap: [:],
      intMap: [:],
      enumMap: [:],
      objectMap: [:],
      listMap: [:],
      mapMap: [:]
    )
    #expect(allTypes.aBool == false)
    #expect(allTypes.anInt == 0)
    #expect(allTypes.anInt64 == 0)
    #expect(allTypes.aDouble == 0.0)
    #expect(allTypes.anEnum == .one)
    #expect(allTypes.anotherEnum == .justInCase)
    #expect(allTypes.aString == "")
  }
}
