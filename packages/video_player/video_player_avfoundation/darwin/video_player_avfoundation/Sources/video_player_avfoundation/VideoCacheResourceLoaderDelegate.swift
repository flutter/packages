// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import Foundation

/// Protocol abstracting `AVAssetResourceLoadingContentInformationRequest` for unit testing.
protocol ContentInformationRequestHandling: AnyObject {
  var contentType: String? { get set }
  var contentLength: Int64 { get set }
  var isByteRangeAccessSupported: Bool { get set }
}

/// Protocol abstracting `AVAssetResourceLoadingDataRequest` for unit testing.
protocol DataRequestHandling: AnyObject {
  var requestedOffset: Int64 { get }
  var requestedLength: Int { get }
  var currentOffset: Int64 { get }
  var requestsAllDataToEndOfResource: Bool { get }
  func respond(with data: Data)
}

/// Protocol abstracting `AVAssetResourceLoadingRequest` for unit testing.
protocol ResourceLoadingRequestHandling: AnyObject {
  var requestIdentifier: ObjectIdentifier { get }
  var contentInfoHandler: ContentInformationRequestHandling? { get }
  var dataRequestHandler: DataRequestHandling? { get }
  var isCancelled: Bool { get }
  func finishLoading()
  func finishLoading(with error: Error?)
}

extension AVAssetResourceLoadingContentInformationRequest: ContentInformationRequestHandling {}

extension AVAssetResourceLoadingDataRequest: DataRequestHandling {}

extension AVAssetResourceLoadingRequest: ResourceLoadingRequestHandling {
  var requestIdentifier: ObjectIdentifier {
    return ObjectIdentifier(self)
  }

  var contentInfoHandler: ContentInformationRequestHandling? {
    return contentInformationRequest
  }

  var dataRequestHandler: DataRequestHandling? {
    return dataRequest
  }
}

/// `AVAssetResourceLoaderDelegate` that intercepts progressive HTTP/HTTPS video requests
/// rewritten to the `flutter-video-cache` scheme, serving pre-cached spans immediately
/// from disk and streaming uncached gaps from the network while persisting them.
final class VideoCacheResourceLoaderDelegate: NSObject, AVAssetResourceLoaderDelegate,
  @unchecked Sendable
{
  /// Custom URL scheme used to force `AVURLAsset` to invoke this delegate.
  static let customScheme = "flutter-video-cache"

  /// Chunk size used when reading cached spans from disk to feed `dataRequest` (256 KB).
  static let diskReadChunkSize: Int64 = 256 * 1024

  /// Dedicated serial dispatch queue for `AVAssetResourceLoader` callbacks.
  let loaderQueue = DispatchQueue(
    label: "dev.flutter.video_player.resource_loader",
    qos: .userInitiated
  )

  let originalURL: URL
  let cacheKey: String?
  let httpHeaders: [String: String]

  private let hashedKey: String
  private let cacheManager: VideoCacheManager
  private let urlSession: URLSession

  private var activeTasksByRequest: [ObjectIdentifier: URLSessionDataTask] = [:]
  private var cancelledRequests: Set<ObjectIdentifier> = []

  init(
    originalURL: URL,
    cacheKey: String?,
    httpHeaders: [String: String],
    cacheManager: VideoCacheManager = .shared,
    urlSession: URLSession? = nil
  ) {
    self.originalURL = originalURL
    self.cacheKey = cacheKey
    self.httpHeaders = httpHeaders
    let rawKey = cacheManager.resolveKey(uri: originalURL.absoluteString, cacheKey: cacheKey)
    self.hashedKey = VideoCacheManager.hashedKey(for: rawKey)
    self.cacheManager = cacheManager
    if let urlSession {
      self.urlSession = urlSession
    } else {
      let config = URLSessionConfiguration.default
      config.requestCachePolicy = .reloadIgnoringLocalCacheData
      config.urlCache = nil
      self.urlSession = URLSession(configuration: config)
    }
    super.init()
  }

  // MARK: - Custom Scheme Rewrite Helpers

  /// Rewrites an `http://` or `https://` URL to `flutter-video-cache://<scheme>/<rest>`.
  ///
  /// Returns `nil` for non-HTTP(S) URLs.
  static func cacheURL(from originalURL: URL) -> URL? {
    guard let scheme = originalURL.scheme?.lowercased(),
      scheme == "http" || scheme == "https"
    else {
      return nil
    }
    let prefix = "\(scheme)://"
    let absolute = originalURL.absoluteString
    guard absolute.lowercased().hasPrefix(prefix) else {
      return nil
    }
    let remainder = String(absolute.dropFirst(prefix.count))
    return URL(string: "\(customScheme)://\(scheme)/\(remainder)")
  }

  /// Restores the original `http://` or `https://` URL from a `flutter-video-cache://` URL.
  static func originalURL(from cacheURL: URL) -> URL? {
    guard cacheURL.scheme?.lowercased() == customScheme else {
      return nil
    }
    let prefix = "\(customScheme)://"
    let absolute = cacheURL.absoluteString
    guard absolute.lowercased().hasPrefix(prefix) else {
      return nil
    }
    let withoutCustomScheme = String(absolute.dropFirst(prefix.count))
    guard let slashIndex = withoutCustomScheme.firstIndex(of: "/") else {
      return nil
    }
    let originalScheme = String(withoutCustomScheme[..<slashIndex])
    let remainder = String(withoutCustomScheme[withoutCustomScheme.index(after: slashIndex)...])
    guard originalScheme == "http" || originalScheme == "https" else {
      return nil
    }
    return URL(string: "\(originalScheme)://\(remainder)")
  }

  // MARK: - AVAssetResourceLoaderDelegate

  func resourceLoader(
    _ resourceLoader: AVAssetResourceLoader,
    shouldWaitForLoadingOfRequestedResource loadingRequest: AVAssetResourceLoadingRequest
  ) -> Bool {
    handleLoadingRequest(loadingRequest)
    return true
  }

  func resourceLoader(
    _ resourceLoader: AVAssetResourceLoader,
    didCancel loadingRequest: AVAssetResourceLoadingRequest
  ) {
    cancelLoadingRequest(loadingRequest)
  }

  // MARK: - Request Handling (Testable via ResourceLoadingRequestHandling)

  func handleLoadingRequest(_ loadingRequest: ResourceLoadingRequestHandling) {
    loaderQueue.async { [weak self] in
      guard let self else {
        return
      }
      let requestId = loadingRequest.requestIdentifier
      if self.cancelledRequests.contains(requestId) || loadingRequest.isCancelled {
        return
      }

      self.cacheManager.touchLastAccess(forHashedKey: self.hashedKey)

      // Step A: Ensure content information is available if requested or if we need contentLength
      // to resolve `requestsAllDataToEndOfResource`.
      let existingMetadata = self.cacheManager.metadata(forHashedKey: self.hashedKey)
      let needsProbe =
        existingMetadata == nil
        && (loadingRequest.contentInfoHandler != nil
          || loadingRequest.dataRequestHandler?.requestsAllDataToEndOfResource == true)

      if needsProbe {
        self.probeMetadata(for: loadingRequest) { [weak self] result in
          guard let self else {
            return
          }
          self.loaderQueue.async {
            if self.isRequestCancelled(loadingRequest) {
              self.cleanupRequest(requestId)
              return
            }
            switch result {
            case .success(let metadata):
              self.populateContentInfo(metadata, on: loadingRequest)
              self.fulfillDataRequest(for: loadingRequest, metadata: metadata)
            case .failure(let error):
              self.cleanupRequest(requestId)
              loadingRequest.finishLoading(with: error)
            }
          }
        }
        return
      }

      if let existingMetadata {
        self.populateContentInfo(existingMetadata, on: loadingRequest)
      }
      self.fulfillDataRequest(for: loadingRequest, metadata: existingMetadata)
    }
  }

  func cancelLoadingRequest(_ loadingRequest: ResourceLoadingRequestHandling) {
    let requestId = loadingRequest.requestIdentifier
    loaderQueue.async { [weak self] in
      guard let self else {
        return
      }
      self.cancelledRequests.insert(requestId)
      if let task = self.activeTasksByRequest.removeValue(forKey: requestId) {
        task.cancel()
      }
    }
  }

  /// Cancels all in-flight network requests owned by this delegate (called on player disposal).
  func cancelAllRequests() {
    loaderQueue.async { [weak self] in
      guard let self else {
        return
      }
      for (_, task) in self.activeTasksByRequest {
        task.cancel()
      }
      self.activeTasksByRequest.removeAll()
      self.cancelledRequests.removeAll()
    }
  }

  // MARK: - Private Implementation

  private func isRequestCancelled(_ loadingRequest: ResourceLoadingRequestHandling) -> Bool {
    return loadingRequest.isCancelled
      || cancelledRequests.contains(loadingRequest.requestIdentifier)
  }

  private func cleanupRequest(_ requestId: ObjectIdentifier) {
    activeTasksByRequest.removeValue(forKey: requestId)
    cancelledRequests.remove(requestId)
  }

  private func populateContentInfo(
    _ metadata: VideoCacheMetadata,
    on loadingRequest: ResourceLoadingRequestHandling
  ) {
    guard let contentInfo = loadingRequest.contentInfoHandler else {
      return
    }
    contentInfo.contentType = metadata.contentType
    contentInfo.contentLength = metadata.contentLength
    contentInfo.isByteRangeAccessSupported = metadata.byteRangeSupported
  }

  private func probeMetadata(
    for loadingRequest: ResourceLoadingRequestHandling,
    completion: @escaping (Result<VideoCacheMetadata, Error>) -> Void
  ) {
    var request = makeBaseURLRequest()
    request.setValue("bytes=0-1", forHTTPHeaderField: "Range")

    let requestId = loadingRequest.requestIdentifier
    let task = urlSession.dataTask(with: request) { [weak self] data, response, error in
      guard let self else {
        return
      }
      if let nsError = error as NSError?, nsError.domain == NSURLErrorDomain,
        nsError.code == NSURLErrorCancelled
      {
        return
      }
      if let error {
        completion(.failure(error))
        return
      }
      guard let httpResponse = response as? HTTPURLResponse else {
        completion(
          .failure(
            NSError(
              domain: NSURLErrorDomain,
              code: NSURLErrorBadServerResponse,
              userInfo: nil
            )))
        return
      }

      let isPartial = httpResponse.statusCode == 206
      let contentRange = httpResponse.value(forHTTPHeaderField: "Content-Range")
      let acceptRanges = httpResponse.value(forHTTPHeaderField: "Accept-Ranges")?.lowercased()
      let byteRangeSupported = isPartial || acceptRanges == "bytes"

      let totalLength: Int64
      if let parsed = VideoCacheManager.parseTotalLength(fromContentRange: contentRange) {
        totalLength = parsed
      } else if httpResponse.expectedContentLength > 0 {
        totalLength = httpResponse.expectedContentLength
      } else {
        totalLength = Int64(data?.count ?? 0)
      }

      let mimeType =
        httpResponse.mimeType ?? httpResponse.value(forHTTPHeaderField: "Content-Type")
      let contentType = VideoCacheManager.uti(forMimeType: mimeType, fallbackURL: self.originalURL)
      let metadata = VideoCacheMetadata(
        contentLength: totalLength,
        contentType: contentType,
        byteRangeSupported: byteRangeSupported,
        lastAccessEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
      )

      self.cacheManager.saveMetadata(metadata, forHashedKey: self.hashedKey)
      if isPartial, let data, !data.isEmpty {
        self.cacheManager.writeSpan(data: data, atOffset: 0, forHashedKey: self.hashedKey)
      }

      completion(.success(metadata))
    }

    activeTasksByRequest[requestId] = task
    task.resume()
  }

  private func fulfillDataRequest(
    for loadingRequest: ResourceLoadingRequestHandling,
    metadata: VideoCacheMetadata?
  ) {
    let requestId = loadingRequest.requestIdentifier

    guard let dataRequest = loadingRequest.dataRequestHandler else {
      cleanupRequest(requestId)
      loadingRequest.finishLoading()
      return
    }

    let startOffset = dataRequest.currentOffset
    let requestedLength: Int64
    if dataRequest.requestsAllDataToEndOfResource,
      let contentLength = metadata?.contentLength,
      contentLength > startOffset
    {
      requestedLength = contentLength - startOffset
    } else {
      let rawLength = Int64(dataRequest.requestedLength)
      if let contentLength = metadata?.contentLength, contentLength > 0 {
        requestedLength = min(rawLength, max(0, contentLength - startOffset))
      } else {
        requestedLength = rawLength
      }
    }

    guard requestedLength > 0 else {
      cleanupRequest(requestId)
      loadingRequest.finishLoading()
      return
    }

    let requestedRange = ByteRange(offset: startOffset, length: requestedLength)
    let cachedSpans = cacheManager.cachedSpans(forHashedKey: hashedKey)
    let slices = ByteRange.orderedSlices(for: requestedRange, cached: cachedSpans)

    processSlices(
      slices,
      index: 0,
      loadingRequest: loadingRequest,
      dataRequest: dataRequest
    )
  }

  private func processSlices(
    _ slices: [SpanSlice],
    index: Int,
    loadingRequest: ResourceLoadingRequestHandling,
    dataRequest: DataRequestHandling
  ) {
    let requestId = loadingRequest.requestIdentifier
    if isRequestCancelled(loadingRequest) {
      cleanupRequest(requestId)
      return
    }

    guard index < slices.count else {
      cleanupRequest(requestId)
      loadingRequest.finishLoading()
      return
    }

    switch slices[index] {
    case .cached(let range):
      // Serve cached bytes directly from disk in 256 KB chunks.
      var cursor = range.offset
      let end = range.endOffset
      while cursor < end {
        if isRequestCancelled(loadingRequest) {
          cleanupRequest(requestId)
          return
        }
        let chunkLen = min(VideoCacheResourceLoaderDelegate.diskReadChunkSize, end - cursor)
        let chunkRange = ByteRange(offset: cursor, length: chunkLen)
        if let chunkData = cacheManager.readSpan(range: chunkRange, forHashedKey: hashedKey) {
          dataRequest.respond(with: chunkData)
          cursor += chunkLen
        } else {
          // Span was evicted concurrently; fall back to fetching the remaining slice from network.
          let remaining = ByteRange(offset: cursor, length: end - cursor)
          fetchUncachedSlice(
            remaining,
            loadingRequest: loadingRequest,
            dataRequest: dataRequest
          ) { [weak self] error in
            guard let self else {
              return
            }
            self.loaderQueue.async {
              if let error {
                self.cleanupRequest(requestId)
                loadingRequest.finishLoading(with: error)
                return
              }
              self.processSlices(
                slices,
                index: index + 1,
                loadingRequest: loadingRequest,
                dataRequest: dataRequest
              )
            }
          }
          return
        }
      }

      processSlices(
        slices,
        index: index + 1,
        loadingRequest: loadingRequest,
        dataRequest: dataRequest
      )

    case .uncached(let range):
      fetchUncachedSlice(
        range,
        loadingRequest: loadingRequest,
        dataRequest: dataRequest
      ) { [weak self] error in
        guard let self else {
          return
        }
        self.loaderQueue.async {
          if self.isRequestCancelled(loadingRequest) {
            self.cleanupRequest(requestId)
            return
          }
          if let error {
            self.cleanupRequest(requestId)
            loadingRequest.finishLoading(with: error)
            return
          }
          self.processSlices(
            slices,
            index: index + 1,
            loadingRequest: loadingRequest,
            dataRequest: dataRequest
          )
        }
      }
    }
  }

  private func fetchUncachedSlice(
    _ range: ByteRange,
    loadingRequest: ResourceLoadingRequestHandling,
    dataRequest: DataRequestHandling,
    completion: @escaping (Error?) -> Void
  ) {
    var request = makeBaseURLRequest()
    let endInclusive = range.offset + range.length - 1
    request.setValue("bytes=\(range.offset)-\(endInclusive)", forHTTPHeaderField: "Range")

    let requestId = loadingRequest.requestIdentifier
    let task = urlSession.dataTask(with: request) { [weak self] data, response, error in
      guard let self else {
        return
      }

      if let nsError = error as NSError?, nsError.domain == NSURLErrorDomain,
        nsError.code == NSURLErrorCancelled
      {
        return
      }

      if let error {
        completion(error)
        return
      }

      guard let httpResponse = response as? HTTPURLResponse else {
        completion(
          NSError(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse, userInfo: nil))
        return
      }

      let statusCode = httpResponse.statusCode
      guard statusCode == 200 || statusCode == 206 else {
        completion(
          NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorBadServerResponse,
            userInfo: [
              NSLocalizedDescriptionKey: "Unexpected HTTP status \(statusCode)"
            ]
          ))
        return
      }

      let receivedData = data ?? Data()
      let isPartial = statusCode == 206
      let contentRange = httpResponse.value(forHTTPHeaderField: "Content-Range")
      let acceptRanges = httpResponse.value(forHTTPHeaderField: "Accept-Ranges")?.lowercased()
      let byteRangeSupported = isPartial || acceptRanges == "bytes"

      if self.cacheManager.metadata(forHashedKey: self.hashedKey) == nil {
        let totalLength: Int64
        if let parsed = VideoCacheManager.parseTotalLength(fromContentRange: contentRange) {
          totalLength = parsed
        } else if httpResponse.expectedContentLength > 0 {
          totalLength = httpResponse.expectedContentLength
        } else {
          totalLength = Int64(receivedData.count)
        }
        let mimeType =
          httpResponse.mimeType ?? httpResponse.value(forHTTPHeaderField: "Content-Type")
        let contentType = VideoCacheManager.uti(
          forMimeType: mimeType, fallbackURL: self.originalURL)
        let metadata = VideoCacheMetadata(
          contentLength: totalLength,
          contentType: contentType,
          byteRangeSupported: byteRangeSupported,
          lastAccessEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
        )
        self.cacheManager.saveMetadata(metadata, forHashedKey: self.hashedKey)
        self.populateContentInfo(metadata, on: loadingRequest)
      }

      let sliceData: Data
      if isPartial {
        sliceData = receivedData
      } else {
        // Server ignored Range and returned HTTP 200 with full body.
        // Extract the requested slice if within bounds.
        let startIdx = Int(range.offset)
        let endIdx = min(receivedData.count, Int(range.endOffset))
        if startIdx < endIdx {
          sliceData = receivedData.subdata(in: startIdx..<endIdx)
        } else {
          sliceData = Data()
        }
      }

      if !sliceData.isEmpty {
        dataRequest.respond(with: sliceData)
        self.cacheManager.writeSpan(
          data: sliceData, atOffset: range.offset, forHashedKey: self.hashedKey)
        self.cacheManager.evictIfNeeded()
      }

      completion(nil)
    }

    activeTasksByRequest[requestId] = task
    task.resume()
  }

  private func makeBaseURLRequest() -> URLRequest {
    var request = URLRequest(url: originalURL)
    request.httpMethod = "GET"
    for (key, value) in httpHeaders {
      request.setValue(value, forHTTPHeaderField: key)
    }
    return request
  }
}
