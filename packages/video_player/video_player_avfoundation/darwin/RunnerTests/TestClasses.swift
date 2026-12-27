// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import Testing

@testable import video_player_avfoundation

#if os(iOS)
  import Flutter
  import UIKit
#else
  import FlutterMacOS
#endif

/// An AVPlayer subclass that records method call parameters for inspection.
// TODO(stuartmorgan): Replace with a protocol like the other classes.
@MainActor final class InspectableAVPlayer: AVPlayer {
  private(set) nonisolated(unsafe) var beforeTolerance: NSNumber?
  private(set) nonisolated(unsafe) var afterTolerance: NSNumber?
  private(set) nonisolated(unsafe) var lastSeekTime: CMTime = .invalid

  override func seek(
    to time: CMTime,
    toleranceBefore: CMTime,
    toleranceAfter: CMTime,
    completionHandler: @escaping @Sendable (Bool) -> Void
  ) {
    beforeTolerance = NSNumber(value: toleranceBefore.value)
    afterTolerance = NSNumber(value: toleranceAfter.value)
    lastSeekTime = time
    super.seek(
      to: time, toleranceBefore: toleranceBefore, toleranceAfter: toleranceAfter,
      completionHandler: completionHandler)
  }
}

final class TestAsset: WrappedAVAsset {
  private let duration: CMTime
  private let tracks: [AVAssetTrack]
  var continuation: CheckedContinuation<Void, Never>?

  var loadedValue = false

  init(
    duration: CMTime = CMTime.zero,
    tracks: [AVAssetTrack] = [],
    continuation: CheckedContinuation<Void, Never>? = nil
  ) {
    self.duration = duration
    self.tracks = tracks
    self.continuation = continuation
  }

  func load<T>(_ property: AVAsyncProperty<AVAsset, T>, isolation: isolated (any Actor)?)
    async throws -> T
  {
    loadedValue = true
    continuation?.resume()
    continuation = nil
    if let tracks = tracks as? T {
      return tracks
    }
    if let duration = duration as? T {
      return duration
    }
    fatalError("Unimplemented property in stub")
  }
}

final class StubPlayerItem: WrappedAVPlayerItem {
  let asset: WrappedAVAsset
  var videoComposition: AVVideoComposition?

  init(asset: WrappedAVAsset = TestAsset()) {
    self.asset = asset
  }
}

final class StubBinaryMessenger: NSObject, FlutterBinaryMessenger {
  func send(onChannel channel: String, message: Data?) {}
  func send(
    onChannel channel: String,
    message: Data?,
    binaryReply callback: FlutterBinaryReply? = nil
  ) {}
  func setMessageHandlerOnChannel(
    _ channel: String,
    binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
  ) -> FlutterBinaryMessengerConnection {
    return 0
  }
  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

final class TestTextureRegistry: NSObject, FlutterTextureRegistry {
  private(set) var registeredTexture = false
  private(set) var unregisteredTexture = false
  private(set) var textureFrameAvailableCount = 0

  func register(_ texture: FlutterTexture) -> Int64 {
    registeredTexture = true
    return 1
  }

  func unregisterTexture(_ textureId: Int64) {
    if textureId != 1 {
      Issue.record("Unregistering texture with wrong ID")
    }
    unregisteredTexture = true
  }

  func textureFrameAvailable(_ textureId: Int64) {
    if textureId != 1 {
      Issue.record("Texture frame available with wrong ID")
    }
    textureFrameAvailableCount += 1
  }
}

final class StubViewProvider: ViewProvider {
  #if os(iOS)
    var viewController: UIViewController?
    init(viewController: UIViewController? = nil) {
      self.viewController = viewController
    }
  #else
    var view: NSView?
    init(view: NSView? = nil) {
      self.view = view
    }
  #endif
}

final class StubAssetProvider: AssetProvider {
  func lookupKey(forAsset asset: String) -> String? {
    return asset
  }

  func lookupKey(forAsset asset: String, fromPackage package: String) -> String? {
    return asset
  }
}

final class TestPixelBufferSource: PixelBufferSource {
  var pixelBuffer: CVPixelBuffer?
  let videoOutput: AVPlayerItemVideoOutput

  init() {
    videoOutput = AVPlayerItemVideoOutput(pixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: String],
    ])
  }

  func itemTime(forHostTime hostTimeInSeconds: CFTimeInterval) -> CMTime {
    return CMTimeMakeWithSeconds(hostTimeInSeconds, preferredTimescale: 1000)
  }

  func hasNewPixelBuffer(forItemTime itemTime: CMTime) -> Bool {
    return pixelBuffer != nil
  }

  func copyPixelBuffer(
    forItemTime itemTime: CMTime,
    itemTimeForDisplay: UnsafeMutablePointer<CMTime>?
  ) -> CVPixelBuffer? {
    let buffer = pixelBuffer
    // Ownership is transferred to the caller.
    pixelBuffer = nil
    return buffer
  }
}

#if os(iOS)
  final class TestAudioSession: WrappedAVAudioSession {
    var category: AVAudioSession.Category = .ambient
    var categoryOptions: AVAudioSession.CategoryOptions = []
    private(set) var setCategoryCalled = false

    func setCategory(
      _ category: AVAudioSession.Category,
      options: AVAudioSession.CategoryOptions
    ) throws {
      setCategoryCalled = true
      self.category = category
      self.categoryOptions = options
    }
  }
#endif

final class StubAVFactory: WrappedAVObjectFactory {
  let player: AVPlayer
  let playerItem: WrappedAVPlayerItem
  let pixelBufferSource: PixelBufferSource?
  private(set) var lastOutputSettings: [String: Any]?
  private(set) var lastAssetURL: URL?
  private(set) var playerCreatedCount = 0
  private(set) var videoOutputCreatedCount = 0
  #if os(iOS)
    var audioSession: WrappedAVAudioSession
  #endif

  init(
    player: AVPlayer? = nil,
    playerItem: WrappedAVPlayerItem? = nil,
    pixelBufferSource: PixelBufferSource? = nil,
    assetURL: String? = nil,
  ) {
    let url = URL(string: assetURL ?? "https://flutter.dev")!
    self.player =
      player
      ?? AVPlayer(playerItem: AVPlayerItem(url: url))
    self.playerItem = playerItem ?? StubPlayerItem()
    self.pixelBufferSource = pixelBufferSource
    #if os(iOS)
      self.audioSession = TestAudioSession()
    #endif
  }

  func urlAsset(with url: URL, options: [String: Any]?) -> WrappedAVAsset {
    lastAssetURL = url
    return playerItem.asset
  }

  func playerItem(with asset: WrappedAVAsset) -> WrappedAVPlayerItem {
    return playerItem
  }

  func player(with playerItem: WrappedAVPlayerItem) -> AVPlayer {
    playerCreatedCount += 1
    return self.player
  }

  func videoOutput(outputSettings: [String: Any]) -> PixelBufferSource {
    videoOutputCreatedCount += 1
    lastOutputSettings = outputSettings
    return pixelBufferSource ?? TestPixelBufferSource()
  }

  #if os(iOS)
    func sharedAudioSession() -> WrappedAVAudioSession {
      return audioSession
    }
  #endif
}

final class StubDisplayLink: DisplayLink {
  var running: Bool = false
  var duration: CFTimeInterval {
    return 1.0 / 60.0
  }
}

final class StubDisplayLinkFactory: DisplayLinkFactory {
  let displayLink = StubDisplayLink()
  var fireDisplayLink: (() -> Void)?

  func displayLink(
    with viewProvider: ViewProvider,
    callback: @escaping () -> Void
  ) -> DisplayLink {
    fireDisplayLink = callback
    return displayLink
  }
}

@MainActor final class StubEventListener: VideoEventListener {
  var onInitialized: (() -> Void)?
  private(set) var initializationDuration: Int64 = 0
  private(set) var initializationSize: CGSize = .zero

  init(onInitialized: (() -> Void)? = nil) {
    self.onInitialized = onInitialized
  }

  func videoPlayerDidComplete() {}
  func videoPlayerDidEndBuffering() {}
  func videoPlayerDidError(withMessage errorMessage: String) {}
  func videoPlayerDidInitialize(withDuration duration: Int64, size: CGSize) {
    onInitialized?()
    initializationDuration = duration
    initializationSize = size
  }
  func videoPlayerDidSetPlaying(_ playing: Bool) {}
  func videoPlayerDidStartBuffering() {}
  func videoPlayerDidUpdateBufferRegions(_ regions: [PlatformDurationRange]) {}
  func videoPlayerWasDisposed() {}
}

final class StubTexture: NSObject, FlutterTexture {
  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    return nil
  }
}

final class MockContentInformationRequest: ContentInformationRequestHandling {
  var contentType: String?
  var contentLength: Int64 = 0
  var isByteRangeAccessSupported: Bool = false
}

final class MockDataRequest: DataRequestHandling {
  let requestedOffset: Int64
  let requestedLength: Int
  var currentOffset: Int64
  let requestsAllDataToEndOfResource: Bool
  private(set) var receivedData = Data()

  init(
    requestedOffset: Int64,
    requestedLength: Int,
    requestsAllDataToEndOfResource: Bool = false
  ) {
    self.requestedOffset = requestedOffset
    self.requestedLength = requestedLength
    self.currentOffset = requestedOffset
    self.requestsAllDataToEndOfResource = requestsAllDataToEndOfResource
  }

  func respond(with data: Data) {
    receivedData.append(data)
    currentOffset += Int64(data.count)
  }
}

final class MockResourceLoadingRequest: ResourceLoadingRequestHandling {
  var requestIdentifier: ObjectIdentifier {
    return ObjectIdentifier(self)
  }
  let contentInfoHandler: ContentInformationRequestHandling?
  let dataRequestHandler: DataRequestHandling?
  var isCancelled: Bool = false
  private(set) var didFinishLoading = false
  private(set) var finishError: Error?
  var onFinish: (() -> Void)?

  init(
    contentInfo: ContentInformationRequestHandling? = nil,
    dataRequest: DataRequestHandling? = nil
  ) {
    self.contentInfoHandler = contentInfo
    self.dataRequestHandler = dataRequest
  }

  func finishLoading() {
    didFinishLoading = true
    onFinish?()
  }

  func finishLoading(with error: Error?) {
    didFinishLoading = true
    finishError = error
    onFinish?()
  }
}

/// Thread-safe `URLProtocol` mock for intercepting `URLSession` requests in unit tests.
final class MockURLProtocol: URLProtocol {
  private static let lock = NSLock()
  nonisolated(unsafe) private static var handlers:
    [String: @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)] = [:]
  nonisolated(unsafe) private static var recordedRequestsByHost: [String: [URLRequest]] = [:]

  static func registerHandler(
    forHost host: String,
    handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
  ) {
    lock.lock()
    defer { lock.unlock() }
    handlers[host] = handler
    recordedRequestsByHost[host] = []
  }

  static func unregisterHandler(forHost host: String) {
    lock.lock()
    defer { lock.unlock() }
    handlers.removeValue(forKey: host)
    recordedRequestsByHost.removeValue(forKey: host)
  }

  static func recordedRequests(forHost host: String) -> [URLRequest] {
    lock.lock()
    defer { lock.unlock() }
    return recordedRequestsByHost[host] ?? []
  }

  override class func canInit(with request: URLRequest) -> Bool {
    return true
  }

  override class func canonicalRequest(for request: URLRequest) -> URLRequest {
    return request
  }

  override func startLoading() {
    guard let host = request.url?.host else {
      client?.urlProtocol(
        self, didFailWithError: NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL))
      return
    }
    let handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))? = {
      MockURLProtocol.lock.lock()
      defer { MockURLProtocol.lock.unlock() }
      MockURLProtocol.recordedRequestsByHost[host, default: []].append(request)
      return MockURLProtocol.handlers[host]
    }()

    guard let handler else {
      client?.urlProtocol(
        self, didFailWithError: NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotFindHost))
      return
    }

    do {
      let (response, data) = try handler(request)
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: data)
      client?.urlProtocolDidFinishLoading(self)
    } catch {
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}
}
