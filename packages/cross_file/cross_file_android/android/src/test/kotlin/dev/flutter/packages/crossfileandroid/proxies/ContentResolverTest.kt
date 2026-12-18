// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package dev.flutter.packages.crossfileandroid.proxies

import android.content.ContentResolver
import android.net.Uri
import dev.flutter.packages.crossfileandroid.TestProxyApiRegistrar
import java.io.InputStream
import java.io.OutputStream
import kotlin.test.Test
import kotlin.test.assertEquals
import org.mockito.kotlin.mock
import org.mockito.kotlin.whenever

class ContentResolverTest {
  @Test
  fun instance() {
    val registrar = TestProxyApiRegistrar()
    val api = registrar.getPigeonApiContentResolver()

    val instance = mock<ContentResolver>()
    whenever(registrar.context.contentResolver).thenReturn(instance)

    assertEquals(instance, api.instance())
  }

  @Test
  fun openInputStream() {
    val api = TestProxyApiRegistrar().getPigeonApiContentResolver()

    val instance = mock<ContentResolver>()
    val uri = Uri("myString")
    val value = mock<InputStream>()
    whenever(instance.openInputStream(uri)).thenReturn(value)

    assertEquals(value, api.openInputStream(instance, uri.toString()))
  }

  @Test
  fun openOutputStream() {
    val api = TestProxyApiRegistrar().getPigeonApiContentResolver()

    val instance = mock<ContentResolver>()
    val uri = Uri("myString")
    val mode = "w"
    val value = mock<OutputStream>()
    whenever(instance.openOutputStream(uri)).thenReturn(value)

    assertEquals(value, api.openOutputStream(instance, uri.toString()))
  }
  @Test
  fun openOutputStreamWithMode() {
    val api = TestProxyApiRegistrar().getPigeonApiContentResolver()

    val instance = mock<ContentResolver>()
    val uri = Uri("myString")
    val mode = "w"
    val value = mock<OutputStream>()
    whenever(instance.openOutputStream(uri, mode)).thenReturn(value)

    assertEquals(value, api.openOutputStreamWithMode(instance, uri.toString(), mode))
  }
}
