// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.example.test_plugin

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.mockk.every
import io.mockk.mockk

/** MockK fixtures and internal Kotlin-default calls for the Java overload tests. */
object JvmOverloadsTestFixtures {
  @JvmStatic
  fun engine(): FlutterEngine {
    val engine = mockk<FlutterEngine>()
    every { engine.engineId } returns 1701L
    every { engine.dartExecutor } returns mockk<DartExecutor>()
    return engine
  }

  @JvmStatic
  fun binding(engine: FlutterEngine): FlutterPluginBinding {
    val binding = mockk<FlutterPluginBinding>()
    every { binding.binaryMessenger } returns engine.dartExecutor
    return binding
  }

  @JvmStatic fun hostApi(): NativeInteropReservedNamesHostApi = mockk()

  @JvmStatic
  fun resolveHost(): NativeInteropReservedNamesHostApiRegistrar? =
      NativeInteropReservedNamesHostApiRegistrar.pigeonResolveInstance(
          Long.MIN_VALUE, Long.MIN_VALUE)

  @JvmStatic
  fun flutterApi(): NativeInteropReservedNamesFlutterApiBridge {
    val api = mockk<NativeInteropReservedNamesFlutterApiBridge>()
    every { api.release("ping") } returns "java"
    return api
  }

  @JvmStatic
  fun registerFlutter(api: NativeInteropReservedNamesFlutterApiBridge) {
    NativeInteropReservedNamesFlutterApiRegistrar()
        .registerInstance(api, Long.MIN_VALUE, Long.MIN_VALUE)
  }

  @JvmStatic
  fun unregisterFlutter(api: NativeInteropReservedNamesFlutterApiBridge) {
    NativeInteropReservedNamesFlutterApiRegistrar().unregisterInstance(api)
  }
}
