// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include <atomic>
#include <chrono>
#include <cstdlib>
#include <future>
#include <stdexcept>
#include <thread>

#include "messages.ffi.h"
#include "messages.h"
#include "sync_messages.ffi.h"
#include "sync_messages.h"

#define ABI(name) pigeon_test_x5f_plugin_cpp_x5f_test_messages_x2e_h_##name
#define SYNC_ABI(name) \
  pigeon_test_x5f_plugin_cpp_x5f_sync_x5f_test_sync_x5f_messages_x2e_h_##name
#define CHECK(condition)            \
  do {                              \
    if (!(condition)) std::abort(); \
  } while (false)

namespace {
int64_t request_id;
const int32_t* queued_data;
void Mixed(int64_t, int64_t, const uint8_t*, size_t, uint8_t, const uint8_t*,
           size_t, const uint8_t*, size_t) {
  std::abort();
}
void Delayed(int64_t id, int64_t value) {
  request_id = id;
  CHECK(value == 42);
}
void NoArguments(int64_t) { std::abort(); }
void Int32(int64_t id, const int32_t* data, size_t length, uint8_t is_null) {
  request_id = id;
  queued_data = data;
  CHECK(length == 2 && !is_null);
}
void Enum(int64_t, int64_t, uint8_t) { std::abort(); }

class SyncImplementation : public cpp_sync_test::CppTestApi {
 public:
  std::function<int64_t(int64_t)> action;
  cpp_sync_test::ErrorOr<int64_t> Add(int64_t value) override {
    return action(value);
  }
};

void TestUnregisterWaits() {
  using namespace std::chrono_literals;
  std::promise<void> entered;
  std::promise<void> release;
  auto ready = entered.get_future();
  auto proceed = release.get_future();
  SyncImplementation api;
  api.action = [&](int64_t value) {
    if (value == 42) {
      entered.set_value();
      proceed.wait();
    }
    return value;
  };
  const uint8_t name[] = "blocking";
  const auto registration =
      cpp_sync_test::RegisterCppTestApiFfi(&api, "blocking");
  void* handle = SYNC_ABI(10_CppTestApi_get)(name, sizeof(name) - 1);
  CHECK(handle != nullptr);
  auto call = std::async(std::launch::async, [&] {
    return SYNC_ABI(10_CppTestApi_3_add)(handle, 42);
  });
  CHECK(ready.wait_for(5s) == std::future_status::ready);
  auto removal = std::async(std::launch::async, [&] {
    cpp_sync_test::UnregisterCppTestApiFfi(registration);
  });
  // Observe the closed gate through the ABI before checking that unregister
  // is still waiting for the first call. No test-only runtime hooks are needed.
  const auto deadline = std::chrono::steady_clock::now() + 5s;
  while (true) {
    auto* probe = SYNC_ABI(10_CppTestApi_3_add)(handle, 0);
    CHECK(probe != nullptr);
    const bool closed = probe->is_error != 0;
    SYNC_ABI(free_result)(probe);
    if (closed) break;
    CHECK(std::chrono::steady_clock::now() < deadline);
    std::this_thread::yield();
  }
  CHECK(removal.wait_for(20ms) == std::future_status::timeout);
  release.set_value();
  auto* result = call.get();
  CHECK(result && !result->is_error && result->integer == 42);
  SYNC_ABI(free_result)(result);
  removal.get();
  SYNC_ABI(10_CppTestApi_release)(handle);
}

void TestReentrantUnregister() {
  SyncImplementation api;
  const auto registration =
      cpp_sync_test::RegisterCppTestApiFfi(&api, "reentrant");
  api.action = [&](int64_t value) {
    cpp_sync_test::UnregisterCppTestApiFfi(registration);
    return value;
  };
  const uint8_t name[] = "reentrant";
  void* handle = SYNC_ABI(10_CppTestApi_get)(name, sizeof(name) - 1);
  CHECK(handle != nullptr);
  auto* result = SYNC_ABI(10_CppTestApi_3_add)(handle, 1);
  CHECK(result && result->is_error);
  SYNC_ABI(free_result)(result);
  // A rejected self-unregister must leave the registration usable.
  api.action = [](int64_t value) { return value; };
  result = SYNC_ABI(10_CppTestApi_3_add)(handle, 2);
  CHECK(result && !result->is_error && result->integer == 2);
  SYNC_ABI(free_result)(result);
  cpp_sync_test::UnregisterCppTestApiFfi(registration);
  SYNC_ABI(10_CppTestApi_release)(handle);
}

class RaceImplementation : public cpp_test::CppRaceApi {
 public:
  std::function<void(cpp_test::ErrorOr<int64_t>)> reply;
  void Echo(int64_t value,
            std::function<void(cpp_test::ErrorOr<int64_t>)> callback) override {
    reply = std::move(callback);
  }
};

std::atomic<int> replies{0};
void Reply(int64_t id, PigeonCppResult* result) {
  CHECK(id == 7 && result != nullptr);
  CHECK(result->is_error || result->integer == 42);
  ++replies;
  ABI(free_result)(result);
}

void TestCompletionRacesCancellation() {
  for (int iteration = 0; iteration < 32; ++iteration) {
    RaceImplementation api;
    const auto registration = cpp_test::RegisterCppRaceApiFfi(&api, "race");
    const uint8_t name[] = "race";
    void* handle = ABI(10_CppRaceApi_get)(name, sizeof(name) - 1);
    CHECK(handle != nullptr);
    replies = 0;
    ABI(10_CppRaceApi_4_echo)(handle, 42, 7, Reply);
    std::promise<void> start;
    const auto ready = start.get_future().share();
    std::thread completion([&] {
      ready.wait();
      api.reply(42);
    });
    std::thread cancellation([&] {
      ready.wait();
      cpp_test::UnregisterCppRaceApiFfi(registration);
    });
    start.set_value();
    completion.join();
    cancellation.join();
    api.reply(42);  // A late duplicate must not reach the callback either.
    CHECK(replies == 1);
    ABI(10_CppRaceApi_release)(handle);
  }
}
}  // namespace

int main() {
  TestUnregisterWaits();
  TestReentrantUnregister();
  TestCompletionRacesCancellation();
  const uint8_t name[] = "native-test";
  const ABI(Callbacks_13_CppFlutterApi)
      callbacks = {Mixed, Delayed, NoArguments, NoArguments, Int32, Enum};
  void* registration =
      ABI(13_CppFlutterApi_register)(name, sizeof(name) - 1, &callbacks);
  CHECK(registration != nullptr);
  CHECK(ABI(13_CppFlutterApi_register)(name, sizeof(name) - 1, &callbacks) ==
        nullptr);
  auto api =
      cpp_test::CppFlutterApi::GetInstanceForNativeInterop("native-test");
  CHECK(api != nullptr);

  int successes = 0;
  int errors = 0;
  std::thread worker([&] {
    api->Delayed(
        42,
        [&](int64_t result) {
          CHECK(result == 43);
          ++successes;
        },
        [&](const cpp_test::FlutterError&) { ++errors; });
  });
  worker.join();
  ABI(13_CppFlutterApi_acknowledge)(registration, request_id);
  PigeonCppResult result{};
  result.integer = 43;
  ABI(13_CppFlutterApi_complete)(registration, request_id, &result);
  ABI(13_CppFlutterApi_complete)(registration, request_id, &result);
  CHECK(successes == 1 && errors == 0);

  // The original C++ arguments go out of scope before Dart receives them.
  {
    std::vector<int32_t> values{10, 20};
    api->EchoInt32(
        &values, [](const std::vector<int32_t>*) { std::abort(); },
        [&](const cpp_test::FlutterError&) { ++errors; });
  }
  CHECK(queued_data[0] == 10 && queued_data[1] == 20);
  CHECK(ABI(13_CppFlutterApi_unregister)(registration) == 1);
  CHECK(errors == 1);
  CHECK(queued_data[0] == 10 && queued_data[1] == 20);
  ABI(13_CppFlutterApi_acknowledge)(registration, request_id);
  ABI(13_CppFlutterApi_complete)(registration, request_id, &result);
  ABI(13_CppFlutterApi_release)(registration);
  CHECK(errors == 1);
  CHECK(cpp_test::CppFlutterApi::GetInstanceForNativeInterop("native-test") ==
        nullptr);

  // A retained C++ facade cannot post through the closed callback pointer.
  // A throwing user error callback must still run exactly once.
  try {
    api->Delayed(
        42, [](int64_t) { std::abort(); },
        [&](const cpp_test::FlutterError&) {
          ++errors;
          throw std::runtime_error("user callback");
        });
    std::abort();
  } catch (const std::runtime_error&) {
  }
  CHECK(errors == 2);
  return 0;
}
