// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "photo_handler.h"

#include <mfapi.h>
#include <mfcaptureengine.h>
#include <mferror.h>
#include <objbase.h>
#include <wincodec.h>
#include <windows.h>

#include <cassert>
#include <climits>

#include "capture_engine_listener.h"
#include "string_utils.h"

namespace camera_windows {

using Microsoft::WRL::ComPtr;

namespace {

// Initializes media type for direct JPEG file photo capture.
HRESULT BuildMediaTypeForPhotoCapture(IMFMediaType* src_media_type,
                                      IMFMediaType** photo_media_type,
                                      GUID image_format) {
  assert(src_media_type);
  ComPtr<IMFMediaType> new_media_type;

  HRESULT hr = MFCreateMediaType(&new_media_type);
  if (FAILED(hr)) {
    return hr;
  }

  // Clones everything from original media type.
  hr = src_media_type->CopyAllItems(new_media_type.Get());
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Image);
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetGUID(MF_MT_SUBTYPE, image_format);
  if (FAILED(hr)) {
    return hr;
  }

  new_media_type.CopyTo(photo_media_type);
  return hr;
}

// Initializes media type for uncompressed RGB32 photo sample capture.
HRESULT BuildMediaTypeForRgb32PhotoCapture(IMFMediaType* src_media_type,
                                           IMFMediaType** photo_media_type,
                                           uint32_t* width, uint32_t* height) {
  assert(src_media_type);
  assert(width);
  assert(height);

  uint32_t frame_width = 0;
  uint32_t frame_height = 0;
  HRESULT hr = MFGetAttributeSize(src_media_type, MF_MT_FRAME_SIZE,
                                  &frame_width, &frame_height);
  if (FAILED(hr) || frame_width == 0 || frame_height == 0) {
    return FAILED(hr) ? hr : MF_E_INVALIDMEDIATYPE;
  }

  const uint64_t stride64 = static_cast<uint64_t>(frame_width) * 4;
  const uint64_t sample_size64 = stride64 * frame_height;
  if (stride64 > INT32_MAX || sample_size64 > UINT32_MAX) {
    return MF_E_INVALIDMEDIATYPE;
  }

  ComPtr<IMFMediaType> new_media_type;
  hr = MFCreateMediaType(&new_media_type);
  if (FAILED(hr)) {
    return hr;
  }

  hr = src_media_type->CopyAllItems(new_media_type.Get());
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32);
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetUINT32(MF_MT_ALL_SAMPLES_INDEPENDENT, TRUE);
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetUINT32(MF_MT_FIXED_SIZE_SAMPLES, TRUE);
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetUINT32(MF_MT_COMPRESSED, FALSE);
  if (FAILED(hr)) {
    return hr;
  }

  // Clear optional compressed-stream attributes inherited via CopyAllItems.
  (void)new_media_type->DeleteItem(MF_MT_AVG_BITRATE);
  (void)new_media_type->DeleteItem(MF_MT_USER_DATA);

  hr = new_media_type->SetUINT32(MF_MT_DEFAULT_STRIDE,
                                 static_cast<UINT32>(stride64));
  if (FAILED(hr)) {
    return hr;
  }

  hr = new_media_type->SetUINT32(MF_MT_SAMPLE_SIZE,
                                 static_cast<UINT32>(sample_size64));
  if (FAILED(hr)) {
    return hr;
  }

  *width = frame_width;
  *height = frame_height;
  new_media_type.CopyTo(photo_media_type);
  return S_OK;
}

// Encodes a top-down 32bpp BGRX buffer to a JPEG file using WIC with the
// specified quality (1-100).
HRESULT EncodeRgb32ToJpegFile(const std::wstring& file_path, uint8_t* data,
                              uint32_t data_length, uint32_t width,
                              uint32_t height, int quality) {
  if (!data || width == 0 || height == 0 || quality < 1 || quality > 100) {
    return E_INVALIDARG;
  }

  const uint64_t expected_stride64 = static_cast<uint64_t>(width) * 4;
  const uint64_t expected_size64 = expected_stride64 * height;
  if (expected_size64 > UINT32_MAX || data_length < expected_size64) {
    return E_INVALIDARG;
  }
  const UINT stride = static_cast<UINT>(expected_stride64);
  const UINT buffer_size = static_cast<UINT>(expected_size64);

  HRESULT co_hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  const bool should_uninitialize_com = SUCCEEDED(co_hr);
  struct ComScopeExit {
    bool active;
    ~ComScopeExit() {
      if (active) {
        CoUninitialize();
      }
    }
  } com_guard{should_uninitialize_com};
  if (FAILED(co_hr) && co_hr != RPC_E_CHANGED_MODE) {
    return co_hr;
  }

  ComPtr<IWICImagingFactory> wic_factory;
  HRESULT hr =
      CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
                       IID_PPV_ARGS(&wic_factory));
  if (FAILED(hr)) {
    return hr;
  }

  struct IncompleteFileCleanup {
    const wchar_t* path;
    bool active;
    ~IncompleteFileCleanup() {
      if (active) {
        DeleteFileW(path);
      }
    }
  } file_cleanup{file_path.c_str(), false};

  ComPtr<IWICStream> stream;
  hr = wic_factory->CreateStream(&stream);
  if (FAILED(hr)) {
    return hr;
  }

  hr = stream->InitializeFromFilename(file_path.c_str(), GENERIC_WRITE);
  if (FAILED(hr)) {
    return hr;
  }
  file_cleanup.active = true;

  ComPtr<IWICBitmapEncoder> encoder;
  hr = wic_factory->CreateEncoder(GUID_ContainerFormatJpeg, nullptr, &encoder);
  if (FAILED(hr)) {
    return hr;
  }

  hr = encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache);
  if (FAILED(hr)) {
    return hr;
  }

  ComPtr<IWICBitmapFrameEncode> frame;
  ComPtr<IPropertyBag2> property_bag;
  hr = encoder->CreateNewFrame(&frame, &property_bag);
  if (FAILED(hr)) {
    return hr;
  }

  if (property_bag) {
    PROPBAG2 option = {};
    wchar_t option_name[] = L"ImageQuality";
    option.pstrName = option_name;
    VARIANT var_value;
    VariantInit(&var_value);
    var_value.vt = VT_R4;
    var_value.fltVal = static_cast<float>(quality) / 100.0f;
    hr = property_bag->Write(1, &option, &var_value);
    VariantClear(&var_value);
    if (FAILED(hr)) {
      return hr;
    }
  }

  hr = frame->Initialize(property_bag.Get());
  if (FAILED(hr)) {
    return hr;
  }

  hr = frame->SetSize(width, height);
  if (FAILED(hr)) {
    return hr;
  }

  WICPixelFormatGUID pixel_format = GUID_WICPixelFormat24bppBGR;
  hr = frame->SetPixelFormat(&pixel_format);
  if (FAILED(hr)) {
    return hr;
  }

  ComPtr<IWICBitmap> bitmap;
  hr = wic_factory->CreateBitmapFromMemory(
      width, height, GUID_WICPixelFormat32bppBGR, stride, buffer_size,
      static_cast<BYTE*>(data), &bitmap);
  if (FAILED(hr)) {
    return hr;
  }

  ComPtr<IWICBitmapSource> source_to_write = bitmap;
  if (!IsEqualGUID(pixel_format, GUID_WICPixelFormat32bppBGR)) {
    ComPtr<IWICFormatConverter> converter;
    hr = wic_factory->CreateFormatConverter(&converter);
    if (FAILED(hr)) {
      return hr;
    }
    hr = converter->Initialize(bitmap.Get(), pixel_format,
                               WICBitmapDitherTypeNone, nullptr, 0.0f,
                               WICBitmapPaletteTypeCustom);
    if (FAILED(hr)) {
      return hr;
    }
    source_to_write = converter;
  }

  hr = frame->WriteSource(source_to_write.Get(), nullptr);
  if (FAILED(hr)) {
    return hr;
  }

  hr = frame->Commit();
  if (FAILED(hr)) {
    return hr;
  }

  hr = encoder->Commit();
  if (SUCCEEDED(hr)) {
    file_cleanup.active = false;
  }
  return hr;
}

}  // namespace

// COM sample callback forwarding captured photo samples to PhotoHandler.
class PhotoHandler::PhotoSampleCallback
    : public IMFCaptureEngineOnSampleCallback {
 public:
  explicit PhotoSampleCallback(PhotoHandler* owner) : owner_(owner) {}

  PhotoSampleCallback(const PhotoSampleCallback&) = delete;
  PhotoSampleCallback& operator=(const PhotoSampleCallback&) = delete;

  void Detach() {
    const std::lock_guard<std::mutex> lock(owner_mutex_);
    owner_ = nullptr;
  }

  // IUnknown
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&ref_); }

  STDMETHODIMP_(ULONG) Release() override {
    LONG ref = InterlockedDecrement(&ref_);
    if (ref == 0) {
      delete this;
    }
    return ref;
  }

  STDMETHODIMP QueryInterface(const IID& riid, void** ppv) override {
    if (!ppv) {
      return E_POINTER;
    }
    *ppv = nullptr;
    if (riid == IID_IUnknown || riid == IID_IMFCaptureEngineOnSampleCallback) {
      *ppv = static_cast<IMFCaptureEngineOnSampleCallback*>(this);
      AddRef();
      return S_OK;
    }
    return E_NOINTERFACE;
  }

  // IMFCaptureEngineOnSampleCallback
  STDMETHODIMP OnSample(IMFSample* sample) override {
    const std::lock_guard<std::mutex> lock(owner_mutex_);
    if (owner_) {
      return owner_->HandleSample(sample);
    }
    return S_OK;
  }

 private:
  virtual ~PhotoSampleCallback() = default;

  std::mutex owner_mutex_;
  PhotoHandler* owner_ = nullptr;
  volatile ULONG ref_ = 0;
};

PhotoHandler::PhotoHandler() = default;

PhotoHandler::~PhotoHandler() {
  if (sample_callback_) {
    sample_callback_->Detach();
    sample_callback_ = nullptr;
  }
}

HRESULT PhotoHandler::InitPhotoSink(const std::string& file_path,
                                    IMFCaptureEngine* capture_engine,
                                    IMFMediaType* base_media_type,
                                    DWORD source_stream_index,
                                    std::optional<int> jpeg_quality) {
  assert(capture_engine);
  assert(base_media_type);

  HRESULT hr = S_OK;
  const SinkMode desired_mode =
      jpeg_quality.has_value() ? SinkMode::kSampleCallback : SinkMode::kFile;

  bool already_in_desired_mode = false;
  {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    already_in_desired_mode = photo_sink_ && sink_mode_ == desired_mode;
  }

  auto reset_sink = [this]() {
    photo_sink_ = nullptr;
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    sink_mode_ = SinkMode::kUninitialized;
  };

  if (already_in_desired_mode) {
    if (desired_mode == SinkMode::kFile) {
      // If photo sink already exists in file mode, only update output filename.
      hr = photo_sink_->SetOutputFileName(Utf16FromUtf8(file_path).c_str());

      if (FAILED(hr)) {
        reset_sink();
      }
    }
    return hr;
  }

  if (!photo_sink_) {
    ComPtr<IMFCaptureSink> capture_sink;

    // Get sink with photo type.
    hr = capture_engine->GetSink(MF_CAPTURE_ENGINE_SINK_TYPE_PHOTO,
                                 &capture_sink);
    if (FAILED(hr)) {
      return hr;
    }

    hr = capture_sink.As(&photo_sink_);
    if (FAILED(hr)) {
      photo_sink_ = nullptr;
      return hr;
    }
  }

  hr = photo_sink_->RemoveAllStreams();
  if (FAILED(hr)) {
    reset_sink();
    return hr;
  }

  ComPtr<IMFMediaType> photo_media_type;
  uint32_t width = 0;
  uint32_t height = 0;
  if (desired_mode == SinkMode::kSampleCallback) {
    hr = BuildMediaTypeForRgb32PhotoCapture(
        base_media_type, photo_media_type.GetAddressOf(), &width, &height);
  } else {
    hr = BuildMediaTypeForPhotoCapture(base_media_type,
                                       photo_media_type.GetAddressOf(),
                                       GUID_ContainerFormatJpeg);
  }
  if (FAILED(hr)) {
    reset_sink();
    return hr;
  }

  DWORD photo_sink_stream_index = 0;
  hr = photo_sink_->AddStream(source_stream_index, photo_media_type.Get(),
                              nullptr, &photo_sink_stream_index);
  if (FAILED(hr)) {
    reset_sink();
    return hr;
  }

  if (desired_mode == SinkMode::kSampleCallback) {
    if (!sample_callback_) {
      sample_callback_ = new PhotoSampleCallback(this);
    }
    hr = photo_sink_->SetSampleCallback(sample_callback_.Get());
  } else {
    hr = photo_sink_->SetOutputFileName(Utf16FromUtf8(file_path).c_str());
  }
  if (FAILED(hr)) {
    reset_sink();
    return hr;
  }

  {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    if (desired_mode == SinkMode::kSampleCallback) {
      frame_width_ = width;
      frame_height_ = height;
    }
    sink_mode_ = desired_mode;
  }
  return S_OK;
}

HRESULT PhotoHandler::TakePhoto(const std::string& file_path,
                                IMFCaptureEngine* capture_engine,
                                IMFMediaType* base_media_type,
                                DWORD source_stream_index,
                                std::optional<int> jpeg_quality) {
  assert(!file_path.empty());
  assert(capture_engine);
  assert(base_media_type);

  {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    file_path_ = file_path;
  }

  HRESULT hr = InitPhotoSink(file_path, capture_engine, base_media_type,
                             source_stream_index, jpeg_quality);
  if (FAILED(hr)) {
    return hr;
  }

  {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    jpeg_quality_ = jpeg_quality;
    sample_received_ = false;
    encoding_in_progress_ = false;
    sample_result_ = jpeg_quality.has_value() ? E_FAIL : S_OK;
    photo_state_ = PhotoState::kTakingPhoto;
  }

  hr = capture_engine->TakePhoto();
  if (FAILED(hr)) {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    photo_state_ = PhotoState::kIdle;
  }
  return hr;
}

HRESULT PhotoHandler::HandleSample(IMFSample* sample) {
  if (!sample) {
    return S_OK;
  }

  std::string file_path;
  int quality = 100;
  uint32_t width = 0;
  uint32_t height = 0;
  {
    const std::lock_guard<std::mutex> lock(sample_mutex_);
    if (photo_state_ != PhotoState::kTakingPhoto || sample_received_ ||
        !jpeg_quality_.has_value()) {
      return S_OK;
    }
    sample_received_ = true;
    encoding_in_progress_ = true;
    file_path = file_path_;
    quality = jpeg_quality_.value();
    width = frame_width_;
    height = frame_height_;
  }

  HRESULT hr = E_FAIL;
  struct EncodingGuard {
    PhotoHandler* handler;
    HRESULT* result;
    ~EncodingGuard() {
      {
        const std::lock_guard<std::mutex> lock(handler->sample_mutex_);
        handler->sample_result_ = *result;
        handler->encoding_in_progress_ = false;
      }
      handler->sample_cv_.notify_all();
    }
  } encoding_guard{this, &hr};

  ComPtr<IMFMediaBuffer> buffer;
  hr = sample->ConvertToContiguousBuffer(&buffer);
  if (SUCCEEDED(hr) && buffer) {
    DWORD max_length = 0;
    DWORD current_length = 0;
    uint8_t* data = nullptr;
    hr = buffer->Lock(&data, &max_length, &current_length);
    if (SUCCEEDED(hr)) {
      HRESULT encode_hr =
          EncodeRgb32ToJpegFile(Utf16FromUtf8(file_path), data, current_length,
                                width, height, quality);
      HRESULT unlock_hr = buffer->Unlock();
      hr = FAILED(encode_hr) ? encode_hr : unlock_hr;
    }
  } else if (SUCCEEDED(hr)) {
    hr = E_FAIL;
  }

  return S_OK;
}

HRESULT PhotoHandler::OnPhotoTaken() {
  std::unique_lock<std::mutex> lock(sample_mutex_);
  sample_cv_.wait(lock, [this]() { return !encoding_in_progress_; });
  assert(photo_state_ == PhotoState::kTakingPhoto);
  photo_state_ = PhotoState::kIdle;
  if (sink_mode_ == SinkMode::kSampleCallback) {
    return sample_received_ ? sample_result_ : E_FAIL;
  }
  return S_OK;
}

}  // namespace camera_windows
