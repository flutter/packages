// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import GoogleMaps
import GoogleMapsUtils
import Testing

@testable import google_maps_flutter_ios_sdk10

class MockCATransaction: MapAnimationCATransactionProtocol {
  var beginCalled = false
  var commitCalled = false
  var animationDuration: CFTimeInterval = 0.0

  func begin() {
    beginCalled = true
  }

  func commit() {
    commitCalled = true
  }

  func setAnimationDuration(_ duration: CFTimeInterval) {
    animationDuration = duration
  }
}

// No-op implementation of FlutterBinaryMessenger.
class StubBinaryMessenger: NSObject, FlutterBinaryMessenger {
  func send(onChannel channel: String, message: Data?) {}
  func send(onChannel channel: String, message: Data?, binaryReply reply: FlutterBinaryReply?) {}
  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    return 0
  }
}

/// Records POI tap callbacks for unit tests.
class MockMapEventHandler: TestMapEventHandler {
  var lastTappedPointOfInterestPlaceIdentifier: String?
  private var pointOfInterestTapContinuation: CheckedContinuation<Void, Never>?

  func waitForPointOfInterestTap() async {
    if lastTappedPointOfInterestPlaceIdentifier != nil {
      return
    }
    await withCheckedContinuation { continuation in
      pointOfInterestTapContinuation = continuation
    }
  }

  override func didTapPointOfInterest(withPlaceIdentifier placeIdArg: String) async throws {
    lastTappedPointOfInterestPlaceIdentifier = placeIdArg
    pointOfInterestTapContinuation?.resume()
    pointOfInterestTapContinuation = nil
  }
}

/// Event handler whose callbacks stay suspended until `resumeAll()` is called, which keeps the
/// `Task`s that the controller starts for them in flight.
///
/// Callbacks are recorded by the delegate method that produces them, so a test can wait for the
/// specific callback it triggered rather than for any callback.
final class SuspendingMapEventHandler: TestMapEventHandler, @unchecked Sendable {
  private let lock = NSLock()
  private var suspendedMethods: Set<AnyHashable> = []
  private var continuations: [CheckedContinuation<Void, Never>] = []
  private var released = false

  private func suspend(for method: some Hashable & Sendable) async {
    await withCheckedContinuation { continuation in
      lock.lock()
      if released {
        lock.unlock()
        continuation.resume()
        return
      }
      suspendedMethods.insert(AnyHashable(method))
      continuations.append(continuation)
      lock.unlock()
    }
  }

  private func isSuspended(_ method: some Hashable & Sendable) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return suspendedMethods.contains(AnyHashable(method))
  }

  /// Returns whether the callback for `method` became suspended within `timeout`.
  ///
  /// Polls instead of waiting on a continuation so that a callback that is never delivered fails
  /// the test promptly instead of hanging it.
  func waitUntilSuspended(
    for method: some Hashable & Sendable, timeout: TimeInterval = 10
  ) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !isSuspended(method) && Date() < deadline {
      try? await Task.sleep(nanoseconds: 10_000_000)
    }
    return isSuspended(method)
  }

  /// Resumes all suspended callbacks, and lets any that arrive later complete immediately.
  func resumeAll() {
    lock.lock()
    released = true
    let pending = continuations
    continuations = []
    lock.unlock()
    for continuation in pending {
      continuation.resume()
    }
  }

  override func didStartCameraMove() async throws {
    await suspend(for: DartCallbackDelegateMethod.willMove)
  }
  override func didMoveCamera(to cameraPositionArg: PlatformCameraPosition) async throws {
    await suspend(for: DartCallbackDelegateMethod.didChangePosition)
  }
  override func didIdleCamera() async throws { await suspend(for: DartCallbackDelegateMethod.idle) }
  override func didTap(at positionArg: PlatformLatLng) async throws {
    await suspend(for: DartCallbackDelegateMethod.didTap)
  }
  override func didLongPress(at positionArg: PlatformLatLng) async throws {
    await suspend(for: DartCallbackDelegateMethod.didLongPress)
  }
  override func didTapPointOfInterest(withPlaceIdentifier placeIdArg: String) async throws {
    await suspend(for: DartCallbackDelegateMethod.didTapPointOfInterest)
  }

  override func didTapMarker(withIdentifier markerIdArg: String) async throws {
    await suspend(for: SubControllerCallback.markerTap)
  }
  override func didStartDragForMarker(
    withIdentifier markerIdArg: String, at positionArg: PlatformLatLng
  ) async throws {
    await suspend(for: SubControllerCallback.markerDragStart)
  }
  override func didDragMarker(withIdentifier markerIdArg: String, at positionArg: PlatformLatLng)
    async throws
  {
    await suspend(for: SubControllerCallback.markerDrag)
  }
  override func didEndDragForMarker(
    withIdentifier markerIdArg: String, at positionArg: PlatformLatLng
  ) async throws {
    await suspend(for: SubControllerCallback.markerDragEnd)
  }
  override func didTapInfoWindowOfMarker(withIdentifier markerIdArg: String) async throws {
    await suspend(for: SubControllerCallback.markerInfoWindowTap)
  }
  override func didTapCircle(withIdentifier circleIdArg: String) async throws {
    await suspend(for: SubControllerCallback.circleTap)
  }
  override func didTapPolygon(withIdentifier polygonIdArg: String) async throws {
    await suspend(for: SubControllerCallback.polygonTap)
  }
  override func didTapPolyline(withIdentifier polylineIdArg: String) async throws {
    await suspend(for: SubControllerCallback.polylineTap)
  }
  override func didTapCluster(_ clusterArg: PlatformCluster) async throws {
    await suspend(for: SubControllerCallback.clusterTap)
  }
  override func didTapGroundOverlay(withIdentifier groundOverlayIdArg: String) async throws {
    await suspend(for: SubControllerCallback.groundOverlayTap)
  }
}

/// The `GMSMapViewDelegate` methods that forward to the Dart callback handler from a `Task`.
enum DartCallbackDelegateMethod: CaseIterable, Sendable {
  case willMove, didChangePosition, idle, didTap, didLongPress, didTapPointOfInterest
}

/// The overlay controller methods that forward to the Dart callback handler from a `Task`.
enum SubControllerCallback: CaseIterable, Sendable {
  case markerTap, markerInfoWindowTap, markerDragStart, markerDrag, markerDragEnd, circleTap,
    polygonTap, polylineTap, clusterTap, groundOverlayTap
}

class StubPluginRegistrar: NSObject, FlutterPluginRegistrar {
  var engineIdentifier: Int64 { 0 }
  var viewController: UIViewController? { nil }
  func publish(_ value: NSObject) {}
  func addMethodCallDelegate(_ delegate: any FlutterPlugin, channel: FlutterMethodChannel) {}
  func addApplicationDelegate(_ delegate: any FlutterPlugin) {}
  func addSceneDelegate(_ delegate: any FlutterSceneLifeCycleDelegate) {}
  func lookupKey(forAsset asset: String) -> String { "" }
  func lookupKey(forAsset asset: String, fromPackage package: String) -> String { "" }
  func valuePublished(byPlugin pluginKey: String) -> NSObject? { nil }
  func messenger() -> any FlutterBinaryMessenger { StubBinaryMessenger() }
  func textures() -> any FlutterTextureRegistry { fatalError() }
  func register(_ factory: any FlutterPlatformViewFactory, withId factoryId: String) {}
  func register(
    _ factory: any FlutterPlatformViewFactory, withId factoryId: String,
    gestureRecognizersBlockingPolicy: FlutterPlatformViewGestureRecognizersBlockingPolicy
  ) {}
}

@MainActor struct GoogleMapsTests {

  @Test func plugin() {
    // Verify that creating an actual plugin instance succeeds.
    let _ = GoogleMapsPlugin()
  }

  @Test func frameObserver() {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let options = GMSMapViewOptions()
    options.frame = frame
    options.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)
    let mapView = PartiallyMockedMapView(options: options)
    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger()
    )

    for _ in 0..<10 {
      _ = controller.view()
    }
    #expect(mapView.frameObserverCount == 1)

    mapView.frame = frame
    #expect(mapView.frameObserverCount == 0)
  }

  @Test func handleResultTileDownsamplesWideGamutImages() throws {
    let controller = TileProviderController(
      tileOverlayIdentifier: "test",
      tileProvider: TestTileProvider(onTileCalled: {})
    )

    let bundle = Bundle(for: MockCATransaction.self)
    let imagePath = try #require(
      bundle.path(forResource: "widegamut", ofType: "png", inDirectory: "assets"))
    let wideGamutImage = try #require(UIImage(contentsOfFile: imagePath))

    let downsampledImage = try #require(controller.handleResultTile(wideGamutImage))

    let imageRef = try #require(downsampledImage.cgImage)
    let bitsPerComponent = imageRef.bitsPerComponent

    // non wide gamut images use 8 bit format
    #expect(bitsPerComponent == 8)
    #expect(imageRef.alphaInfo == .premultipliedLast)
  }

  @Test func animateCameraWithUpdate() throws {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = frame

    // Init camera with zero zoom.
    mapViewOptions.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)

    let mapView = PartiallyMockedMapView(options: mapViewOptions)

    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger()
    )

    let mockTransactionWrapper = MockCATransaction()
    controller.callHandler.transactionWrapper = mockTransactionWrapper

    let zoomTo = PlatformCameraUpdateZoomTo(zoom: 10.0)

    try controller.callHandler.animateCamera(zoomTo, duration: nil)
    #expect(mapView.didAnimateCamera)
    #expect(!mockTransactionWrapper.beginCalled)
    #expect(!mockTransactionWrapper.commitCalled)
  }

  @Test func animateCameraWithUpdateAndDuration() throws {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = frame

    // Init camera with zero zoom.
    mapViewOptions.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)

    let mapView = PartiallyMockedMapView(options: mapViewOptions)

    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger()
    )

    let mockTransactionWrapper = MockCATransaction()
    controller.callHandler.transactionWrapper = mockTransactionWrapper

    let zoomTo = PlatformCameraUpdateZoomTo(zoom: 10.0)

    let durationMilliseconds: Int64 = 100
    try controller.callHandler.animateCamera(zoomTo, duration: durationMilliseconds)
    #expect(mapView.didAnimateCamera)
    #expect(mockTransactionWrapper.beginCalled)
    #expect(mockTransactionWrapper.commitCalled)
    #expect(mockTransactionWrapper.animationDuration == Double(durationMilliseconds) / 1000)
  }

  @Test func didTapPOIForwardsPlaceIdentifierToCallbackApi() async {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = frame
    mapViewOptions.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)

    let mapView = PartiallyMockedMapView(options: mapViewOptions)

    let mapEventHandler = MockMapEventHandler()
    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger(),
      callbackHandler: mapEventHandler,
      tileProvider: mapEventHandler
    )

    async let poiTapReceived: Void = mapEventHandler.waitForPointOfInterestTap()
    controller.mapView(
      mapView,
      didTapPOIWithPlaceID: "place-123",
      name: "Test Place",
      location: CLLocationCoordinate2DMake(0, 0)
    )
    await poiTapReceived

    #expect(mapEventHandler.lastTappedPointOfInterestPlaceIdentifier == "place-123")
  }

  // The Tasks that deliver callbacks to Dart must not keep the controller alive: if one held the
  // last reference, the controller would be released (and its deinit run) on a background thread
  // when the Task finished, rather than on the platform thread.
  @Test(arguments: DartCallbackDelegateMethod.allCases)
  func dartCallbackTasksDoNotRetainController(method: DartCallbackDelegateMethod) async {
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    mapViewOptions.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)
    let mapView = PartiallyMockedMapView(options: mapViewOptions)
    let handler = SuspendingMapEventHandler()

    var controller: GoogleMapController? = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(trackCameraPosition: true),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger(),
      callbackHandler: handler,
      tileProvider: handler
    )
    weak var weakController = controller

    let coordinate = CLLocationCoordinate2D(latitude: 0, longitude: 0)
    switch method {
    case .willMove:
      controller?.mapView(mapView, willMove: true)
    case .didChangePosition:
      controller?.mapView(mapView, didChange: mapView.camera)
    case .idle:
      controller?.mapView(mapView, idleAt: mapView.camera)
    case .didTap:
      controller?.mapView(mapView, didTapAt: coordinate)
    case .didLongPress:
      controller?.mapView(mapView, didLongPressAt: coordinate)
    case .didTapPointOfInterest:
      controller?.mapView(
        mapView, didTapPOIWithPlaceID: "place-123", name: "Test Place", location: coordinate)
    }
    // The Task is now running, suspended inside the Dart callback.
    let delivered = await handler.waitUntilSuspended(for: method)
    #expect(delivered, "The \(method) callback never reached the Dart callback handler.")

    controller = nil
    #expect(weakController == nil, "The in-flight callback Task kept the controller alive.")

    handler.resumeAll()
  }

  // The overlay controllers (markers, circles, ...) also start a `Task` per callback. If the Task
  // captured the overlay controller, it would be released wherever the Task finished instead of
  // when the map is disposed.
  @Test(arguments: SubControllerCallback.allCases)
  func dartCallbackTasksDoNotRetainOverlayControllers(callback: SubControllerCallback) async {
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    mapViewOptions.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)
    let mapView = PartiallyMockedMapView(options: mapViewOptions)
    let handler = SuspendingMapEventHandler()

    var parameters = emptyCreationParameters()
    parameters.initialMarkers = [
      PlatformMarker(
        alpha: 1, anchor: PlatformPoint(x: 0, y: 0), consumeTapEvents: false, draggable: false,
        flat: false, icon: PlatformBitmapDefaultMarker(hue: 0),
        infoWindow: PlatformInfoWindow(title: "t", snippet: "s", anchor: PlatformPoint(x: 0, y: 0)),
        position: PlatformLatLng(latitude: 1, longitude: 1), rotation: 0, visible: true,
        zIndex: 0, markerId: "marker", clusterManagerId: nil, collisionBehavior: nil),
      PlatformMarker(
        alpha: 1, anchor: PlatformPoint(x: 0, y: 0), consumeTapEvents: false, draggable: false,
        flat: false, icon: PlatformBitmapDefaultMarker(hue: 0),
        infoWindow: PlatformInfoWindow(title: "t", snippet: "s", anchor: PlatformPoint(x: 0, y: 0)),
        position: PlatformLatLng(latitude: 1, longitude: 1), rotation: 0, visible: true,
        zIndex: 0, markerId: "clustered", clusterManagerId: "cluster-manager",
        collisionBehavior: nil),
    ]
    parameters.initialClusterManagers = [PlatformClusterManager(identifier: "cluster-manager")]
    parameters.initialGroundOverlays = [
      PlatformGroundOverlay(
        groundOverlayId: "ground-overlay", image: PlatformBitmapDefaultMarker(hue: 0),
        position: PlatformLatLng(latitude: 1, longitude: 1), bounds: nil,
        anchor: PlatformPoint(x: 0.5, y: 0.5), transparency: 0, bearing: 0, zIndex: 0,
        visible: true, clickable: true, zoomLevel: 14)
    ]
    parameters.initialCircles = [
      PlatformCircle(
        consumeTapEvents: false, fillColor: PlatformColor(red: 0, green: 0, blue: 0, alpha: 0),
        strokeColor: PlatformColor(red: 0, green: 0, blue: 0, alpha: 0), visible: true,
        strokeWidth: 0, zIndex: 0, center: PlatformLatLng(latitude: 1, longitude: 1), radius: 10,
        circleId: "circle")
    ]
    parameters.initialPolygons = [
      PlatformPolygon(
        polygonId: "polygon", consumesTapEvents: false,
        fillColor: PlatformColor(red: 0, green: 0, blue: 0, alpha: 0), geodesic: false,
        points: [], holes: [], visible: true,
        strokeColor: PlatformColor(red: 0, green: 0, blue: 0, alpha: 0), strokeWidth: 0, zIndex: 0)
    ]
    parameters.initialPolylines = [
      PlatformPolyline(
        polylineId: "polyline", consumesTapEvents: false,
        color: PlatformColor(red: 0, green: 0, blue: 0, alpha: 0), geodesic: false,
        jointType: .round, patterns: [], points: [], visible: true, width: 1, zIndex: 0)
    ]

    var controller: GoogleMapController? = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: parameters,
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger(),
      callbackHandler: handler,
      tileProvider: handler
    )
    weak var weakOverlayController: AnyObject?

    let location = CLLocationCoordinate2D(latitude: 1, longitude: 1)
    switch callback {
    case .markerTap, .markerInfoWindowTap, .markerDragStart, .markerDrag, .markerDragEnd:
      let markers = controller!.markersController
      weakOverlayController = markers
      switch callback {
      case .markerTap: _ = markers.didTapMarker(withIdentifier: "marker")
      case .markerInfoWindowTap: markers.didTapInfoWindowOfMarker(withIdentifier: "marker")
      case .markerDragStart:
        markers.didStartDraggingMarker(withIdentifier: "marker", location: location)
      case .markerDrag: markers.didDragMarker(withIdentifier: "marker", location: location)
      default: markers.didEndDraggingMarker(withIdentifier: "marker", location: location)
      }
    case .circleTap:
      weakOverlayController = controller!.circlesController
      controller!.circlesController.didTapCircle(withIdentifier: "circle")
    case .polygonTap:
      weakOverlayController = controller!.polygonsController
      controller!.polygonsController.didTapPolygon(withIdentifier: "polygon")
    case .polylineTap:
      weakOverlayController = controller!.polylinesController
      controller!.polylinesController.didTapPolyline(withIdentifier: "polyline")
    case .clusterTap:
      let clusterManagers = controller!.clusterManagersController
      weakOverlayController = clusterManagers
      let marker = controller!.markersController.markerIdentifierToController["clustered"]!.marker
      let cluster = GMUStaticCluster(position: location)
      cluster.addItem(marker)
      clusterManagers.didTap(cluster)
    case .groundOverlayTap:
      weakOverlayController = controller!.groundOverlaysController
      controller!.groundOverlaysController.didTapGroundOverlay(withIdentifier: "ground-overlay")
    }
    // The Task is now running, suspended inside the Dart callback.
    let delivered = await handler.waitUntilSuspended(for: callback)
    #expect(delivered, "The \(callback) callback never reached the Dart callback handler.")

    controller = nil
    #expect(
      weakOverlayController == nil, "The in-flight callback Task kept the overlay controller alive."
    )

    handler.resumeAll()
  }

  @Test func inspectorAPICameraPosition() throws {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let mapViewOptions = GMSMapViewOptions()
    mapViewOptions.frame = frame

    // Init camera with specific position.
    let initialCameraPosition = GMSCameraPosition(latitude: 37.7749, longitude: -122.4194, zoom: 10)
    mapViewOptions.camera = initialCameraPosition

    let mapView = PartiallyMockedMapView(options: mapViewOptions)

    let binaryMessenger = StubBinaryMessenger()
    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: binaryMessenger
    )

    let inspector = MapInspector(messenger: binaryMessenger, pigeonSuffix: "0")
    inspector.controller = controller

    let cameraPosition = try inspector.cameraPosition()

    #expect(cameraPosition.target.latitude == initialCameraPosition.target.latitude)
    #expect(cameraPosition.target.longitude == initialCameraPosition.target.longitude)
    #expect(Double(cameraPosition.zoom) == Double(initialCameraPosition.zoom))
  }

  /// Creates an empty creation parameters object for tests where the values don't matter, just that
  /// there's a valid object to pass in.
  private func emptyCreationParameters(trackCameraPosition: Bool? = nil)
    -> PlatformMapViewCreationParams
  {
    return PlatformMapViewCreationParams(
      initialCameraPosition: PlatformCameraPosition(
        bearing: 0.0,
        target: PlatformLatLng(latitude: 0.0, longitude: 0.0),
        tilt: 0.0,
        zoom: 0.0
      ),
      mapConfiguration: PlatformMapConfiguration(
        compassEnabled: nil,
        cameraTargetBounds: nil,
        mapType: nil,
        minMaxZoomPreference: nil,
        rotateGesturesEnabled: nil,
        scrollGesturesEnabled: nil,
        tiltGesturesEnabled: nil,
        trackCameraPosition: trackCameraPosition,
        zoomGesturesEnabled: nil,
        myLocationEnabled: nil,
        myLocationButtonEnabled: nil,
        padding: nil,
        indoorViewEnabled: nil,
        trafficEnabled: nil,
        buildingsEnabled: nil,
        markerType: .marker,
        mapId: nil,
        style: nil
      ),
      initialCircles: [],
      initialMarkers: [],
      initialPolygons: [],
      initialPolylines: [],
      initialHeatmaps: [],
      initialTileOverlays: [],
      initialClusterManagers: [],
      initialGroundOverlays: []
    )
  }

  @Test func frameObserverRemovedOnDeinitIfNeverFired() {
    let options = GMSMapViewOptions()
    options.frame = .zero
    options.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)
    let mapView = PartiallyMockedMapView(options: options)

    var controller: GoogleMapController? = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger()
    )

    #expect(mapView.frameObserverCount == 1)

    withExtendedLifetime(controller) {}
    // Deallocate the controller
    controller = nil

    #expect(mapView.frameObserverCount == 0)
  }

  @Test func styleErrorPersistsAcrossConfigUpdates() {
    let mapView = PartiallyMockedMapView(options: GMSMapViewOptions())
    let controller = GoogleMapController(
      mapView: mapView,
      viewIdentifier: 0,
      creationParameters: emptyCreationParameters(),
      assetProvider: TestAssetProvider(),
      binaryMessenger: StubBinaryMessenger()
    )

    // Set an invalid style to trigger an error
    _ = controller.setMapStyle("invalid json")
    #expect(controller.styleError != nil)

    // Update config without style
    let config = PlatformMapConfiguration(
      compassEnabled: true,
      cameraTargetBounds: nil,
      mapType: nil,
      minMaxZoomPreference: nil,
      rotateGesturesEnabled: nil,
      scrollGesturesEnabled: nil,
      tiltGesturesEnabled: nil,
      trackCameraPosition: nil,
      zoomGesturesEnabled: nil,
      myLocationEnabled: nil,
      myLocationButtonEnabled: nil,
      padding: nil,
      indoorViewEnabled: nil,
      trafficEnabled: nil,
      buildingsEnabled: nil,
      markerType: .marker,
      mapId: nil,
      style: nil
    )
    controller.interpretMapConfiguration(config)

    // The style error should still be present
    #expect(controller.styleError != nil)
  }
}
