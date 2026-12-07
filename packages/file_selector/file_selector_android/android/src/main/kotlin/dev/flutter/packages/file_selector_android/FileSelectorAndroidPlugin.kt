// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package dev.flutter.packages.file_selector_android

import dev.flutter.packages.file_selector_android.FileSelectorApi.Companion.setUp
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/** Native portion of the Android platform implementation of the file_selector plugin.  */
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
        setUp(pluginBinding!!.getBinaryMessenger(), fileSelectorApi)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        if (fileSelectorApi != null) {
            fileSelectorApi!!.setActivityPluginBinding(null)
        }
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        if (fileSelectorApi != null) {
            fileSelectorApi!!.setActivityPluginBinding(binding)
        } else {
            fileSelectorApi = FileSelectorApiImpl(binding)
            setUp(pluginBinding!!.getBinaryMessenger(), fileSelectorApi)
        }
    }

    override fun onDetachedFromActivity() {
        if (fileSelectorApi != null) {
            fileSelectorApi!!.setActivityPluginBinding(null)
        }
    }
}
