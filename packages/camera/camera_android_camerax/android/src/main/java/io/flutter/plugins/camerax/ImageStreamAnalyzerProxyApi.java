// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camerax;

import android.graphics.ImageFormat;
import android.util.Log;
import androidx.annotation.NonNull;
import androidx.annotation.VisibleForTesting;
import androidx.camera.core.ImageAnalysis.Analyzer;
import androidx.camera.core.ImageProxy;
import androidx.camera.core.ImageProxy.PlaneProxy;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.Objects;
import java.util.concurrent.atomic.AtomicReference;

/**
 * ProxyApi implementation for {@link ImageStreamAnalyzer}. Extracts image plane bytes and closes
 * each {@link ImageProxy} on the analyzer's background executor before dispatching the frame data
 * to Dart on the main thread.
 */
public class ImageStreamAnalyzerProxyApi extends PigeonApiImageStreamAnalyzer {
  private static final String TAG = "ImageStreamAnalyzer";

  ImageStreamAnalyzerProxyApi(@NonNull ProxyApiRegistrar pigeonRegistrar) {
    super(pigeonRegistrar);
  }

  @NonNull
  @Override
  public ProxyApiRegistrar getPigeonRegistrar() {
    return (ProxyApiRegistrar) super.getPigeonRegistrar();
  }

  /**
   * Extracted frame payload ready to be forwarded to Dart without holding the {@link ImageProxy}.
   */
  @VisibleForTesting
  static final class FrameData {
    final long width;
    final long height;
    final long format;
    final List<byte[]> planeBuffers;
    final List<Long> planeRowStrides;
    final List<Long> planePixelStrides;

    FrameData(
        long width,
        long height,
        long format,
        @NonNull List<byte[]> planeBuffers,
        @NonNull List<Long> planeRowStrides,
        @NonNull List<Long> planePixelStrides) {
      this.width = width;
      this.height = height;
      this.format = format;
      this.planeBuffers = planeBuffers;
      this.planeRowStrides = planeRowStrides;
      this.planePixelStrides = planePixelStrides;
    }
  }

  /**
   * {@link Analyzer} implementation that copies frame bytes and closes the {@link ImageProxy}
   * immediately so CameraX is never blocked waiting on the Dart UI isolate.
   */
  public static class ImageStreamAnalyzer implements Analyzer {
    final ImageStreamAnalyzerProxyApi api;
    final boolean convertToNv21;
    final AtomicReference<FrameData> pendingFrame = new AtomicReference<>();

    public ImageStreamAnalyzer(@NonNull ImageStreamAnalyzerProxyApi api, boolean convertToNv21) {
      this.api = api;
      this.convertToNv21 = convertToNv21;
    }

    @Override
    public void analyze(@NonNull ImageProxy image) {
      final FrameData frameData;
      try {
        final int width = image.getWidth();
        final int height = image.getHeight();
        final long format;
        final List<byte[]> planeBuffers;
        final List<Long> planeRowStrides;
        final List<Long> planePixelStrides;

        if (convertToNv21) {
          final ByteBuffer nv21Buffer =
              ImageProxyUtils.planesToNV21(Arrays.asList(image.getPlanes()), width, height);
          final byte[] bytes;
          if (nv21Buffer.hasArray()
              && nv21Buffer.arrayOffset() == 0
              && nv21Buffer.remaining() == nv21Buffer.array().length) {
            bytes = nv21Buffer.array();
          } else {
            bytes = new byte[nv21Buffer.remaining()];
            nv21Buffer.get(bytes, 0, bytes.length);
          }

          format = ImageFormat.NV21;
          planeBuffers = Collections.singletonList(bytes);
          planeRowStrides = Collections.singletonList((long) width);
          planePixelStrides = Collections.singletonList(1L);
        } else {
          final PlaneProxy[] planes = image.getPlanes();
          planeBuffers = new ArrayList<>(planes.length);
          planeRowStrides = new ArrayList<>(planes.length);
          planePixelStrides = new ArrayList<>(planes.length);

          for (final PlaneProxy plane : planes) {
            final ByteBuffer buffer = plane.getBuffer();
            final byte[] bytes = new byte[buffer.remaining()];
            buffer.get(bytes, 0, bytes.length);

            planeBuffers.add(bytes);
            planeRowStrides.add((long) plane.getRowStride());
            planePixelStrides.add((long) plane.getPixelStride());
          }
          format = image.getFormat();
        }

        frameData =
            new FrameData(width, height, format, planeBuffers, planeRowStrides, planePixelStrides);
      } catch (IllegalStateException e) {
        Log.w(TAG, "Failed to extract image frame: " + e.getMessage());
        return;
      } finally {
        image.close();
      }

      // Overwrite any unconsumed frame so a busy UI isolate drops stale frames rather than
      // queuing large buffers.
      if (pendingFrame.getAndSet(frameData) == null) {
        scheduleDispatch();
      }
    }

    private boolean frameInFlight = false;

    private void scheduleDispatch() {
      api.getPigeonRegistrar()
          .runOnMainThread(
              new ProxyApiRegistrar.FlutterMethodRunnable() {
                @Override
                public void run() {
                  dispatchPendingFrame(this);
                }
              });
    }

    private void dispatchPendingFrame(
        @NonNull ProxyApiRegistrar.FlutterMethodRunnable errorHandler) {
      if (frameInFlight) {
        return;
      }
      final FrameData latest = pendingFrame.getAndSet(null);
      if (latest == null) {
        return;
      }
      frameInFlight = true;
      api.onFrame(
          ImageStreamAnalyzer.this,
          latest.width,
          latest.height,
          latest.format,
          latest.planeBuffers,
          latest.planeRowStrides,
          latest.planePixelStrides,
          ResultCompat.asCompatCallback(
              result -> {
                frameInFlight = false;
                if (result.isFailure()) {
                  pendingFrame.set(null);
                  errorHandler.onFailure(
                      "ImageStreamAnalyzer.onFrame",
                      Objects.requireNonNull(result.exceptionOrNull()));
                  return null;
                }
                dispatchPendingFrame(errorHandler);
                return null;
              }));
    }
  }

  @NonNull
  @Override
  public ImageStreamAnalyzer pigeon_defaultConstructor(boolean convertToNv21) {
    return new ImageStreamAnalyzer(this, convertToNv21);
  }
}
