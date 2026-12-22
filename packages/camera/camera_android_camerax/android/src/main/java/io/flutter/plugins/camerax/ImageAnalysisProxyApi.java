// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.camerax;

import android.hardware.camera2.CaptureRequest;
import android.util.Range;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.OptIn;
import androidx.camera.camera2.interop.Camera2Interop;
import androidx.camera.camera2.interop.ExperimentalCamera2Interop;
import androidx.camera.core.ImageAnalysis;
import androidx.camera.core.resolutionselector.ResolutionSelector;
import androidx.core.content.ContextCompat;
import java.util.Collections;
import java.util.Set;
import java.util.WeakHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ProxyApi implementation for {@link ImageAnalysis}. This class may handle instantiating native
 * object instances that are attached to a Dart instance or handle method calls on the associated
 * native class or an instance of that class.
 */
class ImageAnalysisProxyApi extends PigeonApiImageAnalysis {
  static final long CLEAR_FINALIZED_WEAK_REFERENCES_INTERVAL_FOR_IMAGE_ANALYSIS = 1000;

  private final Set<ImageAnalysis> activeImageAnalyses =
      Collections.newSetFromMap(new WeakHashMap<>());

  @Nullable private ExecutorService imageStreamExecutor;

  // Range<?> is defined as Range<Integer> in pigeon.
  @SuppressWarnings("unchecked")
  @OptIn(markerClass = ExperimentalCamera2Interop.class)
  @NonNull
  @Override
  public ImageAnalysis pigeon_defaultConstructor(
      @Nullable ResolutionSelector resolutionSelector,
      @Nullable Long targetRotation,
      @Nullable Range<?> targetFpsRange,
      @Nullable Long outputImageFormat) {
    final ImageAnalysis.Builder builder = new ImageAnalysis.Builder();
    if (resolutionSelector != null) {
      builder.setResolutionSelector(resolutionSelector);
    }
    if (targetRotation != null) {
      builder.setTargetRotation(targetRotation.intValue());
    }

    if (outputImageFormat != null) {
      builder.setOutputImageFormat(outputImageFormat.intValue());
    }

    if (targetFpsRange != null) {
      Camera2Interop.Extender<ImageAnalysis> extender = new Camera2Interop.Extender<>(builder);
      extender.setCaptureRequestOption(
          CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, (Range<Integer>) targetFpsRange);
    }

    return builder.build();
  }

  ImageAnalysisProxyApi(@NonNull ProxyApiRegistrar pigeonRegistrar) {
    super(pigeonRegistrar);
  }

  @NonNull
  @Override
  public ProxyApiRegistrar getPigeonRegistrar() {
    return (ProxyApiRegistrar) super.getPigeonRegistrar();
  }

  @Override
  public void setAnalyzer(ImageAnalysis pigeonInstance, @NonNull ImageAnalysis.Analyzer analyzer) {
    getPigeonRegistrar()
        .getInstanceManager()
        .setClearFinalizedWeakReferencesInterval(
            CLEAR_FINALIZED_WEAK_REFERENCES_INTERVAL_FOR_IMAGE_ANALYSIS);
    pigeonInstance.setAnalyzer(
        ContextCompat.getMainExecutor(getPigeonRegistrar().getContext()), analyzer);
  }

  private synchronized ExecutorService getImageStreamExecutor() {
    if (imageStreamExecutor == null || imageStreamExecutor.isShutdown()) {
      imageStreamExecutor =
          Executors.newSingleThreadExecutor(
              runnable -> {
                final Thread thread = new Thread(runnable, "CameraX-ImageStreamAnalyzer");
                thread.setDaemon(true);
                return thread;
              });
    }
    return imageStreamExecutor;
  }

  @Override
  public void setImageStreamAnalyzer(
      ImageAnalysis pigeonInstance,
      @NonNull ImageStreamAnalyzerProxyApi.ImageStreamAnalyzer analyzer) {
    activeImageAnalyses.add(pigeonInstance);
    pigeonInstance.setAnalyzer(getImageStreamExecutor(), analyzer);
  }

  @Override
  public void clearAnalyzer(ImageAnalysis pigeonInstance) {
    pigeonInstance.clearAnalyzer();
    activeImageAnalyses.remove(pigeonInstance);
    getPigeonRegistrar()
        .getInstanceManager()
        .setClearFinalizedWeakReferencesInterval(
            getPigeonRegistrar().getDefaultClearFinalizedWeakReferencesInterval());
  }

  synchronized void shutdownAllExecutors() {
    for (final ImageAnalysis imageAnalysis : activeImageAnalyses) {
      if (imageAnalysis != null) {
        imageAnalysis.clearAnalyzer();
      }
    }
    activeImageAnalyses.clear();
    if (imageStreamExecutor != null) {
      imageStreamExecutor.shutdown();
      imageStreamExecutor = null;
    }
  }

  @Override
  public void setTargetRotation(ImageAnalysis pigeonInstance, long rotation) {
    pigeonInstance.setTargetRotation((int) rotation);
  }

  @Nullable
  @Override
  public ResolutionSelector resolutionSelector(@NonNull ImageAnalysis pigeonInstance) {
    return pigeonInstance.getResolutionSelector();
  }
}
