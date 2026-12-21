// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#if os(macOS)
  import Cocoa
  import CoreVideo

  /// An implementation of DisplayLink using CVDisplayLink.
  // CVDisplayLink is deprecated; this implementation is only used on macOS < 14.0
  // where CADisplayLink is not available.
  @available(macOS, deprecated: 14.0, message: "Use CoreAnimationDisplayLink instead")
  class CoreVideoDisplayLink: DisplayLink {
    // The underlying display link implementation.
    private let displayLink: CVDisplayLink?
    // A dispatch source to move display link callbacks to the main thread. Its data is the host time
    // at which the frame being prepared will be shown.
    private let displayLinkSource: DispatchSourceUserDataReplace
    // The view provider, to get screen information.
    private let viewProvider: ViewProvider
    // The output host time of the latest display link callback, or 0 before the first one.
    private var outputHostTime: UInt64 = 0

    /// Initializes a display link that calls the given callback when fired.
    ///
    /// The display link starts paused, so must be started, by setting 'running' to true, before the
    /// callback will fire.
    init(viewProvider: ViewProvider, callback: @escaping () -> Void) {
      self.viewProvider = viewProvider
      // Create the main-thread dispatch queue to drive frameUpdater.
      let source = DispatchSource.makeUserDataReplaceSource(queue: .main)
      displayLinkSource = source
      let sourcePointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(source).toOpaque())
      // `let` variables can't be used as out parameters, so pass through a local.
      var outDisplayLink: CVDisplayLink?
      if CVDisplayLinkCreateWithActiveCGDisplays(&outDisplayLink) == kCVReturnSuccess,
        let link = outDisplayLink
      {
        CVDisplayLinkSetOutputCallback(
          link,
          { (_, _, outputTime, _, _, displayLinkContext) -> CVReturn in
            guard let context = displayLinkContext else { return kCVReturnSuccess }
            let source = Unmanaged<DispatchSourceUserDataReplace>.fromOpaque(context)
              .takeUnretainedValue()
            // Trigger the main-thread dispatch queue, to drive the callback there. The host time is
            // never 0, which would not trigger it.
            source.replace(data: UInt(outputTime.pointee.hostTime))
            return kCVReturnSuccess
          },
          sourcePointer)
      }
      displayLink = outDisplayLink
      source.setEventHandler { [weak self] in
        autoreleasepool {
          if let self {
            self.outputHostTime = UInt64(self.displayLinkSource.data)
          }
          callback()
        }
      }
      source.resume()
    }

    deinit {
      if let displayLink {
        CVDisplayLinkStop(displayLink)
      }
      displayLinkSource.cancel()
    }

    var running: Bool {
      get {
        guard let link = displayLink else {
          return false
        }
        return CVDisplayLinkIsRunning(link)
      }
      set {
        guard newValue != running, let link = displayLink else {
          return
        }
        if newValue {
          // TODO(stuartmorgan): Move this to init + a screen change listener; this won't correctly
          // handle windows being dragged to another screen until the next pause/play cycle. That will
          // likely require new plugin registrar APIs.
          if let screen = viewProvider.view?.window?.screen,
            let displayID = screen.deviceDescription[
              NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
          {
            CVDisplayLinkSetCurrentCGDisplay(link, displayID)
          }
          CVDisplayLinkStart(link)
        } else {
          CVDisplayLinkStop(link)
        }
      }
    }

    var duration: CFTimeInterval {
      guard let link = displayLink else {
        return .zero
      }
      var timestamp = CVTimeStamp()
      guard CVDisplayLinkGetCurrentTime(link, &timestamp) == kCVReturnSuccess else {
        return .zero
      }
      let timeScale = timestamp.videoTimeScale
      return timeScale == 0
        ? .zero : CFTimeInterval(timestamp.videoRefreshPeriod) / CFTimeInterval(timeScale)
    }

    var targetTimestamp: CFTimeInterval {
      guard outputHostTime != 0 else {
        return CACurrentMediaTime() + duration
      }
      // Host time is in the time base of CACurrentMediaTime().
      return CFTimeInterval(outputHostTime) / CVGetHostClockFrequency()
    }
  }
#endif
