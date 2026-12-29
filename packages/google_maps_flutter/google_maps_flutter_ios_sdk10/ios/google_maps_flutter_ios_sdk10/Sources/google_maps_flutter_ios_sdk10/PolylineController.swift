// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import GoogleMaps

/// Defines polyline controllable by Flutter.
class PolylineController {
  // TODO(stuartmorgan): Change to 'let' when removing @MapsSDKObjectOwner.
  @MapsSDKObjectOwner var polyline: GMSPolyline
  private weak var mapView: GMSMapView?

  init(identifier: String, mapView: GMSMapView) {
    self.polyline = GMSPolyline()
    self.mapView = mapView
    self.polyline.userData = [identifier]
  }

  func removePolyline() {
    polyline.map = nil
  }

  /// Updates the controller's polyline with the properties from a PlatformPolyline.
  ///
  /// Setting the polyline to visible will set its map to the controller's mapView.
  func update(from platformPolyline: PlatformPolyline) {
    if let mapView = mapView {
      PolylineController.update(polyline, from: platformPolyline, with: mapView)
    }
  }

  /// Updates the given GMSPolyline with the properties from a PlatformPolyline.
  ///
  /// Setting the polyline to visible will set its map to the given mapView.
  static func update(
    _ polyline: GMSPolyline,
    from platformPolyline: PlatformPolyline,
    with mapView: GMSMapView
  ) {
    polyline.isTappable = platformPolyline.consumesTapEvents
    polyline.zIndex = Int32(platformPolyline.zIndex)
    let gmsPath = makePath(from: platformPolyline.points.map { $0.toCLLocationCoordinate2D() })
    polyline.path = gmsPath
    let strokeColor = platformPolyline.color.toUIColor()
    polyline.strokeColor = strokeColor
    polyline.strokeWidth = CGFloat(platformPolyline.width)
    polyline.geodesic = platformPolyline.geodesic
    polyline.spans = GMSStyleSpans(
      gmsPath,
      platformPolyline.patterns.map { $0.gmsStrokeStyle(strokeColor: strokeColor) },
      platformPolyline.patterns.map { $0.gmsStyleSpanLength() },
      .rhumb
    )

    // This must be done last, to avoid visual flickers of default property values.
    polyline.map = platformPolyline.visible ? mapView : nil
  }
}

class PolylinesController {
  private var polylineIdentifierToController: [String: PolylineController] = [:]
  private weak var eventDelegate: MapEventDelegate?
  private weak var mapView: GMSMapView?

  init(mapView: GMSMapView, eventDelegate: MapEventDelegate) {
    self.mapView = mapView
    self.eventDelegate = eventDelegate
  }

  func add(_ polylines: [PlatformPolyline]) {
    guard let mapView = mapView else { return }
    for polyline in polylines {
      let identifier = polyline.polylineId
      let controller = PolylineController(identifier: identifier, mapView: mapView)
      // TODO(stuarmorgan): Consider updating the flow here to do the update from within
      // the initialiazer, as in CircleController.
      controller.update(from: polyline)
      polylineIdentifierToController[identifier] = controller
    }
  }

  func change(_ polylines: [PlatformPolyline]) {
    for polyline in polylines {
      let identifier = polyline.polylineId
      polylineIdentifierToController[identifier]?.update(from: polyline)
    }
  }

  func removePolyline(withIdentifiers identifiers: [String]) {
    for identifier in identifiers {
      if let controller = polylineIdentifierToController[identifier] {
        controller.removePolyline()
        polylineIdentifierToController.removeValue(forKey: identifier)
      }
    }
  }

  func didTapPolyline(withIdentifier identifier: String) {
    if hasPolyline(withIdentifier: identifier) {
      // Avoid extending self lifetime unnecessarily.
      let delegate = eventDelegate
      Task {
        try? await delegate?.didTapPolyline(withIdentifier: identifier)
      }
    }
  }

  func hasPolyline(withIdentifier identifier: String) -> Bool {
    return polylineIdentifierToController[identifier] != nil
  }
}
