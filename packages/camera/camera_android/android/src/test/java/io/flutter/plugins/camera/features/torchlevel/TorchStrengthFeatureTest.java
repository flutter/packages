// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camera.features.torchlevel;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import android.hardware.camera2.CaptureRequest;
import android.os.Build;
import io.flutter.plugins.camera.CameraProperties;
import io.flutter.plugins.camera.SdkCapabilityChecker;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;

public class TorchStrengthFeatureTest {
  private CameraProperties mockCameraProperties;

  @Before
  public void before() {
    mockCameraProperties = mock(CameraProperties.class);
    SdkCapabilityChecker.SDK_VERSION = Build.VERSION_CODES.CUR_DEVELOPMENT;
  }

  @After
  public void after() {
    // Make sure we reset the SDK_VERSION field to it's original value.
    SdkCapabilityChecker.SDK_VERSION = 0;
  }

  @Test
  public void ctor_whenParametersAreValid() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    final TorchStrengthFeature torchStrengthFeature =
        new TorchStrengthFeature(mockCameraProperties);

    verify(mockCameraProperties, times(1)).getTorchStrengthMaxLevel();
    assertNotNull(torchStrengthFeature);
    assertTrue(torchStrengthFeature.checkIsSupported());
    assertEquals(4.0, torchStrengthFeature.getMaximumTorchLevel(), 0);
  }

  @Test
  public void ctor_whenStrengthMaxLevelIsNull() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(null);

    final TorchStrengthFeature torchStrengthFeature =
        new TorchStrengthFeature(mockCameraProperties);

    verify(mockCameraProperties, times(1)).getTorchStrengthMaxLevel();
    assertNotNull(torchStrengthFeature);
    assertFalse(torchStrengthFeature.checkIsSupported());
    assertEquals(1.0, torchStrengthFeature.getMaximumTorchLevel(), 0);
  }

  @Test
  public void ctor_whenStrengthMaxLevelIsNotGreaterThanDefault() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(1);

    final TorchStrengthFeature torchStrengthFeature =
        new TorchStrengthFeature(mockCameraProperties);

    verify(mockCameraProperties, times(1)).getTorchStrengthMaxLevel();
    assertNotNull(torchStrengthFeature);
    assertFalse(torchStrengthFeature.checkIsSupported());
    assertEquals(1.0, torchStrengthFeature.getMaximumTorchLevel(), 0);
  }

  @Test
  public void ctor_whenSdkVersionIsBelowVanillaIceCream_doesNotQueryCharacteristic() {
    SdkCapabilityChecker.SDK_VERSION = Build.VERSION_CODES.S;
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    final TorchStrengthFeature torchStrengthFeature =
        new TorchStrengthFeature(mockCameraProperties);

    verify(mockCameraProperties, never()).getTorchStrengthMaxLevel();
    assertNotNull(torchStrengthFeature);
    assertFalse(torchStrengthFeature.checkIsSupported());
    assertEquals(1.0, torchStrengthFeature.getMaximumTorchLevel(), 0);
  }

  @Test
  public void getDebugName_shouldReturnTheNameOfTheFeature() {
    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);

    assertEquals("TorchStrengthFeature", torchStrengthFeature.getDebugName());
  }

  @Test
  public void getValue_shouldReturnDefaultIfNotSet() {
    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);

    assertEquals(1.0, torchStrengthFeature.getValue(), 0);
  }

  @Test
  public void getValue_shouldEchoSetValue() {
    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);

    torchStrengthFeature.setValue(2.3);

    assertEquals(2.3, torchStrengthFeature.getValue(), 0);
  }

  @Test
  public void updateBuilder_shouldNotSetTorchStrengthWhenCheckIsSupportedIsFalse() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(1);

    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);
    torchStrengthFeature.setValue(1.0);
    CaptureRequest.Builder mockBuilder = mock(CaptureRequest.Builder.class);

    torchStrengthFeature.updateBuilder(mockBuilder);

    verify(mockBuilder, never()).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 1);
  }

  @Test
  public void updateBuilder_shouldSetTorchStrengthWhenCheckIsSupportedIsTrue() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);
    torchStrengthFeature.setValue(2.0);
    CaptureRequest.Builder mockBuilder = mock(CaptureRequest.Builder.class);

    torchStrengthFeature.updateBuilder(mockBuilder);

    verify(mockBuilder, times(1)).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 2);
  }

  @Test
  public void updateBuilder_shouldClampTorchStrengthToMaximumLevel() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);
    torchStrengthFeature.setValue(10.0);
    CaptureRequest.Builder mockBuilder = mock(CaptureRequest.Builder.class);

    torchStrengthFeature.updateBuilder(mockBuilder);

    verify(mockBuilder, times(1)).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 4);
  }

  @Test
  public void updateBuilder_shouldClampTorchStrengthToMinimumLevel() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);
    torchStrengthFeature.setValue(0.2);
    CaptureRequest.Builder mockBuilder = mock(CaptureRequest.Builder.class);

    torchStrengthFeature.updateBuilder(mockBuilder);

    verify(mockBuilder, times(1)).set(CaptureRequest.FLASH_STRENGTH_LEVEL, 1);
  }

  @Test
  public void getMaximumTorchLevel() {
    when(mockCameraProperties.getTorchStrengthMaxLevel()).thenReturn(4);

    TorchStrengthFeature torchStrengthFeature = new TorchStrengthFeature(mockCameraProperties);

    assertEquals(4.0, torchStrengthFeature.getMaximumTorchLevel(), 0);
  }
}
