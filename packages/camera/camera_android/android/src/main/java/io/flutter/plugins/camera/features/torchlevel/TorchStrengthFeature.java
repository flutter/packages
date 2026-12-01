// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camera.features.torchlevel;

import android.annotation.SuppressLint;
import android.hardware.camera2.CaptureRequest;
import androidx.annotation.NonNull;
import io.flutter.plugins.camera.CameraProperties;
import io.flutter.plugins.camera.SdkCapabilityChecker;
import io.flutter.plugins.camera.features.CameraFeature;

/**
 * Controls the torch strength level on the {@link android.hardware.camera2} API.
 *
 * <p>The level only takes effect while {@link
 * io.flutter.plugins.camera.features.flash.FlashMode#torch} is the active flash mode: {@link
 * CaptureRequest#FLASH_STRENGTH_LEVEL} is ignored by the camera device unless {@link
 * CaptureRequest#FLASH_MODE} is set to {@link CaptureRequest#FLASH_MODE_TORCH}.
 */
public class TorchStrengthFeature extends CameraFeature<Double> {
  private static final double DEFAULT_LEVEL = 1.0;
  private final int maximumLevel;
  private final boolean hasSupport;
  @NonNull private Double currentSetting = DEFAULT_LEVEL;

  /**
   * Creates a new instance of the {@link TorchStrengthFeature}.
   *
   * @param cameraProperties Collection of characteristics for the current camera device.
   */
  public TorchStrengthFeature(@NonNull CameraProperties cameraProperties) {
    super(cameraProperties);

    if (!SdkCapabilityChecker.supportsTorchStrengthControl()) {
      maximumLevel = (int) DEFAULT_LEVEL;
      hasSupport = false;
      return;
    }

    final Integer strengthMaxLevel = cameraProperties.getTorchStrengthMaxLevel();
    maximumLevel =
        (strengthMaxLevel == null || strengthMaxLevel < 1) ? (int) DEFAULT_LEVEL : strengthMaxLevel;
    hasSupport = maximumLevel > (int) DEFAULT_LEVEL;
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

  @Override
  public void setValue(@NonNull Double value) {
    currentSetting = value;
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
    // FLASH_STRENGTH_LEVEL accepts an int in [1, FLASH_TORCH_STRENGTH_MAX_LEVEL] and only
    // takes effect while FLASH_MODE is set to FLASH_MODE_TORCH.
    final int level = Math.max(1, Math.min((int) Math.round(currentSetting), maximumLevel));
    requestBuilder.set(CaptureRequest.FLASH_STRENGTH_LEVEL, level);
  }

  /**
   * Gets the maximum supported torch strength level.
   *
   * @return The maximum torch strength level, or 1.0 when only the default strength is available.
   */
  public double getMaximumTorchLevel() {
    return maximumLevel;
  }
}
