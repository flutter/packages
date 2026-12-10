// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camerax;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import android.graphics.ImageFormat;
import androidx.camera.core.ImageProxy;
import androidx.camera.core.ImageProxy.PlaneProxy;
import java.nio.ByteBuffer;
import java.util.Collections;
import kotlin.Result;
import kotlin.Unit;
import kotlin.jvm.functions.Function1;
import org.junit.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;

public class ImageStreamAnalyzerTest {
  @Test
  public void pigeon_defaultConstructor_createsImageStreamAnalyzerInstance() {
    final PigeonApiImageStreamAnalyzer api =
        new TestProxyApiRegistrar().getPigeonApiImageStreamAnalyzer();

    assertTrue(
        api.pigeon_defaultConstructor(false)
            instanceof ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer);
  }

  @Test
  public void analyze_extractsPlanesClosesImageAndForwardsFrame() {
    final ImageStreamAnalyzerProxyApi mockApi = mock(ImageStreamAnalyzerProxyApi.class);
    when(mockApi.getPigeonRegistrar()).thenReturn(new TestProxyApiRegistrar());

    final ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer instance =
        new ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer(mockApi, false);

    final ImageProxy mockImage = mock(ImageProxy.class);
    final PlaneProxy mockPlane = mock(PlaneProxy.class);
    final byte[] rawBytes = new byte[] {1, 2, 3, 4};
    when(mockImage.getWidth()).thenReturn(200);
    when(mockImage.getHeight()).thenReturn(100);
    when(mockImage.getFormat()).thenReturn(ImageFormat.YUV_420_888);
    when(mockImage.getPlanes()).thenReturn(new PlaneProxy[] {mockPlane});
    when(mockPlane.getBuffer()).thenReturn(ByteBuffer.wrap(rawBytes));
    when(mockPlane.getRowStride()).thenReturn(200);
    when(mockPlane.getPixelStride()).thenReturn(1);

    instance.analyze(mockImage);

    verify(mockImage).close();

    @SuppressWarnings("unchecked")
    final ArgumentCaptor<java.util.List<byte[]>> buffersCaptor =
        ArgumentCaptor.forClass(java.util.List.class);
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(200L),
            eq(100L),
            eq((long) ImageFormat.YUV_420_888),
            buffersCaptor.capture(),
            eq(Collections.singletonList(200L)),
            eq(Collections.singletonList(1L)),
            any());
    assertEquals(1, buffersCaptor.getValue().size());
    assertArrayEquals(rawBytes, buffersCaptor.getValue().get(0));
  }

  @Test
  public void analyze_convertsToNv21ClosesImageAndForwardsFrame() {
    final ImageStreamAnalyzerProxyApi mockApi = mock(ImageStreamAnalyzerProxyApi.class);
    when(mockApi.getPigeonRegistrar()).thenReturn(new TestProxyApiRegistrar());

    final ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer instance =
        new ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer(mockApi, true);

    final ImageProxy mockImage = mock(ImageProxy.class);
    final PlaneProxy mockPlane = mock(PlaneProxy.class);
    final PlaneProxy[] planes = new PlaneProxy[] {mockPlane, mockPlane, mockPlane};
    final byte[] nv21Bytes = new byte[] {9, 8, 7};

    when(mockImage.getWidth()).thenReturn(4);
    when(mockImage.getHeight()).thenReturn(2);
    when(mockImage.getPlanes()).thenReturn(planes);

    try (MockedStatic<ImageProxyUtils> mockedUtils = mockStatic(ImageProxyUtils.class)) {
      mockedUtils
          .when(() -> ImageProxyUtils.planesToNV21(any(), eq(4), eq(2)))
          .thenReturn(ByteBuffer.wrap(nv21Bytes));

      instance.analyze(mockImage);
    }

    verify(mockImage).close();

    @SuppressWarnings("unchecked")
    final ArgumentCaptor<java.util.List<byte[]>> buffersCaptor =
        ArgumentCaptor.forClass(java.util.List.class);
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(4L),
            eq(2L),
            eq((long) ImageFormat.NV21),
            buffersCaptor.capture(),
            eq(Collections.singletonList(4L)),
            eq(Collections.singletonList(1L)),
            any());
    assertEquals(1, buffersCaptor.getValue().size());
    assertArrayEquals(nv21Bytes, buffersCaptor.getValue().get(0));
  }

  @Test
  public void analyze_closesImageWhenBufferIsInaccessible() {
    final ImageStreamAnalyzerProxyApi mockApi = mock(ImageStreamAnalyzerProxyApi.class);
    when(mockApi.getPigeonRegistrar()).thenReturn(new TestProxyApiRegistrar());

    final ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer instance =
        new ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer(mockApi, false);

    final ImageProxy mockImage = mock(ImageProxy.class);
    when(mockImage.getPlanes()).thenThrow(new IllegalStateException("buffer closed"));

    instance.analyze(mockImage);

    verify(mockImage).close();
    verify(mockApi, never())
        .onFrame(any(), anyLong(), anyLong(), anyLong(), any(), any(), any(), any());
  }

  @Test
  public void analyze_dropsStaleFramesWhileFrameIsInFlightAndDispatchesLatestOnCompletion() {
    final ImageStreamAnalyzerProxyApi mockApi = mock(ImageStreamAnalyzerProxyApi.class);
    when(mockApi.getPigeonRegistrar()).thenReturn(new TestProxyApiRegistrar());

    final ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer instance =
        new ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer(mockApi, false);

    final ImageProxy frame1 = createMockYuvFrame(100, 50, new byte[] {1});
    final ImageProxy frame2 = createMockYuvFrame(200, 100, new byte[] {2});
    final ImageProxy frame3 = createMockYuvFrame(300, 150, new byte[] {3});

    // First frame is dispatched immediately and becomes in-flight.
    instance.analyze(frame1);
    verify(frame1).close();

    @SuppressWarnings("unchecked")
    final ArgumentCaptor<Function1<? super Result<Unit>, Unit>> callbackCaptor =
        ArgumentCaptor.forClass(Function1.class);
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(100L),
            eq(50L),
            eq((long) ImageFormat.YUV_420_888),
            any(),
            any(),
            any(),
            callbackCaptor.capture());

    // Subsequent frames arriving while frame1 is still in-flight close their ImageProxy immediately
    // and overwrite pendingFrame without queuing additional onFrame calls.
    instance.analyze(frame2);
    instance.analyze(frame3);
    verify(frame2).close();
    verify(frame3).close();
    verify(mockApi, never())
        .onFrame(eq(instance), eq(200L), anyLong(), anyLong(), any(), any(), any(), any());
    verify(mockApi, never())
        .onFrame(eq(instance), eq(300L), anyLong(), anyLong(), any(), any(), any(), any());

    // Completing frame1 immediately dispatches only the latest pending frame (frame3).
    ResultCompat.success(Unit.INSTANCE, callbackCaptor.getValue());
    verify(mockApi, never())
        .onFrame(eq(instance), eq(200L), anyLong(), anyLong(), any(), any(), any(), any());
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(300L),
            eq(150L),
            eq((long) ImageFormat.YUV_420_888),
            any(),
            any(),
            any(),
            any());
  }

  @Test
  public void analyze_recoversAfterOnFrameFailure() {
    final ImageStreamAnalyzerProxyApi mockApi = mock(ImageStreamAnalyzerProxyApi.class);
    when(mockApi.getPigeonRegistrar()).thenReturn(new TestProxyApiRegistrar());

    final ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer instance =
        new ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer(mockApi, false);

    final ImageProxy frame1 = createMockYuvFrame(100, 50, new byte[] {1});
    final ImageProxy frame2 = createMockYuvFrame(200, 100, new byte[] {2});
    final ImageProxy frame3 = createMockYuvFrame(300, 150, new byte[] {3});

    instance.analyze(frame1);

    @SuppressWarnings("unchecked")
    final ArgumentCaptor<Function1<? super Result<Unit>, Unit>> callbackCaptor =
        ArgumentCaptor.forClass(Function1.class);
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(100L),
            eq(50L),
            eq((long) ImageFormat.YUV_420_888),
            any(),
            any(),
            any(),
            callbackCaptor.capture());

    // Queue a pending frame while frame1 is in-flight, then fail frame1.
    instance.analyze(frame2);
    ResultCompat.failure(new RuntimeException("transient failure"), callbackCaptor.getValue());

    // A subsequent frame must still schedule dispatch and resume streaming.
    instance.analyze(frame3);
    verify(mockApi)
        .onFrame(
            eq(instance),
            eq(300L),
            eq(150L),
            eq((long) ImageFormat.YUV_420_888),
            any(),
            any(),
            any(),
            any());
  }

  private static ImageProxy createMockYuvFrame(int width, int height, byte[] bytes) {
    final ImageProxy mockImage = mock(ImageProxy.class);
    final PlaneProxy mockPlane = mock(PlaneProxy.class);
    when(mockImage.getWidth()).thenReturn(width);
    when(mockImage.getHeight()).thenReturn(height);
    when(mockImage.getFormat()).thenReturn(ImageFormat.YUV_420_888);
    when(mockImage.getPlanes()).thenReturn(new PlaneProxy[] {mockPlane});
    when(mockPlane.getBuffer()).thenReturn(ByteBuffer.wrap(bytes));
    when(mockPlane.getRowStride()).thenReturn(width);
    when(mockPlane.getPixelStride()).thenReturn(1);
    return mockImage;
  }
}
