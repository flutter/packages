// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package dev.flutter.packages.file_selector_android

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.MimeTypeMap
import androidx.core.net.toUri
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener
import java.io.DataInputStream
import java.io.IOException
import java.io.InputStream

internal class FileSelectorApiImpl(
    var activityPluginBinding: ActivityPluginBinding?,
    private val objectFactory: NativeObjectFactory = NativeObjectFactory()
) : FileSelectorApi {
  // Handles instantiating class objects that are needed by this class. This is provided to be
  // overridden for tests.
  internal class NativeObjectFactory {
    fun newIntent(action: String): Intent {
      return Intent(action)
    }

    fun newDataInputStream(inputStream: InputStream?): DataInputStream {
      return DataInputStream(inputStream)
    }
  }

  override fun openFile(
      initialDirectory: String?,
      allowedTypes: FileTypes,
      callback: (Result<FileResponse?>) -> Unit
  ) {
    val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT)
    intent.addCategory(Intent.CATEGORY_OPENABLE)

    setMimeTypes(intent, allowedTypes)
    trySetInitialDirectory(intent, initialDirectory)

    try {
      startActivityForResult(intent, OPEN_FILE) listener@{ resultCode, data ->
        if (resultCode == Activity.RESULT_OK && data != null) {
          val uri =
              data.data
                  ?: run {
                    // No data retrieved from opening file.
                    callback(
                        Result.failure(Exception("Failed to retrieve data from opening file.")))
                    return@listener
                  }

          val file = toFileResponse(uri)
          if (file != null) {
            callback(Result.success(file))
          } else {
            callback(Result.failure(Exception("Failed to read file: $uri")))
          }
        } else {
          callback(Result.success(null))
        }
      }
    } catch (exception: Exception) {
      callback(Result.failure(exception))
    }
  }

  override fun openFiles(
      initialDirectory: String?,
      allowedTypes: FileTypes,
      callback: (Result<List<FileResponse>>) -> Unit
  ) {
    val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT)
    intent.addCategory(Intent.CATEGORY_OPENABLE)
    intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)

    setMimeTypes(intent, allowedTypes)
    trySetInitialDirectory(intent, initialDirectory)

    try {
      startActivityForResult(intent, OPEN_FILES) listener@{ resultCode, data ->
        if (resultCode == Activity.RESULT_OK && data != null) {
          // Only one file was returned.
          data.data?.let { uri ->
            val file = toFileResponse(uri)
            if (file != null) {
              callback(Result.success(listOf(file)))
            } else {
              callback(Result.failure(Exception("Failed to read file: $uri")))
            }
            return@listener
          }

          // Multiple files were returned.
          data.clipData?.let { clipData ->
            val files: MutableList<FileResponse> = ArrayList(clipData.itemCount)
            for (i in 0 ..< clipData.itemCount) {
              val clipItem = clipData.getItemAt(i)
              val file = toFileResponse(clipItem.uri)
              if (file != null) {
                files.add(file)
              } else {
                callback(Result.failure(Exception("Failed to read file: ${clipItem.uri}")))
                return@listener
              }
            }
            callback(Result.success(files))
            return@listener
          }
          callback(Result.success(emptyList()))
        } else {
          callback(Result.success(emptyList()))
        }
      }
    } catch (exception: Exception) {
      callback(Result.failure(exception))
    }
  }

  override fun getDirectoryPath(initialDirectory: String?, callback: (Result<String?>) -> Unit) {
    val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT_TREE)
    trySetInitialDirectory(intent, initialDirectory)

    try {
      startActivityForResult(intent, OPEN_DIR) listener@{ resultCode, data ->
        if (resultCode == Activity.RESULT_OK && data != null) {
          val uri =
              data.data
                  ?: run {
                    // No data retrieved from opening directory.
                    callback(
                        Result.failure(
                            Exception("Failed to retrieve data from opening directory.")))
                    return@listener
                  }

          val docUri =
              DocumentsContract.buildDocumentUriUsingTree(
                  uri, DocumentsContract.getTreeDocumentId(uri))
          try {
            val activity =
                activityPluginBinding?.activity
                    ?: run {
                      callback(Result.failure(Exception("No activity is available.")))
                      return@listener
                    }
            val path = FileUtils.getPathFromUri(activity, docUri)
            callback(Result.success(path))
          } catch (exception: UnsupportedOperationException) {
            callback(Result.failure(exception))
          }
        } else {
          callback(Result.success(null))
        }
      }
    } catch (exception: Exception) {
      callback(Result.failure(exception))
    }
  }

  // Setting the mimeType with `setType` is required when opening files. This handles setting the
  // mimeType based on the `mimeTypes` list and converts extensions to mimeTypes.
  // See https://developer.android.com/guide/components/intents-common#OpenFile
  private fun setMimeTypes(intent: Intent, allowedTypes: FileTypes) {
    val allMimetypes = buildSet {
      addAll(allowedTypes.mimeTypes)
      addAll(tryConvertExtensionsToMimetypes(allowedTypes.extensions))
    }

    when (allMimetypes.size) {
      0 -> intent.type = "*/*"
      1 -> intent.type = allMimetypes.first()
      else -> {
        intent.type = "*/*"
        intent.putExtra(Intent.EXTRA_MIME_TYPES, allMimetypes.toTypedArray())
      }
    }
  }

  // Attempts to convert each extension to Android compatible mimeType. Logs a warning if an
  // extension could not be converted.
  private fun tryConvertExtensionsToMimetypes(extensions: List<String>): List<String> {
    if (extensions.isEmpty()) {
      return emptyList()
    }

    val mimeTypeMap = MimeTypeMap.getSingleton()
    return extensions.mapNotNull {
      val mimetype = mimeTypeMap.getMimeTypeFromExtension(it)
      if (mimetype == null) {
        Log.w(TAG, "Extension not supported: $it")
      }
      mimetype
    }
  }

  private fun trySetInitialDirectory(intent: Intent, initialDirectory: String?) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && initialDirectory != null) {
      intent.putExtra(DocumentsContract.EXTRA_INITIAL_URI, initialDirectory.toUri())
    }
  }

  private fun startActivityForResult(
      intent: Intent,
      attemptRequestCode: Int,
      resultListener: (resultCode: Int, data: Intent?) -> Unit
  ) {
    val binding = activityPluginBinding ?: throw Exception("No activity is available.")
    binding.addActivityResultListener(
        object : ActivityResultListener {
          override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
            if (requestCode == attemptRequestCode) {
              resultListener(resultCode, data)
              binding.removeActivityResultListener(this)
              return true
            }

            return false
          }
        })
    binding.activity.startActivityForResult(intent, attemptRequestCode)
  }

  private fun toFileResponse(uri: Uri): FileResponse? {
    val activityPluginBinding =
        activityPluginBinding
            ?: run {
              Log.d(TAG, "Activity is not available.")
              return null
            }

    val contentResolver = activityPluginBinding.activity.contentResolver

    var name: String? = null
    var size: Int? = null
    contentResolver.query(uri, null, null, null, null, null).use { cursor ->
      if (cursor != null && cursor.moveToFirst()) {
        // Note it's called "Display Name". This is
        // provider-specific, and might not necessarily be the file name.
        val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
        if (nameIndex >= 0) {
          name = cursor.getString(nameIndex)
        }

        val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
        // If the size is unknown, the value stored is null. This will
        // happen often: The storage API allows for remote files, whose
        // size might not be locally known.
        if (!cursor.isNull(sizeIndex)) {
          size = cursor.getInt(sizeIndex)
        }
      }
    }
    if (size == null) {
      return null
    }

    val bytes = ByteArray(size)
    try {
      contentResolver.openInputStream(uri).use { inputStream ->
        if (inputStream == null) {
          // `ContentResolver#openInputStream()` returns null when the provider cannot serve the
          // file (for example after the provider crashed). Reading it would throw a
          // NullPointerException on the activity-result callback, i.e. the main thread.
          Log.w(TAG, "The content provider returned no stream for the selected file.")
          return null
        }
        val dataInputStream = objectFactory.newDataInputStream(inputStream)
        dataInputStream.readFully(bytes)
      }
    } catch (exception: IOException) {
      Log.w(TAG, exception.message ?: "Unknown exception")
      return null
    }

    var nativeError: FileSelectorNativeException? = null

    val uriPath =
        try {
          FileUtils.getPathFromCopyOfFileFromUri(activityPluginBinding.activity, uri)
        } catch (_: IOException) {
          // If closing the output stream fails, we cannot be sure that the
          // target file was written in full. Flushing the stream merely moves
          // the bytes into the OS, not necessarily to the file.
          null
        } catch (_: SecurityException) {
          // Calling `ContentResolver#openInputStream()` has been reported to throw a
          // `SecurityException` on some devices in certain circumstances. Instead of crashing, we
          // return `null`.
          //
          // See https://github.com/flutter/flutter/issues/100025 for more details.
          null
        } catch (e: IllegalArgumentException) {
          nativeError =
              FileSelectorNativeException(
                  FileSelectorExceptionCode.ILLEGAL_ARGUMENT_EXCEPTION, e.message ?: "")
          FileUtils.FILE_SELECTOR_EXCEPTION_PLACEHOLDER_PATH
        }

    if (uriPath == null) {
      // `getPathFromCopyOfFileFromUri` can fail to produce a path: by throwing (handled above by
      // returning a null `uriPath`). Return null so the caller surfaces the failure to Dart,
      // instead of building a `FileResponse` with a null `path`, which the non-null field rejects
      // at runtime.
      // See https://github.com/flutter/flutter/issues/159568.
      return null
    }

    return FileResponse(
        uriPath, contentResolver.getType(uri), name, size.toLong(), bytes, nativeError)
  }

  private companion object {
    const val TAG = "FileSelectorApiImpl"

    // Request code for selecting a file.
    const val OPEN_FILE = 221

    // Request code for selecting files.
    const val OPEN_FILES = 222

    // Request code for selecting a directory.
    const val OPEN_DIR = 223
  }
}
