// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif

/// A subclass of VideoPlayer that adds functionality related to texture-based view as a way of
/// displaying the video in the app. It manages the CALayer associated with the Flutter view,
/// updates frames, and handles display link callbacks.
/// If you need to display a video using platform view, use VideoPlayer instead.
class TextureBasedVideoPlayer: VideoPlayer, FlutterTexture {

  // The updater that drives callbacks to the engine to indicate that a new frame is ready.
  private let frameUpdater: FrameUpdater
  // The display link that drives frameUpdater.
  private var displayLink: DisplayLink?
  // The latest buffer obtained from video output. This is stored so that it can be returned from
  // copyPixelBuffer again if nothing new is available, since the engine has undefined behavior when
  // returning NULL.
  private var latestPixelBuffer: CVPixelBuffer?
  // Whether the engine has been told about latestPixelBuffer and has not copied it yet. The engine
  // merges a textureFrameAvailable call made before that copy into the frame it has pending, so
  // taking another buffer at that point would drop latestPixelBuffer without it being shown.
  private var frameInFlight = false
  // Whether a new frame came due while frameInFlight was set. It is taken as soon as the frame in
  // flight has been copied.
  private var frameDueAfterCopy = false
  // Guards latestPixelBuffer, frameInFlight and frameDueAfterCopy, which are written on the main
  // thread and read in copyPixelBuffer on the raster thread.
  private let frameLock = NSLock()
  // Whether a new frame needs to be provided to the engine regardless of the current play/pause state
  // (e.g., after a seek while paused). If true, the display link should continue to run until the next
  // frame is successfully provided.
  private var waitingForFrame = false

  /// The AVPlayerLayer used to display the video content.
  /// This is to fix 2 bugs: 1. blank video for encrypted video streams on iOS 16
  /// (https://github.com/flutter/flutter/issues/111457) and 2. swapped width and height for some
  /// video streams (not just iOS 16).  (https://github.com/flutter/flutter/issues/109116). An
  /// invisible AVPlayerLayer is used to overwrite the protection of pixel buffers in those streams
  /// for issue #1, and restore the correct width and height for issue #2.
  private(set) var playerLayer: AVPlayerLayer?

  /// Initializes a new instance of TextureBasedVideoPlayer with the given player item,
  /// frame updater, display link, AV factory, and view provider.
  init(
    playerItem: WrappedAVPlayerItem,
    frameUpdater: FrameUpdater,
    displayLink: DisplayLink,
    avFactory: WrappedAVObjectFactory,
    viewProvider: ViewProvider
  ) {
    self.frameUpdater = frameUpdater
    self.displayLink = displayLink
    self.frameUpdater.displayLink = displayLink
    super.init(playerItem: playerItem, avFactory: avFactory, viewProvider: viewProvider)
    frameUpdater.takeNewFrame = { [weak self] in self?.takeNewFrame() ?? false }

    // This is to fix 2 bugs: 1. blank video for encrypted video streams on iOS 16
    // (https://github.com/flutter/flutter/issues/111457) and 2. swapped width and height for some
    // video streams (not just iOS 16).  (https://github.com/flutter/flutter/issues/109116). An
    // invisible AVPlayerLayer is used to overwrite the protection of pixel buffers in those streams
    // for issue #1, and restore the correct width and height for issue #2.
    let layer = AVPlayerLayer(player: player)
    #if os(iOS)
      let flutterLayer = viewProvider.viewController?.view.layer
    #else
      let flutterLayer = viewProvider.view?.layer
    #endif
    playerLayer = layer
    flutterLayer?.addSublayer(layer)
  }

  /// Sets the texture Identifier for the frame updater. This method should be called once the texture
  /// identifier is obtained from the texture registry.
  func setTextureIdentifier(_ textureIdentifier: Int64) {
    frameUpdater.textureIdentifier = textureIdentifier

    // Ensure that the first frame is drawn once available, even if the video isn't played, since
    // the engine is now expecting the texture to be populated.
    expectFrame()
  }

  /// Ensures that the frame updater runs until a frame is rendered, regardless of play/pause state.
  private func expectFrame() {
    waitingForFrame = true
    displayLink?.running = true
  }

  // MARK: Overrides

  @MainActor override func updatePlayingState() {
    super.updatePlayingState()
    // If the texture is still waiting for an expected frame, the display link needs to keep
    // running until it arrives regardless of the play/pause state.
    displayLink?.running = isPlaying || waitingForFrame
  }

  @MainActor override func seek(to position: Int64) async throws {
    let previousCMTime = player.currentTime()
    try await super.seek(to: position)
    if self.player.currentTime() != previousCMTime {
      // Ensure that a frame is drawn once available, even if currently paused. In theory a
      // race is possible here where the new frame has already drawn by the time this code
      // runs, and the display link stays on indefinitely, but that should be relatively
      // harmless. This must use the display link rather than just informing the engine that a
      // new frame is available because the seek completing doesn't guarantee that the pixel
      // buffer is already available.
      self.expectFrame()
    }
  }

  @MainActor override func dispose() {
    super.dispose()

    playerLayer?.removeFromSuperlayer()

    displayLink?.running = false
    displayLink = nil
  }

  /// Takes the video frame for the next screen refresh, if there is a new one and the engine has
  /// copied the previous one. Returns whether a frame was taken.
  ///
  /// The engine is only asked to draw when this returns true, so a 30 fps video makes the engine
  /// draw 30 frames a second rather than one per screen refresh.
  private func takeNewFrame() -> Bool {
    // The display link's target time is when the frame being prepared will be shown.
    // TODO: Ideally the engine would provide the time at which the texture will be displayed.
    // https://github.com/flutter/flutter/issues/159087
    let hostTime =
      displayLink?.targetTimestamp ?? (CACurrentMediaTime() + frameUpdater.frameDuration)
    let itemTime = pixelBufferSource.itemTime(forHostTime: hostTime)
    guard pixelBufferSource.hasNewPixelBuffer(forItemTime: itemTime) else {
      return false
    }
    let previousFrameInFlight = frameLock.withLock {
      if frameInFlight {
        frameDueAfterCopy = true
      }
      return frameInFlight
    }
    guard !previousFrameInFlight,
      let buffer = pixelBufferSource.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: nil)
    else {
      return false
    }
    frameLock.withLock {
      latestPixelBuffer = buffer
      frameInFlight = true
    }

    if waitingForFrame {
      waitingForFrame = false
      // If the display link was only running temporarily to pick up a new frame while the video was
      // paused, stop it again.
      if !isPlaying {
        displayLink?.running = false
      }
    }
    return true
  }

  // MARK: FlutterTexture

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    let (buffer, frameDue) = frameLock.withLock {
      let frameDue = frameDueAfterCopy
      frameInFlight = false
      frameDueAfterCopy = false
      return (latestPixelBuffer, frameDue)
    }
    if frameDue {
      // A frame that came due while the previous one was in flight can be announced now that the
      // engine has copied the previous one.
      DispatchQueue.main.async { [weak self] in
        self?.frameUpdater.notifyIfNewFrame()
      }
    }
    guard let buffer else {
      return nil
    }
    // Add a retain for the engine, since the engine expects an owning reference.
    return Unmanaged.passRetained(buffer)
  }

  /// Called when the texture is unregistered.
  /// This method is used to clean up resources associated with the texture.
  func onTextureUnregistered(_ texture: any FlutterTexture) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if !disposed {
        dispose()
      }
    }
  }

}
