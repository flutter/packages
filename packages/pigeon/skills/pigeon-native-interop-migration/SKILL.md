---
name: pigeon-native-interop-migration
description: Migrates a Flutter plugin from channel-based Pigeon code to direct Native Interop (useFfi for Swift, useJni for Kotlin)
---

# Skill: Migrating Flutter Plugins to Pigeon Native Interop (FFI & JNI)

## Overview
This skill guides AI agents and developers through migrating an existing Flutter plugin package (containing Swift for iOS/macOS and/or Kotlin for Android) from platform-channel-based Pigeon code to direct **Native Interop** (`useFfi: true` for Swift, `useJni: true` for Kotlin).

> [!IMPORTANT]
> **Golden Rule for Generated Code**: Generated code files (`.g.dart`, `.native_interop.g.dart`, `.g.swift`, `.g.kt`, `.g.jni.dart`, `.g.ffi.dart`) should be produced automatically by Pigeon, FFIgen, or JNIgen without manual edits. If you encounter a code generation error or bug that prevents compilation and cannot be resolved through configuration options:
> 1. File a detailed bug report describing the generator issue.
> 2. **Do not modify generated files without explicit user permission**. You may ask the user if they want you to temporarily alter the generated code to unblock testing, but you must inform them that re-running code generation will overwrite these manual edits.

---

## 1. Add Dependencies

Add the required runtime dependencies to `dependencies` and code generators/config-script dependencies to `dev_dependencies` in the package where Pigeon runs (for a plugin package, add these to the **plugin's** `pubspec.yaml`, not `example/pubspec.yaml`, unless the example app runs Pigeon directly).

Because Pigeon generates helper scripts in `tool/pigeon/` (`*_ffigen_config.dart` and `*_jnigen_config.dart`), `dart pub publish --dry-run` (and `flutter_plugin_tools publish-check`) requires every package imported by `lib/` or `tool/` to be explicitly declared in `pubspec.yaml`:

```bash
# Add Pigeon (if not already added):
flutter pub add dev:pigeon

# For iOS/macOS Swift FFI:
flutter pub add ffi objective_c meta
# Code generators and packages imported by tool/pigeon/*_ffigen_config.dart:
flutter pub add dev:ffigen dev:swift2objc dev:swiftgen dev:path dev:pub_semver

# For Android Kotlin JNI (jni 1.1.1+ required for Android R8 keep rules):
flutter pub add 'jni:^1.1.1' meta
# Code generator imported by tool/pigeon/*_jnigen_config.dart:
flutter pub add 'dev:jnigen:^1.0.0'
```

---

## 2. Configure `@ConfigurePigeon` Options

In your Pigeon Dart definition file (`pigeons/<messages_file>.dart`), update `@ConfigurePigeon` to enable native interop for Swift and Kotlin.

> [!NOTE]
> Keep your package's existing file paths and options (`input`, `dartOut`, `swiftOut`, `kotlinOut`, `package`, `fileSpecificClassNameComponent`, `copyrightHeader`) unchanged. You only need to enable `useFfi: true`, `useJni: true`, and configure `appDirectory`.

```dart
// Example configuration (keep existing paths and options, add native interop settings):
@ConfigurePigeon(
  PigeonOptions(
    appDirectory: 'example/', // <-- ADD/UPDATE: Application directory (e.g. 'example/' for plugins, './' for apps)
    input: 'pigeons/messages.dart', // Your existing input path
    dartOut: 'lib/src/messages.g.dart', // Your existing Dart output path
    swiftOut: 'darwin/my_plugin/Sources/my_plugin/messages.g.swift', // Your existing Swift output path
    swiftOptions: SwiftOptions(
      useFfi: true, // <-- ADD/UPDATE: Enables Swift FFI
    ),
    fileSpecificClassNameComponent: 'Messages', // Your existing fileSpecificClassNameComponent (if present)
    kotlinOut: 'android/src/main/kotlin/com/example/my_plugin/Messages.g.kt', // Your existing Kotlin output path
    kotlinOptions: KotlinOptions(
      package: 'com.example.my_plugin', // Your existing Kotlin package
      useJni: true, // <-- ADD/UPDATE: Enables Kotlin JNI
    ),
    copyrightHeader: 'pigeons/copyright.txt',
  ),
)
```

### Key Option Breakdown:
- **`appDirectory`**: Root path of the compiled Flutter **application** context required by both `ffigen` and `jnigen` (use `'example/'` for plugins with an example app, or `'./'` for standalone Flutter apps; can be overridden per platform via `swiftOptions.appDirectory` or `kotlinOptions.appDirectory`).
- **`swiftOptions: SwiftOptions(useFfi: true)`**: Enables Swift FFI code generation.
- **`kotlinOptions: KotlinOptions(useJni: true)`**: Enables Kotlin JNI code generation.

> [!WARNING]
> **Unsupported Features & Threading**: Except for Swift FFI `@async` methods, Native Interop host methods enter directly on the calling isolate's OS thread—the main UI thread when called from the root isolate (unless the application developer has opted out of thread merging, which [is still possible on macOS](https://github.com/flutter/flutter/issues/181874)). Swift FFI `@asyncCallback` handlers enter in invocation order for calls from the same isolate, and replies may complete in a different order. Swift FFI `@async` handlers run as Swift concurrency tasks: Swift chooses the executor, and unawaited calls have no guaranteed handler entry order.
> - **`@ProxyApi` is unsupported**: Move any `@ProxyApi` definitions into a separate Pigeon file without `useFfi` / `useJni`. (`@HostApi` `Stream<T>` methods are supported with Native Interop; migrate any legacy `@EventChannelApi` definitions to `@HostApi` `Stream<T>` methods.) Swift FFI also requires `SwiftOptions.includeErrorClass: true` (use a distinct `errorClassName` per file if multiple Swift FFI files share a module).
> - **`@TaskQueue` is unsupported**: Because calls do not use Flutter Engine message queues, `@TaskQueue` annotations must be removed from the Pigeon file.
> - **Migrating background work**:
>   - *Option A (Native Concurrency)*: Replace `@TaskQueue` with `@async` in the Pigeon definition file and implement the generated Swift `async` or Kotlin `suspend` function. In Swift FFI, use `@asyncCallback` and schedule work from the callback handler if the plugin requires calling-thread entry or invocation order for unawaited calls.
>   - *Option B (Dart Isolates)*: Keep the method synchronous and call it from a worker isolate using `await Isolate.run(() => api.doSomething())`. Unlike platform channels, Native Interop Host API calls work out of the box in background isolates without `BackgroundIsolateBinaryMessenger`. Callers must ensure the isolate stays alive while there are pending asynchronous calls, as attempting to execute a callback after the isolate has terminated will cause a crash.

---

## 3. iOS/macOS Build System Configurations (Swift FFI)

Swift FFI generates Objective-C bridging files under `<swift_output_dir>_objc_gen`:
- **`.h` (Headers)**: Always generated to declare module interfaces and types.
- **`.m` (Bridging Implementation)**: Generated when the schema includes async methods, `Stream<T>` methods, callbacks, closures, Flutter APIs, or Objective-C blocks requiring trampoline implementations.
- **`.o` (Temporary Object Files)**: Intermediate binary files generated during `ffigen`/`swiftgen` AST parsing. These are **not** needed after code generation and must **not** be committed to version control (they can be deleted or added to `.gitignore`).

Both CocoaPods and Swift Package Manager (SPM) must be configured to compile these Objective-C sources:

### 3.1 CocoaPods (`<plugin_name>.podspec`)
Ensure `s.source_files` includes `.m` and `.h` files alongside `.swift`:

```ruby
s.source_files = 'my_plugin/Sources/**/*.{swift,m,h}'
```

### 3.2 Swift Package Manager (`Package.swift`)
All SwiftPM plugins using `useFfi: true` **must** depend on `FlutterFramework` (`path: "../FlutterFramework"`) so the generated `#if canImport(Flutter)` / `#if canImport(FlutterMacOS)` registration APIs compile.

In addition, **only if a `.m` file is generated** in `<swift_output_dir>_objc_gen`, split the targets in `Package.swift` into an Objective-C bridging target (`<plugin_name>_objc_gen`) and the main Swift target (since SPM targets cannot mix Swift and Objective-C files in a single target):

```swift
dependencies: [
  .package(name: "FlutterFramework", path: "../FlutterFramework")
],
targets: [
  .target(
    name: "my_plugin_objc_gen",
    dependencies: [],
    publicHeadersPath: "."
  ),
  .target(
    name: "my_plugin",
    dependencies: [
      "my_plugin_objc_gen",
      .product(name: "FlutterFramework", package: "FlutterFramework"),
    ],
    resources: [
      .process("Resources")
    ]
  ),
]
```

> [!IMPORTANT]
> **Keep `FlutterFramework`, but do NOT add `<plugin_name>_objc_gen` to `Package.swift` if no `.m` file is generated!**
> If your Pigeon schema only has non-streaming synchronous `@HostApi()` methods, `ffigen` only generates a `.h` header (and a temporary `.o` file that should be deleted/ignored) in `<swift_output_dir>_objc_gen`, without a `.m` file. Keep the `FlutterFramework` package and `.product(name: "FlutterFramework", package: "FlutterFramework")` target dependency, but omit `my_plugin_objc_gen` — SwiftPM requires every `.target` to have at least one compilable source file (`.m`, `.c`, or `.swift`), so declaring `<plugin_name>_objc_gen` without a `.m` file will cause `flutter build ios`/`macos` to fail with:
> `Error (Xcode): Build input file cannot be found: '.../<plugin_name>_objc_gen.o'`

### 3.3 Application & Example App Targets
When implementing Native Interop host APIs directly in an application target (such as a plugin's `example/` app or a standalone app) rather than a plugin package:

1. **Swift Module Name Configuration (`ffiModuleName`)**:
   Swift namespaces `@objc` classes with the module name (`<module>.<class>`). Set `ffiModuleName` in `SwiftOptions` to match the application's Swift module name (defaults to `'Runner'`).

   If iOS and macOS share the same generated Dart FFI output, both platforms must compile under the same Swift module name. Because Flutter's macOS template defaults to using the app name instead of `Runner`, unify them by setting `PRODUCT_MODULE_NAME` in `macos/Runner/Configs/AppInfo.xcconfig` to match `ffiModuleName`:
   ```xcconfig
   PRODUCT_MODULE_NAME = Runner // or your custom ffiModuleName
   ```
   *(Note: If iOS and macOS have separate generated outputs or you only target one platform, aligning module names between platforms is not required.)*
2. **Native Host Registration Location**:
   - **iOS**: Register in `AppDelegate.swift` inside `didInitializeImplicitFlutterEngine`:
     ```swift
     let api = PigeonApiImplementation()
     if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MyApi") {
       MyApiSetup.register(api: api, registrar: registrar)
     }
     ```
   - **macOS**: Register in `MainFlutterWindow.swift` inside `awakeFromNib()`:
     ```swift
     let api = PigeonApiImplementation()
     MyApiSetup.register(
       api: api, registrar: flutterViewController.registrar(forPlugin: "MyApi"))
     ```
   - **Android**: Register in `MainActivity.configureFlutterEngine`:
     ```kotlin
     MyApiRegistrar().register(MyApiImplementation(), flutterEngine)
     ```
   *Note: Calling `MyApiSetup.register(api:registrar:)` in native code also prevents the Xcode linker (`-dead_strip`) from stripping the setup class from the compiled binary.*


---

## 4. Update Native Plugin Implementations

> **Main-thread registration**: As with platform channel `setUp`, Native Interop registration and unregistration (`register` / `unregister`, and Dart `setUp` / `Registrar` calls from the root isolate) are not intended for multi-threaded registration and must be called on the platform main thread (where plugin attach/detach callbacks and engine configuration already run).

### 4.1 Swift Implementation (`<PluginName>.swift`)
1. **Registration & Multi-Engine Deregistration Calls**: Replace platform channel setup calls with FFI registration against the plugin's registrar, publish the instance, and unregister it for that registrar in `detachFromEngine(for:)` so detaching a secondary `FlutterEngine` does not clear other active engines (note that Swift FFI `@HostApi` protocols conform to `AnyObject`, so implementations must be classes). Store the registrar on the instance if it also makes native `@FlutterApi` lookups:
   ```swift
   // BEFORE (platform channels):
   // LegacyUserDefaultsApiSetup.setUp(binaryMessenger: messenger, api: instance)

   // AFTER (Native Interop FFI):
   registrar.publish(instance)
   LegacyUserDefaultsApiSetup.register(api: instance, registrar: registrar)

   // In detachFromEngine(for registrar: FlutterPluginRegistrar):
   LegacyUserDefaultsApiSetup.unregister(api: self, registrar: registrar)
   ```
   *Note: iOS only calls `detachFromEngine(for:)` on instances published with `registrar.publish(instance)`. On macOS, `FlutterMacOS`'s `FlutterPlugin` protocol has no detach callback, so macOS registrations currently outlive their engine; plugins with engine-specific state on macOS should stay on platform channels for now.*

2. **Async Method Signatures**: With `@asyncCallback`, keep the completion-handler signature when the plugin requires calling-thread entry or invocation order for unawaited calls from the same isolate. Use `@async` for Swift `async/await` when Swift can choose the executor and unawaited calls may enter out of order.
   ```swift
   // @asyncCallback:
   func fetchData(id: String, completion: @escaping (Result<Data, Error>) -> Void) {
     completion(.success(data))
   }

   // @async:
   func fetchData(id: String) async throws -> Data {
     return data
   }
   ```

### 4.2 Kotlin Implementation (`<PluginName>.kt`)
1. **Registration & Multi-Engine Deregistration Calls**: Replace platform channel setup/teardown with JNI registrars, passing the plugin binding so the registration is tied to that engine, and using `MyApiRegistrar().unregister(this, binding)` in `onDetachedFromEngine` so detaching a secondary `FlutterEngine` does not wipe out other active engines:
   ```kotlin
   // In onAttachedToEngine:
   // BEFORE: MyApi.setUp(binding.binaryMessenger, this)
   // AFTER:  MyApiRegistrar().register(this, binding)

   // In onDetachedFromEngine:
   // BEFORE: MyApi.setUp(binding.binaryMessenger, null)
   // AFTER:  MyApiRegistrar().unregister(this, binding)
   ```
   *Apps that own a `FlutterEngine` (for example, in `MainActivity.configureFlutterEngine`) use `MyApiRegistrar().register(api, flutterEngine)` / `MyApiRegistrar().unregister(api, flutterEngine)`. If spawning a custom or headless `FlutterEngine` without `GeneratedPluginRegistrant.registerWith(flutterEngine)`, register `JniPlugin` (`flutterEngine.plugins.add(com.github.dart_lang.jni.JniPlugin())`) before executing Dart code that uses JNI. (If upgrading from Pigeon `29.x` Native Interop: `unregister` replaces `register(null)` / `register(api: nil)`, and the name-only native `@HostApi` `getInstance(name)` is removed.)*
2. **Async Method Signatures**: Replace callback interfaces with Kotlin Coroutine `suspend` functions:
   ```kotlin
   // BEFORE (Callback style):
   fun fetchData(id: String, callback: (Result<Data>) -> Unit) {
     callback(Result.success(data))
   }

   // AFTER (Native Interop suspend style):
   suspend fun fetchData(id: String): Data {
     return data
   }
   ```

### 4.3 FlutterApi (Host-to-Dart Calls)
For `@FlutterApi()` interfaces (where host native code calls into Dart):

- **Dart side**: Register your Dart implementation using `MyFlutterApi.setUp(MyFlutterApiImpl())` (or `MyFlutterApiRegistrar().register(MyFlutterApiImpl())` / `MyFlutterApiRegistrar().unregister(...)` for explicit lifecycle management). Calling `MyFlutterApi.setUp(null)` (or `unregister`) removes **only** that isolate's registration so other active engines stay registered.
  > **Stale `@FlutterApi` registrations**: Dart has no isolate-shutdown hook, so a registration is only removed when Dart explicitly calls `setUp(null)` or `unregister`. If an isolate disappears without doing so (for example, after a hot restart or when an engine is destroyed while its `@FlutterApi` is still registered), its stale registration stays in native memory and can still be returned by `<FlutterApi>Registrar.getInstance(...)`; native callers should be prepared for those calls to fail, and Dart code should unregister before isolate/engine teardown whenever possible.
- **Swift (FFI)**: Look up the instance for the plugin's engine via `MyFlutterApiRegistrar.getInstance(registrar:)` instead of passing a `BinaryMessenger` (keep the registrar from `register(with:)` on the plugin instance):
  ```swift
  // BEFORE (platform channels):
  // let flutterApi = MyFlutterApi(binaryMessenger: messenger)
  // flutterApi.onEvent(data) { result in ... }

  // AFTER (Native Interop FFI):
  if let flutterApi = MyFlutterApiRegistrar.getInstance(registrar: registrar) {
    try await flutterApi.onEvent(data)
  }
  ```
- **Kotlin (JNI)**: Look up the instance for the plugin's engine via `MyFlutterApiRegistrar().getInstance(binding)` (or `getInstance(flutterEngine)` in an app) instead of passing a `BinaryMessenger` (keep the binding from `onAttachedToEngine` in a field):
  ```kotlin
  // BEFORE (platform channels):
  // val flutterApi = MyFlutterApi(messenger)
  // flutterApi.onEvent(data) { ... }

  // AFTER (Native Interop JNI):
  MyFlutterApiRegistrar().getInstance(binding)?.onEvent(data)
  ```
- These lookups return the instance registered by that engine's Dart isolate when native code can match an exact engine identifier, or when that isolate has resolved a `@HostApi` handle from that engine defined in the same Pigeon input file (registered before or after); otherwise they fall back to the most recent registration (including for `@FlutterApi`-only files without exact engine identifiers). The old name-only `MyFlutterApiRegistrar().getInstance(name)` in Kotlin and `MyFlutterApiRegistrar.getInstance(name:)` / `MyFlutterApi.getInstance(name:)` in Swift no longer exist.

### 4.4 Dart Plugin Client (`createWithNativeInteropApi` & `dartPluginClass`)
In your Dart plugin implementation class, instantiate the Pigeon Host API using `<MyApi>.createWithNativeInteropApi()` (passing `messageChannelSuffix` if multiple named instances are registered on the host).

> [!CAUTION]
> **Initialize `createWithNativeInteropApi()` Lazily (`late final`)**:
> If your plugin declares `dartPluginClass` in `pubspec.yaml`, Flutter calls `<PluginClass>.registerWith()` during Dart plugin registration **before `main()`** and before `JniPlugin` initializes `DartJNI` on Android (or before native host registration). Calling `createWithNativeInteropApi()` eagerly in the constructor initializer list will crash the app at startup on Android (`F DartJNI : JNI is not initialized`). Always initialize the API lazily using `late final`:

```dart
class MyPluginAndroid extends MyPluginPlatform {
  MyPluginAndroid({@visibleForTesting MyApi? api}) : _apiOverride = api;

  final MyApi? _apiOverride;

  @visibleForTesting
  late final MyApi api = _apiOverride ?? MyApi.createWithNativeInteropApi();
}
```

- **Multi-Engine Routing & Detached Instances**:
  - **Flutter 3.50.0 or higher is strongly recommended** with Native Interop; if a project runs into multi-engine routing issues on an earlier Flutter version, upgrade to Flutter 3.50.0+.
  - `createWithNativeInteropApi()` resolves a host instance at lookup time, preferring: (1) exact `PlatformDispatcher.instance.engineId` match (always available for Kotlin `register(api, flutterEngine)`, and for plugin bindings/registrars on **Flutter 3.50.0+**), (2) the engine this isolate first resolved a handle from in that Pigeon file, or (3) the most recent registration.
  - When routing is best-effort (Flutter < 3.50.0 plugin bindings/registrars without engine IDs, engines spawned back-to-back before Dart starts, lazy first lookup while a secondary engine is attached, or `Isolate.spawn` / `Isolate.run` background isolates which lack `PlatformDispatcher.engineId`), lookups can bind to another engine's instance.
  - A `<MyApi>` object stays bound to the resolved host instance for its lifetime; calling it after its engine detaches throws a `PlatformException` with code `'unregistered-instance'`. Stateless or process-wide plugins work across any number of engines, while APIs holding **engine-specific state** (such as Android `Activity` via `ActivityAware`, `TextureRegistry`, or `UIViewController`) should pass a distinct `messageChannelSuffix` per engine or remain on platform channels / `@ProxyApi` unless exact routing is guaranteed.

---

## 5. Code Generation, Formatting, and Validation

1. **Run Pigeon Generator** (this also runs JNIgen and FFIgen automatically):
   ```bash
   dart run pigeon --input pigeons/messages.dart
   ```
2. **Format Code**:
   ```bash
   dart run script/tool/bin/flutter_plugin_tools.dart format --packages <plugin_name>
   ```
3. **Run Analysis, Unit Tests, and Publish Check**:
   ```bash
   # Static Analysis & Unit Tests
   dart run script/tool/bin/flutter_plugin_tools.dart analyze --packages <plugin_name>
   dart run script/tool/bin/flutter_plugin_tools.dart dart-test --packages <plugin_name>

   # Verify pubspec.yaml dependencies (including tool/pigeon/*_config.dart imports)
   dart run script/tool/bin/flutter_plugin_tools.dart publish-check --packages <plugin_name>

   # Integration Tests
   dart run script/tool/bin/flutter_plugin_tools.dart drive-examples --macos --packages <plugin_name>
   dart run script/tool/bin/flutter_plugin_tools.dart drive-examples --android --packages <plugin_name>
   ```

---

## 6. Troubleshooting & Common Edge Cases

### 6.1 Synchronous Host API Execution
Host API methods executed via FFI/JNI run directly on the calling thread without message loop scheduling. Ensure native operations intended to be synchronous are thread-safe and do not perform long-running blocking I/O on the main UI thread.

### 6.2 Unupdated Native Code or Uncompiled Bytecode (JNI)
JNIgen parses compiled `.class` bytecode files. If you change a Pigeon schema and run Pigeon before updating or compiling your native Kotlin/Java implementation, JNIgen will fail to parse class signatures.
- **Solution**: Compile your native code first to produce up-to-date `.class` files:
  ```bash
  cd android && ./gradlew compileReleaseKotlin
  ```
  Then re-run `dart run pigeon --input pigeons/<messages_file>.dart`.

### 6.3 Missing Class Files or Non-Standard Build Directory (JNI)
For standalone Flutter applications, JNIgen defaults to searching `build/app/tmp/kotlin-classes/release`. If your build configuration uses a different output path (or hasn't been built yet), JNIgen will fail.
- **Solution**: Ensure the project has been built at least once, or specify custom class paths via `jniClassPaths` under `KotlinOptions`:
  ```dart
  kotlinOptions: KotlinOptions(
    useJni: true,
    jniClassPaths: <String>['build/app/tmp/kotlin-classes/debug'],
  )
  ```

### 6.4 Direct Interop Config Script Execution (Debugging)
Pigeon automatically generates input-specific config scripts under `tool/pigeon/` named `<input_name>_jnigen_config.dart` and `<input_name>_ffigen_config.dart` (for example, `messages_jnigen_config.dart` for `pigeons/messages.dart`). `dart run pigeon` surfaces `jnigen` / `ffigen` errors directly, and you can also execute these generated configuration scripts directly to iterate on toolchain errors in isolation:
```bash
# Debug JNIgen (Android):
dart run tool/pigeon/<input_name>_jnigen_config.dart

# Debug FFIgen (iOS/macOS):
dart run tool/pigeon/<input_name>_ffigen_config.dart
```

### 6.5 Environment Prerequisites & Tooling Versions
- **Flutter 3.50.0 or higher (strongly recommended)**: Exposes engine identifiers on plugin bindings and registrars for exact multi-engine routing. Upgrade to Flutter 3.50.0+ if you encounter multi-engine issues on earlier versions.
- **Android SDK & JDK 17–21**: An Android SDK must be installed and configured (via Flutter, `android/local.properties`, or `ANDROID_HOME`). JNIgen uses the JDK configured for Flutter (`flutter config --machine` → `jdk-dir`, which defaults to Android Studio's bundled JBR or `JAVA_HOME`), so no separate JDK setup is needed if Android Studio is installed; otherwise install a JDK (17–21) and configure it via `flutter config --jdk-dir` or `JAVA_HOME`.
- **`jnigen` 1.0.0+ and `jni` 1.1.1+**: Pigeon's generated `*_jnigen_config.dart` uses the `JniGenerator` Dart config API introduced in `jnigen` 1.0.0 (which also supports Kotlin metadata up to 2.4; do not downgrade the project's Kotlin version to work around metadata errors on older `jnigen`), and requires `jni: ^1.1.1` for Android R8 keep rules.
- **LLVM / Xcode Command Line Tools**: Required by FFIgen to parse C/Objective-C headers (`xcode-select --install`).

### 6.6 Threading, Isolates & Platform UI Affinity
- **Dart Isolates**: Native Interop Host API calls can be made from any Dart worker isolate (`Isolate.run`) without needing `BackgroundIsolateBinaryMessenger` or `RootIsolateToken`. The native code executes synchronously on the OS thread backing that isolate. Callers must ensure the isolate stays alive while there are pending asynchronous calls, as attempting to execute a callback after the isolate has terminated will cause a crash.
- **Platform UI Thread Affinity**: If native code interacts with platform UI elements (such as UIKit views on iOS/macOS or `Activity`/view hierarchies on Android), that work must execute on the platform's main thread. If an interop call is initiated from a background isolate or dispatches work to a background queue, the native implementation must explicitly dispatch to the main thread (`DispatchQueue.main.async` in Swift, `Handler(Looper.getMainLooper()).post` in Kotlin) before interacting with UI APIs.
- **`FlutterApi` Synchronous Callbacks**: Synchronous callbacks into Dart are isolate-local and must be invoked on the isolate that registered them.

### 6.7 Failed to Load Objective-C Class (`<ffiModuleName>.<Api>Setup`)
If the application crashes at startup with `FailedToLoadClassException: Failed to load Objective-C class`:
- **Module Name Mismatch**: Ensure `ffiModuleName` matches the app's Swift module name. If iOS and macOS share the same generated Dart FFI file, ensure both platforms use the same module name (e.g., align macOS by setting `PRODUCT_MODULE_NAME` in `macos/Runner/Configs/AppInfo.xcconfig`).
- **Linker Dead-Code Stripping**: The Xcode linker (`-dead_strip`) strips native classes that are not directly referenced in compiled code. Ensure your host application instantiates and registers the native implementation (e.g. calling `MyApiSetup.register(api: api, registrar: registrar)` in `MainFlutterWindow.swift` on macOS or `AppDelegate.swift` on iOS).

### 6.8 Startup Crash on Android (`VmServiceDisappearedException` / `JNI is not initialized`)
If integration tests fail during test loading with `VmServiceDisappearedException` and `adb logcat` shows:
```text
F DartJNI : JNI is not initialized. Are you trying to invoke a Java API from Dart code too early, before 'main()' (such as during Dart plugin class registration)?
```
- **Cause**: Your plugin's `registerWith()` method (invoked by Flutter's `_PluginRegistrant.register()` before `main()`) constructed your Dart plugin class, and its constructor eagerly called `<MyApi>.createWithNativeInteropApi()` before `JniPlugin` initialized `DartJNI`.
- **Solution**: Initialize `<MyApi>.createWithNativeInteropApi()` lazily using `late final` (see [Section 4.4](#44-dart-plugin-client-createwithnativeinteropapi--dartpluginclass)).

### 6.9 Xcode Build Error: `Build input file cannot be found: '.../<plugin_name>_objc_gen.o'`
If an iOS or macOS SwiftPM build fails because `<plugin_name>_objc_gen.o` cannot be found:
- **Cause**: `Package.swift` defines a `<plugin_name>_objc_gen` target, but `ffigen` did not generate a `.m` implementation file in `Sources/<plugin_name>_objc_gen/` (because the Pigeon schema has no async callbacks, `Stream<T>` methods, closures, or `@FlutterApi` methods requiring Objective-C trampolines). Without a `.m` source file, SwiftPM does not produce an object file for the target. (Note: any `.o` file produced inside `Sources/<plugin_name>_objc_gen/` during `ffigen` execution is a temporary `swiftc` artifact and must be deleted/ignored, never committed.)
- **Solution**: Remove the `<plugin_name>_objc_gen` target and its dependency entry from `Package.swift`.

### 6.10 `ClassNotFoundException` or `NoSuchMethodError` in Android Release Builds (JNI)
If native interop calls work in debug builds but fail in release builds with `java.lang.ClassNotFoundException` or `java.lang.NoSuchMethodError`:
- **Cause**: R8 removed or renamed a class or member that JNI looks up by name.
- **Solution**:
  - If the error names a class generated by Pigeon, regenerate with Pigeon 29.0.7 or later, which adds `@Keep` to every generated class that JNI reaches.
  - To see what R8 removed or renamed, check `build/app/outputs/mapping/release/mapping.txt` in the example app directory.

### 6.11 Multi-Engine Deregistration & Per-Engine State (`ArgumentError` / `unregistered-instance`)
If creating and destroying a secondary `FlutterEngine` causes subsequent Dart calls on a still-running engine to fail with `ArgumentError: Invalid argument(s): No instance ... has been registered.` (when calling `createWithNativeInteropApi()`) or `PlatformException(code: 'unregistered-instance', ...)` (when calling a previously resolved handle), or calls reach another engine's instance:
- **Cause**: One of:
  - The plugin used a Pigeon version prior to `30.0.0`, which kept a single instance per name, and called `register(null)` / `register(api: nil)` during engine teardown.
  - The handle was resolved from the detached engine's registration (for example, a lookup that ran before the engine's own registration existed, without exact engine routing).
- **Solution**:
  - Upgrade to **Flutter 3.50.0 or higher** (strongly recommended) if calls reach another engine's instance on earlier Flutter versions, and regenerate with Pigeon `30.0.0` or later, which keeps each engine's registration separate so detaching one engine only removes its own registration.
  - Register and unregister with the engine: `MyApiRegistrar().register(this, binding)` / `MyApiRegistrar().unregister(this, binding)` in Kotlin (or `register(api, flutterEngine)` / `unregister(api, flutterEngine)` in an app), and `MyApiSetup.register(api: instance, registrar: registrar)` / `MyApiSetup.unregister(api: self, registrar: registrar)` in Swift. On iOS, call `registrar.publish(instance)` so `detachFromEngine(for:)` runs.
  - Resolve the first Dart handle early in startup (for example at the start of `main()`; on Android not in `registerWith`, where JNI isn't initialized yet) so each engine's isolate binds to its own engine when exact engine identifiers aren't available.
  - In native code, look up `@FlutterApi` instances with `MyFlutterApiRegistrar().getInstance(binding)` / `getInstance(flutterEngine)` (Kotlin) or `getInstance(registrar:)` (Swift).
  - **Per-Engine State Caveat**: Routing to the calling engine is exact on an engine's root isolate when native code knows the engine identifier (always for Kotlin `register(api, flutterEngine)`, and for plugin bindings/registrars on **Flutter 3.50.0 or higher**). Otherwise (on Flutter < 3.50.0, and in background isolates via `Isolate.spawn` / `Isolate.run`, which have no `PlatformDispatcher.engineId`), routing is best-effort and can misroute engines created back-to-back before their Dart starts, a Pigeon file whose first lookup happens lazily while another engine is attached, or calls from background isolates. macOS plugins get no detach callback, so macOS registrations outlive their engine. Plugins holding engine-specific state (such as `ActivityAware` activities, `TextureRegistry`, or view controllers) in these cases should register under a unique `messageChannelSuffix` per engine or keep engine-scoped operations on platform channels / `@ProxyApi` (and on macOS, stay on platform channels for now). See [Step 5 of the Native Interop Guide](https://github.com/flutter/packages/blob/main/packages/pigeon/native_interop_guide.md#step-5-plugin-registration-deregistration-and-multi-engine-support).

