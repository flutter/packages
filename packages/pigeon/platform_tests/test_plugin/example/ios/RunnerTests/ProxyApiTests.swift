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
}
