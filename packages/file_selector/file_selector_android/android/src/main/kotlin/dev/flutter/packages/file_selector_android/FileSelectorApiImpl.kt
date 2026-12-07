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
import androidx.annotation.ChecksSdkIntAtLeast
import androidx.annotation.VisibleForTesting
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener
import java.io.DataInputStream
import java.io.IOException
import java.io.InputStream
import kotlin.jvm.functions.Function1

class FileSelectorApiImpl @VisibleForTesting internal constructor(
    activityPluginBinding: ActivityPluginBinding,
    objectFactory: NativeObjectFactory,
    sdkChecker: AndroidSdkChecker
) : FileSelectorApi {
    private val objectFactory: NativeObjectFactory
    private val sdkChecker: AndroidSdkChecker
    var activityPluginBinding: ActivityPluginBinding?

    private abstract class OnResultListener {
        abstract fun onResult(resultCode: Int, data: Intent?)
    }

    // Handles instantiating class objects that are needed by this class. This is provided to be
    // overridden for tests.
    @VisibleForTesting
    internal class NativeObjectFactory {
        fun newIntent(action: String): Intent {
            return Intent(action)
        }

        fun newDataInputStream(inputStream: InputStream?): DataInputStream {
            return DataInputStream(inputStream)
        }
    }

    // Interface for an injectable SDK version checker.
    @VisibleForTesting
    internal interface AndroidSdkChecker {
        @ChecksSdkIntAtLeast(parameter = 0)
        fun sdkIsAtLeast(version: Int): Boolean
    }

    constructor(activityPluginBinding: ActivityPluginBinding) : this(
        activityPluginBinding,
        NativeObjectFactory(),
        AndroidSdkChecker { version: Int -> Build.VERSION.SDK_INT >= version })

    init {
        this.activityPluginBinding = activityPluginBinding
        this.objectFactory = objectFactory
        this.sdkChecker = sdkChecker
    }

    override fun openFile(
        initialDirectory: String?,
        allowedTypes: FileTypes,
        callback: Function1<in Result<FileResponse?>, Unit>
    ) {
        val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)

        setMimeTypes(intent, allowedTypes)
        trySetInitialDirectory(intent, initialDirectory)

        try {
            startActivityForResult(
                intent,
                OPEN_FILE,
                object : OnResultListener() {
                    override fun onResult(resultCode: Int, data: Intent?) {
                        if (resultCode == Activity.RESULT_OK && data != null) {
                            val uri = data.getData()
                            if (uri == null) {
                                // No data retrieved from opening file.
                                completeWithError<FileResponse?>(
                                    callback,
                                    Exception("Failed to retrieve data from opening file.")
                                )
                                return
                            }

                            val file = toFileResponse(uri)
                            if (file != null) {
                                completeWithValue<FileResponse?>(callback, file)
                            } else {
                                completeWithError<FileResponse?>(
                                    callback, Exception("Failed to read file: " + uri)
                                )
                            }
                        } else {
                            completeWithValue<FileResponse?>(callback, null)
                        }
                    }
                })
        } catch (exception: Exception) {
            completeWithError<FileResponse?>(callback, exception)
        }
    }

    override fun openFiles(
        initialDirectory: String?,
        allowedTypes: FileTypes,
        callback: Function1<in Result<out MutableList<FileResponse>>, Unit>
    ) {
        val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)

        setMimeTypes(intent, allowedTypes)
        trySetInitialDirectory(intent, initialDirectory)

        try {
            startActivityForResult(
                intent,
                OPEN_FILES,
                object : OnResultListener() {
                    override fun onResult(resultCode: Int, data: Intent?) {
                        if (resultCode == Activity.RESULT_OK && data != null) {
                            // Only one file was returned.
                            val uri = data.getData()
                            if (uri != null) {
                                val file = toFileResponse(uri)
                                if (file != null) {
                                    completeWithValue<MutableList<FileResponse>?>(
                                        callback,
                                        mutableListOf<FileResponse>(file)
                                    )
                                } else {
                                    completeWithError<MutableList<FileResponse>>(
                                        callback, Exception("Failed to read file: " + uri)
                                    )
                                }
                            }

                            // Multiple files were returned.
                            val clipData = data.getClipData()
                            if (clipData != null) {
                                val files: MutableList<FileResponse?> =
                                    ArrayList<FileResponse?>(clipData.getItemCount())
                                for (i in 0..<clipData.getItemCount()) {
                                    val clipItem = clipData.getItemAt(i)
                                    val file = toFileResponse(clipItem.getUri())
                                    if (file != null) {
                                        files.add(file)
                                    } else {
                                        completeWithError<MutableList<FileResponse>>(
                                            callback, Exception("Failed to read file: " + uri)
                                        )
                                        return
                                    }
                                }
                                completeWithValue<MutableList<FileResponse?>?>(callback, files)
                            }
                        } else {
                            completeWithValue<ArrayList<FileResponse>?>(
                                callback,
                                ArrayList<FileResponse?>()
                            )
                        }
                    }
                })
        } catch (exception: Exception) {
            completeWithError<MutableList<FileResponse>>(callback, exception)
        }
    }

    override fun getDirectoryPath(
        initialDirectory: String?,
        callback: Function1<in Result<String?>, Unit>
    ) {
        val intent = objectFactory.newIntent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        trySetInitialDirectory(intent, initialDirectory)

        try {
            startActivityForResult(
                intent,
                OPEN_DIR,
                object : OnResultListener() {
                    override fun onResult(resultCode: Int, data: Intent?) {
                        if (resultCode == Activity.RESULT_OK && data != null) {
                            val uri = data.getData()
                            if (uri == null) {
                                // No data retrieved from opening directory.
                                completeWithError<String?>(
                                    callback,
                                    Exception("Failed to retrieve data from opening directory.")
                                )
                                return
                            }

                            val docUri =
                                DocumentsContract.buildDocumentUriUsingTree(
                                    uri, DocumentsContract.getTreeDocumentId(uri)
                                )
                            try {
                                val path =
                                    FileUtils.getPathFromUri(
                                        activityPluginBinding!!.getActivity(),
                                        docUri
                                    )
                                completeWithValue<String?>(callback, path)
                            } catch (exception: UnsupportedOperationException) {
                                completeWithError<String?>(callback, exception)
                            }
                        } else {
                            completeWithValue<String?>(callback, null)
                        }
                    }
                })
        } catch (exception: Exception) {
            completeWithError<String?>(callback, exception)
        }
    }

    fun setActivityPluginBinding(activityPluginBinding: ActivityPluginBinding?) {
        this.activityPluginBinding = activityPluginBinding
    }

    // Setting the mimeType with `setType` is required when opening files. This handles setting the
    // mimeType based on the `mimeTypes` list and converts extensions to mimeTypes.
    // See https://developer.android.com/guide/components/intents-common#OpenFile
    private fun setMimeTypes(intent: Intent, allowedTypes: FileTypes) {
        val allMimetypes: MutableSet<String?> = HashSet<String?>()
        allMimetypes.addAll(allowedTypes.mimeTypes)
        allMimetypes.addAll(tryConvertExtensionsToMimetypes(allowedTypes.extensions))

        if (allMimetypes.isEmpty()) {
            intent.setType("*/*")
        } else if (allMimetypes.size == 1) {
            intent.setType(allMimetypes.iterator().next())
        } else {
            intent.setType("*/*")
            intent.putExtra(Intent.EXTRA_MIME_TYPES, allMimetypes.toTypedArray<String?>())
        }
    }

    // Attempts to convert each extension to Android compatible mimeType. Logs a warning if an
    // extension could not be converted.
    private fun tryConvertExtensionsToMimetypes(extensions: MutableList<String?>): MutableList<String?> {
        if (extensions.isEmpty()) {
            return mutableListOf<String?>()
        }

        val mimeTypeMap = MimeTypeMap.getSingleton()
        val mimeTypes: MutableSet<String?> = HashSet<String?>()
        for (extension in extensions) {
            val mimetype = mimeTypeMap.getMimeTypeFromExtension(extension)
            if (mimetype != null) {
                mimeTypes.add(mimetype)
            } else {
                Log.w(TAG, "Extension not supported: " + extension)
            }
        }

        return ArrayList<String?>(mimeTypes)
    }

    private fun trySetInitialDirectory(intent: Intent, initialDirectory: String?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && initialDirectory != null) {
            intent.putExtra(DocumentsContract.EXTRA_INITIAL_URI, Uri.parse(initialDirectory))
        }
    }

    @Throws(Exception::class)
    private fun startActivityForResult(
        intent: Intent, attemptRequestCode: Int, resultListener: OnResultListener
    ) {
        if (activityPluginBinding == null) {
            throw Exception("No activity is available.")
        }
        activityPluginBinding!!.addActivityResultListener(
            object : ActivityResultListener {
                override fun onActivityResult(
                    requestCode: Int,
                    resultCode: Int,
                    data: Intent?
                ): Boolean {
                    if (requestCode == attemptRequestCode) {
                        resultListener.onResult(resultCode, data)
                        activityPluginBinding!!.removeActivityResultListener(this)
                        return true
                    }

                    return false
                }
            })
        activityPluginBinding!!.getActivity().startActivityForResult(intent, attemptRequestCode)
    }

    fun toFileResponse(uri: Uri): FileResponse? {
        if (activityPluginBinding == null) {
            Log.d(TAG, "Activity is not available.")
            return null
        }

        val contentResolver =
            activityPluginBinding!!.getActivity().getContentResolver()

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
            Log.w(TAG, exception.message!!)
            return null
        }

        var uriPath: String?
        var nativeError: FileSelectorNativeException? = null

        try {
            uriPath =
                FileUtils.getPathFromCopyOfFileFromUri(activityPluginBinding!!.getActivity(), uri)
        } catch (e: IOException) {
            // If closing the output stream fails, we cannot be sure that the
            // target file was written in full. Flushing the stream merely moves
            // the bytes into the OS, not necessarily to the file.
            uriPath = null
        } catch (e: SecurityException) {
            // Calling `ContentResolver#openInputStream()` has been reported to throw a
            // `SecurityException` on some devices in certain circumstances. Instead of crashing, we
            // return `null`.
            //
            // See https://github.com/flutter/flutter/issues/100025 for more details.
            uriPath = null
        } catch (e: IllegalArgumentException) {
            uriPath = FileUtils.FILE_SELECTOR_EXCEPTION_PLACEHOLDER_PATH
            nativeError =
                FileSelectorNativeException(
                    FileSelectorExceptionCode.ILLEGAL_ARGUMENT_EXCEPTION,
                    (if (e.message == null) "" else e.message)!!
                )
        }

        if (uriPath == null) {
            // `getPathFromCopyOfFileFromUri` can fail to produce a path: either by
            // throwing (handled above by returning a null `uriPath`) or by returning
            // null directly. Return null so the caller surfaces the failure to Dart,
            // instead of building a `FileResponse` with a null `path`, which the
            // non-null field rejects at runtime.
            // See https://github.com/flutter/flutter/issues/159568.
            return null
        }

        return FileResponse(
            uriPath,
            contentResolver.getType(uri),
            name,
            size.toLong(),
            bytes,
            nativeError
        )
    }

    companion object {
        private const val TAG = "FileSelectorApiImpl"

        // Request code for selecting a file.
        private const val OPEN_FILE = 221

        // Request code for selecting files.
        private const val OPEN_FILES = 222

        // Request code for selecting a directory.
        private const val OPEN_DIR = 223
    }
}
