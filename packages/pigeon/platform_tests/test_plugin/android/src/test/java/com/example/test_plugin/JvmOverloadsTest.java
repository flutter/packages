// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.example.test_plugin;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding;
import org.junit.Test;

/** Verifies public native interop overloads that omit the instance name from Java. */
public class JvmOverloadsTest {
  @Test
  public void registerAndUnregisterWithBindingWithoutName() {
    FlutterPluginBinding binding =
        JvmOverloadsTestFixtures.binding(JvmOverloadsTestFixtures.engine());
    NativeInteropReservedNamesHostApi api = JvmOverloadsTestFixtures.hostApi();
    NativeInteropReservedNamesHostApiRegistrar registrar =
        new NativeInteropReservedNamesHostApiRegistrar();
    try {
      registrar.register(api, binding);
      assertNotNull(JvmOverloadsTestFixtures.resolveHost());
      registrar.unregister(api, binding);
      assertNull(JvmOverloadsTestFixtures.resolveHost());
    } finally {
      registrar.unregister(api, binding);
    }
  }

  @Test
  public void registerAndUnregisterWithEngineWithoutName() {
    FlutterEngine engine = JvmOverloadsTestFixtures.engine();
    NativeInteropReservedNamesHostApi api = JvmOverloadsTestFixtures.hostApi();
    NativeInteropReservedNamesHostApiRegistrar registrar =
        new NativeInteropReservedNamesHostApiRegistrar();
    try {
      registrar.register(api, engine);
      assertNotNull(JvmOverloadsTestFixtures.resolveHost());
      registrar.unregister(api, engine);
      assertNull(JvmOverloadsTestFixtures.resolveHost());
    } finally {
      registrar.unregister(api, engine);
    }
  }

  @Test
  public void getInstanceWithBindingWithoutName() {
    FlutterPluginBinding binding =
        JvmOverloadsTestFixtures.binding(JvmOverloadsTestFixtures.engine());
    NativeInteropReservedNamesFlutterApiBridge api = JvmOverloadsTestFixtures.flutterApi();
    NativeInteropReservedNamesFlutterApiRegistrar registrar =
        new NativeInteropReservedNamesFlutterApiRegistrar();
    try {
      JvmOverloadsTestFixtures.registerFlutter(api);
      assertNotNull(registrar.getInstance(binding));
      assertEquals("java", registrar.getInstance(binding).release("ping"));
    } finally {
      JvmOverloadsTestFixtures.unregisterFlutter(api);
    }
    assertNull(registrar.getInstance(binding));
  }

  @Test
  public void getInstanceWithEngineWithoutName() {
    FlutterEngine engine = JvmOverloadsTestFixtures.engine();
    NativeInteropReservedNamesFlutterApiBridge api = JvmOverloadsTestFixtures.flutterApi();
    NativeInteropReservedNamesFlutterApiRegistrar registrar =
        new NativeInteropReservedNamesFlutterApiRegistrar();
    try {
      JvmOverloadsTestFixtures.registerFlutter(api);
      assertNotNull(registrar.getInstance(engine));
      assertEquals("java", registrar.getInstance(engine).release("ping"));
    } finally {
      JvmOverloadsTestFixtures.unregisterFlutter(api);
    }
    assertNull(registrar.getInstance(engine));
  }
}
