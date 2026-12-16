// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package dev.flutter.packages.crossfileandroid.proxies

import android.content.ContentResolver
import androidx.core.net.toUri
import dev.flutter.packages.crossfileandroid.ProxyApiRegistrar
import java.io.InputStream
import java.io.OutputStream

/**
 * ProxyApi implementation for [ContentResolver].
 *
 * This class may handle instantiating native object instances that are attached to a Dart instance
 * or handle method calls on the associated native class or an instance of that class.
 */
class ContentResolverProxyApi(override val pigeonRegistrar: ProxyApiRegistrar) :
    PigeonApiContentResolver(pigeonRegistrar) {
  override fun instance(): ContentResolver {
    return pigeonRegistrar.context.contentResolver
  }

  override fun openInputStream(pigeon_instance: ContentResolver, uri: String): InputStream? {
    return pigeon_instance.openInputStream(uri.toUri())
  }

    override fun openOutputStream(
        pigeon_instance: ContentResolver,
        uri: String
    ): OutputStream? {
        return pigeon_instance.openOutputStream(uri.toUri())
    }

    override fun openOutputStreamWithMode(
        pigeon_instance: ContentResolver,
        uri: String,
        mode: String
    ): OutputStream? {
        return pigeon_instance.openOutputStream(uri.toUri(), mode)
    }
}
