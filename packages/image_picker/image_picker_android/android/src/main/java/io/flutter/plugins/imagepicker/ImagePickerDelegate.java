// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.imagepicker;

import android.Manifest;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.ContentResolver;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.hardware.camera2.CameraCharacteristics;
import android.media.MediaScannerConnection;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.util.Log;
import androidx.activity.result.PickVisualMediaRequest;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.VisibleForTesting;
import androidx.core.app.ActivityCompat;
import androidx.core.content.FileProvider;
import io.flutter.plugin.common.PluginRegistry;
import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import kotlin.Result;
import kotlin.Unit;
import kotlin.jvm.functions.Function1;
import org.jetbrains.annotations.NotNull;

/**
 * A delegate class doing the heavy lifting for the plugin.
 *
 * <p>When invoked, both the {@link #chooseImageFromGallery} and {@link #takeImageWithCamera}
 * methods go through the same steps:
 *
 * <p>1. Check for an existing {@link #pendingCallState}. If a previous pendingCallState exists,
 * this means that the chooseImageFromGallery() or takeImageWithCamera() method was called at least
 * twice. In this case, stop executing and finish with an error.
 *
 * <p>2. Check that a required runtime permission has been granted. The takeImageWithCamera() method
 * checks that {@link Manifest.permission#CAMERA} has been granted.
 *
 * <p>The permission check can end up in two different outcomes:
 *
 * <p>A) If the permission has already been granted, continue with picking the image from gallery or
 * camera.
 *
 * <p>B) If the permission hasn't already been granted, ask for the permission from the user. If the
 * user grants the permission, proceed with step #3. If the user denies the permission, stop doing
 * anything else and finish with a null result.
 *
 * <p>3. Launch the gallery or camera for picking the image, depending on whether
 * chooseImageFromGallery() or takeImageWithCamera() was called.
 *
 * <p>This can end up in three different outcomes:
 *
 * <p>A) User picks an image. No maxWidth or maxHeight was specified when calling {@code
 * pickImage()} method in the Dart side of this plugin. Finish with full path for the picked image
 * as the result.
 *
 * <p>B) User picks an image. A maxWidth and/or maxHeight was provided when calling {@code
 * pickImage()} method in the Dart side of this plugin. A scaled copy of the image is created.
 * Finish with full path for the scaled image as the result.
 *
 * <p>C) User cancels picking an image. Finish with null result.
 */
public class ImagePickerDelegate
    implements PluginRegistry.ActivityResultListener,
        PluginRegistry.RequestPermissionsResultListener {
  @VisibleForTesting static final int REQUEST_CODE_CHOOSE_IMAGE_FROM_GALLERY = 2342;
  @VisibleForTesting static final int REQUEST_CODE_TAKE_IMAGE_WITH_CAMERA = 2343;
  @VisibleForTesting static final int REQUEST_CAMERA_IMAGE_PERMISSION = 2345;
  @VisibleForTesting static final int REQUEST_CODE_CHOOSE_MULTI_IMAGE_FROM_GALLERY = 2346;
  @VisibleForTesting static final int REQUEST_CODE_CHOOSE_MEDIA_FROM_GALLERY = 2347;
  @VisibleForTesting static final int REQUEST_CODE_CHOOSE_MULTI_VIDEO_FROM_GALLERY = 2348;

  @VisibleForTesting static final int REQUEST_CODE_CHOOSE_VIDEO_FROM_GALLERY = 2352;
  @VisibleForTesting static final int REQUEST_CODE_TAKE_VIDEO_WITH_CAMERA = 2353;
  @VisibleForTesting static final int REQUEST_CAMERA_VIDEO_PERMISSION = 2355;

  public enum CameraDevice {
    REAR,
    FRONT
  }

  /** Holds call state during intent handling. */
  private static class PendingCallState {
    public final @Nullable ImageSelectionOptions imageOptions;
    public final @Nullable VideoSelectionOptions videoOptions;
    public final @NonNull Function1<
            ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
        callback;

    PendingCallState(
        @Nullable ImageSelectionOptions imageOptions,
        @Nullable VideoSelectionOptions videoOptions,
        @NonNull
            Function1<
                    ? super @NotNull Result<? extends @NotNull List<@NotNull String>>,
                    @NotNull Unit>
                callback) {
      this.imageOptions = imageOptions;
      this.videoOptions = videoOptions;
      this.callback = callback;
    }
  }

  @VisibleForTesting final String fileProviderName;

  private final @NonNull Activity activity;
  private final @NonNull ImageResizer imageResizer;
  private final @NonNull ImagePickerCache cache;
  private final PermissionManager permissionManager;
  private final FileUriResolver fileUriResolver;
  private final FileUtils fileUtils;
  private final ExecutorService executor;
  private CameraDevice cameraDevice;

  interface PermissionManager {
    boolean isPermissionGranted(String permissionName);

    void askForPermission(String permissionName, int requestCode);

    boolean needRequestCameraPermission();
  }

  interface FileUriResolver {
    Uri resolveFileProviderUriForFile(String fileProviderName, File imageFile);

    void getFullImagePath(Uri imageUri, OnPathReadyListener listener);
  }

  interface OnPathReadyListener {
    void onPathReady(String path);
  }

  private Uri pendingCameraMediaUri;
  private @Nullable PendingCallState pendingCallState;
  private final Object pendingCallStateLock = new Object();

  public ImagePickerDelegate(
      final @NonNull Activity activity,
      final @NonNull ImageResizer imageResizer,
      final @NonNull ImagePickerCache cache) {
    this(
        activity,
        imageResizer,
        null,
        null,
        null,
        cache,
        new PermissionManager() {
          @Override
          public boolean isPermissionGranted(String permissionName) {
            return ActivityCompat.checkSelfPermission(activity, permissionName)
                == PackageManager.PERMISSION_GRANTED;
          }

          @Override
          public void askForPermission(String permissionName, int requestCode) {
            ActivityCompat.requestPermissions(activity, new String[] {permissionName}, requestCode);
          }

          @Override
          public boolean needRequestCameraPermission() {
            return ImagePickerUtils.needRequestCameraPermission(activity);
          }
        },
        new FileUriResolver() {
          @Override
          public Uri resolveFileProviderUriForFile(String fileProviderName, File file) {
            return FileProvider.getUriForFile(activity, fileProviderName, file);
          }

          @Override
          public void getFullImagePath(final Uri imageUri, final OnPathReadyListener listener) {
            MediaScannerConnection.scanFile(
                activity,
                new String[] {(imageUri != null) ? imageUri.getPath() : ""},
                null,
                (path, uri) -> listener.onPathReady(path));
          }
        },
        new FileUtils(),
        Executors.newSingleThreadExecutor());
  }

  /**
   * This constructor is used exclusively for testing; it can be used to provide mocks to final
   * fields of this class. Otherwise those fields would have to be mutable and visible.
   */
  @VisibleForTesting
  ImagePickerDelegate(
      final @NonNull Activity activity,
      final @NonNull ImageResizer imageResizer,
      final @Nullable ImageSelectionOptions pendingImageOptions,
      final @Nullable VideoSelectionOptions pendingVideoOptions,
      final @Nullable Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback,
      final @NonNull ImagePickerCache cache,
      final PermissionManager permissionManager,
      final FileUriResolver fileUriResolver,
      final FileUtils fileUtils,
      final ExecutorService executor) {
    this.activity = activity;
    this.imageResizer = imageResizer;
    this.fileProviderName = activity.getPackageName() + ".flutter.image_provider";
    if (callback != null) {
      this.pendingCallState =
          new PendingCallState(pendingImageOptions, pendingVideoOptions, callback);
    }
    this.permissionManager = permissionManager;
    this.fileUriResolver = fileUriResolver;
    this.fileUtils = fileUtils;
    this.cache = cache;
    this.executor = executor;
  }

  void setCameraDevice(CameraDevice device) {
    cameraDevice = device;
  }

  // Save the state of the image picker so it can be retrieved with `retrieveLostImage`.
  void saveStateBeforeResult() {
    ImageSelectionOptions localImageOptions;
    synchronized (pendingCallStateLock) {
      if (pendingCallState == null) {
        return;
      }
      localImageOptions = pendingCallState.imageOptions;
    }

    cache.saveType(
        localImageOptions != null
            ? ImagePickerCache.CacheType.IMAGE
            : ImagePickerCache.CacheType.VIDEO);
    if (localImageOptions != null) {
      cache.saveDimensionWithOutputOptions(localImageOptions);
    }

    final Uri localPendingCameraMediaUri = pendingCameraMediaUri;
    if (localPendingCameraMediaUri != null) {
      cache.savePendingCameraMediaUriPath(localPendingCameraMediaUri);
    }
  }

  @Nullable
  CacheRetrievalResult retrieveLostImage() {
    Map<String, Object> cacheMap = cache.getCacheMap();
    if (cacheMap.isEmpty()) {
      return null;
    }

    CacheRetrievalType type = (CacheRetrievalType) cacheMap.get(ImagePickerCache.MAP_KEY_TYPE);
    @SuppressWarnings("unchecked")
    ArrayList<String> pathList =
        (ArrayList<String>) cacheMap.get(ImagePickerCache.MAP_KEY_PATH_LIST);
    if (type == null || pathList == null) {
      // This should never happen, so if it does the cache is no longer valid.
      cache.clear();
      return null;
    }
    ArrayList<String> newPathList = new ArrayList<>();
    for (String path : pathList) {
      Double maxWidth = (Double) cacheMap.get(ImagePickerCache.MAP_KEY_MAX_WIDTH);
      Double maxHeight = (Double) cacheMap.get(ImagePickerCache.MAP_KEY_MAX_HEIGHT);
      Integer boxedImageQuality = (Integer) cacheMap.get(ImagePickerCache.MAP_KEY_IMAGE_QUALITY);
      int imageQuality = boxedImageQuality == null ? 100 : boxedImageQuality;

      newPathList.add(imageResizer.resizeImageIfNeeded(path, maxWidth, maxHeight, imageQuality));
    }

    cache.clear();

    return new CacheRetrievalResult(
        type, (CacheRetrievalError) cacheMap.get(ImagePickerCache.MAP_KEY_ERROR), newPathList);
  }

  public void chooseMediaFromGallery(
      @NonNull MediaSelectionOptions options,
      @NonNull GeneralOptions generalOptions,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(options.getImageSelectionOptions(), null, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    launchPickMediaFromGalleryIntent(generalOptions);
  }

  private void launchPickMediaFromGalleryIntent(GeneralOptions generalOptions) {
    Intent pickMediaIntent;
    if (ImagePickerUtils.effectiveUsePhotoPicker(generalOptions.getUsePhotoPicker())) {
      if (generalOptions.getAllowMultiple()) {
        int limit = ImagePickerUtils.getLimitFromOption(generalOptions);

        pickMediaIntent =
            new ActivityResultContracts.PickMultipleVisualMedia(limit)
                .createIntent(
                    activity,
                    new PickVisualMediaRequest.Builder()
                        .setMediaType(
                            ActivityResultContracts.PickVisualMedia.ImageAndVideo.INSTANCE)
                        .build());
      } else {
        pickMediaIntent =
            new ActivityResultContracts.PickVisualMedia()
                .createIntent(
                    activity,
                    new PickVisualMediaRequest.Builder()
                        .setMediaType(
                            ActivityResultContracts.PickVisualMedia.ImageAndVideo.INSTANCE)
                        .build());
      }
    } else {
      pickMediaIntent = new Intent(Intent.ACTION_GET_CONTENT);
      pickMediaIntent.setType("*/*");
      String[] mimeTypes = {"video/*", "image/*"};
      pickMediaIntent.putExtra("CONTENT_TYPE", mimeTypes);
      pickMediaIntent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, generalOptions.getAllowMultiple());
    }
    activity.startActivityForResult(pickMediaIntent, REQUEST_CODE_CHOOSE_MEDIA_FROM_GALLERY);
  }

  public void chooseVideoFromGallery(
      @NonNull VideoSelectionOptions options,
      boolean usePhotoPicker,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(null, options, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    launchPickVideoFromGalleryIntent(usePhotoPicker);
  }

  private void launchPickVideoFromGalleryIntent(Boolean usePhotoPicker) {
    Intent pickVideoIntent;
    if (ImagePickerUtils.effectiveUsePhotoPicker(usePhotoPicker)) {
      pickVideoIntent =
          new ActivityResultContracts.PickVisualMedia()
              .createIntent(
                  activity,
                  new PickVisualMediaRequest.Builder()
                      .setMediaType(ActivityResultContracts.PickVisualMedia.VideoOnly.INSTANCE)
                      .build());
    } else {
      pickVideoIntent = new Intent(Intent.ACTION_GET_CONTENT);
      pickVideoIntent.setType("video/*");
    }

    activity.startActivityForResult(pickVideoIntent, REQUEST_CODE_CHOOSE_VIDEO_FROM_GALLERY);
  }

  public void takeVideoWithCamera(
      @NonNull VideoSelectionOptions options,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(null, options, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    if (needRequestCameraPermission()
        && !permissionManager.isPermissionGranted(Manifest.permission.CAMERA)) {
      permissionManager.askForPermission(
          Manifest.permission.CAMERA, REQUEST_CAMERA_VIDEO_PERMISSION);
      return;
    }

    launchTakeVideoWithCameraIntent();
  }

  private void launchTakeVideoWithCameraIntent() {
    Intent intent = new Intent(MediaStore.ACTION_VIDEO_CAPTURE);

    VideoSelectionOptions localVideoOptions = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        localVideoOptions = pendingCallState.videoOptions;
      }
    }

    if (localVideoOptions != null && localVideoOptions.getMaxDurationSeconds() != null) {
      int maxSeconds = localVideoOptions.getMaxDurationSeconds().intValue();
      intent.putExtra(MediaStore.EXTRA_DURATION_LIMIT, maxSeconds);
    }
    if (cameraDevice == CameraDevice.FRONT) {
      useFrontCamera(intent);
    }

    File videoFile = createTemporaryWritableVideoFile();
    pendingCameraMediaUri = Uri.parse("file:" + videoFile.getAbsolutePath());

    Uri videoUri = fileUriResolver.resolveFileProviderUriForFile(fileProviderName, videoFile);
    intent.putExtra(MediaStore.EXTRA_OUTPUT, videoUri);
    grantUriPermissions(intent, videoUri);

    try {
      activity.startActivityForResult(intent, REQUEST_CODE_TAKE_VIDEO_WITH_CAMERA);
    } catch (ActivityNotFoundException e) {
      try {
        // If we can't delete the file again here, there's not really anything we can do about it.
        // noinspection ResultOfMethodCallIgnored
        videoFile.delete();
      } catch (SecurityException exception) {
        exception.printStackTrace();
      }
      finishWithError("no_available_camera", "No cameras available for taking pictures.");
    }
  }

  public void chooseImageFromGallery(
      @NonNull ImageSelectionOptions options,
      boolean usePhotoPicker,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(options, null, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    launchPickImageFromGalleryIntent(usePhotoPicker);
  }

  public void chooseMultiImageFromGallery(
      @NonNull ImageSelectionOptions options,
      boolean usePhotoPicker,
      int limit,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(options, null, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    launchMultiPickImageFromGalleryIntent(usePhotoPicker, limit);
  }

  private void launchPickImageFromGalleryIntent(Boolean usePhotoPicker) {
    Intent pickImageIntent;
    if (ImagePickerUtils.effectiveUsePhotoPicker(usePhotoPicker)) {
      pickImageIntent =
          new ActivityResultContracts.PickVisualMedia()
              .createIntent(
                  activity,
                  new PickVisualMediaRequest.Builder()
                      .setMediaType(ActivityResultContracts.PickVisualMedia.ImageOnly.INSTANCE)
                      .build());
    } else {
      pickImageIntent = new Intent(Intent.ACTION_GET_CONTENT);
      pickImageIntent.setType("image/*");
    }
    activity.startActivityForResult(pickImageIntent, REQUEST_CODE_CHOOSE_IMAGE_FROM_GALLERY);
  }

  private void launchMultiPickImageFromGalleryIntent(Boolean usePhotoPicker, int limit) {
    Intent pickMultiImageIntent;
    if (ImagePickerUtils.effectiveUsePhotoPicker(usePhotoPicker)) {
      pickMultiImageIntent =
          new ActivityResultContracts.PickMultipleVisualMedia(limit)
              .createIntent(
                  activity,
                  new PickVisualMediaRequest.Builder()
                      .setMediaType(ActivityResultContracts.PickVisualMedia.ImageOnly.INSTANCE)
                      .build());
    } else {
      pickMultiImageIntent = new Intent(Intent.ACTION_GET_CONTENT);
      pickMultiImageIntent.setType("image/*");
      pickMultiImageIntent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
    }
    activity.startActivityForResult(
        pickMultiImageIntent, REQUEST_CODE_CHOOSE_MULTI_IMAGE_FROM_GALLERY);
  }

  public void chooseMultiVideoFromGallery(
      @NonNull VideoSelectionOptions options,
      boolean usePhotoPicker,
      int limit,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(null, options, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    launchMultiPickVideoFromGalleryIntent(usePhotoPicker, limit);
  }

  private void launchMultiPickVideoFromGalleryIntent(Boolean usePhotoPicker, int limit) {
    Intent pickMultiVideoIntent;
    if (ImagePickerUtils.effectiveUsePhotoPicker(usePhotoPicker)) {
      pickMultiVideoIntent =
          new ActivityResultContracts.PickMultipleVisualMedia(limit)
              .createIntent(
                  activity,
                  new PickVisualMediaRequest.Builder()
                      .setMediaType(ActivityResultContracts.PickVisualMedia.VideoOnly.INSTANCE)
                      .build());
    } else {
      pickMultiVideoIntent = new Intent(Intent.ACTION_GET_CONTENT);
      pickMultiVideoIntent.setType("video/*");
      pickMultiVideoIntent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
    }
    activity.startActivityForResult(
        pickMultiVideoIntent, REQUEST_CODE_CHOOSE_MULTI_VIDEO_FROM_GALLERY);
  }

  public void takeImageWithCamera(
      @NonNull ImageSelectionOptions options,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    if (!setPendingOptionsAndResult(options, null, callback)) {
      finishWithAlreadyActiveError(callback);
      return;
    }

    if (needRequestCameraPermission()
        && !permissionManager.isPermissionGranted(Manifest.permission.CAMERA)) {
      permissionManager.askForPermission(
          Manifest.permission.CAMERA, REQUEST_CAMERA_IMAGE_PERMISSION);
      return;
    }
    launchTakeImageWithCameraIntent();
  }

  private boolean needRequestCameraPermission() {
    if (permissionManager == null) {
      return false;
    }
    return permissionManager.needRequestCameraPermission();
  }

  private void launchTakeImageWithCameraIntent() {
    Intent intent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
    if (cameraDevice == CameraDevice.FRONT) {
      useFrontCamera(intent);
    }

    File imageFile = createTemporaryWritableImageFile();
    pendingCameraMediaUri = Uri.parse("file:" + imageFile.getAbsolutePath());

    Uri imageUri = fileUriResolver.resolveFileProviderUriForFile(fileProviderName, imageFile);
    intent.putExtra(MediaStore.EXTRA_OUTPUT, imageUri);
    grantUriPermissions(intent, imageUri);

    try {
      activity.startActivityForResult(intent, REQUEST_CODE_TAKE_IMAGE_WITH_CAMERA);
    } catch (ActivityNotFoundException e) {
      try {
        // If we can't delete the file again here, there's not really anything we can do about it.
        // noinspection ResultOfMethodCallIgnored
        imageFile.delete();
      } catch (SecurityException exception) {
        exception.printStackTrace();
      }
      finishWithError("no_available_camera", "No cameras available for taking pictures.");
    }
  }

  private File createTemporaryWritableImageFile() {
    return createTemporaryWritableFile(".jpg");
  }

  private File createTemporaryWritableVideoFile() {
    return createTemporaryWritableFile(".mp4");
  }

  private File createTemporaryWritableFile(String suffix) {
    String filename = UUID.randomUUID().toString();
    File image;
    File externalFilesDirectory = activity.getCacheDir();

    try {
      externalFilesDirectory.mkdirs();
      image = File.createTempFile(filename, suffix, externalFilesDirectory);
    } catch (IOException e) {
      throw new RuntimeException(e);
    }

    return image;
  }

  @SuppressWarnings("QueryPermissionsNeeded")
  private void grantUriPermissions(Intent intent, Uri imageUri) {
    // Grant access to whichever activity handles the intent. Android used to add these flags to
    // capture intents itself, and stops doing so for apps that target Android 18:
    // https://developer.android.com/about/versions/18/features-and-changes#restrict-implicit-uri-grants
    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);

    PackageManager packageManager = activity.getPackageManager();
    List<ResolveInfo> compatibleActivities;
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      compatibleActivities =
          packageManager.queryIntentActivities(
              intent, PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY));
    } else {
      compatibleActivities = queryIntentActivitiesPreApi33(packageManager, intent);
    }

    for (ResolveInfo info : compatibleActivities) {
      activity.grantUriPermission(
          info.activityInfo.packageName,
          imageUri,
          Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
    }
  }

  @SuppressWarnings({"deprecation", "QueryPermissionsNeeded"})
  private static List<ResolveInfo> queryIntentActivitiesPreApi33(
      PackageManager packageManager, Intent intent) {
    try {
      return packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY);
    } catch (Exception e) {
      Log.e(
          "ImagePickerDelegate",
          "Fallback query for intent activities failed. Ensure the intent is properly "
              + "formatted and check if Android 11+ package visibility restrictions "
              + "require a specific <queries> declaration in your app's AndroidManifest.xml.",
          e);
      return Collections.emptyList();
    }
  }

  @Override
  public boolean onRequestPermissionsResult(
      int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
    boolean permissionGranted =
        grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED;

    switch (requestCode) {
      case REQUEST_CAMERA_IMAGE_PERMISSION:
        if (permissionGranted) {
          launchTakeImageWithCameraIntent();
        }
        break;
      case REQUEST_CAMERA_VIDEO_PERMISSION:
        if (permissionGranted) {
          launchTakeVideoWithCameraIntent();
        }
        break;
      default:
        return false;
    }

    if (!permissionGranted) {
      switch (requestCode) {
        case REQUEST_CAMERA_IMAGE_PERMISSION:
        case REQUEST_CAMERA_VIDEO_PERMISSION:
          finishWithError("camera_access_denied", "The user did not allow camera access.");
          break;
      }
    }

    return true;
  }

  @Override
  public boolean onActivityResult(
      final int requestCode, final int resultCode, final @Nullable Intent data) {
    Runnable handlerRunnable;

    switch (requestCode) {
      case REQUEST_CODE_CHOOSE_IMAGE_FROM_GALLERY:
        handlerRunnable = () -> handleChooseImageResult(resultCode, data);
        break;
      case REQUEST_CODE_CHOOSE_MULTI_IMAGE_FROM_GALLERY:
        handlerRunnable = () -> handleChooseMultiImageResult(resultCode, data);
        break;
      case REQUEST_CODE_CHOOSE_MULTI_VIDEO_FROM_GALLERY:
        handlerRunnable = () -> handleChooseMultiVideoResult(resultCode, data);
        break;
      case REQUEST_CODE_TAKE_IMAGE_WITH_CAMERA:
        handlerRunnable = () -> handleCaptureImageResult(resultCode);
        break;
      case REQUEST_CODE_CHOOSE_MEDIA_FROM_GALLERY:
        handlerRunnable = () -> handleChooseMediaResult(resultCode, data);
        break;
      case REQUEST_CODE_CHOOSE_VIDEO_FROM_GALLERY:
        handlerRunnable = () -> handleChooseVideoResult(resultCode, data);
        break;
      case REQUEST_CODE_TAKE_VIDEO_WITH_CAMERA:
        handlerRunnable = () -> handleCaptureVideoResult(resultCode);
        break;
      default:
        return false;
    }

    executor.execute(handlerRunnable);

    return true;
  }

  @Nullable
  private ArrayList<Uri> getUrisFromIntent(@NonNull Intent data) {
    ArrayList<Uri> paths = new ArrayList<>();

    Uri uri = data.getData();
    // On several pre-Android 13 devices using Android Photo Picker, the Uri from getData() could
    // be null.
    if (uri == null) {
      ClipData clipData = data.getClipData();

      // If data.getData() and data.getClipData() are both null, we are in an error state. By
      // convention we return null from here, and then finish with an error from the corresponding
      // handler.
      if (clipData == null) {
        return null;
      }

      for (int i = 0; i < data.getClipData().getItemCount(); i++) {
        uri = data.getClipData().getItemAt(i).getUri();
        // Same error state as above.
        if (uri == null) {
          return null;
        }

        paths.add(uri);
      }
    } else {
      paths.add(uri);
    }
    return paths;
  }

  @Nullable
  private String handleUri(@NonNull Uri uri, @Nullable PendingCallState callState) {
    if (callState == null) {
      return fileUtils.getPathFromUri(activity, uri);
    }

    final String mimeType = activity.getContentResolver().getType(uri);
    if (callState.imageOptions != null && (mimeType == null || !mimeType.startsWith("video/"))) {
      final ImageSelectionOptions imageSelectionOptions = callState.imageOptions;

      final Double maxWidth = imageSelectionOptions.getMaxWidth();
      final Double maxHeight = imageSelectionOptions.getMaxHeight();
      final long imageQuality = imageSelectionOptions.getQuality();
      boolean shouldScale = maxWidth != null || maxHeight != null || imageQuality < 100;
      if (shouldScale) {
        final String tempPath = fileUtils.getPathFromUri(activity, uri);
        if (tempPath == null) {
          return null;
        }

        return getResizedImagePath(tempPath, imageSelectionOptions);
      }
    }

    if (ContentResolver.SCHEME_CONTENT.equals(uri.getScheme())) {
      return uri.toString();
    }

    return fileUtils.getPathFromUri(activity, uri);
  }

  @Nullable
  private ArrayList<String> handleUris(@NonNull List<Uri> uris, @Nullable PendingCallState callState) {
    final ArrayList<String> paths = new ArrayList<>(uris.size());
    for (final Uri uri : uris) {
      final String path = handleUri(uri, callState);
      if (path == null) {
        return null;
      }

      paths.add(path);
    }

    return paths;
  }

  @Nullable
  PendingCallState getPendingCallState() {
    PendingCallState callState;
    synchronized (pendingCallStateLock) {
      callState = pendingCallState;
    }

    return callState;
  }

  private void handleChooseImageResult(int resultCode, Intent data) {
    if (resultCode == Activity.RESULT_OK && data != null) {
      List<Uri> uris = getUrisFromIntent(data);

      // If there's no valid Uri, return an error
      if (uris == null || uris.isEmpty()) {
        finishWithError("no_valid_image_uri", "Cannot find the selected image.");
      } else {
        final PendingCallState callState = getPendingCallState();

        final ArrayList<String> paths = handleUris(uris, callState);
        if (paths == null) {
          finishWithError("no_valid_image_uri", "Cannot find the selected image.");
        } else {
          finishWithListSuccess(paths);
        }
      }
    } else {
      // User cancelled choosing a picture.
      finishWithSuccess(null);
    }
  }

  private void handleChooseMultiVideoResult(int resultCode, Intent intent) {
    if (resultCode == Activity.RESULT_OK && intent != null) {
      ArrayList<Uri> uris = getUrisFromIntent(intent);

      // If there's no valid Uri, return an error
      if (uris == null || uris.isEmpty()) {
        finishWithError(
                "missing_valid_video_uri", "Cannot find at least one of the selected videos.");
      } else {
        final PendingCallState callState = getPendingCallState();

        final ArrayList<String> paths = handleUris(uris, callState);
        if (paths == null) {
          finishWithError(
                  "missing_valid_video_uri", "Cannot find at least one of the selected videos.");
        } else {
          finishWithListSuccess(paths);
        }
      }
    } else {
      // User cancelled choosing a video.
      finishWithSuccess(null);
    }
  }

  static public class MediaPath {
    public MediaPath(@NonNull String path, @Nullable String mimeType) {
      this.path = path;
      this.mimeType = mimeType;
    }

    @NonNull
    final String path;

    @Nullable
    final String mimeType;
  }

  private void handleChooseMediaResult(int resultCode, Intent intent) {
    if (resultCode == Activity.RESULT_OK && intent != null) {
      ArrayList<Uri> uris = getUrisFromIntent(intent);

      // If there's no valid Uri, return an error
      if (uris == null || uris.isEmpty()) {
        finishWithError("no_valid_media_uri", "Cannot find the selected media.");
      } else {
        final PendingCallState callState = getPendingCallState();

        final ArrayList<String> paths = handleUris(uris, callState);
        if (paths == null) {
          finishWithError("no_valid_media_uri", "Cannot find the selected media.");
        } else {
          finishWithListSuccess(paths);
        }
      }
    } else {
      // User cancelled choosing a picture.
      finishWithSuccess(null);
    }
  }

  private void handleChooseMultiImageResult(int resultCode, Intent intent) {
    if (resultCode == Activity.RESULT_OK && intent != null) {
      ArrayList<Uri> uris = getUrisFromIntent(intent);

      // If there's no valid Uri, return an error
      if (uris == null || uris.isEmpty()) {
        finishWithError(
                "missing_valid_image_uri", "Cannot find at least one of the selected images.");
      } else {
        final PendingCallState callState = getPendingCallState();

        final ArrayList<String> paths = handleUris(uris, callState);
        if (paths == null) {
          finishWithError(
                  "missing_valid_image_uri", "Cannot find at least one of the selected images.");
        } else {
          finishWithListSuccess(paths);
        }
      }
    } else {
      // User cancelled choosing a picture.
      finishWithSuccess(null);
    }
  }

  private void handleChooseVideoResult(int resultCode, Intent data) {
    if (resultCode == Activity.RESULT_OK && data != null) {
      ArrayList<Uri> uris = getUrisFromIntent(data);

      // If there's no valid Uri, return an error
      if (uris == null || uris.isEmpty()) {
        finishWithError("no_valid_video_uri", "Cannot find the selected video.");
      } else {
        final PendingCallState callState = getPendingCallState();

        final ArrayList<String> paths = handleUris(uris, callState);
        if (paths == null) {
          finishWithError("no_valid_video_uri", "Cannot find the selected video.");
        } else {
          finishWithListSuccess(paths);
        }
      }
    } else {
      // User cancelled choosing a video.
      finishWithSuccess(null);
    }
  }

  private void handleCaptureImageResult(int resultCode) {
    if (resultCode == Activity.RESULT_OK) {
      final Uri localPendingCameraMediaUri = pendingCameraMediaUri;

      fileUriResolver.getFullImagePath(
          localPendingCameraMediaUri != null
              ? localPendingCameraMediaUri
              : Uri.parse(cache.retrievePendingCameraMediaUriPath()),
              this::handleImageResult);
      return;
    }

    // User cancelled taking a picture.
    finishWithSuccess(null);
  }

  private void handleCaptureVideoResult(int resultCode) {
    if (resultCode == Activity.RESULT_OK) {
      final Uri localPendingCameraMediaUrl = pendingCameraMediaUri;
      fileUriResolver.getFullImagePath(
          localPendingCameraMediaUrl != null
              ? localPendingCameraMediaUrl
              : Uri.parse(cache.retrievePendingCameraMediaUriPath()),
          this::finishWithSuccess);
      return;
    }

    // User cancelled taking a picture.
    finishWithSuccess(null);
  }

  void handleImageResult(String path) {
    ImageSelectionOptions localImageOptions = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        localImageOptions = pendingCallState.imageOptions;
      }
    }

    if (localImageOptions != null) {
      String finalImagePath = getResizedImagePath(path, localImageOptions);
      // Delete original file if scaled.
      if (finalImagePath != null && !finalImagePath.equals(path)) {
        new File(path).delete();
      }
      finishWithSuccess(finalImagePath);
    } else {
      finishWithSuccess(path);
    }
  }

  private String getResizedImagePath(String path, @NonNull ImageSelectionOptions outputOptions) {
    return imageResizer.resizeImageIfNeeded(
        path,
        outputOptions.getMaxWidth(),
        outputOptions.getMaxHeight(),
        (int) outputOptions.getQuality());
  }

  private void handleMediaResult(@NonNull ArrayList<MediaPath> paths) {
    ImageSelectionOptions localImageOptions = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        localImageOptions = pendingCallState.imageOptions;
      }
    }

    ArrayList<String> finalPaths = new ArrayList<>();
    if (localImageOptions != null) {
      for (int i = 0; i < paths.size(); i++) {
        MediaPath path = paths.get(i);
        String finalPath = path.path;
        if (path.mimeType == null || !path.mimeType.startsWith("video/")) {
          finalPath = getResizedImagePath(path.path, localImageOptions);
        }
        finalPaths.add(finalPath);
      }
      finishWithListSuccess(finalPaths);
    } else {
      for (int i = 0; i < paths.size(); i++) {
        finalPaths.add(paths.get(i).path);
      }
      finishWithListSuccess(finalPaths);
    }
  }

  private boolean setPendingOptionsAndResult(
      @Nullable ImageSelectionOptions imageOptions,
      @Nullable VideoSelectionOptions videoOptions,
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        return false;
      }
      pendingCallState = new PendingCallState(imageOptions, videoOptions, callback);
    }

    // Clean up cache if a new image picker is launched.
    cache.clear();

    return true;
  }

  // Handles completion of selection with a single result.
  //
  // A null imagePath indicates that the image picker was cancelled without
  // selection.
  private void finishWithSuccess(@Nullable String imagePath) {
    ArrayList<String> pathList = new ArrayList<>();
    if (imagePath != null) {
      pathList.add(imagePath);
    }

    Function1<? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
        callback = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        callback = pendingCallState.callback;
      }
      pendingCallState = null;
    }

    if (callback == null) {
      // Only save data for later retrieval if something was actually selected.
      if (!pathList.isEmpty()) {
        cache.saveResult(pathList, null, null);
      }
    } else {
      ResultUtilsKt.completeWithValue(callback, pathList);
    }
  }

  private void finishWithListSuccess(@NonNull ArrayList<String> imagePaths) {
    Function1<? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
        callback = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        callback = pendingCallState.callback;
      }
      pendingCallState = null;
    }

    if (callback == null) {
      cache.saveResult(imagePaths, null, null);
    } else {
      ResultUtilsKt.completeWithValue(callback, imagePaths);
    }
  }

  private void finishWithAlreadyActiveError(
      @NonNull
          Function1<
                  ? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
              callback) {
    ResultUtilsKt.completeWithError(
        callback, new FlutterError("already_active", "Image picker is already active", null));
  }

  private void finishWithError(String errorCode, String errorMessage) {
    Function1<? super @NotNull Result<? extends @NotNull List<@NotNull String>>, @NotNull Unit>
        callback = null;
    synchronized (pendingCallStateLock) {
      if (pendingCallState != null) {
        callback = pendingCallState.callback;
      }
      pendingCallState = null;
    }

    if (callback == null) {
      cache.saveResult(null, errorCode, errorMessage);
    } else {
      ResultUtilsKt.completeWithError(callback, new FlutterError(errorCode, errorMessage, null));
    }
  }

  private void useFrontCamera(Intent intent) {
    intent.putExtra("android.intent.extras.CAMERA_FACING", CameraCharacteristics.LENS_FACING_FRONT);
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      intent.putExtra("android.intent.extra.USE_FRONT_CAMERA", true);
    }
  }
}
