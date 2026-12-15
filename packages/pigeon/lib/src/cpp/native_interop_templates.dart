// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Utilities shared by native interop methods in one generated translation unit.
const String cppNativeInteropUtilities = r'''
void PigeonFfiDestroyResult(PigeonCppResult* result) {
  if (!result) return;
  delete[] result->data;
  delete result;
}

// Unregistration waits for native method entries, not asynchronous business
// work. The caller must stop that work before destroying its implementation.
class PigeonFfiGate {
 public:
  struct Call {
    PigeonFfiGate* gate;
    Call* previous;
  };
  bool Enter(Call* call) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!active_) return false;
    ++calls_;
    call->gate = this;
    call->previous = Current();
    Current() = call;
    return true;
  }
  void Leave(Call* call) {
    Current() = call->previous;
    std::lock_guard<std::mutex> lock(mutex_);
    if (--calls_ == 0) idle_.notify_all();
  }
  void Close() {
    for (auto* call = Current(); call; call = call->previous) {
      if (call->gate == this) {
        throw std::logic_error("Cannot unregister from an active native interop call.");
      }
    }
    std::unique_lock<std::mutex> lock(mutex_);
    active_ = false;
    idle_.wait(lock, [this] { return calls_ == 0; });
  }

 private:
  static Call*& Current() {
    static thread_local Call* call = nullptr;
    return call;
  }
  std::mutex mutex_;
  std::condition_variable idle_;
  bool active_ = true;
  size_t calls_ = 0;
};

class PigeonFfiLease {
 public:
  explicit PigeonFfiLease(PigeonFfiGate& gate)
      : gate_(gate.Enter(&call_) ? &gate : nullptr) {}
  ~PigeonFfiLease() {
    if (gate_) gate_->Leave(&call_);
  }
  PigeonFfiLease(const PigeonFfiLease&) = delete;
  PigeonFfiLease& operator=(const PigeonFfiLease&) = delete;
  explicit operator bool() const { return gate_ != nullptr; }

 private:
  PigeonFfiGate::Call call_;
  PigeonFfiGate* gate_;
};
''';

/// Registration and reply lifetime for generated Host APIs.
String cppNativeInteropHostUtilities({required bool hasAsync}) =>
    '''
PigeonCppResult* PigeonFfiBytes(const void* data, size_t length) {
  auto result = std::make_unique<PigeonCppResult>();
  if (length) {
    result->data = new uint8_t[length];
    std::memcpy(result->data, data, length);
  }
  result->length = length;
  return result.release();
}

PigeonCppResult* PigeonFfiEncode(const flutter::StandardMessageCodec& codec,
                               const EncodableValue& value) {
  auto bytes = codec.EncodeMessage(value);
  return PigeonFfiBytes(bytes->data(), bytes->size());
}

PigeonCppResult* PigeonFfiError(const flutter::StandardMessageCodec& codec,
                              const FlutterError& error) noexcept {
  try {
    auto* result = PigeonFfiEncode(codec, EncodableValue(EncodableList{
        EncodableValue(error.code()), EncodableValue(error.message()),
        error.details()}));
    result->is_error = 1;
    return result;
  } catch (...) {
    // A null result reports allocation/encoding failure without unwinding
    // through a Dart FFI frame.
    return nullptr;
  }
}

PigeonCppResult* PigeonFfiError(const flutter::StandardMessageCodec& codec,
                              const char* code, const char* message) noexcept {
  try {
    return PigeonFfiError(codec, FlutterError(code, message));
  } catch (...) {
    return nullptr;
  }
}

${hasAsync ? '''
struct PigeonFfiReply {
  int64_t id;
  PigeonCppReply callback;
  const flutter::StandardMessageCodec* codec;
  std::atomic<bool> sent{false};

  void Send(PigeonCppResult* result) noexcept {
    if (sent.exchange(true)) {
      PigeonFfiDestroyResult(result);
      return;
    }
    // Dart retains its listener until this terminal notification is consumed.
    // A losing completion must never touch the callback pointer.
    callback(id, result);
  }
  void Cancel() noexcept {
    Send(PigeonFfiError(*codec, "unregistered-instance",
                        "Native interop registration was removed."));
  }
};
''' : ''}

template <typename T>
struct PigeonFfiRegistration {
  int64_t id;
  T* api;
  PigeonFfiGate gate;
${hasAsync ? '''
  std::mutex mutex;
  std::vector<std::shared_ptr<PigeonFfiReply>> replies;

  void Track(const std::shared_ptr<PigeonFfiReply>& reply) {
    std::lock_guard<std::mutex> lock(mutex);
    replies.erase(std::remove_if(replies.begin(), replies.end(),
                                [](const auto& item) { return item->sent.load(); }),
                  replies.end());
    replies.push_back(reply);
  }
  void Cancel() {
    std::vector<std::shared_ptr<PigeonFfiReply>> pending;
    {
      std::lock_guard<std::mutex> lock(mutex);
      pending.swap(replies);
    }
    for (const auto& reply : pending) reply->Cancel();
  }
''' : ''}
};

template <typename T>
class PigeonFfiRegistry {
 public:
  using Registration = PigeonFfiRegistration<T>;
  int64_t Register(T* api, const std::string& name) {
    if (!api) throw std::invalid_argument("Native interop implementation is null.");
    std::lock_guard<std::mutex> lock(mutex_);
    if (registrations_.count(name)) {
      throw std::invalid_argument("Native interop name already registered.");
    }
    if (next_id_ == std::numeric_limits<int64_t>::max()) {
      throw std::overflow_error("Native interop registration identifiers exhausted.");
    }
    auto registration = std::make_shared<Registration>();
    registration->id = next_id_++;
    registration->api = api;
    registrations_.emplace(name, registration);
    return registration->id;
  }
  std::shared_ptr<Registration> Get(const std::string& name) {
    std::lock_guard<std::mutex> lock(mutex_);
    auto entry = registrations_.find(name);
    return entry == registrations_.end() ? nullptr : entry->second;
  }
  void Unregister(int64_t id) {
    std::shared_ptr<Registration> registration;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      for (const auto& entry : registrations_) {
        if (entry.second->id == id) {
          registration = entry.second;
          break;
        }
      }
    }
    if (!registration) return;
    registration->gate.Close();
    {
      std::lock_guard<std::mutex> lock(mutex_);
      for (auto entry = registrations_.begin(); entry != registrations_.end(); ++entry) {
        if (entry->second == registration) {
          registrations_.erase(entry);
          break;
        }
      }
    }
${hasAsync ? '    registration->Cancel();' : ''}
  }

 private:
  std::mutex mutex_;
  std::map<std::string, std::shared_ptr<Registration>> registrations_;
  int64_t next_id_ = 1;
};
''';

/// Owns arguments until Dart acknowledges delivery, and replies until completion.
const String cppNativeInteropFlutterUtilities = r'''
class PigeonFfiFlutterState {
 public:
  using Sender = std::function<void(int64_t)>;
  using Completion = std::function<void(const PigeonCppResult*)>;

  bool Invoke(Sender send, Completion complete) {
    PigeonFfiLease lease(gate_);
    if (!lease) {
      return false;
    }
    // Both the queue and this invocation retain the arguments: Dart may
    // acknowledge delivery before the native callback returns.
    auto arguments = std::make_shared<Sender>(std::move(send));
    int64_t id;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (next_id_ == std::numeric_limits<int64_t>::max()) {
        throw std::overflow_error("Native interop request identifiers exhausted.");
      }
      id = next_id_++;
      calls_.emplace(id, Call{arguments, std::move(complete)});
    }
    (*arguments)(id);
    return true;
  }

  void Acknowledge(int64_t id) {
    std::lock_guard<std::mutex> lock(mutex_);
    auto entry = calls_.find(id);
    if (entry == calls_.end()) return;
    entry->second.arguments.reset();
    if (!entry->second.complete) calls_.erase(entry);
  }

  void Complete(int64_t id, const PigeonCppResult* result) {
    Completion complete;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      auto entry = calls_.find(id);
      if (entry == calls_.end()) return;
      complete = std::move(entry->second.complete);
      if (!entry->second.arguments) calls_.erase(entry);
    }
    if (complete) complete(result);
  }

  size_t Close() {
    gate_.Close();
    int64_t previous = 0;
    while (true) {
      Completion complete;
      {
        std::lock_guard<std::mutex> lock(mutex_);
        auto entry = calls_.upper_bound(previous);
        if (entry == calls_.end()) return calls_.size();
        previous = entry->first;
        complete = std::move(entry->second.complete);
        if (!entry->second.arguments) calls_.erase(entry);
      }
      // User callbacks cannot unwind through the C ABI. Continue cancelling
      // the other requests even if one error callback throws.
      try { if (complete) complete(nullptr); }
      catch (...) {}
    }
  }

 private:
  struct Call {
    std::shared_ptr<Sender> arguments;
    Completion complete;
  };
  PigeonFfiGate gate_;
  std::mutex mutex_;
  std::map<int64_t, Call> calls_;
  int64_t next_id_ = 1;
};

template <typename T>
class PigeonFfiFlutterRegistry {
 public:
  void Add(const std::string& name, const std::shared_ptr<T>& state) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!registrations_.emplace(name, state).second) {
      throw std::invalid_argument("Native interop name already registered.");
    }
  }
  std::shared_ptr<T> Get(const std::string& name) {
    std::lock_guard<std::mutex> lock(mutex_);
    auto entry = registrations_.find(name);
    return entry == registrations_.end() ? nullptr : entry->second;
  }
  void Remove(const std::shared_ptr<T>& state) {
    std::lock_guard<std::mutex> lock(mutex_);
    for (auto entry = registrations_.begin(); entry != registrations_.end(); ++entry) {
      if (entry->second == state) {
        registrations_.erase(entry);
        return;
      }
    }
  }

 private:
  std::mutex mutex_;
  std::map<std::string, std::shared_ptr<T>> registrations_;
};
''';
