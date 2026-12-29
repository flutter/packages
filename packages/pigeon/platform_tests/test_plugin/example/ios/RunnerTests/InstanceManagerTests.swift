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

private final class ReleaseHolder: @unchecked Sendable {
  nonisolated(unsafe) var value: NSObject?

  nonisolated init(_ value: NSObject) {
    self.value = value
  }
}

private final class LockedFlag: @unchecked Sendable {
  private let lock = NSLock()
  private var value = false

  nonisolated func set() {
    lock.lock()
    defer { lock.unlock() }
    value = true
  }

  nonisolated func get() -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return value
  }
}

private final class SendObservingBinaryMessenger: NSObject, FlutterBinaryMessenger,
  @unchecked Sendable
{
  var onSend: (@Sendable (String, Data?) -> Void)?

  func send(onChannel channel: String, message: Data?) {
    onSend?(channel, message)
  }

  func send(
    onChannel channel: String,
    message: Data?,
    binaryReply callback: FlutterBinaryReply? = nil
  ) {
    onSend?(channel, message)
  }

  func setMessageHandlerOnChannel(
    _ channel: String,
    binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
  ) -> FlutterBinaryMessengerConnection {
    return 0
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

@MainActor
struct InstanceManagerTests {
  @Test
  func addDartCreatedInstance() {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)
    let object = NSObject()

    instanceManager.addDartCreatedInstance(object, withIdentifier: 0)
    #expect(instanceManager.instance(forIdentifier: 0) === object)
    #expect(instanceManager.identifierWithStrongReference(forInstance: object) == 0)
  }

  @Test
  func addHostCreatedInstance() throws {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)
    let object = NSObject()
    _ = instanceManager.addHostCreatedInstance(object)

    let identifier = instanceManager.identifierWithStrongReference(forInstance: object)
    let unwrappedIdentifier = try #require(identifier)
    #expect(instanceManager.instance(forIdentifier: unwrappedIdentifier) === object)
  }

  @Test
  func removeInstance() {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)
    let object = NSObject()

    instanceManager.addDartCreatedInstance(object, withIdentifier: 0)

    #expect(try! instanceManager.removeInstance(withIdentifier: 0) === object)
    #expect(instanceManager.strongInstanceCount == 0)
  }

  @Test
  func finalizerCallsDelegateMethod() {
    let finalizerDelegate = TestFinalizerDelegate()

    var object: NSObject? = NSObject()
    ProxyApiTestsPigeonInternalFinalizer.attach(
      to: object!, identifier: 0, delegate: finalizerDelegate)

    object = nil
    #expect(finalizerDelegate.lastHandledIdentifier == 0)
  }

  @Test
  func removeAllObjects() {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)
    let object = NSObject()

    instanceManager.addDartCreatedInstance(object, withIdentifier: 0)
    try? instanceManager.removeAllObjects()

    #expect(instanceManager.strongInstanceCount == 0)
    #expect(instanceManager.weakInstanceCount == 0)
  }

  @Test
  func canAddSameObjectWithAddDartCreatedInstance() {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)
    let object = NSObject()

    instanceManager.addDartCreatedInstance(object, withIdentifier: 0)
    instanceManager.addDartCreatedInstance(object, withIdentifier: 1)

    let instance1: NSObject? = instanceManager.instance(forIdentifier: 0)
    let instance2: NSObject? = instanceManager.instance(forIdentifier: 1)

    #expect(instance1 === instance2)
  }

  @Test
  func objectsAreStoredWithPointerHashcode() {
    let finalizerDelegate = EmptyFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)

    class EquatableClass: Equatable {
      static func == (lhs: EquatableClass, rhs: EquatableClass) -> Bool {
        return true
      }
    }

    let instance1 = EquatableClass()
    let instance2 = EquatableClass()

    // Ensure instances are considered equal.
    #expect(instance1 == instance2)

    _ = instanceManager.addHostCreatedInstance(instance1)
    _ = instanceManager.addHostCreatedInstance(instance2)

    #expect(
      instanceManager.identifierWithStrongReference(forInstance: instance1)
        != instanceManager.identifierWithStrongReference(forInstance: instance2))
  }

  @Test
  func instanceManagerCanBeDeallocated() {
    let binaryMessenger = MockBinaryMessenger<String>(
      codec: FlutterStandardMessageCodec.sharedInstance())

    var registrar: ProxyApiTestsPigeonProxyApiRegistrar? = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())

    // Add the scenario where the InstanceManager contains an instance that contains a ProxyApi implementation
    class TestClass {
      let api: PigeonApiProxyApiTestClass

      init(_ api: PigeonApiProxyApiTestClass) {
        self.api = api
      }
    }
    _ = registrar!.instanceManager.addHostCreatedInstance(
      TestClass(registrar!.apiDelegate.pigeonApiProxyApiTestClass(registrar!)))

    registrar!.setUp()
    registrar!.tearDown()

    let finalizerDelegate = TestFinalizerDelegate()

    ProxyApiTestsPigeonInternalFinalizer.attach(
      to: registrar!.instanceManager, identifier: 0, delegate: finalizerDelegate)
    registrar = nil
    #expect(finalizerDelegate.lastHandledIdentifier == 0)
  }

  @Test
  func removeAllObjectsRemovesFinalizersFromWeakInstances() {
    let finalizerDelegate = TestFinalizerDelegate()
    let instanceManager = ProxyApiTestsPigeonInstanceManager(finalizerDelegate: finalizerDelegate)

    let object: NSObject? = NSObject()
    let identifier = instanceManager.addHostCreatedInstance(object!)
    let finalizer =
      objc_getAssociatedObject(object!, ProxyApiTestsPigeonInternalFinalizer.associatedObjectKey)
      as! ProxyApiTestsPigeonInternalFinalizer

    let _: AnyObject? = try! instanceManager.removeInstance(withIdentifier: identifier)
    try? instanceManager.removeAllObjects()

    #expect(finalizer.delegate == nil)
    #expect(
      objc_getAssociatedObject(object!, ProxyApiTestsPigeonInternalFinalizer.associatedObjectKey)
        == nil)
  }

  @Test
  func registrarFinalizerDispatchesRemoveStrongReferenceOnMainThreadWhenReleasedOffMain()
    async throws
  {
    let binaryMessenger = SendObservingBinaryMessenger()
    let registrar = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    defer { try? registrar.instanceManager.removeAllObjects() }

    weak var weakObject: NSObject?
    let (identifier, holder): (Int64, ReleaseHolder) = try autoreleasepool {
      let object = NSObject()
      weakObject = object
      let id = registrar.instanceManager.addHostCreatedInstance(object)
      let _: NSObject? = try registrar.instanceManager.removeInstance(withIdentifier: id)
      return (id, ReleaseHolder(object))
    }
    #expect(weakObject != nil)

    let (channel, sentOnMainThread, data) = await withCheckedContinuation {
      (continuation: CheckedContinuation<(String, Bool, Data?), Never>) in
      binaryMessenger.onSend = { channel, data in
        continuation.resume(returning: (channel, isCurrentThreadMain(), data))
      }
      DispatchQueue.global().async {
        #expect(!isCurrentThreadMain())
        holder.value = nil
      }
    }

    #expect(
      channel
        == "dev.flutter.pigeon.pigeon_integration_tests.PigeonInternalInstanceManager.removeStrongReference"
    )
    #expect(sentOnMainThread)
    let args = try #require(FlutterStandardMessageCodec.sharedInstance().decode(data) as? [Int64])
    #expect(args == [identifier])
  }

  @Test
  func registrarFinalizerSkipsRemoveStrongReferenceAfterRegistrarDeallocated() async throws {
    let binaryMessenger = SendObservingBinaryMessenger()
    let sent = LockedFlag()
    binaryMessenger.onSend = { _, _ in
      sent.set()
    }
    var registrar: ProxyApiTestsPigeonProxyApiRegistrar? = ProxyApiTestsPigeonProxyApiRegistrar(
      binaryMessenger: binaryMessenger, apiDelegate: ProxyApiDelegate())
    weak var weakRegistrar = registrar

    try autoreleasepool {
      let object = NSObject()
      let id = registrar!.instanceManager.addHostCreatedInstance(object)
      let _: NSObject? = try registrar!.instanceManager.removeInstance(withIdentifier: id)
    }

    // `object` deallocated above and queued `DispatchQueue.main.async` on the finalizer delegate;
    // tear down and release `registrar` before that queued block drains.
    registrar!.tearDown()
    registrar = nil
    #expect(weakRegistrar == nil)

    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      DispatchQueue.main.async {
        continuation.resume()
      }
    }
    #expect(!sent.get())
  }
}

final class EmptyFinalizerDelegate: ProxyApiTestsPigeonInternalFinalizerDelegate {
  nonisolated func onDeinit(identifier: Int64) {}
}

@MainActor
final class TestFinalizerDelegate: ProxyApiTestsPigeonInternalFinalizerDelegate {
  var lastHandledIdentifier: Int64?

  nonisolated func onDeinit(identifier: Int64) {
    // The finalizer calls this on the thread that releases the observed object,
    // and these tests only release it on the main thread.
    MainActor.assumeIsolated {
      lastHandledIdentifier = identifier
    }
  }
}
