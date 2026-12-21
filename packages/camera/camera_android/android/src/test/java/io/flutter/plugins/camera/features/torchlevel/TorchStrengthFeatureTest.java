// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camera.features.torchlevel;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import android.hardware.camera2.CaptureRequest;
import android.os.Build;
import io.flutter.plugins.camera.CameraProperties;
import io.flutter.plugins.camera.SdkCapabilityChecker;
import io.flutter.plugins.camera.features.flash.FlashFeature;
import io.flutter.plugins.camera.features.flash.FlashMode;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;

public class TorchStrengthFeatureTest {
  private CameraProperties mockCameraProperties;
  private FlashFeature mockFlashFeature;
  private CaptureRequest.Builder mockBuilder;

  @Before
  public void before() {
    mockCameraProperties = mock(CameraProperties.class);
    mockFlashFeature = mock(FlashFeature.class);
    mockBuilder = mock(CaptureRequest.Builder.class);
    when(mockFlashFeature.getValue()).thenReturn(FlashMode.torch);
    SdkCapabilityChecker.SDK_VERSION = Build.VERSION_CODES.VANILLA_ICE_CREAM;
  }

  @After
  public void after() {
    // Make sure we reset the SDK_VERSION field to it's original value.
    SdkCapabilityChecker.SDK_VERSION = 0;
  }

  private TorchStrengthFeature createFeature(Integer maxLevel, Integer defaultLevel) {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(maxLevel);
    when(mockCameraProperties.getTorchStrengthDefaultLevel()).thenReturn(defaultLevel);
    return new TorchStrengthFeature(mockCameraProperties, mockFlashFeature);
  }

  @Test
  public void getDebugName_shouldReturnTheNameOfTheFeature() {
    assertEquals("TorchStrengthFeature", createFeature(4, 2).getDebugName());
  }

  @Test
  public void checkIsSupported_isTrueWhenMaxLevelIsGreaterThanOne() {
    assertTrue(createFeature(4, 2).checkIsSupported());
  }

  @Test
  public void checkIsSupported_isFalseWhenMaxLevelIsMissingOrOne() {
    assertFalse(createFeature(null, null).checkIsSupported());
    assertFalse(createFeature(1, 1).checkIsSupported());
  }

  @Test
  public void checkIsSupported_isFalseBelowVanillaIceCream_withoutQueryingCharacteristics() {
    SdkCapabilityChecker.SDK_VERSION = Build.VERSION_CODES.UPSIDE_DOWN_CAKE;

    TorchStrengthFeature feature = createFeature(4, 2);

    assertFalse(feature.checkIsSupported());
    verify(mockCameraProperties, never()).getTorchStrengthMaxLevel();
    assertEquals(1.0, feature.getValue(), 0);
  }

  @Test
  public void getValue_defaultsToTheDefaultLevelAsAFractionOfTheMaxLevel() {
    assertEquals(0.5, createFeature(4, 2).getValue(), 0);
  }

  @Test
  public void getValue_defaultsToOneWhenTheDefaultLevelIsMissing() {
    assertEquals(1.0, createFeature(4, null).getValue(), 0);
  }

  @Test
  public void setValue_isClampedToOne() {
    TorchStrengthFeature feature = createFeature(4, 2);

    feature.setValue(0.25);
    assertEquals(0.25, feature.getValue(), 0);

    feature.setValue(3.0);
    assertEquals(1.0, feature.getValue(), 0);
  }

  @Test
  public void getTorchStrengthLevel_mapsTheFractionToTheLevelRange() {
    TorchStrengthFeature feature = createFeature(10, 5);

    feature.setValue(0.34);
    assertEquals(3, feature.getTorchStrengthLevel());

    feature.setValue(1.0);
    assertEquals(10, feature.getTorchStrengthLevel());

    feature.setValue(0.01);
    assertEquals(1, feature.getTorchStrengthLevel());
  }

  @Test
  public void updateBuilder_setsTheTorchStrengthLevelWhileTorchModeIsActive() {
    TorchStrengthFeature feature = createFeature(4, 2);
    feature.setValue(0.75);

    feature.updateBuilder(mockBuilder);

    verify(mockBuilder).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 3);
  }

  @Test
  public void updateBuilder_setsTheDefaultSingleStrengthLevelOutsideTorchMode() {
    when(mockFlashFeature.getValue()).thenReturn(FlashMode.always);
    when(mockCameraProperties.getSingleStrengthDefaultLevel()).thenReturn(7);
    TorchStrengthFeature feature = createFeature(4, 2);
    feature.setValue(0.75);

    feature.updateBuilder(mockBuilder);

    verify(mockBuilder).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 7);
  }

  @Test
  public void updateBuilder_doesNothingOutsideTorchModeWithoutADefaultSingleStrengthLevel() {
    when(mockFlashFeature.getValue()).thenReturn(FlashMode.off);
    when(mockCameraProperties.getSingleStrengthDefaultLevel()).thenReturn(null);
    TorchStrengthFeature feature = createFeature(4, 2);

    feature.updateBuilder(mockBuilder);

    verify(mockBuilder, never()).set(any(), any());
  }

  @Test
  public void updateBuilder_doesNothingWhenNotSupported() {
    TorchStrengthFeature feature = createFeature(1, 1);

    feature.updateBuilder(mockBuilder);

    verify(mockBuilder, never()).set(any(), any());
  }
}
