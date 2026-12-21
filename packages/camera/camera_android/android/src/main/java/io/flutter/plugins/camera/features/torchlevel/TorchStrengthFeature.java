// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camera.features.torchlevel;

import android.annotation.SuppressLint;
import android.hardware.camera2.CaptureRequest;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import io.flutter.plugins.camera.CameraProperties;
import io.flutter.plugins.camera.SdkCapabilityChecker;
import io.flutter.plugins.camera.features.CameraFeature;
import io.flutter.plugins.camera.features.flash.FlashFeature;
import io.flutter.plugins.camera.features.flash.FlashMode;

/**
 * Controls the torch strength on the {@link android.hardware.camera2} API.
 *
 * <p>The value is a fraction of the maximum torch strength, greater than 0 and at most 1. It is
 * mapped to the integer {@link CaptureRequest#FLASH_STRENGTH_LEVEL} range of the camera device.
 *
 * <p>{@link CaptureRequest#FLASH_STRENGTH_LEVEL} also controls the strength of the single flash
 * used when taking pictures, so the torch strength is only sent while {@link FlashMode#torch} is
 * the active flash mode. In every other flash mode the default single flash strength is sent.
 */
public class TorchStrengthFeature extends CameraFeature<Double> {
  private static final int MINIMUM_LEVEL = 1;

  @NonNull private final FlashFeature flashFeature;
  private final int maximumLevel;
  @Nullable private final Integer singleStrengthDefaultLevel;
  private final boolean hasSupport;
  @NonNull private Double currentSetting;

  /**
   * Creates a new instance of the {@link TorchStrengthFeature}.
   *
   * @param cameraProperties Collection of characteristics for the current camera device.
   * @param flashFeature The flash feature of the same camera, used to know whether torch mode is
   *     active.
   */
  public TorchStrengthFeature(
      @NonNull CameraProperties cameraProperties, @NonNull FlashFeature flashFeature) {
    super(cameraProperties);
    this.flashFeature = flashFeature;

    if (!SdkCapabilityChecker.supportsTorchStrengthControl()) {
      maximumLevel = MINIMUM_LEVEL;
      singleStrengthDefaultLevel = null;
      hasSupport = false;
      currentSetting = 1.0;
      return;
    }

    final Integer maxLevel = cameraProperties.getTorchStrengthMaxLevel();
    maximumLevel = (maxLevel == null || maxLevel < MINIMUM_LEVEL) ? MINIMUM_LEVEL : maxLevel;
    hasSupport = maximumLevel > MINIMUM_LEVEL;
    singleStrengthDefaultLevel = cameraProperties.getSingleStrengthDefaultLevel();

    final Integer defaultLevel = cameraProperties.getTorchStrengthDefaultLevel();
    currentSetting =
        (defaultLevel == null || !hasSupport)
            ? 1.0
            : Math.min(1.0, Math.max(MINIMUM_LEVEL, defaultLevel) / (double) maximumLevel);
  }

  @NonNull
  @Override
  public String getDebugName() {
    return "TorchStrengthFeature";
  }

  @SuppressLint("KotlinPropertyAccess")
  @NonNull
  @Override
  public Double getValue() {
    return currentSetting;
  }

  /** Sets the torch strength as a fraction of the maximum strength, clamped to at most 1. */
  @Override
  public void setValue(@NonNull Double value) {
    currentSetting = Math.min(1.0, value);
  }

  @Override
  public boolean checkIsSupported() {
    return hasSupport;
  }

  @Override
  public void updateBuilder(@NonNull CaptureRequest.Builder requestBuilder) {
    if (!checkIsSupported()) {
      return;
    }
    if (flashFeature.getValue() == FlashMode.torch) {
      requestBuilder.set(CaptureRequest.FLASH_STRENGTH_LEVEL, getTorchStrengthLevel());
    } else if (singleStrengthDefaultLevel != null) {
      requestBuilder.set(CaptureRequest.FLASH_STRENGTH_LEVEL, singleStrengthDefaultLevel);
    }
  }

  /**
   * Gets the {@link CaptureRequest#FLASH_STRENGTH_LEVEL} that corresponds to the current setting.
   *
   * @return A level between 1 and the maximum torch strength level of the camera device.
   */
  public int getTorchStrengthLevel() {
    final int level = (int) Math.round(currentSetting * maximumLevel);
    return Math.max(MINIMUM_LEVEL, Math.min(level, maximumLevel));
  }
}
