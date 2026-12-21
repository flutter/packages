// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camerax;

import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import android.hardware.camera2.CaptureRequest;
import androidx.camera.camera2.interop.CaptureRequestOptions;
import java.util.Map;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
public class CaptureRequestOptionsFlashStrengthLevelTest {
  @SuppressWarnings("unchecked")
  @Config(minSdk = 35)
  @Test
  public void pigeon_defaultConstructor_convertsFlashStrengthLevelToInteger() {
    final CaptureRequestOptions.Builder mockBuilder = mock(CaptureRequestOptions.Builder.class);
    when(mockBuilder.build()).thenReturn(mock(CaptureRequestOptions.class));
    final PigeonApiCaptureRequestOptions api =
        new CaptureRequestOptionsProxyApi(new TestProxyApiRegistrar()) {
          @Override
          CaptureRequestOptions.Builder createBuilder() {
            return mockBuilder;
          }
        };

    // Pigeon sends a Dart int as a Long, while the key holds an Integer.
    api.pigeon_defaultConstructor(Map.of(CaptureRequest.FLASH_STRENGTH_LEVEL, 3L));

    verify(mockBuilder).setCaptureRequestOption(CaptureRequest.FLASH_STRENGTH_LEVEL, 3);
  }
}
