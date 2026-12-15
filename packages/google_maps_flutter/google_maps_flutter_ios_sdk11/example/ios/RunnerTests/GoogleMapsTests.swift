// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import Flutter
import GoogleMaps
import Testing

@testable import google_maps_flutter_ios_sdk11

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

/// Records handler removal so cleanup can be checked across the main-actor hop.
class CleanupRecordingMessenger: StubBinaryMessenger {
  var registeredChannels = Set<String>()
  var removedChannels = Set<String>()

  override func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    #expect(Thread.isMainThread)
    if handler == nil {
      removedChannels.insert(channel)
    } else {
      registeredChannels.insert(channel)
    }
    return 0
  }
}

// Deliberately transfers the last controller reference to reproduce off-main deinit.
private final class ControllerReleaseBox: @unchecked Sendable {
  var controller: GoogleMapController?
  init(_ controller: GoogleMapController) { self.controller = controller }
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

  @Test func handlersDoNotRetainMessenger() {
    var messenger: StubBinaryMessenger? = StubBinaryMessenger()
    let handler = MapCallHandler(messenger: messenger!, pigeonSuffix: "0")
    let inspector = MapInspector(messenger: messenger!, pigeonSuffix: "0")
    messenger = nil
    #expect(handler.messenger == nil)
    #expect(inspector.messenger == nil)
  }

  @Test func backgroundDeinitUnregistersHandlersOnMainThread() async {
    let options = GMSMapViewOptions()
    options.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    options.camera = GMSCameraPosition(latitude: 0, longitude: 0, zoom: 0)
    let mapView = PartiallyMockedMapView(options: options)
    let messenger = CleanupRecordingMessenger()
    let box = ControllerReleaseBox(
      GoogleMapController(
        mapView: mapView,
        viewIdentifier: 123,
        creationParameters: emptyCreationParameters(),
        assetProvider: TestAssetProvider(),
        binaryMessenger: messenger
      ))
    weak var controller = box.controller
    #expect(!messenger.registeredChannels.isEmpty)
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      DispatchQueue.global().async {
        #expect(!Thread.isMainThread)
        box.controller = nil
        continuation.resume()
      }
    }
    #expect(controller == nil)
    let deadline = Date().addingTimeInterval(5)
    while messenger.removedChannels != messenger.registeredChannels && Date() < deadline {
      try? await Task.sleep(nanoseconds: 10_000_000)
    }
    #expect(messenger.removedChannels == messenger.registeredChannels)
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
  private func emptyCreationParameters() -> PlatformMapViewCreationParams {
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
