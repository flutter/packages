// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef PACKAGES_CAMERA_CAMERA_WINDOWS_WINDOWS_PHOTO_HANDLER_H_
#define PACKAGES_CAMERA_CAMERA_WINDOWS_WINDOWS_PHOTO_HANDLER_H_

#include <mfapi.h>
#include <mfcaptureengine.h>
#include <wrl/client.h>

#include <condition_variable>
#include <cstdint>
#include <memory>
#include <mutex>
#include <optional>
#include <string>

#include "capture_engine_listener.h"

namespace camera_windows {
using Microsoft::WRL::ComPtr;

// Various states that the photo handler can be in.
//
// When created, the handler is in |kNotStarted| state and transtions in
// sequential order through the states.
enum class PhotoState {
  kNotStarted,
  kIdle,
  kTakingPhoto,
};

// Handles photo sink initialization and tracks photo capture states.
class PhotoHandler {
 public:
  PhotoHandler() {}
  virtual ~PhotoHandler();

  // Prevent copying.
  PhotoHandler(PhotoHandler const&) = delete;
  PhotoHandler& operator=(PhotoHandler const&) = delete;

  // Initializes photo sink if not initialized and requests the capture engine
  // to take photo.
  //
  // Sets photo state to: kTakingPhoto.
  //
  // file_path:           A string that holds file path for photo capture.
  // capture_engine:      A pointer to capture engine instance.
  //                      Called to take the photo.
  // base_media_type:     A pointer to base media type used as a base
  //                      for the actual photo capture media type.
  // source_stream_index: The source stream to connect to the photo sink.
  // jpeg_quality:        Optional JPEG compression quality (1-100). When set,
  //                      captures an uncompressed RGB32 sample and encodes it
  //                      with WIC using the requested quality.
  HRESULT TakePhoto(const std::string& file_path,
                    IMFCaptureEngine* capture_engine,
                    IMFMediaType* base_media_type, DWORD source_stream_index,
                    std::optional<int> jpeg_quality = std::nullopt);

  // Finalizes the current photo capture, sets the photo handler state to kIdle,
  // and returns the encoding result (S_OK on success).
  HRESULT OnPhotoTaken();

  // Returns true if photo state is kIdle.
  bool IsInitialized() const {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    return photo_state_ == PhotoState::kIdle;
  }

  // Returns true if photo state is kTakingPhoto.
  bool IsTakingPhoto() const {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    return photo_state_ == PhotoState::kTakingPhoto;
  }

  // Returns the filesystem path of the captured photo.
  std::string GetPhotoPath() const {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    return file_path_;
  }

 private:
  class PhotoSampleCallback;

  enum class SinkMode {
    kUninitialized,
    kFile,
    kSampleCallback,
  };

  // Initializes or reconfigures photo sink for still photo capture.
  HRESULT InitPhotoSink(const std::string& file_path,
                        IMFCaptureEngine* capture_engine,
                        IMFMediaType* base_media_type,
                        DWORD source_stream_index,
                        std::optional<int> jpeg_quality);

  // Processes a captured RGB32 sample and writes it as a JPEG file via WIC.
  HRESULT HandleSample(IMFSample* sample);

  mutable std::mutex sample_mutex_;
  std::condition_variable sample_cv_;
  std::string file_path_;
  std::optional<int> jpeg_quality_;
  uint32_t frame_width_ = 0;
  uint32_t frame_height_ = 0;
  bool sample_received_ = false;
  bool encoding_in_progress_ = false;
  HRESULT sample_result_ = S_OK;
  PhotoState photo_state_ = PhotoState::kNotStarted;
  SinkMode sink_mode_ = SinkMode::kUninitialized;
  ComPtr<IMFCapturePhotoSink> photo_sink_;
  ComPtr<PhotoSampleCallback> sample_callback_;
};

}  // namespace camera_windows

#endif  // PACKAGES_CAMERA_CAMERA_WINDOWS_WINDOWS_PHOTO_HANDLER_H_
