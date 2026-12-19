// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import CryptoKit
import Foundation
import UniformTypeIdentifiers

/// Represents a half-open byte range `[offset, offset + length)`.
struct ByteRange: Equatable, Hashable, Comparable, Codable, Sendable {
  let offset: Int64
  let length: Int64

  var endOffset: Int64 {
    return offset + length
  }

  var isEmpty: Bool {
    return length <= 0
  }

  static func < (lhs: ByteRange, rhs: ByteRange) -> Bool {
    if lhs.offset != rhs.offset {
      return lhs.offset < rhs.offset
    }
    return lhs.length < rhs.length
  }

  /// Merges overlapping or adjacent byte ranges into a sorted, minimal list.
  static func mergeAdjacentOrOverlapping(_ ranges: [ByteRange]) -> [ByteRange] {
    let nonEmpty = ranges.filter { !$0.isEmpty }.sorted()
    guard !nonEmpty.isEmpty else {
      return []
    }

    var merged: [ByteRange] = [nonEmpty[0]]
    for current in nonEmpty.dropFirst() {
      let last = merged[merged.count - 1]
      if current.offset <= last.endOffset {
        let newEnd = max(last.endOffset, current.endOffset)
        merged[merged.count - 1] = ByteRange(offset: last.offset, length: newEnd - last.offset)
      } else {
        merged.append(current)
      }
    }
    return merged
  }

  /// Computes the uncached subranges within `requested` given the currently `cached` spans.
  static func missingSubranges(within requested: ByteRange, cached: [ByteRange]) -> [ByteRange] {
    guard !requested.isEmpty else {
      return []
    }
    let normalized = mergeAdjacentOrOverlapping(cached)
    var missing: [ByteRange] = []
    var cursor = requested.offset
    let targetEnd = requested.endOffset

    for span in normalized {
      if span.endOffset <= cursor {
        continue
      }
      if span.offset >= targetEnd {
        break
      }
      if span.offset > cursor {
        missing.append(ByteRange(offset: cursor, length: span.offset - cursor))
      }
      cursor = max(cursor, min(span.endOffset, targetEnd))
      if cursor >= targetEnd {
        break
      }
    }

    if cursor < targetEnd {
      missing.append(ByteRange(offset: cursor, length: targetEnd - cursor))
    }

    return missing
  }

  /// Splits `requested` into ordered alternating cached and uncached slices.
  static func orderedSlices(for requested: ByteRange, cached: [ByteRange]) -> [SpanSlice] {
    guard !requested.isEmpty else {
      return []
    }
    let normalized = mergeAdjacentOrOverlapping(cached)
    var slices: [SpanSlice] = []
    var cursor = requested.offset
    let targetEnd = requested.endOffset

    for span in normalized {
      if span.endOffset <= cursor {
        continue
      }
      if span.offset >= targetEnd {
        break
      }
      if span.offset > cursor {
        slices.append(.uncached(ByteRange(offset: cursor, length: span.offset - cursor)))
      }
      let hitStart = max(cursor, span.offset)
      let hitEnd = min(targetEnd, span.endOffset)
      if hitEnd > hitStart {
        slices.append(.cached(ByteRange(offset: hitStart, length: hitEnd - hitStart)))
        cursor = hitEnd
      }
      if cursor >= targetEnd {
        break
      }
    }

    if cursor < targetEnd {
      slices.append(.uncached(ByteRange(offset: cursor, length: targetEnd - cursor)))
    }

    return slices
  }
}

/// A contiguous subrange classified as either present on disk or needing network fetch.
enum SpanSlice: Equatable, Sendable {
  case cached(ByteRange)
  case uncached(ByteRange)

  var range: ByteRange {
    switch self {
    case .cached(let range), .uncached(let range):
      return range
    }
  }
}

/// Serialized HTTP metadata stored alongside cached byte spans for a video entry.
struct VideoCacheMetadata: Codable, Equatable, Sendable {
  var contentLength: Int64
  var contentType: String
  var byteRangeSupported: Bool
  var lastAccessEpochMs: Int64
}

/// Protocol abstracting video caching operations for testability.
protocol VideoCacheProviding: AnyObject, Sendable {
  /// Pre-caches initial bytes (or HLS segments) for the given options without allocating AVPlayer.
  func precache(options: PrecacheOptions) async throws

  /// Cancels any active pre-cache operation matching the URI and optional cache key.
  func cancelPrecache(uri: String, cacheKey: String?)

  /// Cancels all active pre-cache tasks and deletes all cached disk entries.
  func clearCache() async

  /// Returns a cached local `.movpkg` asset URL for an HLS stream if available on disk.
  func cachedHLSAssetURL(forURI uri: String, cacheKey: String?) -> URL?

  /// Resolves the canonical cache key string from a URI and optional explicit cache key.
  func resolveKey(uri: String, cacheKey: String?) -> String

  /// Creates a resource loader delegate configured for the given original URL and cache key.
  func makeResourceLoaderDelegate(
    originalURL: URL,
    cacheKey: String?,
    httpHeaders: [String: String]
  ) -> VideoCacheResourceLoaderDelegate
}

/// Manages sparse byte-span disk caching, LRU eviction, progressive prefetching,
/// and HLS `.movpkg` caching on iOS and macOS.
final class VideoCacheManager: NSObject, VideoCacheProviding, @unchecked Sendable {
  /// Shared singleton cache manager backed by `<Caches>/flutter_video_cache`.
  static let shared = VideoCacheManager()

  /// Default number of initial bytes to pre-cache for progressive videos (2 MB).
  static let defaultPrecacheBytes: Int64 = 2 * 1024 * 1024

  /// Default maximum total disk cache size before LRU eviction triggers (100 MB).
  static let defaultMaxCacheSizeBytes: Int64 = 100 * 1024 * 1024

  /// Number of tail bytes to probe for non-faststart MP4 `moov` atoms (64 KB).
  static let tailMoovProbeBytes: Int64 = 64 * 1024

  /// Target pre-cached duration in seconds for HLS `AVAssetDownloadTask` on iOS.
  static let defaultHLSPreloadSeconds: Double = 5.0

  private static let cacheDirectoryName = "flutter_video_cache"
  private static let metadataFileName = "metadata.json"
  private static let spansDirectoryName = "spans"
  private static let hlsIndexFileName = "hls_index.json"

  let cacheRootDirectory: URL
  let maxCacheSizeBytes: Int64

  private let fileManager: FileManager
  private let ioQueue = DispatchQueue(
    label: "dev.flutter.video_player.cache.io",
    qos: .utility
  )
  private let stateQueue = DispatchQueue(
    label: "dev.flutter.video_player.cache.state",
    qos: .utility
  )
  private let urlSession: URLSession

  /// Active progressive precache tasks indexed by hashed cache key.
  private var activeTasks: [String: (token: UUID, task: URLSessionDataTask)] = [:]

  #if os(iOS) && !targetEnvironment(simulator)
    private var _hlsDownloadSession: AVAssetDownloadURLSession?
    private var hlsDownloadSession: AVAssetDownloadURLSession {
      return stateQueue.sync {
        if let session = _hlsDownloadSession {
          return session
        }
        let config = URLSessionConfiguration.background(
          withIdentifier: "dev.flutter.video_player.hls_precache.\(UUID().uuidString)"
        )
        let session = AVAssetDownloadURLSession(
          configuration: config,
          assetDownloadDelegate: self,
          delegateQueue: OperationQueue()
        )
        _hlsDownloadSession = session
        return session
      }
    }
    private var activeHLSTasks: [String: AVAssetDownloadTask] = [:]
    private var activeHLSContinuations: [String: CheckedContinuation<Void, Error>] = [:]
    private var hlsTaskToKey: [Int: String] = [:]
    private var hlsTaskDestinationURLs: [Int: URL] = [:]
  #endif

  init(
    cacheDirectory: URL? = nil,
    maxCacheSizeBytes: Int64 = VideoCacheManager.defaultMaxCacheSizeBytes,
    urlSession: URLSession? = nil,
    fileManager: FileManager = .default
  ) {
    self.fileManager = fileManager
    self.maxCacheSizeBytes = maxCacheSizeBytes

    if let cacheDirectory {
      self.cacheRootDirectory = cacheDirectory
    } else {
      let cachesDir =
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
        ?? fileManager.temporaryDirectory
      self.cacheRootDirectory = cachesDir.appendingPathComponent(
        VideoCacheManager.cacheDirectoryName,
        isDirectory: true
      )
    }

    if let urlSession {
      self.urlSession = urlSession
    } else {
      let config = URLSessionConfiguration.default
      config.requestCachePolicy = .reloadIgnoringLocalCacheData
      config.urlCache = nil
      self.urlSession = URLSession(configuration: config)
    }

    super.init()

    try? fileManager.createDirectory(
      at: self.cacheRootDirectory,
      withIntermediateDirectories: true
    )
  }

  // MARK: - Key Resolution & Stream Type Detection

  /// Returns `cacheKey` when non-empty, otherwise falls back to `uri`.
  func resolveKey(uri: String, cacheKey: String?) -> String {
    if let cacheKey, !cacheKey.isEmpty {
      return cacheKey
    }
    return uri
  }

  /// Computes a deterministic lowercase SHA-256 hex digest for a cache key.
  static func hashedKey(for rawKey: String) -> String {
    let digest = SHA256.hash(data: Data(rawKey.utf8))
    return digest.map { String(format: "%02x", $0) }.joined()
  }

  /// Returns `true` if `url` points to an HLS `.m3u8` playlist.
  static func isHLSURL(_ url: URL) -> Bool {
    if url.pathExtension.lowercased() == "m3u8" {
      return true
    }
    if url.path.lowercased().hasSuffix(".m3u8") {
      return true
    }
    if let query = url.query?.lowercased(), query.contains(".m3u8") {
      return true
    }
    return false
  }

  /// Returns `true` if `mimeType` corresponds to an HLS playlist.
  static func isHLSMimeType(_ mimeType: String?) -> Bool {
    guard let mimeType = mimeType?.lowercased() else {
      return false
    }
    return mimeType.contains("application/vnd.apple.mpegurl")
      || mimeType.contains("audio/mpegurl")
      || mimeType.contains("application/x-mpegurl")
  }

  /// Maps a MIME type (e.g. `video/mp4`) to an Apple UTI string (e.g. `public.mpeg-4`).
  static func uti(forMimeType mimeType: String?, fallbackURL: URL? = nil) -> String {
    if let mimeType, !mimeType.isEmpty {
      let cleanMime =
        mimeType.split(separator: ";").first.map(String.init)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? mimeType
      if let utType = UTType(mimeType: cleanMime) {
        return utType.identifier
      }
    }
    if let ext = fallbackURL?.pathExtension, !ext.isEmpty,
      let utType = UTType(filenameExtension: ext)
    {
      return utType.identifier
    }
    return UTType.mpeg4Movie.identifier
  }

  /// Parses an HTTP `Content-Range` header (e.g. `bytes 0-1023/15482910`) and returns
  /// the total entity length if present.
  static func parseTotalLength(fromContentRange contentRange: String?) -> Int64? {
    guard let contentRange else {
      return nil
    }
    let parts = contentRange.split(separator: "/")
    guard parts.count == 2 else {
      return nil
    }
    let totalPart = parts[1].trimmingCharacters(in: .whitespaces)
    if totalPart == "*" {
      return nil
    }
    return Int64(totalPart)
  }

  /// Inspects top-level ISO BMFF (MP4/MOV) boxes in `data` starting at offset 0.
  ///
  /// Returns `true` when the data appears to be an MP4/MOV file where `mdat` precedes
  /// `moov` and `moov` has not been encountered within `data` (non-faststart layout),
  /// indicating that a tail `moov` probe should be performed.
  static func mp4NeedsTailMoovProbe(in data: Data) -> Bool {
    let count = data.count
    guard count >= 8 else {
      return false
    }

    var offset = 0
    var sawFtyp = false
    var sawMdat = false

    while offset + 8 <= count {
      let size32 =
        (UInt64(data[offset]) << 24)
        | (UInt64(data[offset + 1]) << 16)
        | (UInt64(data[offset + 2]) << 8)
        | UInt64(data[offset + 3])

      let typeBytes = data[(offset + 4)..<(offset + 8)]
      guard let boxType = String(bytes: typeBytes, encoding: .ascii) else {
        break
      }

      if boxType == "ftyp" {
        sawFtyp = true
      } else if boxType == "moov" {
        // Faststart: moov atom is already in the prefetched prefix.
        return false
      } else if boxType == "mdat" {
        sawMdat = true
      }

      let boxSize: UInt64
      if size32 == 1 {
        // 64-bit extended box size immediately follows the 8-byte header.
        guard offset + 16 <= count else {
          break
        }
        var extSize: UInt64 = 0
        for i in 0..<8 {
          extSize = (extSize << 8) | UInt64(data[offset + 8 + i])
        }
        boxSize = extSize
      } else if size32 == 0 {
        // Box extends to EOF.
        break
      } else {
        boxSize = size32
      }

      if boxSize < 8 {
        break
      }
      if boxSize > UInt64(count - offset) {
        // This box extends past the prefetched buffer.
        break
      }
      offset += Int(boxSize)
    }

    return sawFtyp && sawMdat
  }

  // MARK: - VideoCacheProviding

  func makeResourceLoaderDelegate(
    originalURL: URL,
    cacheKey: String?,
    httpHeaders: [String: String]
  ) -> VideoCacheResourceLoaderDelegate {
    return VideoCacheResourceLoaderDelegate(
      originalURL: originalURL,
      cacheKey: cacheKey,
      httpHeaders: httpHeaders,
      cacheManager: self,
      urlSession: urlSession
    )
  }

  func precache(options: PrecacheOptions) async throws {
    guard let url = URL(string: options.uri) else {
      throw PigeonError(code: "video_player", message: "Invalid URI for precache", details: nil)
    }

    let rawKey = resolveKey(uri: options.uri, cacheKey: options.cacheKey)
    let hash = VideoCacheManager.hashedKey(for: rawKey)

    if VideoCacheManager.isHLSURL(url) {
      try await precacheHLS(url: url, hashedKey: hash, httpHeaders: options.httpHeaders)
      return
    }

    let requestedBytes: Int64 =
      if let maxBytes = options.maxCacheBytes, maxBytes > 0 {
        maxBytes
      } else {
        VideoCacheManager.defaultPrecacheBytes
      }

    // Fast path: if the requested prefix is already fully cached on disk, return immediately
    // without issuing any network I/O.
    if isPrefixCached(targetBytes: requestedBytes, hashedKey: hash) {
      touchLastAccess(forHashedKey: hash)
      return
    }

    try await precacheProgressive(
      url: url,
      hashedKey: hash,
      targetBytes: requestedBytes,
      httpHeaders: options.httpHeaders
    )
  }

  func cancelPrecache(uri: String, cacheKey: String?) {
    let rawKey = resolveKey(uri: uri, cacheKey: cacheKey)
    let hash = VideoCacheManager.hashedKey(for: rawKey)

    stateQueue.sync {
      if let entry = activeTasks.removeValue(forKey: hash) {
        entry.task.cancel()
      }
      #if os(iOS) && !targetEnvironment(simulator)
        if let hlsTask = activeHLSTasks.removeValue(forKey: hash) {
          hlsTaskToKey.removeValue(forKey: hlsTask.taskIdentifier)
          hlsTaskDestinationURLs.removeValue(forKey: hlsTask.taskIdentifier)
          hlsTask.cancel()
        }
        if let continuation = activeHLSContinuations.removeValue(forKey: hash) {
          continuation.resume()
        }
      #endif
    }
  }

  func clearCache() async {
    // 1. Cancel all active tasks and resume pending continuations cleanly.
    stateQueue.sync {
      for (_, entry) in activeTasks {
        entry.task.cancel()
      }
      activeTasks.removeAll()

      #if os(iOS) && !targetEnvironment(simulator)
        for (_, hlsTask) in activeHLSTasks {
          hlsTask.cancel()
        }
        activeHLSTasks.removeAll()
        for (_, continuation) in activeHLSContinuations {
          continuation.resume()
        }
        activeHLSContinuations.removeAll()
        hlsTaskToKey.removeAll()
        hlsTaskDestinationURLs.removeAll()
      #endif
    }

    // 2. Delete all tracked .movpkg bundles and the entire cache directory on ioQueue.
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      ioQueue.async {
        let hlsIndex = self.loadHLSIndexUnlocked()
        for (_, path) in hlsIndex {
          let bundleURL = self.resolveHLSBundleURL(forStoredPath: path)
          try? self.fileManager.removeItem(at: bundleURL)
        }

        if self.fileManager.fileExists(atPath: self.cacheRootDirectory.path) {
          try? self.fileManager.removeItem(at: self.cacheRootDirectory)
        }
        try? self.fileManager.createDirectory(
          at: self.cacheRootDirectory,
          withIntermediateDirectories: true
        )
        continuation.resume()
      }
    }
  }

  func cachedHLSAssetURL(forURI uri: String, cacheKey: String?) -> URL? {
    let rawKey = resolveKey(uri: uri, cacheKey: cacheKey)
    let hash = VideoCacheManager.hashedKey(for: rawKey)
    return ioQueue.sync {
      let index = loadHLSIndexUnlocked()
      guard let path = index[hash] else {
        return nil
      }
      let resolvedURL = resolveHLSBundleURL(forStoredPath: path)
      guard fileManager.fileExists(atPath: resolvedURL.path) else {
        return nil
      }
      return resolvedURL
    }
  }

  /// Resolves a stored HLS bundle path (either absolute or relative to `NSHomeDirectory()`),
  /// handling iOS container UUID changes across app launches.
  private func resolveHLSBundleURL(forStoredPath path: String) -> URL {
    let directURL = URL(fileURLWithPath: path)
    if fileManager.fileExists(atPath: directURL.path) {
      return directURL
    }
    let relative = path.hasPrefix("/") ? String(path.dropFirst()) : path
    return URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(relative)
  }

  // MARK: - Progressive Pre-Caching (No AVPlayer Allocation)

  private func precacheProgressive(
    url: URL,
    hashedKey: String,
    targetBytes: Int64,
    httpHeaders: [String: String]
  ) async throws {
    let initialResult: (data: Data, metadata: VideoCacheMetadata)? =
      try await fetchRangeForPrecache(
        url: url,
        hashedKey: hashedKey,
        range: ByteRange(offset: 0, length: targetBytes),
        httpHeaders: httpHeaders
      )

    guard let initialResult else {
      // Cancelled cleanly.
      return
    }

    // Persist metadata and initial prefix span.
    saveMetadata(initialResult.metadata, forHashedKey: hashedKey)
    if !initialResult.data.isEmpty {
      writeSpan(data: initialResult.data, atOffset: 0, forHashedKey: hashedKey)
    }

    // Check for non-faststart MP4 where moov atom is placed after mdat.
    let totalLength = initialResult.metadata.contentLength
    let fetchedEnd = Int64(initialResult.data.count)
    if initialResult.metadata.byteRangeSupported,
      totalLength > fetchedEnd,
      VideoCacheManager.mp4NeedsTailMoovProbe(in: initialResult.data)
    {
      let tailStart = max(fetchedEnd, totalLength - VideoCacheManager.tailMoovProbeBytes)
      let tailLength = totalLength - tailStart
      if tailLength > 0 {
        let tailRange = ByteRange(offset: tailStart, length: tailLength)
        if !isRangeCached(tailRange, forHashedKey: hashedKey) {
          if let tailResult = try? await fetchRangeForPrecache(
            url: url,
            hashedKey: hashedKey,
            range: tailRange,
            httpHeaders: httpHeaders
          ), !tailResult.data.isEmpty {
            writeSpan(data: tailResult.data, atOffset: tailStart, forHashedKey: hashedKey)
          }
        }
      }
    }

    evictIfNeeded()
  }

  private func fetchRangeForPrecache(
    url: URL,
    hashedKey: String,
    range: ByteRange,
    httpHeaders: [String: String]
  ) async throws -> (data: Data, metadata: VideoCacheMetadata)? {
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    for (headerKey, headerValue) in httpHeaders {
      request.setValue(headerValue, forHTTPHeaderField: headerKey)
    }
    let endInclusive = range.offset + range.length - 1
    request.setValue("bytes=\(range.offset)-\(endInclusive)", forHTTPHeaderField: "Range")

    return try await withCheckedThrowingContinuation { continuation in
      let taskToken = UUID()
      let task = self.urlSession.dataTask(with: request) { [weak self] data, response, error in
        if let self {
          self.stateQueue.sync {
            if let existing = self.activeTasks[hashedKey], existing.token == taskToken {
              self.activeTasks.removeValue(forKey: hashedKey)
            }
          }
        }

        if let nsError = error as NSError?, nsError.domain == NSURLErrorDomain,
          nsError.code == NSURLErrorCancelled
        {
          // Cancellation is not an error.
          continuation.resume(returning: nil)
          return
        }

        if let error {
          continuation.resume(throwing: error)
          return
        }

        guard let httpResponse = response as? HTTPURLResponse else {
          continuation.resume(returning: nil)
          return
        }

        let statusCode = httpResponse.statusCode
        guard statusCode == 200 || statusCode == 206 else {
          continuation.resume(
            throwing: PigeonError(
              code: "precache_http_error",
              message:
                "Unexpected HTTP status \(statusCode) while precaching \(url.absoluteString)",
              details: nil
            )
          )
          return
        }

        let receivedData = data ?? Data()
        let isPartial = statusCode == 206
        let contentRange = httpResponse.value(forHTTPHeaderField: "Content-Range")
        let acceptRanges = httpResponse.value(forHTTPHeaderField: "Accept-Ranges")?.lowercased()
        let byteRangeSupported = isPartial || acceptRanges == "bytes"

        let totalLength: Int64
        if let parsedTotal = VideoCacheManager.parseTotalLength(fromContentRange: contentRange) {
          totalLength = parsedTotal
        } else if httpResponse.expectedContentLength > 0 {
          totalLength = httpResponse.expectedContentLength
        } else {
          totalLength = Int64(receivedData.count)
        }

        let mimeType =
          httpResponse.mimeType ?? httpResponse.value(forHTTPHeaderField: "Content-Type")
        let contentType = VideoCacheManager.uti(forMimeType: mimeType, fallbackURL: url)
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        let metadata = VideoCacheMetadata(
          contentLength: totalLength,
          contentType: contentType,
          byteRangeSupported: byteRangeSupported,
          lastAccessEpochMs: nowMs
        )

        // If server ignored Range (HTTP 200), cap stored prefix to requested range length.
        let boundedData: Data
        if !isPartial && range.offset == 0 && Int64(receivedData.count) > range.length {
          boundedData = receivedData.prefix(Int(range.length))
        } else {
          boundedData = receivedData
        }

        continuation.resume(returning: (boundedData, metadata))
      }
      self.stateQueue.sync {
        // Cancel any previous in-flight precache for the same key.
        if let previousEntry = self.activeTasks.removeValue(forKey: hashedKey) {
          previousEntry.task.cancel()
        }
        self.activeTasks[hashedKey] = (token: taskToken, task: task)
      }

      task.resume()
    }
  }

  // MARK: - HLS Pre-Caching

  private func precacheHLS(
    url: URL,
    hashedKey: String,
    httpHeaders: [String: String]
  ) async throws {
    // If already cached on disk, complete immediately.
    if cachedHLSAssetURL(forURI: url.absoluteString, cacheKey: nil) != nil {
      return
    }

    #if os(iOS) && !targetEnvironment(simulator)
      try await withCheckedThrowingContinuation {
        (continuation: CheckedContinuation<Void, Error>) in
        let options: [String: Any]? =
          httpHeaders.isEmpty ? nil : ["AVURLAssetHTTPHeaderFieldsKey": httpHeaders]
        let asset = AVURLAsset(url: url, options: options)
        let downloadOptions: [String: Any] = [
          AVAssetDownloadTaskMinimumRequiredMediaBitrateKey: 265_000
        ]

        guard
          let task = hlsDownloadSession.makeAssetDownloadTask(
            asset: asset,
            assetTitle: hashedKey,
            assetArtworkData: nil,
            options: downloadOptions
          )
        else {
          continuation.resume()
          return
        }

        stateQueue.sync {
          if let existing = activeHLSTasks.removeValue(forKey: hashedKey) {
            hlsTaskToKey.removeValue(forKey: existing.taskIdentifier)
            existing.cancel()
          }
          if let previousContinuation = activeHLSContinuations.removeValue(forKey: hashedKey) {
            previousContinuation.resume()
          }
          activeHLSTasks[hashedKey] = task
          hlsTaskToKey[task.taskIdentifier] = hashedKey
          activeHLSContinuations[hashedKey] = continuation
        }

        task.resume()
      }
    #else
      // AVAssetDownloadURLSession is unsupported on macOS and iOS Simulator.
      // Gracefully bypass without throwing.
      return
    #endif
  }

  // MARK: - Sparse Disk Span Storage (Thread-Safe via ioQueue)

  func entryDirectory(forHashedKey hashedKey: String) -> URL {
    return cacheRootDirectory.appendingPathComponent(hashedKey, isDirectory: true)
  }

  private func spansDirectory(forHashedKey hashedKey: String) -> URL {
    return entryDirectory(forHashedKey: hashedKey).appendingPathComponent(
      VideoCacheManager.spansDirectoryName,
      isDirectory: true
    )
  }

  private func metadataURL(forHashedKey hashedKey: String) -> URL {
    return entryDirectory(forHashedKey: hashedKey).appendingPathComponent(
      VideoCacheManager.metadataFileName
    )
  }

  private func hlsIndexURL() -> URL {
    return cacheRootDirectory.appendingPathComponent(VideoCacheManager.hlsIndexFileName)
  }

  /// Reads serialized `VideoCacheMetadata` for the given key, if present.
  func metadata(forHashedKey hashedKey: String) -> VideoCacheMetadata? {
    return ioQueue.sync {
      let url = metadataURL(forHashedKey: hashedKey)
      guard let data = try? Data(contentsOf: url) else {
        return nil
      }
      return try? JSONDecoder().decode(VideoCacheMetadata.self, from: data)
    }
  }

  /// Persists `VideoCacheMetadata` for the given key.
  func saveMetadata(_ metadata: VideoCacheMetadata, forHashedKey hashedKey: String) {
    ioQueue.sync {
      let dir = entryDirectory(forHashedKey: hashedKey)
      try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
      if let data = try? JSONEncoder().encode(metadata) {
        try? data.write(to: metadataURL(forHashedKey: hashedKey), options: .atomic)
      }
    }
  }

  /// Updates `lastAccessEpochMs` in `metadata.json` for LRU tracking.
  func touchLastAccess(forHashedKey hashedKey: String) {
    ioQueue.sync {
      let url = metadataURL(forHashedKey: hashedKey)
      guard let data = try? Data(contentsOf: url),
        var meta = try? JSONDecoder().decode(VideoCacheMetadata.self, from: data)
      else {
        return
      }
      meta.lastAccessEpochMs = Int64(Date().timeIntervalSince1970 * 1000)
      if let updated = try? JSONEncoder().encode(meta) {
        try? updated.write(to: url, options: .atomic)
      }
    }
  }

  /// Lists all cached byte spans currently persisted for `hashedKey`.
  func cachedSpans(forHashedKey hashedKey: String) -> [ByteRange] {
    return ioQueue.sync {
      return cachedSpansUnlocked(forHashedKey: hashedKey)
    }
  }

  /// Returns `true` if `range` is completely covered by cached spans on disk.
  func isRangeCached(_ range: ByteRange, forHashedKey hashedKey: String) -> Bool {
    guard !range.isEmpty else {
      return true
    }
    return ioQueue.sync {
      let spans = cachedSpansUnlocked(forHashedKey: hashedKey)
      return ByteRange.missingSubranges(within: range, cached: spans).isEmpty
    }
  }

  /// Returns `true` if the prefix `[0, min(targetBytes, contentLength))` is already cached.
  func isPrefixCached(targetBytes: Int64, hashedKey: String) -> Bool {
    return ioQueue.sync {
      let url = metadataURL(forHashedKey: hashedKey)
      guard let data = try? Data(contentsOf: url),
        let meta = try? JSONDecoder().decode(VideoCacheMetadata.self, from: data)
      else {
        return false
      }
      let effectiveLength: Int64
      if meta.contentLength > 0 {
        effectiveLength = min(targetBytes, meta.contentLength)
      } else {
        effectiveLength = targetBytes
      }
      let needed = ByteRange(offset: 0, length: effectiveLength)
      let spans = cachedSpansUnlocked(forHashedKey: hashedKey)
      return ByteRange.missingSubranges(within: needed, cached: spans).isEmpty
    }
  }

  /// Writes `data` at `offset` for `hashedKey`, coalescing any overlapping or adjacent
  /// spans on disk while preserving disjoint spans (such as a tail `moov` span).
  func writeSpan(data: Data, atOffset offset: Int64, forHashedKey hashedKey: String) {
    guard !data.isEmpty, offset >= 0 else {
      return
    }
    ioQueue.sync {
      let spansDir = spansDirectory(forHashedKey: hashedKey)
      try? fileManager.createDirectory(at: spansDir, withIntermediateDirectories: true)

      let newRange = ByteRange(offset: offset, length: Int64(data.count))
      let existingSpans = cachedSpansUnlocked(forHashedKey: hashedKey)

      // Find all existing spans that overlap or touch `newRange`.
      let overlapping = existingSpans.filter { span in
        span.offset <= newRange.endOffset && span.endOffset >= newRange.offset
      }

      if overlapping.isEmpty {
        let fileURL = spanFileURL(for: newRange, in: spansDir)
        try? data.write(to: fileURL, options: .atomic)
        return
      }

      // Coalesce overlapping/adjacent spans into a single merged span file.
      let mergedStart = min(newRange.offset, overlapping.map(\.offset).min() ?? newRange.offset)
      let mergedEnd = max(
        newRange.endOffset, overlapping.map(\.endOffset).max() ?? newRange.endOffset)
      let mergedLength = Int(mergedEnd - mergedStart)
      var mergedBuffer = Data(count: mergedLength)

      // Copy existing overlapping spans into the merged buffer first.
      for span in overlapping {
        let existingURL = spanFileURL(for: span, in: spansDir)
        if let existingData = try? Data(contentsOf: existingURL) {
          let destOffset = Int(span.offset - mergedStart)
          let copyCount = min(existingData.count, mergedLength - destOffset)
          if copyCount > 0 {
            mergedBuffer.replaceSubrange(
              destOffset..<(destOffset + copyCount),
              with: existingData.prefix(copyCount)
            )
          }
        }
      }

      // Overlay the new data.
      let newDestOffset = Int(newRange.offset - mergedStart)
      mergedBuffer.replaceSubrange(
        newDestOffset..<(newDestOffset + data.count),
        with: data
      )

      let mergedRange = ByteRange(offset: mergedStart, length: Int64(mergedLength))
      let mergedURL = spanFileURL(for: mergedRange, in: spansDir)
      try? mergedBuffer.write(to: mergedURL, options: .atomic)

      // Remove old superseded span files (skipping if the filename matches mergedURL).
      for span in overlapping {
        let oldURL = spanFileURL(for: span, in: spansDir)
        if oldURL != mergedURL {
          try? fileManager.removeItem(at: oldURL)
        }
      }
    }
  }

  /// Reads cached bytes for `range` from disk.
  ///
  /// Returns `nil` if any portion of `range` is missing from disk.
  func readSpan(range: ByteRange, forHashedKey hashedKey: String) -> Data? {
    guard !range.isEmpty else {
      return Data()
    }
    return ioQueue.sync {
      let spansDir = spansDirectory(forHashedKey: hashedKey)
      let spans = cachedSpansUnlocked(forHashedKey: hashedKey)
      guard ByteRange.missingSubranges(within: range, cached: spans).isEmpty else {
        return nil
      }

      var result = Data()
      result.reserveCapacity(Int(range.length))
      var cursor = range.offset
      let targetEnd = range.endOffset

      for span in spans {
        if span.endOffset <= cursor {
          continue
        }
        if span.offset >= targetEnd {
          break
        }
        let readStart = max(cursor, span.offset)
        let readEnd = min(targetEnd, span.endOffset)
        let readLength = Int(readEnd - readStart)
        guard readLength > 0 else {
          continue
        }

        let fileURL = spanFileURL(for: span, in: spansDir)
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else {
          return nil
        }
        defer { try? handle.close() }

        let relativeOffset = UInt64(readStart - span.offset)
        do {
          try handle.seek(toOffset: relativeOffset)
          guard let chunk = try handle.read(upToCount: readLength), chunk.count == readLength
          else {
            return nil
          }
          result.append(chunk)
        } catch {
          return nil
        }

        cursor = readEnd
        if cursor >= targetEnd {
          break
        }
      }

      return cursor == targetEnd ? result : nil
    }
  }

  /// Computes total bytes used by all entries under `cacheRootDirectory`.
  func totalCacheSizeBytes() -> Int64 {
    return ioQueue.sync {
      return totalCacheSizeUnlocked()
    }
  }

  /// Evicts least-recently-used cache entries until total disk usage is at or below
  /// `maxCacheSizeBytes`.
  func evictIfNeeded() {
    ioQueue.sync {
      var totalSize = totalCacheSizeUnlocked()
      guard totalSize > maxCacheSizeBytes else {
        return
      }

      guard
        let contents = try? fileManager.contentsOfDirectory(
          at: cacheRootDirectory,
          includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
          options: [.skipsHiddenFiles]
        )
      else {
        return
      }

      struct CacheEntryInfo {
        let directory: URL
        let lastAccessEpochMs: Int64
        let sizeBytes: Int64
      }

      var entries: [CacheEntryInfo] = []
      for url in contents {
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        guard isDir else {
          continue
        }
        let size = directorySizeUnlocked(at: url)
        let metaURL = url.appendingPathComponent(VideoCacheManager.metadataFileName)
        let lastAccess: Int64
        if let metaData = try? Data(contentsOf: metaURL),
          let meta = try? JSONDecoder().decode(VideoCacheMetadata.self, from: metaData)
        {
          lastAccess = meta.lastAccessEpochMs
        } else {
          let modDate =
            (try? url.resourceValues(forKeys: [.contentModificationDateKey])
              .contentModificationDate) ?? Date.distantPast
          lastAccess = Int64(modDate.timeIntervalSince1970 * 1000)
        }
        entries.append(
          CacheEntryInfo(directory: url, lastAccessEpochMs: lastAccess, sizeBytes: size))
      }

      // Sort oldest-accessed first.
      entries.sort { $0.lastAccessEpochMs < $1.lastAccessEpochMs }

      for entry in entries {
        if totalSize <= maxCacheSizeBytes {
          break
        }
        try? fileManager.removeItem(at: entry.directory)
        totalSize -= entry.sizeBytes
      }
    }
  }

  // MARK: - Private Disk Helpers (Must Be Called on ioQueue)

  private func cachedSpansUnlocked(forHashedKey hashedKey: String) -> [ByteRange] {
    let spansDir = spansDirectory(forHashedKey: hashedKey)
    guard
      let files = try? fileManager.contentsOfDirectory(
        at: spansDir,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles]
      )
    else {
      return []
    }

    var spans: [ByteRange] = []
    for fileURL in files where fileURL.pathExtension == "bin" {
      let stem = fileURL.deletingPathExtension().lastPathComponent
      let parts = stem.split(separator: "_")
      guard parts.count == 2,
        let start = Int64(parts[0]),
        let end = Int64(parts[1]),
        end > start
      else {
        continue
      }
      spans.append(ByteRange(offset: start, length: end - start))
    }
    return spans.sorted()
  }

  private func spanFileURL(for range: ByteRange, in spansDir: URL) -> URL {
    return spansDir.appendingPathComponent("\(range.offset)_\(range.endOffset).bin")
  }

  private func totalCacheSizeUnlocked() -> Int64 {
    return directorySizeUnlocked(at: cacheRootDirectory)
  }

  private func directorySizeUnlocked(at url: URL) -> Int64 {
    guard
      let enumerator = fileManager.enumerator(
        at: url,
        includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
        options: [.skipsHiddenFiles]
      )
    else {
      return 0
    }
    var total: Int64 = 0
    for case let fileURL as URL in enumerator {
      if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
        values.isRegularFile == true,
        let fileSize = values.fileSize
      {
        total += Int64(fileSize)
      }
    }
    return total
  }

  private func loadHLSIndexUnlocked() -> [String: String] {
    guard let data = try? Data(contentsOf: hlsIndexURL()),
      let index = try? JSONDecoder().decode([String: String].self, from: data)
    else {
      return [:]
    }
    return index
  }

  private func saveHLSIndexUnlocked(_ index: [String: String]) {
    try? fileManager.createDirectory(at: cacheRootDirectory, withIntermediateDirectories: true)
    if let data = try? JSONEncoder().encode(index) {
      try? data.write(to: hlsIndexURL(), options: .atomic)
    }
  }

  /// Persists an HLS `.movpkg` mapping in `hls_index.json` (exposed internally for tests).
  func registerCachedHLSAsset(at localURL: URL, forURI uri: String, cacheKey: String?) {
    let rawKey = resolveKey(uri: uri, cacheKey: cacheKey)
    let hash = VideoCacheManager.hashedKey(for: rawKey)
    ioQueue.sync {
      var index = loadHLSIndexUnlocked()
      index[hash] = localURL.path
      saveHLSIndexUnlocked(index)
    }
  }
}

#if os(iOS) && !targetEnvironment(simulator)
  extension VideoCacheManager: AVAssetDownloadDelegate {
    func urlSession(
      _ session: URLSession,
      assetDownloadTask: AVAssetDownloadTask,
      didFinishDownloadingTo location: URL
    ) {
      let hashedKey = stateQueue.sync { () -> String? in
        hlsTaskDestinationURLs[assetDownloadTask.taskIdentifier] = location
        return hlsTaskToKey[assetDownloadTask.taskIdentifier]
      }
      if let hashedKey {
        ioQueue.sync {
          var index = loadHLSIndexUnlocked()
          let home = NSHomeDirectory()
          let path = location.path
          let relativePath = path.hasPrefix(home) ? String(path.dropFirst(home.count)) : path
          index[hashedKey] = relativePath
          saveHLSIndexUnlocked(index)
        }
      }
    }

    func urlSession(
      _ session: URLSession,
      assetDownloadTask: AVAssetDownloadTask,
      didLoad timeRange: CMTimeRange,
      totalTimeRangesLoaded loadedTimeRanges: [NSValue],
      timeRangeExpectedToLoad: CMTimeRange
    ) {
      var loadedSeconds = 0.0
      for value in loadedTimeRanges {
        let range = value.timeRangeValue
        loadedSeconds += CMTimeGetSeconds(range.duration)
      }
      if loadedSeconds >= VideoCacheManager.defaultHLSPreloadSeconds {
        // Initial HLS prefix downloaded; stop task cleanly.
        assetDownloadTask.cancel()
      }
    }

    func urlSession(
      _ session: URLSession,
      task: URLSessionTask,
      didCompleteWithError error: Error?
    ) {
      let continuation = stateQueue.sync { () -> CheckedContinuation<Void, Error>? in
        guard let hashedKey = hlsTaskToKey.removeValue(forKey: task.taskIdentifier) else {
          return nil
        }
        hlsTaskDestinationURLs.removeValue(forKey: task.taskIdentifier)
        activeHLSTasks.removeValue(forKey: hashedKey)
        return activeHLSContinuations.removeValue(forKey: hashedKey)
      }

      guard let continuation else {
        return
      }

      if let nsError = error as NSError?, nsError.domain == NSURLErrorDomain,
        nsError.code == NSURLErrorCancelled
      {
        continuation.resume()
      } else if let error {
        continuation.resume(throwing: error)
      } else {
        continuation.resume()
      }
    }
  }
#endif
