// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "video_player_plugin.h"

#include <flutter_windows.h>
#include <gtest/gtest.h>

namespace video_player_windows {
namespace {
constexpr wchar_t kDispatchWindowClass[] = L"FlutterVideoPlayerWindowsEvents";

bool IsDispatchClassRegistered() {
  WNDCLASSW window_class = {};
  return GetClassInfoW(GetModuleHandleW(nullptr), kDispatchWindowClass,
                       &window_class) != 0;
}

int CountDispatchWindowsOnCurrentThread() {
  int count = 0;
  HWND window = nullptr;
  while ((window = FindWindowExW(HWND_MESSAGE, window, kDispatchWindowClass,
                                 nullptr)) != nullptr) {
    if (GetWindowThreadProcessId(window, nullptr) == GetCurrentThreadId()) {
      ++count;
    }
  }
  return count;
}

TEST(VideoPlayerPlugin, ReleasesDispatchClassAfterLastWindow) {
  FlutterDesktopEngineProperties properties = {};
  properties.assets_path = L"";
  properties.icu_data_path = L"";
  auto engine = FlutterDesktopEngineCreate(&properties);
  ASSERT_NE(engine, nullptr);
  {
    flutter::PluginRegistrarWindows registrar(
        FlutterDesktopEngineGetPluginRegistrar(engine, "video_player_windows"));
    auto messenger = FlutterDesktopEngineGetMessenger(engine);
    for (int cycle = 0; cycle < 2; ++cycle) {
      {
        VideoPlayerPlugin first(&registrar, messenger);
        EXPECT_EQ(CountDispatchWindowsOnCurrentThread(), 1);
        {
          VideoPlayerPlugin second(&registrar, messenger);
          EXPECT_EQ(CountDispatchWindowsOnCurrentThread(), 2);
        }
        EXPECT_EQ(CountDispatchWindowsOnCurrentThread(), 1);
      }
      EXPECT_FALSE(IsDispatchClassRegistered());
    }
  }
  EXPECT_TRUE(FlutterDesktopEngineDestroy(engine));
}

}  // namespace
}  // namespace video_player_windows
