// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package dev.flutter.packages.file_selector_android

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/** Native portion of the Android platform implementation of the file_selector plugin. */
class FileSelectorAndroidPlugin : FlutterPlugin, ActivityAware {
  private var fileSelectorApi: FileSelectorApiImpl? = null
  private var pluginBinding: FlutterPluginBinding? = null

  override fun onAttachedToEngine(binding: FlutterPluginBinding) {
    pluginBinding = binding
  }

  override fun onDetachedFromEngine(binding: FlutterPluginBinding) {
    pluginBinding = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    fileSelectorApi = FileSelectorApiImpl(binding)
    pluginBinding?.let { FileSelectorApi.setUp(it.binaryMessenger, fileSelectorApi) }
  }

  override fun onDetachedFromActivityForConfigChanges() {
    fileSelectorApi?.activityPluginBinding = null
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    val api = fileSelectorApi
    if (api != null) {
      api.activityPluginBinding = binding
    } else {
      fileSelectorApi = FileSelectorApiImpl(binding)
      pluginBinding?.let { FileSelectorApi.setUp(it.binaryMessenger, fileSelectorApi) }
    }
  }

  override fun onDetachedFromActivity() {
    fileSelectorApi?.activityPluginBinding = null
  }
}
