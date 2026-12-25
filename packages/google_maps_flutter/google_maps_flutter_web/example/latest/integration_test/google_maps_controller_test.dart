// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps/google_maps.dart' as gmaps;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:google_maps_flutter_web/google_maps_flutter_web.dart';
// ignore: implementation_imports
import 'package:google_maps_flutter_web/src/utils.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:web/web.dart' as web;
import 'google_maps_controller_test.mocks.dart';
import 'resources/pump_map.dart';

// This value is used when comparing long~num, like
// LatLng values.
const String _kMapId = '000000000000000'; // Dummy map ID.

gmaps.Map mapShim() => throw UnimplementedError();

@GenerateNiceMocks(<MockSpec<dynamic>>[
  MockSpec<CirclesController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<HeatmapsController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<PolygonsController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<PolylinesController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<MarkersController<Object, Object>>(
    fallbackGenerators: <Symbol, Function>{#googleMap: mapShim},
  ),
  MockSpec<TileOverlaysController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<GroundOverlaysController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<MyLocationController>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
  MockSpec<GeolocationApi>(fallbackGenerators: <Symbol, Function>{#googleMap: mapShim}),
])
/// Test Google Map Controller
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('GoogleMapController', () {
    late int mapId;
    late GoogleMapController controller;
    late StreamController<MapEvent<Object?>> stream;

    // Creates a controller with a fresh mapId and the test's stream controller.
    GoogleMapController createController({
      CameraPosition initialCameraPosition = const CameraPosition(target: LatLng(0, 0)),
      MapObjects mapObjects = const MapObjects(),
      MapConfiguration mapConfiguration = const MapConfiguration(),
    }) {
      mapId = getNextMapId();
      return GoogleMapController(
        mapId: mapId,
        streamController: stream,
        widgetConfiguration: MapWidgetConfiguration(
          initialCameraPosition: initialCameraPosition,
          textDirection: TextDirection.ltr,
        ),
        mapObjects: mapObjects,
        mapConfiguration: mapConfiguration,
      );
    }

    setUp(() {
      stream = StreamController<MapEvent<Object?>>.broadcast();
    });

    group('construct/dispose', () {
      setUp(() {
        controller = createController();
      });

      testWidgets('constructor creates widget', (WidgetTester tester) async {
        expect(controller.widget, isNotNull);
        expect(controller.widget, isA<HtmlElementView>());
        expect((controller.widget! as HtmlElementView).viewType, endsWith('$mapId'));
      });

      testWidgets('widget is cached when reused', (WidgetTester tester) async {
        final Widget? first = controller.widget;
        final Widget? again = controller.widget;
        expect(identical(first, again), isTrue);
      });

      group('dispose', () {
        testWidgets('closes the stream and removes the widget', (WidgetTester tester) async {
          controller.dispose();

          expect(stream.isClosed, isTrue);
          expect(controller.widget, isNull);
        });

        testWidgets('cannot call getVisibleRegion after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() async {
            await controller.getVisibleRegion();
          }, throwsAssertionError);
        });

        testWidgets('cannot call getScreenCoordinate after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() async {
            await controller.getScreenCoordinate(const LatLng(43.3072465, -5.6918241));
          }, throwsAssertionError);
        });

        testWidgets('cannot call getLatLng after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() async {
            await controller.getLatLng(const ScreenCoordinate(x: 640, y: 480));
          }, throwsAssertionError);
        });

        testWidgets('cannot call moveCamera after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() async {
            await controller.moveCamera(CameraUpdate.zoomIn());
          }, throwsAssertionError);
        });

        testWidgets('cannot call getZoomLevel after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() async {
            await controller.getZoomLevel();
          }, throwsAssertionError);
        });

        testWidgets('cannot updateCircles after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() {
            controller.updateCircles(CircleUpdates.from(const <Circle>{}, const <Circle>{}));
          }, throwsAssertionError);
        });

        testWidgets('cannot updateHeatmaps after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() {
            controller.updateHeatmaps(HeatmapUpdates.from(const <Heatmap>{}, const <Heatmap>{}));
          }, throwsAssertionError);
        });

        testWidgets('cannot updatePolygons after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() {
            controller.updatePolygons(PolygonUpdates.from(const <Polygon>{}, const <Polygon>{}));
          }, throwsAssertionError);
        });

        testWidgets('cannot updatePolylines after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() {
            controller.updatePolylines(
              PolylineUpdates.from(const <Polyline>{}, const <Polyline>{}),
            );
          }, throwsAssertionError);
        });

        testWidgets('cannot updateMarkers after dispose', (WidgetTester tester) async {
          controller.dispose();

          await expectLater(
            controller.updateMarkers(MarkerUpdates.from(const <Marker>{}, const <Marker>{})),
            throwsAssertionError,
          );

          expect(() {
            controller.showInfoWindow(const MarkerId('any'));
          }, throwsAssertionError);

          expect(() {
            controller.hideInfoWindow(const MarkerId('any'));
          }, throwsAssertionError);
        });

        testWidgets('cannot updateTileOverlays after dispose', (WidgetTester tester) async {
          controller.dispose();

          expect(() {
            controller.updateTileOverlays(const <TileOverlay>{});
          }, throwsAssertionError);
        });

        testWidgets('isInfoWindowShown defaults to false', (WidgetTester tester) async {
          controller.dispose();

          expect(controller.isInfoWindowShown(const MarkerId('any')), false);
        });
      });
    });

    group('init', () {
      late MockCirclesController circles;
      late MockHeatmapsController heatmaps;
      late MockMarkersController markers;
      late MockPolygonsController polygons;
      late MockPolylinesController polylines;
      late MockTileOverlaysController tileOverlays;
      late MockGroundOverlaysController groundOverlays;
      late gmaps.Map map;

      setUp(() {
        circles = MockCirclesController();
        heatmaps = MockHeatmapsController();
        markers = MockMarkersController();
        polygons = MockPolygonsController();
        polylines = MockPolylinesController();
        tileOverlays = MockTileOverlaysController();
        groundOverlays = MockGroundOverlaysController();
        map = gmaps.Map(createDivElement());
      });

      testWidgets('listens to map events', (WidgetTester tester) async {
        controller = createController()
          ..debugSetOverrides(
            createMap: (_, _) => map,
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            groundOverlays: groundOverlays,
          )
          ..init();

        // Trigger events on the map, and verify they've been broadcast to the stream
        final Stream<MapEvent<Object?>> capturedEvents = stream.stream.take(5);

        gmaps.event.trigger(map, 'click', gmaps.MapMouseEvent()..latLng = gmaps.LatLng(0, 0));
        gmaps.event.trigger(map, 'rightclick', gmaps.MapMouseEvent()..latLng = gmaps.LatLng(0, 0));
        // The following line causes 2 events
        gmaps.event.trigger(map, 'bounds_changed');
        gmaps.event.trigger(map, 'idle');

        final List<MapEvent<Object?>> events = await capturedEvents.toList();

        expect(events[0], isA<MapTapEvent>());
        expect(events[1], isA<MapLongPressEvent>());
        expect(events[2], isA<CameraMoveStartedEvent>());
        expect(events[3], isA<CameraMoveEvent>());
        expect(events[4], isA<CameraIdleEvent>());
      });

      testWidgets('reports the map as ready on idle only once its div is laid out', (
        WidgetTester tester,
      ) async {
        late final web.HTMLElement mapDiv;
        controller = createController()
          ..debugSetOverrides(
            createMap: (web.HTMLElement div, _) {
              mapDiv = div;
              return map;
            },
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            groundOverlays: groundOverlays,
          )
          ..init();
        final readyEvents = <MapEvent<Object?>>[];
        final StreamSubscription<MapEvent<Object?>> subscription = stream.stream
            .where((MapEvent<Object?> event) => event is WebMapReadyEvent)
            .listen(readyEvents.add);
        addTearDown(subscription.cancel);

        // The map div is not in the DOM yet: idle must not report readiness.
        gmaps.event.trigger(map, 'idle');
        await tester.pump();
        expect(readyEvents, isEmpty);

        final mapLaidOut = Completer<void>();
        final observer = web.ResizeObserver(
          (JSArray<web.ResizeObserverEntry> entries, web.ResizeObserver observer) {
            if (!mapLaidOut.isCompleted &&
                mapDiv.isConnected &&
                mapDiv.offsetWidth > 0 &&
                mapDiv.offsetHeight > 0) {
              observer.disconnect();
              mapLaidOut.complete();
            }
          }.toJS,
        );
        observer.observe(mapDiv);
        addTearDown(() => observer.disconnect());

        await tester.pumpWidget(
          Center(child: SizedBox(width: 100, height: 100, child: controller.widget)),
        );
        // The platform view is created asynchronously, and on Flutter Web its
        // DOM is committed after rasterization completes. Wait until the map
        // div is attached and laid out in the DOM.
        await tester.pumpAndSettle();
        await mapLaidOut.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => fail(
            'Map div was not laid out within 5 seconds '
            '(connected=${mapDiv.isConnected}, '
            'size=${mapDiv.offsetWidth}x${mapDiv.offsetHeight}).',
          ),
        );
        gmaps.event.trigger(map, 'idle');
        await tester.pump();
        expect(readyEvents, hasLength(1));
      });

      testWidgets('emits point of interest tap when click has placeId', (
        WidgetTester tester,
      ) async {
        controller = createController()
          ..debugSetOverrides(
            createMap: (_, _) => map,
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            groundOverlays: groundOverlays,
          )
          ..init();

        final Stream<MapEvent<Object?>> capturedEvents = stream.stream.take(1);

        gmaps.event.trigger(
          map,
          'click',
          gmaps.IconMouseEvent(placeId: 'place-123')..latLng = gmaps.LatLng(0, 0),
        );

        final List<MapEvent<Object?>> events = await capturedEvents.toList();

        expect(events, hasLength(1));
        expect(events[0], isA<PointOfInterestTapEvent>());
        expect((events[0] as PointOfInterestTapEvent).value, const PointOfInterestId('place-123'));
      });

      testWidgets('stops listening to map events once disposed', (WidgetTester tester) async {
        controller = createController()
          ..debugSetOverrides(
            createMap: (_, _) => map,
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            groundOverlays: groundOverlays,
          )
          ..init();

        controller.dispose();

        // Trigger events on the map, and verify they've been broadcast to the stream
        final Stream<MapEvent<Object?>> capturedEvents = stream.stream.take(5);

        gmaps.event.trigger(map, 'click', gmaps.MapMouseEvent()..latLng = gmaps.LatLng(0, 0));
        gmaps.event.trigger(map, 'rightclick', gmaps.MapMouseEvent()..latLng = gmaps.LatLng(0, 0));
        // The following line causes 2 events
        gmaps.event.trigger(map, 'bounds_changed');
        gmaps.event.trigger(map, 'idle');

        final List<MapEvent<Object?>> events = await capturedEvents.toList();

        expect(events, isEmpty);
      });

      testWidgets("binds geometry controllers to map's", (WidgetTester tester) async {
        controller = createController()
          ..debugSetOverrides(
            createMap: (_, _) => map,
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            tileOverlays: tileOverlays,
            groundOverlays: groundOverlays,
          )
          ..init();

        verify(circles.bindToMap(mapId, map));
        verify(heatmaps.bindToMap(mapId, map));
        verify(markers.bindToMap(mapId, map));
        verify(polygons.bindToMap(mapId, map));
        verify(polylines.bindToMap(mapId, map));
        verify(tileOverlays.bindToMap(mapId, map));
        verify(groundOverlays.bindToMap(mapId, map));
      });

      testWidgets('renders initial geometry', (WidgetTester tester) async {
        final mapObjects = MapObjects(
          circles: <Circle>{const Circle(circleId: CircleId('circle-1'), zIndex: 1234)},
          heatmaps: <Heatmap>{
            const Heatmap(
              heatmapId: HeatmapId('heatmap-1'),
              data: <WeightedLatLng>[
                WeightedLatLng(LatLng(43.355114, -5.851333)),
                WeightedLatLng(LatLng(43.354797, -5.851860)),
                WeightedLatLng(LatLng(43.354469, -5.851318)),
                WeightedLatLng(LatLng(43.354762, -5.850824)),
              ],
              radius: HeatmapRadius.fromPixels(20),
            ),
          },
          markers: <Marker>{
            const Marker(
              markerId: MarkerId('marker-1'),
              infoWindow: InfoWindow(title: 'title for test', snippet: 'snippet for test'),
            ),
          },
          polygons: <Polygon>{
            const Polygon(
              polygonId: PolygonId('polygon-1'),
              points: <LatLng>[
                LatLng(43.355114, -5.851333),
                LatLng(43.354797, -5.851860),
                LatLng(43.354469, -5.851318),
                LatLng(43.354762, -5.850824),
              ],
            ),
            const Polygon(
              polygonId: PolygonId('polygon-2-with-holes'),
              points: <LatLng>[
                LatLng(43.355114, -5.851333),
                LatLng(43.354797, -5.851860),
                LatLng(43.354469, -5.851318),
                LatLng(43.354762, -5.850824),
              ],
              holes: <List<LatLng>>[
                <LatLng>[
                  LatLng(41.354797, -6.851860),
                  LatLng(41.354469, -6.851318),
                  LatLng(41.354762, -6.850824),
                ],
              ],
            ),
          },
          polylines: <Polyline>{
            const Polyline(
              polylineId: PolylineId('polyline-1'),
              points: <LatLng>[
                LatLng(43.355114, -5.851333),
                LatLng(43.354797, -5.851860),
                LatLng(43.354469, -5.851318),
                LatLng(43.354762, -5.850824),
              ],
            ),
          },
          tileOverlays: <TileOverlay>{const TileOverlay(tileOverlayId: TileOverlayId('overlay-1'))},
          groundOverlays: <GroundOverlay>{
            GroundOverlay.fromBounds(
              groundOverlayId: const GroundOverlayId('bounds_1'),
              bounds: LatLngBounds(
                northeast: const LatLng(100, 0),
                southwest: const LatLng(0, 100),
              ),
              image: AssetMapBitmap(
                'assets/red_square.png',
                imagePixelRatio: 1.0,
                bitmapScaling: MapBitmapScaling.none,
              ),
              transparency: 0.7,
              bearing: 10,
              zIndex: 10,
            ),
          },
        );

        controller = createController(mapObjects: mapObjects)
          ..debugSetOverrides(
            circles: circles,
            heatmaps: heatmaps,
            markers: markers,
            polygons: polygons,
            polylines: polylines,
            tileOverlays: tileOverlays,
            groundOverlays: groundOverlays,
          )
          ..init();

        verify(circles.addCircles(mapObjects.circles));
        verify(heatmaps.addHeatmaps(mapObjects.heatmaps));
        verify(markers.addMarkers(mapObjects.markers));
        verify(polygons.addPolygons(mapObjects.polygons));
        verify(polylines.addPolylines(mapObjects.polylines));
        verify(tileOverlays.addTileOverlays(mapObjects.tileOverlays));
        verify(groundOverlays.addGroundOverlays(mapObjects.groundOverlays));
      });

      group('Initialization options', () {
        testWidgets('translates initial options', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              mapType: MapType.satellite,
              zoomControlsEnabled: true,
              mapId: _kMapId,
              fortyFiveDegreeImageryEnabled: false,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.mapTypeId, gmaps.MapTypeId.SATELLITE);
          expect(capturedOptions!.zoomControl, true);
          expect(capturedOptions!.mapId, _kMapId);
          expect(
            capturedOptions!.gestureHandling,
            'auto',
            reason: 'by default the map handles zoom/pan gestures internally',
          );
          expect(capturedOptions!.rotateControl, false);
          expect(capturedOptions!.tilt, 0);
          expect(capturedOptions!.backgroundColor, isNull);
        });

        testWidgets('translates fortyFiveDegreeImageryEnabled option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              scrollGesturesEnabled: false,
              fortyFiveDegreeImageryEnabled: true,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.rotateControl, true);
          expect(capturedOptions!.tilt, isNull);
        });

        testWidgets('translates webGestureHandling option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              zoomGesturesEnabled: false,
              webGestureHandling: WebGestureHandling.greedy,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.gestureHandling, 'greedy');
        });

        testWidgets('translates webCameraControlEnabled option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              zoomGesturesEnabled: false,
              webCameraControlEnabled: true,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.cameraControl, isTrue);
        });

        testWidgets('translates mapTypeControlEnabled option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(mapTypeControlEnabled: true),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.mapTypeControl, isTrue);
        });

        testWidgets('translates fullscreenControlEnabled option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(fullscreenControlEnabled: true),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.fullscreenControl, isTrue);
        });

        testWidgets('translates streetViewControlEnabled option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(streetViewControlEnabled: true),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.streetViewControl, isTrue);
        });

        testWidgets('translates backgroundColor option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              backgroundColor: Color.fromARGB(128, 18, 52, 86),
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.backgroundColor, 'rgba(18, 52, 86, 0.50)');
        });

        testWidgets('translates webCameraControlPosition option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              zoomGesturesEnabled: false,
              webCameraControlEnabled: true,
              webCameraControlPosition: WebCameraControlPosition.bottomLeft,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.cameraControl, isTrue);
          expect(
            capturedOptions!.cameraControlOptions?.position,
            gmaps.ControlPosition.BOTTOM_LEFT,
          );
        });

        testWidgets('translates cameraTargetBounds option', (WidgetTester tester) async {
          final mockLatLngBounds = LatLngBounds(
            southwest: const LatLng(20, 30),
            northeast: const LatLng(25, 35),
          );
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: MapConfiguration(
              cameraTargetBounds: CameraTargetBounds(mockLatLngBounds),
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          final gmaps.LatLngBoundsOrLatLngBoundsLiteral? capturedBounds =
              capturedOptions?.restriction?.latLngBounds;

          expect(capturedOptions, isNotNull);
          expect(capturedBounds, isNotNull);
          expect(capturedBounds!.north, mockLatLngBounds.northeast.latitude);
          expect(capturedBounds.south, mockLatLngBounds.southwest.latitude);
          expect(capturedBounds.east, mockLatLngBounds.northeast.longitude);
          expect(capturedBounds.west, mockLatLngBounds.southwest.longitude);
        });

        testWidgets('sets initial position when passed', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller =
              createController(
                  initialCameraPosition: const CameraPosition(
                    target: LatLng(43.308, -5.6910),
                    zoom: 12,
                  ),
                )
                ..debugSetOverrides(
                  createMap: (_, gmaps.MapOptions options) {
                    capturedOptions = options;
                    return map;
                  },
                )
                ..init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.zoom, 12);
          expect(capturedOptions!.center, isNotNull);
        });

        testWidgets('translates style option', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          const style = '''
[{
  "featureType": "poi.park",
  "elementType": "labels.text.fill",
  "stylers": [{"color": "#6b9a76"}]
}]''';
          controller = createController(mapConfiguration: const MapConfiguration(style: style));
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.styles?.length, 1);
        });

        testWidgets('stores style errors for later querying', (WidgetTester tester) async {
          gmaps.MapOptions? capturedOptions;
          controller = createController(
            mapConfiguration: const MapConfiguration(
              style: '[[invalid style',
              zoomControlsEnabled: true,
            ),
          );
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              capturedOptions = options;
              return map;
            },
          );

          controller.init();

          expect(controller.lastStyleError, isNotNull);
          // Style failures should not prevent other options from being set.
          expect(capturedOptions, isNotNull);
          expect(capturedOptions!.zoomControl, true);
        });

        testWidgets('setting invalid style leaves previous style', (WidgetTester tester) async {
          gmaps.MapOptions? initialCapturedOptions;
          gmaps.MapOptions? updatedCapturedOptions;
          const style = '''
[{
  "featureType": "poi.park",
  "elementType": "labels.text.fill",
  "stylers": [{"color": "#6b9a76"}]
}]''';
          controller = createController(mapConfiguration: const MapConfiguration(style: style));
          controller.debugSetOverrides(
            createMap: (_, gmaps.MapOptions options) {
              initialCapturedOptions = options;
              return map;
            },
            setOptions: (gmaps.MapOptions options) {
              updatedCapturedOptions = options;
            },
          );

          controller.init();
          controller.updateMapConfiguration(const MapConfiguration(style: '[[invalid style'));

          expect(initialCapturedOptions, isNotNull);
          expect(initialCapturedOptions!.styles?.length, 1);
          // The styles should not have changed.
          expect(updatedCapturedOptions!.styles, initialCapturedOptions!.styles);
        });
      });

      group('Traffic Layer', () {
        testWidgets('by default is disabled', (WidgetTester tester) async {
          controller = createController()..init();
          expect(controller.trafficLayer, isNull);
        });

        testWidgets('initializes with traffic layer', (WidgetTester tester) async {
          controller =
              createController(mapConfiguration: const MapConfiguration(trafficEnabled: true))
                ..debugSetOverrides(createMap: (_, _) => map)
                ..init();
          expect(controller.trafficLayer, isNotNull);
        });
      });
    });

    // These are the methods that are delegated to the gmaps.Map object, that we can mock...
    group('Map control methods', () {
      late gmaps.Map map;

      setUp(() {
        map = gmaps.Map(
          createDivElement(),
          gmaps.MapOptions()
            ..zoom = 10
            ..center = gmaps.LatLng(0, 0),
        );
        controller = createController()
          ..debugSetOverrides(createMap: (_, _) => map)
          ..init();
      });

      group('updateMapConfiguration', () {
        testWidgets('can update `options`', (WidgetTester tester) async {
          controller.updateMapConfiguration(const MapConfiguration(mapType: MapType.satellite));

          expect(map.mapTypeId, gmaps.MapTypeId.SATELLITE);
        });

        testWidgets('can turn on/off traffic', (WidgetTester tester) async {
          expect(controller.trafficLayer, isNull);

          controller.updateMapConfiguration(const MapConfiguration(trafficEnabled: true));

          expect(controller.trafficLayer, isNotNull);

          controller.updateMapConfiguration(const MapConfiguration(trafficEnabled: false));

          expect(controller.trafficLayer, isNull);
        });

        testWidgets('can update style', (WidgetTester tester) async {
          const style = '''
[{
  "featureType": "poi.park",
  "elementType": "labels.text.fill",
  "stylers": [{"color": "#6b9a76"}]
}]''';
          controller.updateMapConfiguration(const MapConfiguration(style: style));

          expect(controller.styles.length, 1);
        });

        testWidgets('can update style', (WidgetTester tester) async {
          controller.updateMapConfiguration(const MapConfiguration(style: '[[[invalid style'));

          expect(controller.styles, isEmpty);
          expect(controller.lastStyleError, isNotNull);
        });
      });

      group('viewport getters', () {
        testWidgets('getVisibleRegion', (WidgetTester tester) async {
          final gmaps.LatLng gmCenter = map.center;
          final center = LatLng(gmCenter.lat.toDouble(), gmCenter.lng.toDouble());

          final LatLngBounds bounds = await controller.getVisibleRegion();

          expect(
            bounds.contains(center),
            isTrue,
            reason: 'The computed visible region must contain the center of the created map.',
          );
        });

        testWidgets('getZoomLevel', (WidgetTester tester) async {
          expect(await controller.getZoomLevel(), map.zoom);
        });
      });

      group('moveCamera', () {
        // Tested in projection_test.dart
      });

      group('map.projection methods', () {
        // Tested in projection_test.dart
      });
    });

    // These are the methods that get forwarded to other controllers, so we just verify calls.
    group('Pass-through methods', () {
      testWidgets('updateCircles', (WidgetTester tester) async {
        final mock = MockCirclesController();
        controller = createController()..debugSetOverrides(circles: mock);

        final previous = <Circle>{
          const Circle(circleId: CircleId('to-be-updated')),
          const Circle(circleId: CircleId('to-be-removed')),
        };

        final current = <Circle>{
          const Circle(circleId: CircleId('to-be-updated'), visible: false),
          const Circle(circleId: CircleId('to-be-added')),
        };

        controller.updateCircles(CircleUpdates.from(previous, current));

        verify(mock.removeCircles(<CircleId>{const CircleId('to-be-removed')}));
        verify(mock.addCircles(<Circle>{const Circle(circleId: CircleId('to-be-added'))}));
        verify(
          mock.changeCircles(<Circle>{
            const Circle(circleId: CircleId('to-be-updated'), visible: false),
          }),
        );
      });

      testWidgets('updateHeatmaps', (WidgetTester tester) async {
        final mock = MockHeatmapsController();
        controller.debugSetOverrides(heatmaps: mock);

        const heatmapPoints = <WeightedLatLng>[
          WeightedLatLng(LatLng(37.782, -122.447)),
          WeightedLatLng(LatLng(37.782, -122.445)),
          WeightedLatLng(LatLng(37.782, -122.443)),
          WeightedLatLng(LatLng(37.782, -122.441)),
          WeightedLatLng(LatLng(37.782, -122.439)),
          WeightedLatLng(LatLng(37.782, -122.437)),
          WeightedLatLng(LatLng(37.782, -122.435)),
          WeightedLatLng(LatLng(37.785, -122.447)),
          WeightedLatLng(LatLng(37.785, -122.445)),
          WeightedLatLng(LatLng(37.785, -122.443)),
          WeightedLatLng(LatLng(37.785, -122.441)),
          WeightedLatLng(LatLng(37.785, -122.439)),
          WeightedLatLng(LatLng(37.785, -122.437)),
          WeightedLatLng(LatLng(37.785, -122.435)),
        ];

        final previous = <Heatmap>{
          const Heatmap(
            heatmapId: HeatmapId('to-be-updated'),
            data: heatmapPoints,
            radius: HeatmapRadius.fromPixels(20),
          ),
          const Heatmap(
            heatmapId: HeatmapId('to-be-removed'),
            data: heatmapPoints,
            radius: HeatmapRadius.fromPixels(20),
          ),
        };

        final current = <Heatmap>{
          const Heatmap(
            heatmapId: HeatmapId('to-be-updated'),
            data: heatmapPoints,
            dissipating: false,
            radius: HeatmapRadius.fromPixels(20),
          ),
          const Heatmap(
            heatmapId: HeatmapId('to-be-added'),
            data: heatmapPoints,
            radius: HeatmapRadius.fromPixels(20),
          ),
        };

        controller.updateHeatmaps(HeatmapUpdates.from(previous, current));

        verify(mock.removeHeatmaps(<HeatmapId>{const HeatmapId('to-be-removed')}));
        verify(
          mock.addHeatmaps(<Heatmap>{
            const Heatmap(
              heatmapId: HeatmapId('to-be-added'),
              data: heatmapPoints,
              radius: HeatmapRadius.fromPixels(20),
            ),
          }),
        );
        verify(
          mock.changeHeatmaps(<Heatmap>{
            const Heatmap(
              heatmapId: HeatmapId('to-be-updated'),
              data: heatmapPoints,
              dissipating: false,
              radius: HeatmapRadius.fromPixels(20),
            ),
          }),
        );
      });

      testWidgets('updateMarkers', (WidgetTester tester) async {
        final mock = MockMarkersController();
        controller = createController()..debugSetOverrides(markers: mock);

        final previous = <Marker>{
          const Marker(markerId: MarkerId('to-be-updated')),
          const Marker(markerId: MarkerId('to-be-removed')),
        };

        final current = <Marker>{
          const Marker(markerId: MarkerId('to-be-updated'), visible: false),
          const Marker(markerId: MarkerId('to-be-added')),
        };

        await controller.updateMarkers(MarkerUpdates.from(previous, current));

        verify(mock.removeMarkers(<MarkerId>{const MarkerId('to-be-removed')}));
        verify(mock.addMarkers(<Marker>{const Marker(markerId: MarkerId('to-be-added'))}));
        verify(
          mock.changeMarkers(<Marker>{
            const Marker(markerId: MarkerId('to-be-updated'), visible: false),
          }),
        );
      });

      testWidgets('updatePolygons', (WidgetTester tester) async {
        final mock = MockPolygonsController();
        controller = createController()..debugSetOverrides(polygons: mock);

        final previous = <Polygon>{
          const Polygon(polygonId: PolygonId('to-be-updated')),
          const Polygon(polygonId: PolygonId('to-be-removed')),
        };

        final current = <Polygon>{
          const Polygon(polygonId: PolygonId('to-be-updated'), visible: false),
          const Polygon(polygonId: PolygonId('to-be-added')),
        };

        controller.updatePolygons(PolygonUpdates.from(previous, current));

        verify(mock.removePolygons(<PolygonId>{const PolygonId('to-be-removed')}));
        verify(mock.addPolygons(<Polygon>{const Polygon(polygonId: PolygonId('to-be-added'))}));
        verify(
          mock.changePolygons(<Polygon>{
            const Polygon(polygonId: PolygonId('to-be-updated'), visible: false),
          }),
        );
      });

      testWidgets('updatePolylines', (WidgetTester tester) async {
        final mock = MockPolylinesController();
        controller = createController()..debugSetOverrides(polylines: mock);

        final previous = <Polyline>{
          const Polyline(polylineId: PolylineId('to-be-updated')),
          const Polyline(polylineId: PolylineId('to-be-removed')),
        };

        final current = <Polyline>{
          const Polyline(polylineId: PolylineId('to-be-updated'), visible: false),
          const Polyline(polylineId: PolylineId('to-be-added')),
        };

        controller.updatePolylines(PolylineUpdates.from(previous, current));

        verify(mock.removePolylines(<PolylineId>{const PolylineId('to-be-removed')}));
        verify(
          mock.addPolylines(<Polyline>{const Polyline(polylineId: PolylineId('to-be-added'))}),
        );
        verify(
          mock.changePolylines(<Polyline>{
            const Polyline(polylineId: PolylineId('to-be-updated'), visible: false),
          }),
        );
      });

      testWidgets('updateTileOverlays', (WidgetTester tester) async {
        final mock = MockTileOverlaysController();
        controller = createController(
          mapObjects: MapObjects(
            tileOverlays: <TileOverlay>{
              const TileOverlay(tileOverlayId: TileOverlayId('to-be-updated')),
              const TileOverlay(tileOverlayId: TileOverlayId('to-be-removed')),
            },
          ),
        )..debugSetOverrides(tileOverlays: mock);

        controller.updateTileOverlays(<TileOverlay>{
          const TileOverlay(tileOverlayId: TileOverlayId('to-be-updated'), visible: false),
          const TileOverlay(tileOverlayId: TileOverlayId('to-be-added')),
        });

        verify(mock.removeTileOverlays(<TileOverlayId>{const TileOverlayId('to-be-removed')}));
        verify(
          mock.addTileOverlays(<TileOverlay>{
            const TileOverlay(tileOverlayId: TileOverlayId('to-be-added')),
          }),
        );
        verify(
          mock.changeTileOverlays(<TileOverlay>{
            const TileOverlay(tileOverlayId: TileOverlayId('to-be-updated'), visible: false),
          }),
        );
      });

      testWidgets('updateGroundOverlays', (WidgetTester tester) async {
        final mock = MockGroundOverlaysController();
        controller = createController()..debugSetOverrides(groundOverlays: mock);

        final bounds = LatLngBounds(
          northeast: const LatLng(100, 0),
          southwest: const LatLng(0, 100),
        );
        const position = LatLng(50, 50);
        final image = AssetMapBitmap(
          'assets/red_square.png',
          imagePixelRatio: 1.0,
          bitmapScaling: MapBitmapScaling.none,
        );

        final groundOverlayToBeUpdated = GroundOverlay.fromBounds(
          groundOverlayId: const GroundOverlayId('to-be-updated'),
          image: image,
          bounds: bounds,
        );
        final groundOverlayToBeRemoved = GroundOverlay.fromPosition(
          groundOverlayId: const GroundOverlayId('to-be-removed'),
          image: image,
          position: position,
        );
        final groundOverlayToBeAdded = GroundOverlay.fromPosition(
          groundOverlayId: const GroundOverlayId('to-be-added'),
          image: image,
          position: position,
        );

        final previous = <GroundOverlay>{groundOverlayToBeUpdated, groundOverlayToBeRemoved};

        final current = <GroundOverlay>{
          groundOverlayToBeUpdated.copyWith(visibleParam: false),
          groundOverlayToBeAdded,
        };

        controller.updateGroundOverlays(GroundOverlayUpdates.from(previous, current));

        verify(
          mock.removeGroundOverlays(<GroundOverlayId>{groundOverlayToBeRemoved.groundOverlayId}),
        );
        verify(mock.addGroundOverlays(<GroundOverlay>{groundOverlayToBeAdded}));
        verify(
          mock.changeGroundOverlays(<GroundOverlay>{
            groundOverlayToBeUpdated.copyWith(visibleParam: false),
          }),
        );
      });

      testWidgets('infoWindow visibility', (WidgetTester tester) async {
        final mock = MockMarkersController();
        const markerId = MarkerId('marker-with-infowindow');
        when(mock.isInfoWindowShown(markerId)).thenReturn(true);
        controller = createController()..debugSetOverrides(markers: mock);

        controller.showInfoWindow(markerId);

        verify(mock.showMarkerInfoWindow(markerId));

        controller.hideInfoWindow(markerId);

        verify(mock.hideMarkerInfoWindow(markerId));

        controller.isInfoWindowShown(markerId);

        verify(mock.isInfoWindowShown(markerId));
      });
    });

    group('My Location', () {
      late MockMyLocationController mockMyLocationController;
      late MockGeolocationApi mockGeolocationApi;

      setUp(() {
        mockMyLocationController = MockMyLocationController();
        mockGeolocationApi = MockGeolocationApi();
        when(mockGeolocationApi.isAvailable).thenReturn(true);
      });

      testWidgets('by default is disabled', (WidgetTester tester) async {
        controller = createController();
        controller.init();
        expect(mockMyLocationController.myLocationButton, isNull);
      });

      testWidgets('does not show my location button when geolocation is unavailable', (
        WidgetTester tester,
      ) async {
        when(mockGeolocationApi.isAvailable).thenReturn(false);
        final map = gmaps.Map(createDivElement());
        final myLocationController = MyLocationController(geolocationApi: mockGeolocationApi);

        controller = createController(
          mapConfiguration: const MapConfiguration(
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),
        );
        controller.debugSetOverrides(createMap: (_, _) => map, myLocation: myLocationController);

        controller.init();
        await tester.pumpAndSettle();

        expect(myLocationController.myLocationButton, isNull);
        expect(map.getControlsAt(gmaps.ControlPosition.RIGHT_BOTTOM).length, equals(0));
      });

      testWidgets('initializes with my location & display my location button', (
        WidgetTester tester,
      ) async {
        const currentLocation = LatLng(10.8231, 106.6297);
        final map = gmaps.Map(createDivElement());

        controller = createController(
          mapConfiguration: const MapConfiguration(
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),
        );

        final myLocationController = MyLocationController(geolocationApi: mockGeolocationApi);

        controller.debugSetOverrides(createMap: (_, _) => map, myLocation: myLocationController);

        when(mockGeolocationApi.watchPosition(any, any)).thenAnswer((inv) {
          final onSuccess = inv.positionalArguments[0] as void Function(double, double);
          onSuccess(currentLocation.latitude, currentLocation.longitude);
          return 0;
        });
        when(
          mockGeolocationApi.getCurrentPosition(any, any, timeoutMs: anyNamed('timeoutMs')),
        ).thenAnswer((inv) {
          final onSuccess = inv.positionalArguments[0] as void Function(double, double);
          onSuccess(currentLocation.latitude, currentLocation.longitude);
        });

        controller.init();
        await tester.pumpAndSettle();

        expect(map.getControlsAt(gmaps.ControlPosition.RIGHT_BOTTOM).length, equals(1));
      });

      testWidgets('initializes with my location only', (WidgetTester tester) async {
        final map = gmaps.Map(createDivElement());
        const currentLocation = LatLng(10.8231, 106.6297);

        controller = createController(
          mapConfiguration: const MapConfiguration(
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
          ),
        );

        final myLocationController = MyLocationController(geolocationApi: mockGeolocationApi);

        controller.debugSetOverrides(createMap: (_, _) => map, myLocation: myLocationController);

        when(mockGeolocationApi.watchPosition(any, any)).thenAnswer((inv) {
          final onSuccess = inv.positionalArguments[0] as void Function(double, double);
          onSuccess(currentLocation.latitude, currentLocation.longitude);
          return 0;
        });
        when(
          mockGeolocationApi.getCurrentPosition(any, any, timeoutMs: anyNamed('timeoutMs')),
        ).thenAnswer((inv) {
          final onSuccess = inv.positionalArguments[0] as void Function(double, double);
          onSuccess(currentLocation.latitude, currentLocation.longitude);
        });

        controller.init();
        await tester.pumpAndSettle();

        expect(map.getControlsAt(gmaps.ControlPosition.RIGHT_BOTTOM).length, equals(0));
      });
    });
  });
}
