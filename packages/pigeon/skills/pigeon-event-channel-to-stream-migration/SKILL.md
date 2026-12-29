---
name: pigeon-event-channel-to-stream-migration
description: Migrates a Flutter plugin or app from legacy @EventChannelApi definitions to @HostApi Stream<T> methods in Pigeon 31.0.0
---

# Skill: Migrating from `@EventChannelApi` to `@HostApi` `Stream<T>` (Pigeon 31.0.0)

## Overview
Pigeon 31.0.0 removes `@EventChannelApi`, `KotlinEventChannelOptions`, and `SwiftEventChannelOptions` in favor of `Stream<T>` return types directly on `@HostApi` methods (supported on Dart, Kotlin, and Swift — platform channels in 31.0.0+, and Native Interop `useJni`/`useFfi` in 31.1.0+).

This skill guides AI agents and developers through migrating an existing Flutter plugin or app from legacy `@EventChannelApi` definitions to `@HostApi` `Stream<T>` methods.

> [!IMPORTANT]
> **Do not hand-edit generated files** (`.g.dart`, `.g.kt`, `.g.swift`). Update the Pigeon input schema, re-run `dart run pigeon --input <file>.dart`, and then update your Dart, Kotlin, and Swift call sites.

---

## 1. Choose the Native Streaming Style

Before editing the Pigeon schema, decide which native style fits each stream method:

| Style | Pigeon Annotation | Kotlin Signature | Swift Signature | Best For |
|---|---|---|---|---|
| **Structured Concurrency (default)** | *(none)* | `fun foo(...): Flow<T>` | `func foo(...) -> AsyncThrowingStream<T, Error>` | Coroutine/async producers, timers, `callbackFlow`, new code |
| **Callback Event Sink** | `@asyncCallback` | `fun foo(..., sink: <Prefix>PigeonEventSink<T>): AutoCloseable?` | `func foo(..., sink: <Prefix>PigeonEventSink<T>) -> (@Sendable () -> Void)?` | Minimal-diff migration from existing listener/delegate `StreamHandler`s |

> [!TIP]
> If the existing native code is heavily callback- or delegate-driven (e.g., Android `SensorEventListener` or iOS `CLLocationManagerDelegate`), starting with `@asyncCallback` is usually a clean 1:1 migration from `onListen`/`onCancel` without needing `kotlinx-coroutines` on Android.

---

## 2. Update the Pigeon Schema (`pigeons/*.dart`)

1. Replace `@EventChannelApi()` with `@HostApi()` (or move the methods into an existing `@HostApi()` class).
2. Wrap each method's return type `T` in `Stream<T>`. Typed method parameters are now supported directly on stream methods.
3. Remove `KotlinEventChannelOptions` and `SwiftEventChannelOptions` from `@EventChannelApi(...)` (both classes were removed in 31.0.0).
4. Add `@asyncCallback` to any stream method where you want the callback sink signature.

**Before:**
```dart
@EventChannelApi()
abstract class MyEventChannelApi {
  int streamInts();
  PlatformEvent streamEvents();
}
```

**After:**
```dart
@HostApi()
abstract class MyStreamHostApi {
  Stream<int> streamInts({int count = 5});

  @asyncCallback
  Stream<PlatformEvent> streamEvents();
}
```

### Schema Constraints to Check
- **No `@async` or `@TaskQueue`** on `Stream<T>` methods (both cause a generation error).
- **No nullable `Stream<T>?` or `Stream<void>`** (nullable *element* types like `Stream<int?>` are supported).
- **No parameter named `sink`** on `@asyncCallback` stream methods (reserved for the generated sink parameter).
- **Kotlin/Swift/Dart only**: `Stream<T>` is supported on both platform channels and Native Interop (`useJni` / `useFfi`), and is rejected on `@FlutterApi`, `@ProxyApi`, Java, Objective-C, C++, and GObject.

---

## 3. Regenerate Pigeon Outputs

Run Pigeon for each updated input file:

```bash
dart run pigeon --input pigeons/<your_messages>.dart
```

---

## 4. Update Dart Call Sites

1. **Instantiate the `@HostApi` class** instead of calling top-level generated stream functions.
2. **Replace `instanceName` with `messageChannelSuffix`** on the `@HostApi` constructor.
3. **Check for multiple Dart listeners (Broadcast vs. Single-Subscription)**:
   - Legacy `@EventChannelApi` returned a **broadcast** `Stream`.
   - New `@HostApi` `Stream<T>` methods return a **single-subscription** `Stream` (each `.listen()` creates an independent multiplexed native subscription).
   - If multiple Dart widgets/listeners need to share a single native subscription, append `.asBroadcastStream()`.
4. **Test mocks**: The deprecated `HostApi.dartHostTestHandler` omits `Stream<T>` methods; test stream consumers by injecting a fake/mock `@HostApi` implementation or a fake `BinaryMessenger`.

**Before:**
```dart
final Stream<int> ints = streamInts(instanceName: 'sensorA');
```

**After:**
```dart
final api = MyStreamHostApi(messageChannelSuffix: 'sensorA');
final Stream<int> ints = api.streamInts(count: 5);
```

---

## 5. Update Kotlin Host Implementation (Android)

1. Remove `<Method>StreamHandler` subclasses and `<Method>StreamHandler.register(...)` / `EventChannel.setStreamHandler(null)` calls.
2. Implement the stream methods on your `MyStreamHostApi` class and register/unregister with standard `MyStreamHostApi.setUp(...)`:
   - Attach: `MyStreamHostApi.setUp(binding.binaryMessenger, api, messageChannelSuffix)`
   - Detach (`onDetachedFromEngine`): `MyStreamHostApi.setUp(binding.binaryMessenger, null, messageChannelSuffix)` (automatically cancels all active streams for that `(binaryMessenger, suffix)`).

### Option A: Default `Flow<T>`
```kotlin
override fun streamInts(count: Long): Flow<Long> = flow {
  for (i in 0L until count) {
    emit(i)
  }
}
```
- Cancellation from Dart, `setUp(..., null)` (platform channels), or `unregister(...)` (Native Interop `useJni: true`) cancels the collecting coroutine (clean up in `finally` or `awaitClose`).
- Under Native Interop (`useJni: true`), the returned `Flow<T>` is collected on `Dispatchers.Default` (off-main even when called from the root isolate), so UI work inside it must explicitly dispatch to the main thread.
- Throw your generated `FlutterError` class to send a terminal `PlatformException` to Dart.

### Option B: `@asyncCallback` (`<FilePrefix>PigeonEventSink<T>`)
```kotlin
override fun streamEvents(
    sink: MessagesPigeonEventSink<PlatformEvent>,
): AutoCloseable {
  val listener = MyListener(
      onEvent = { sink.success(it) },
      onError = { sink.error("ERR_CODE", it.message) },
      onComplete = { sink.endOfStream() },
  )
  sdk.register(listener)
  return AutoCloseable { sdk.unregister(listener) }
}
```
- **File-prefixed sink name**: The sink type is `<FilePrefix>PigeonEventSink<T>` (using `fileSpecificClassNameComponent`, which defaults to the PascalCase output filename, e.g. `MessagesPigeonEventSink<T>`).
- **Renamed `error` parameters**: Kotlin's `sink.error(code, message = null, details = null)` replaces the old `(errorCode, errorMessage, errorDetails)` parameter names—update any named arguments.
- **Thread safety**: On platform channels, `success`, `error`, and `endOfStream` marshal to the main `Looper` automatically and ignore calls after termination/cancellation. Under Native Interop (`useJni: true`), `<FilePrefix>PigeonEventSink` invokes async JNI callbacks directly from any thread without main-`Looper` marshalling.
- **Cleanup handle**: The returned `AutoCloseable?` is guaranteed to run at most once when the stream terminates via Dart cancel, teardown (`setUp(..., null)` on platform channels, or `unregister(...)` under `useJni: true`), `sink.endOfStream()`, or `sink.error(...)`.

---

## 6. Update Swift Host Implementation (iOS / macOS)

1. Remove `<Method>StreamHandler` subclasses and `<Method>StreamHandler.register(with:streamHandler:instanceName:)` / `setStreamHandler(nil)` calls.
2. Implement the stream methods on your `MyStreamHostApi` class and register/unregister with standard `MyStreamHostApiSetup.setUp(...)`:
   - Attach: `MyStreamHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: api, messageChannelSuffix: suffix)` *(on macOS, `registrar.messenger` is a property rather than a method)*
   - Detach: `MyStreamHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: nil, messageChannelSuffix: suffix)` (automatically cancels all active streams for that `(binaryMessenger, suffix)`; note that `FlutterPlugin` on macOS has no `detachFromEngine(for:)` callback).

### Option A: Default `AsyncThrowingStream<T, Error>`
```swift
func streamInts(count: Int64) -> AsyncThrowingStream<Int64, Error> {
  AsyncThrowingStream { continuation in
    let task = Task {
      for i in 0..<count {
        if Task.isCancelled { break }
        continuation.yield(i)
      }
      continuation.finish()
    }
    continuation.onTermination = { _ in
      task.cancel()
    }
  }
}
```
- Cancellation from Dart, `setUp(..., api: nil)` (platform channels), or `unregister(...)` (Native Interop `useFfi: true`) cancels the stream and its collecting task.
- Under Native Interop (`useFfi: true`), the returned `AsyncThrowingStream` is collected in a non-`@MainActor` `Task` (off-main even when called from the root isolate), so UI work inside it must explicitly dispatch to `@MainActor` / `DispatchQueue.main`.
- Call `continuation.finish(throwing: PigeonError(code: ..., message: ..., details: ...))` to send a terminal `PlatformException` to Dart.

### Option B: `@asyncCallback` (`<FilePrefix>PigeonEventSink<T>`)
```swift
func streamEvents(
  sink: MessagesPigeonEventSink<PlatformEvent>
) -> (@Sendable () -> Void)? {
  let token = sdk.observe(
    onEvent: { sink.success($0) },
    onError: { sink.error(code: "ERR_CODE", message: $0.localizedDescription) },
    onComplete: { sink.endOfStream() }
  )
  return { [weak self] in
    self?.sdk.removeObserver(token)
  }
}
```
- **File-prefixed sink name**: `<FilePrefix>PigeonEventSink<T>` (defaulting to the PascalCase output filename).
- **Thread safety**: On platform channels, `success`, `error`, and `endOfStream` dispatch to `DispatchQueue.main` when called off-main and ignore calls after termination/cancellation. Under Native Interop (`useFfi: true`), `<FilePrefix>PigeonEventSink` invokes async FFI callbacks directly from any thread without `DispatchQueue.main` marshalling.
- **Cleanup closure**: The returned `(@Sendable () -> Void)?` closure (`(() -> Void)?` when `useFfi: true` or `strictConcurrency: false`) is guaranteed to run at most once when the stream terminates via Dart cancel, teardown (`setUp(..., api: nil)` on platform channels, or `unregister(...)` under `useFfi: true`), `sink.endOfStream()`, or `sink.error(...)`.

---

## 7. Verification Checklist

- [ ] No remaining `@EventChannelApi`, `KotlinEventChannelOptions`, `SwiftEventChannelOptions`, `*StreamHandler.register`, or unprefixed `PigeonEventSink` references.
- [ ] All multi-listener Dart call sites either intentionally open independent subscriptions or use `.asBroadcastStream()`.
- [ ] Plugin detach calls `setUp(messenger, null)` / `setUp(binaryMessenger: ..., api: nil)` (or `unregister(...)` under Native Interop `useJni`/`useFfi`) to cancel active streams.
- [ ] `dart analyze`, Dart unit tests, Android Gradle build/tests, and iOS/macOS Xcode build/tests pass.
