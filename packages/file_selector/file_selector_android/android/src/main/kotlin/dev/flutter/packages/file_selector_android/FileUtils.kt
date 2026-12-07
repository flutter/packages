// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
/*
 * Copyright (C) 2007-2008 OpenIntents.org
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * This file was modified by the Flutter authors from the following original file:
 * https://raw.githubusercontent.com/iPaulPro/aFileChooser/master/aFileChooser/src/com/ipaulpro/afilechooser/utils/FileUtils.java
 */
package dev.flutter.packages.file_selector_android

import android.content.ContentResolver
import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID

object FileUtils {
    /** URI authority that represents access to external storage providers.  */
    const val EXTERNAL_DOCUMENT_AUTHORITY: String = "com.android.externalstorage.documents"

    const val FILE_SELECTOR_EXCEPTION_PLACEHOLDER_PATH: String = "FILE_SELECTOR_EXCEPTION"

    /**
     * Retrieves path of directory represented by the specified `Uri`.
     * 
     * 
     * Intended to handle any cases needed to return paths from URIs retrieved from open
     * documents/directories by starting one of `Intent.ACTION_OPEN_FILE`, `Intent.ACTION_OPEN_FILES`, or `Intent.ACTION_OPEN_DOCUMENT_TREE`.
     * 
     * 
     * Will return the path for on-device directories, but does not handle external storage
     * volumes.
     */
    fun getPathFromUri(context: Context, uri: Uri): String {
        val uriAuthority = uri.getAuthority()

        if (EXTERNAL_DOCUMENT_AUTHORITY == uriAuthority) {
            val uriDocumentId = DocumentsContract.getDocumentId(uri)
            val uriDocumentIdSplit =
                uriDocumentId.split(":".toRegex()).dropLastWhile { it.isEmpty() }.toTypedArray()

            if (uriDocumentIdSplit.size < 2) {
                // We expect the URI document ID to contain its storage volume and name to
                // determine its path.
                throw UnsupportedOperationException(
                    "Retrieving the path of a document with an unknown storage volume or name is"
                            + " unsupported by this plugin."
                )
            }

            val documentStorageVolume = uriDocumentIdSplit[0]

            // Non-primary storage volumes come from SD cards, USB drives, etc. and are
            // not handled here.
            //
            // Constant for primary storage volumes found at
            // https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/provider/DocumentsContract.java;l=255?q=Documentscont&ss=android%2Fplatform%2Fsuperproject%2Fmain.
            if (documentStorageVolume != "primary") {
                throw UnsupportedOperationException(
                    ("Retrieving the path of a document from storage volume "
                            + documentStorageVolume
                            + " is unsupported by this plugin.")
                )
            }
            val innermostDirectoryName: String? = uriDocumentIdSplit[1]
            val externalStorageDirectory = Environment.getExternalStorageDirectory().getPath()

            return externalStorageDirectory + "/" + innermostDirectoryName
        } else {
            throw UnsupportedOperationException(
                ("Retrieving the path from URIs with authority "
                        + uriAuthority.toString()
                        + " is unsupported by this plugin.")
            )
        }
    }

    /**
     * Copies the file from the given content URI to a temporary directory, retaining the original
     * file name if possible.
     * 
     * 
     * If the filename contains path indirection or separators (.. or /), the end file name will be
     * the segment after the final separator, with indirection replaced by underscores. E.g.
     * "example/../..file.png" -> "_file.png". See: [Improperly
     * trusting ContentProvider-provided filename](https://developer.android.com/privacy-and-security/risks/untrustworthy-contentprovider-provided-filename).
     * 
     * 
     * Each file is placed in its own directory to avoid conflicts according to the following
     * scheme: {cacheDir}/{randomUuid}/{fileName}
     * 
     * 
     * File extension is changed to match MIME type of the file, if known. Otherwise, the extension
     * is left unchanged.
     * 
     * 
     * If the original file name is unknown, a predefined "file_selector" filename is used and the
     * file extension is deduced from the mime type.
     * 
     * 
     * Will return null if copying the URI contents into a new file does not complete successfully
     * or if a security exception is encountered when opening the input stream to start the copying.
     */
    @Throws(IOException::class, SecurityException::class, IllegalArgumentException::class)
    fun getPathFromCopyOfFileFromUri(context: Context, uri: Uri): String? {
        context.getContentResolver().openInputStream(uri).use { inputStream ->
            if (inputStream == null) {
                // The provider cannot serve the file (see `FileSelectorApiImpl#toFileResponse`); surface
                // it as the IO failure it is instead of dereferencing the null stream in `copy()`.
                throw IOException("The content provider returned no stream for the file.")
            }
            val uuid = UUID.nameUUIDFromBytes(uri.toString().toByteArray()).toString()
            val targetDirectory = File(context.getCacheDir(), uuid)
            targetDirectory.mkdir()
            targetDirectory.deleteOnExit()
            var fileName = getFileName(context, uri)
            val extension = getFileExtension(context, uri)

            if (fileName == null) {
                checkNotNull(extension != null) { "No name nor extension found for file." }
                fileName = "file_selector" + extension
            } else if (extension != null) {
                fileName = getBaseName(fileName) + extension
            }

            val filePath = File(targetDirectory, fileName).getPath()
            val outputFile = saferOpenFile(filePath, targetDirectory.getCanonicalPath())
            FileOutputStream(outputFile).use { outputStream ->
                copy(inputStream, outputStream)
                return outputFile.getPath()
            }
        }
    }

    /** Returns the extension of file with dot, or null if it's empty.  */
    private fun getFileExtension(context: Context, uriFile: Uri): String? {
        val extension: String?

        if (uriFile.getScheme() == ContentResolver.SCHEME_CONTENT) {
            val mime = MimeTypeMap.getSingleton()
            extension = mime.getExtensionFromMimeType(context.getContentResolver().getType(uriFile))
        } else {
            try {
                val uriFromFile = Uri.fromFile(File(uriFile.getPath()))
                extension = MimeTypeMap.getFileExtensionFromUrl(uriFromFile.toString())
            } catch (e: NullPointerException) {
                // File created from uriFile was null.
                return null
            }
        }

        if (extension == null || extension.isEmpty()) {
            return null
        }

        return "." + sanitizeFilename(extension)
    }

    /** Returns the name of the file provided by ContentResolver; this may be null.  */
    private fun getFileName(context: Context, uriFile: Uri): String? {
        queryFileName(context, uriFile).use { cursor ->
            if (cursor == null || !cursor.moveToFirst() || cursor.getColumnCount() < 1) {
                return null
            }
            val unsanitizedFileName = cursor.getString(0)
            return sanitizeFilename(unsanitizedFileName)
        }
    }

    private fun queryFileName(context: Context, uriFile: Uri): Cursor? {
        return context
            .getContentResolver()
            .query(uriFile, arrayOf<String>(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
    }

    @Throws(IOException::class)
    private fun copy(`in`: InputStream, out: OutputStream) {
        val buffer = ByteArray(4 * 1024)
        var bytesRead: Int
        while ((`in`.read(buffer).also { bytesRead = it }) != -1) {
            out.write(buffer, 0, bytesRead)
        }
        out.flush()
    }

    private fun getBaseName(fileName: String): String {
        val lastDotIndex = fileName.lastIndexOf('.')
        if (lastDotIndex < 0) {
            return fileName
        }
        // Basename is everything before the last '.'.
        return fileName.substring(0, lastDotIndex)
    }

    // From
    // https://developer.android.com/privacy-and-security/risks/untrustworthy-contentprovider-provided-filename#sanitize-provided-filenames.
    internal fun sanitizeFilename(displayName: String?): String? {
        if (displayName == null) {
            return null
        }

        val badCharacters: Array<String?> = arrayOf<String>("..", "/")
        val segments =
            displayName.split("/".toRegex()).dropLastWhile { it.isEmpty() }.toTypedArray()
        var fileName = segments[segments.size - 1]
        for (suspString in badCharacters) {
            fileName = fileName.replace(suspString!!, "_")
        }
        return fileName
    }

    /**
     * Use with file name sanatization and an non-guessable directory. From
     * https://developer.android.com/privacy-and-security/risks/path-traversal#path-traversal-mitigations.
     */
    @Throws(IllegalArgumentException::class, IOException::class)
    internal fun saferOpenFile(path: String, expectedDir: String): File {
        val f = File(path)
        val canonicalPath = f.getCanonicalPath()
        require(canonicalPath.startsWith(expectedDir)) {
            ("Trying to open path outside of the expected directory. File: "
                    + f.getCanonicalPath()
                    + " was expected to be within directory: "
                    + expectedDir
                    + ".")
        }
        return f
    }
}
