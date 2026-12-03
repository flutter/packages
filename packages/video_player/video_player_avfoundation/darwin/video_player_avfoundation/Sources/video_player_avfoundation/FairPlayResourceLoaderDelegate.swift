// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AVFoundation
import Foundation

/// Services the FairPlay key requests that AVFoundation makes for a protected asset.
///
/// AVFoundation surfaces the `skd://` key URI from the HLS manifest as a resource loading request
/// rather than fetching it. This delegate answers those requests by fetching the application
/// certificate, generating the SPC, exchanging it for a CKC with the license server, and handing
/// the CKC back to AVFoundation.
///
/// Only the standard FairPlay exchange is implemented: the SPC is POSTed as an
/// `application/octet-stream` body, and the response body is used as the CKC as-is.
final class FairPlayResourceLoaderDelegate: NSObject, AVAssetResourceLoaderDelegate {
  /// The key URI scheme that AVFoundation hands to the resource loader for FairPlay content.
  private static let keyScheme = "skd"

  static let errorDomain = "dev.flutter.video_player.fairplay"

  enum ErrorCode: Int {
    case certificateUnavailable = 1
    case licenseUnavailable = 2
  }

  private let certificateURL: URL
  private let licenseURL: URL
  private let licenseHeaders: [String: String]
  private let contentId: String?
  private let session = URLSession(configuration: .default)

  /// The task currently servicing each in-flight loading request.
  ///
  /// A request is present exactly while it is being serviced, so this doubles as the record of
  /// which requests are still live: AVFoundation can cancel a request at any point, after which the
  /// request must not be finished. Keys are weak because AVFoundation owns the requests.
  ///
  /// Mutated from both the resource loader's queue and the URL session's queue, so all access is
  /// guarded by `lock`.
  private let tasksByRequest = NSMapTable<AVAssetResourceLoadingRequest, URLSessionTask>
    .weakToStrongObjects()
  private let lock = NSLock()

  /// Creates a delegate that fetches the application certificate from `certificateURL` and
  /// exchanges SPCs for CKCs at `licenseURL`.
  ///
  /// `licenseHeaders` are attached to each license request. If `contentId` is nil or empty, the
  /// content identifier is derived from the `skd://` URL of the request being serviced.
  init(
    certificateURL: URL,
    licenseURL: URL,
    licenseHeaders: [String: String],
    contentId: String?
  ) {
    self.certificateURL = certificateURL
    self.licenseURL = licenseURL
    self.licenseHeaders = licenseHeaders
    self.contentId = contentId
    super.init()
  }

  deinit {
    // Cancels any key exchange still in flight, and releases the session, which would otherwise
    // outlive the delegate until its requests time out.
    session.invalidateAndCancel()
  }

  // MARK: - AVAssetResourceLoaderDelegate

  func resourceLoader(
    _ resourceLoader: AVAssetResourceLoader,
    shouldWaitForLoadingOfRequestedResource loadingRequest: AVAssetResourceLoadingRequest
  ) -> Bool {
    guard loadingRequest.request.url?.scheme == Self.keyScheme else {
      // Not a FairPlay key request; let AVFoundation handle it as it normally would.
      return false
    }
    loadContentKey(for: loadingRequest)
    return true
  }

  func resourceLoader(
    _ resourceLoader: AVAssetResourceLoader,
    shouldWaitForRenewalOfRequestedResource renewalRequest: AVAssetResourceRenewalRequest
  ) -> Bool {
    return self.resourceLoader(
      resourceLoader, shouldWaitForLoadingOfRequestedResource: renewalRequest)
  }

  func resourceLoader(
    _ resourceLoader: AVAssetResourceLoader,
    didCancel loadingRequest: AVAssetResourceLoadingRequest
  ) {
    // AVFoundation gives up on the request when this is called - for example on seek, item
    // replacement, or teardown - so stop the exchange and make sure nothing finishes the request
    // afterwards.
    //
    // This is called on the resource loader's queue, but the key exchange's completion handlers
    // run on the URL session's delegate queue and may be about to finish this same request, so the
    // lookup and removal have to be synchronized with them.
    let task: URLSessionTask? = withLock {
      let task = tasksByRequest.object(forKey: loadingRequest)
      tasksByRequest.removeObject(forKey: loadingRequest)
      return task
    }
    task?.cancel()
  }

  // MARK: - Request tracking

  private func withLock<T>(_ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
  }

  /// Records `task` as the work in flight for `request`.
  private func track(_ request: AVAssetResourceLoadingRequest, task: URLSessionTask) {
    withLock { tasksByRequest.setObject(task, forKey: request) }
  }

  /// Returns whether `request` is still live, i.e. hasn't been cancelled.
  private func isTracking(_ request: AVAssetResourceLoadingRequest) -> Bool {
    return withLock { tasksByRequest.object(forKey: request) != nil }
  }

  /// Swaps in `task` as the work in flight for `request`, returning false if `request` was
  /// cancelled in the meantime, in which case `task` is not tracked and must not be started.
  private func replaceTask(for request: AVAssetResourceLoadingRequest, with task: URLSessionTask)
    -> Bool
  {
    return withLock {
      guard tasksByRequest.object(forKey: request) != nil else { return false }
      tasksByRequest.setObject(task, forKey: request)
      return true
    }
  }

  /// Stops tracking `request`, returning false if it was already cancelled, in which case the
  /// caller must not finish it.
  private func finishTracking(_ request: AVAssetResourceLoadingRequest) -> Bool {
    return withLock {
      guard tasksByRequest.object(forKey: request) != nil else { return false }
      tasksByRequest.removeObject(forKey: request)
      return true
    }
  }

  // MARK: - Key exchange

  /// Runs the FairPlay key exchange for `loadingRequest`, finishing the request with either the
  /// CKC or an error.
  private func loadContentKey(for loadingRequest: AVAssetResourceLoadingRequest) {
    // The closure holds the delegate weakly: the session retains its tasks, which retain this
    // closure, so capturing self strongly would keep the delegate - and through it the player item
    // - alive until the request completed or timed out.
    let task = session.dataTask(with: certificateURL) { [weak self] data, response, error in
      guard let self, self.isTracking(loadingRequest) else {
        // The player was torn down, or the request was cancelled, while the certificate was in
        // flight.
        return
      }
      if let validationError = Self.validate(
        data: data, response: response, error: error, code: .certificateUnavailable,
        description: "Unable to fetch the FairPlay application certificate")
      {
        if self.finishTracking(loadingRequest) {
          loadingRequest.finishLoading(with: validationError)
        }
        return
      }
      self.requestLicense(for: loadingRequest, certificate: data!)
    }
    // Tracked before starting so that a cancellation arriving immediately can find the task. This
    // runs on the resource loader's queue, the same queue cancellations arrive on, so the task
    // can't be cancelled between these two lines.
    track(loadingRequest, task: task)
    task.resume()
  }

  /// Generates the SPC for `loadingRequest` using `certificate`, exchanges it for a CKC, and
  /// finishes the request.
  private func requestLicense(
    for loadingRequest: AVAssetResourceLoadingRequest, certificate: Data
  ) {
    // The content ID defaults to the full skd:// URI that AVFoundation asked to resolve. Providers
    // differ on what they expect here: some key licenses on the whole URI, others on just the
    // identifier within it. Anything other than the full URI has to be supplied explicitly via
    // FairPlayDrmConfiguration.contentId.
    let resolvedContentId =
      (contentId?.isEmpty == false ? contentId : loadingRequest.request.url?.absoluteString) ?? ""

    let spcData: Data
    do {
      spcData = try loadingRequest.streamingContentKeyRequestData(
        forApp: certificate, contentIdentifier: Data(resolvedContentId.utf8), options: nil)
    } catch {
      if finishTracking(loadingRequest) {
        loadingRequest.finishLoading(with: error)
      }
      return
    }

    var licenseRequest = URLRequest(url: licenseURL)
    licenseRequest.httpMethod = "POST"
    licenseRequest.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
    for (name, value) in licenseHeaders {
      licenseRequest.setValue(value, forHTTPHeaderField: name)
    }
    licenseRequest.httpBody = spcData

    let task = session.dataTask(with: licenseRequest) { [weak self] data, response, error in
      guard let self, self.finishTracking(loadingRequest) else {
        // The player was torn down, or the request was cancelled, while the license was in
        // flight.
        return
      }
      if let validationError = Self.validate(
        data: data, response: response, error: error, code: .licenseUnavailable,
        description: "Unable to fetch the FairPlay license")
      {
        loadingRequest.finishLoading(with: validationError)
        return
      }
      loadingRequest.dataRequest?.respond(with: data!)
      loadingRequest.finishLoading()
    }
    // Unlike the certificate request, this runs on the session's queue rather than the resource
    // loader's, so the request may already have been cancelled.
    guard replaceTask(for: loadingRequest, with: task) else { return }
    task.resume()
  }

  // MARK: - Errors

  /// Returns an error to fail a key request with, using `underlyingError` as the cause if there is
  /// one.
  private static func fairPlayError(
    _ code: ErrorCode, _ description: String, underlyingError: Error? = nil
  ) -> NSError {
    var userInfo: [String: Any] = [NSLocalizedDescriptionKey: description]
    if let underlyingError {
      userInfo[NSUnderlyingErrorKey] = underlyingError
    }
    return NSError(domain: errorDomain, code: code.rawValue, userInfo: userInfo)
  }

  /// Returns the error in a response, or nil if it was a successful response with a non-empty
  /// body.
  private static func validate(
    data: Data?, response: URLResponse?, error: Error?, code: ErrorCode, description: String
  ) -> NSError? {
    if let error {
      return fairPlayError(code, description, underlyingError: error)
    }
    if let httpResponse = response as? HTTPURLResponse,
      !(200...299).contains(httpResponse.statusCode)
    {
      return fairPlayError(code, "\(description) (HTTP status \(httpResponse.statusCode))")
    }
    if data?.isEmpty ?? true {
      return fairPlayError(code, "\(description) (empty response)")
    }
    return nil
  }
}
