// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import Foundation
import Testing

@testable import test_plugin

private nonisolated func isCurrentThreadMain() -> Bool {
  Thread.isMainThread
}

private final class LockedArray<Element>: @unchecked Sendable {
  private let lock = NSLock()
  private var storage: [Element] = []

  nonisolated func append(_ element: Element) {
    lock.lock()
    defer { lock.unlock() }
    storage.append(element)
  }

  nonisolated func snapshot() -> [Element] {
    lock.lock()
    defer { lock.unlock() }
    return storage
  }
}

private final class RecordingBinaryMessenger: NSObject, FlutterBinaryMessenger, @unchecked Sendable
{
  let onSend: @Sendable (String, Data?) -> Void
  private(set) var handlers: [String: FlutterBinaryMessageHandler] = [:]

  init(onSend: @escaping @Sendable (String, Data?) -> Void) {
    self.onSend = onSend
    super.init()
  }

  func send(onChannel channel: String, message: Data?) {
    onSend(channel, message)
  }

  func send(
    onChannel channel: String,
    message: Data?,
    binaryReply callback: FlutterBinaryReply? = nil
  ) {
    onSend(channel, message)
  }

  func setMessageHandlerOnChannel(
    _ channel: String,
    binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
  ) -> FlutterBinaryMessengerConnection {
    handlers[channel] = handler
    return .init(handlers.count)
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

private final class BackgroundNoopAsyncDelegate: ProxyApiTestClassDelegate {
  override func noopAsync(
    pigeonApi: PigeonApiProxyApiTestClass, pigeonInstance: ProxyApiTestClass,
    completion: @escaping @Sendable (Result<Void, Error>) -> Void
  ) {
    DispatchQueue.global().async {
      #expect(!isCurrentThreadMain())
      completion(.success(()))
    }
  }
}

private final class BackgroundFailingNoopAsyncDelegate: ProxyApiTestClassDelegate {
  override func noopAsync(
    pigeonApi: PigeonApiProxyApiTestClass, pigeonInstance: ProxyApiTestClass,
    completion: @escaping @Sendable (Result<Void, Error>) -> Void
  ) {
    DispatchQueue.global().async {
      #expect(!isCurrentThreadMain())
      completion(.failure(ProxyApiTestsError(code: "code", message: "message", details: "details")))
    }
  }
}

private final class BackgroundUnregisteredProxyApiDelegate: ProxyApiTestClassDelegate {
  override func echoAsyncObject(
    pigeonApi: PigeonApiProxyApiTestClass, pigeonInstance: ProxyApiTestClass, anObject: Any,
    completion: @escaping @Sendable (Result<Any, Error>) -> Void
  ) {
    DispatchQueue.global().async {
      #expect(!isCurrentThreadMain())
      completion(.success(ProxyApiSuperClass()))
    }
  }
}

@MainActor
struct ProxyApiTests {
  @Test
  func callsToDartFailIfTheInstanceIsNotInTheInstanceManager() async {
    let testObject = ProxyApiTestClass()

    let binaryMessenger = MockBinaryMessenger<Any>(
      codec: FlutterStandardMessageCodec.sharedInstance())
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())

    _ = registrar.instanceManager.addHostCreatedInstance(testObject)
    try? registrar.instanceManager.removeAllObjects()

    let api = PigeonApiProxyApiTestClass(
      pigeonRegistrar: registrar, delegate: ProxyApiTestClassDelegate())

    await confirmation { confirmed in
      api.flutterNoop(pigeonInstance: testObject) { response in
        if case .failure(let error) = response {
          #expect(
            error.message
              == "Callback to `ProxyApiTestClass.flutterNoop` failed because native instance was not in the instance manager."
          )
          confirmed()
        }
      }
    }
  }

  @Test
  func asyncHostHandlerRepliesOnMainThreadWhenCompletedOffMain() async throws {
    let testObject = ProxyApiTestClass()
    let binaryMessenger = MockBinaryMessenger<Any>(
      codec: FlutterStandardMessageCodec.sharedInstance())
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    defer { try? registrar.instanceManager.removeAllObjects() }
    _ = registrar.instanceManager.addHostCreatedInstance(testObject)

    let api = PigeonApiProxyApiTestClass(
      pigeonRegistrar: registrar, delegate: BackgroundNoopAsyncDelegate())
    PigeonApiProxyApiTestClass.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: api)

    let handler = try #require(
      binaryMessenger.handlers[
        "dev.flutter.pigeon.pigeon_integration_tests.ProxyApiTestClass.noopAsync"
      ])
    let message = registrar.codec.encode([testObject])

    let repliedOnMainThread = await withCheckedContinuation { continuation in
      handler(message) { _ in
        continuation.resume(returning: isCurrentThreadMain())
      }
    }
    #expect(repliedOnMainThread)
  }

  @Test
  func asyncHostHandlerRepliesOnMainThreadWhenReturningUnregisteredProxyApiOffMain() async throws {
    let testObject = ProxyApiTestClass()
    let events = LockedArray<(channel: String, onMainThread: Bool, data: Data?)>()
    let binaryMessenger = RecordingBinaryMessenger { channel, data in
      events.append((channel, isCurrentThreadMain(), data))
    }
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    defer { try? registrar.instanceManager.removeAllObjects() }
    _ = registrar.instanceManager.addHostCreatedInstance(testObject)

    let api = PigeonApiProxyApiTestClass(
      pigeonRegistrar: registrar, delegate: BackgroundUnregisteredProxyApiDelegate())
    PigeonApiProxyApiTestClass.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: api)

    let handler = try #require(
      binaryMessenger.handlers[
        "dev.flutter.pigeon.pigeon_integration_tests.ProxyApiTestClass.echoAsyncObject"
      ])
    let message = registrar.codec.encode([testObject, "ignored"])

    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      handler(message) { data in
        events.append(("reply", isCurrentThreadMain(), data))
        continuation.resume()
      }
    }

    let recorded = events.snapshot()
    try #require(recorded.count == 2)
    #expect(
      recorded[0].channel
        == "dev.flutter.pigeon.pigeon_integration_tests.ProxyApiSuperClass.pigeon_newInstance")
    #expect(recorded[0].onMainThread)
    #expect(recorded[1].channel == "reply")
    #expect(recorded[1].onMainThread)

    let newInstanceArgs = try #require(registrar.codec.decode(recorded[0].data) as? [Any?])
    let identifier = try #require(newInstanceArgs.first as? Int64)
    let registered: ProxyApiSuperClass = try #require(
      registrar.instanceManager.instance(forIdentifier: identifier))
    let replyArgs = try #require(registrar.codec.decode(recorded[1].data) as? [Any?])
    let returned = try #require(replyArgs.first as? ProxyApiSuperClass)
    #expect(returned === registered)
  }

  @Test
  func asyncHostHandlerRepliesOnMainThreadWhenFailingOffMain() async throws {
    let testObject = ProxyApiTestClass()
    let binaryMessenger = MockBinaryMessenger<Any>(
      codec: FlutterStandardMessageCodec.sharedInstance())
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    defer { try? registrar.instanceManager.removeAllObjects() }
    _ = registrar.instanceManager.addHostCreatedInstance(testObject)

    let api = PigeonApiProxyApiTestClass(
      pigeonRegistrar: registrar, delegate: BackgroundFailingNoopAsyncDelegate())
    PigeonApiProxyApiTestClass.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: api)

    let handler = try #require(
      binaryMessenger.handlers[
        "dev.flutter.pigeon.pigeon_integration_tests.ProxyApiTestClass.noopAsync"
      ])
    let message = registrar.codec.encode([testObject])

    let (repliedOnMainThread, replyData) = await withCheckedContinuation { continuation in
      handler(message) { data in
        continuation.resume(returning: (isCurrentThreadMain(), data))
      }
    }
    #expect(repliedOnMainThread)
    let decoded = try #require(registrar.codec.decode(replyData) as? [String])
    #expect(decoded == ["code", "message", "details"])
  }

  @Test
  func asyncHostHandlerRepliesSynchronouslyOnMainThread() throws {
    let testObject = ProxyApiTestClass()
    let binaryMessenger = MockBinaryMessenger<Any>(
      codec: FlutterStandardMessageCodec.sharedInstance())
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    defer { try? registrar.instanceManager.removeAllObjects() }
    _ = registrar.instanceManager.addHostCreatedInstance(testObject)

    let api = PigeonApiProxyApiTestClass(
      pigeonRegistrar: registrar, delegate: ProxyApiTestClassDelegate())
    PigeonApiProxyApiTestClass.setUpMessageHandlers(binaryMessenger: binaryMessenger, api: api)

    let handler = try #require(
      binaryMessenger.handlers[
        "dev.flutter.pigeon.pigeon_integration_tests.ProxyApiTestClass.noopAsync"
      ])
    let message = registrar.codec.encode([testObject])

    let replies = LockedArray<Bool>()
    handler(message) { _ in
      replies.append(isCurrentThreadMain())
    }
    #expect(replies.snapshot() == [true])
  }
}
