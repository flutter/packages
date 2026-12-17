// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui' as ui;

import 'package:camera_android_camerax/src/camerax_library.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelPrefix = 'dev.flutter.pigeon.camera_android_camerax';

  late _FakeBinaryMessenger messenger;

  setUp(() {
    messenger = _FakeBinaryMessenger();
    GenericsPigeonOverrides.reset();
  });

  tearDown(() {
    GenericsPigeonOverrides.reset();
  });

  group('setUpGenerics', () {
    test('creates a LiveData typed with CameraState for a native cameraState LiveData', () async {
      setUpGenerics(pigeonBinaryMessenger: messenger);
      final int identifier = _nextHostIdentifier++;

      await _sendFromNative('$channelPrefix.LiveData.pigeon_newInstance', <Object?>[
        identifier,
        LiveDataSupportedType.cameraState,
      ]);

      final Object? instance = PigeonInstanceManager.instance.getInstanceWithWeakReference(
        identifier,
      );
      expect(instance, isA<LiveData<CameraState>>());
      final liveData = instance! as LiveData<CameraState>;
      expect(liveData.type, LiveDataSupportedType.cameraState);

      await liveData.getValue();
      expect(messenger.sentChannels, <String>['$channelPrefix.LiveData.getValue']);
    });

    test('creates a LiveData typed with ZoomState for a native zoomState LiveData', () async {
      setUpGenerics(pigeonBinaryMessenger: messenger);
      final int identifier = _nextHostIdentifier++;

      await _sendFromNative('$channelPrefix.LiveData.pigeon_newInstance', <Object?>[
        identifier,
        LiveDataSupportedType.zoomState,
      ]);

      final Object? instance = PigeonInstanceManager.instance.getInstanceWithWeakReference(
        identifier,
      );
      expect(instance, isA<LiveData<ZoomState>>());
      final liveData = instance! as LiveData<ZoomState>;
      expect(liveData.type, LiveDataSupportedType.zoomState);

      await liveData.getValue();
      expect(messenger.sentChannels, <String>['$channelPrefix.LiveData.getValue']);
    });

    test('creates the CameraInfo wrapper for a native CameraInfo', () async {
      setUpGenerics(pigeonBinaryMessenger: messenger);
      const sensorRotationDegrees = 270;
      const LensFacing lensFacing = LensFacing.external;
      final ExposureState exposureState = _createExposureState();
      _addHostCreatedInstance(exposureState);
      final int identifier = _nextHostIdentifier++;

      await _sendFromNative('$channelPrefix.CameraInfo.pigeon_newInstance', <Object?>[
        identifier,
        sensorRotationDegrees,
        lensFacing,
        exposureState,
      ]);

      final Object? instance = PigeonInstanceManager.instance.getInstanceWithWeakReference(
        identifier,
      );
      expect(instance, isA<CameraInfo>());
      final cameraInfo = instance! as CameraInfo;
      expect(cameraInfo.sensorRotationDegrees, sensorRotationDegrees);
      expect(cameraInfo.lensFacing, lensFacing);
      expect(
        PigeonInstanceManager.instance.getIdentifier(cameraInfo.exposureState),
        PigeonInstanceManager.instance.getIdentifier(exposureState),
      );

      final liveCameraState = _TestLiveData<CameraState>(
        type: LiveDataSupportedType.cameraState,
        pigeon_binaryMessenger: messenger,
      );
      _addHostCreatedInstance(liveCameraState);
      messenger.replies['$channelPrefix.CameraInfo.getCameraState'] = liveCameraState;
      await cameraInfo.getCameraState();
      expect(messenger.sentChannels, <String>['$channelPrefix.CameraInfo.getCameraState']);
    });
  });

  group('CameraInfo', () {
    test('pigeon_copy returns a CameraInfo with the same values', () {
      const sensorRotationDegrees = 90;
      const LensFacing lensFacing = LensFacing.front;
      final ExposureState exposureState = _createExposureState();
      final cameraInfo = CameraInfo.detached(
        sensorRotationDegrees: sensorRotationDegrees,
        lensFacing: lensFacing,
        exposureState: exposureState,
        pigeon_binaryMessenger: messenger,
      );

      final CameraInfo copy = cameraInfo.pigeon_copy();

      expect(copy, isNot(same(cameraInfo)));
      expect(copy.sensorRotationDegrees, sensorRotationDegrees);
      expect(copy.lensFacing, lensFacing);
      expect(copy.exposureState, same(exposureState));
    });

    test('pigeon_copy returns a CameraInfo that uses the same BinaryMessenger', () async {
      final liveCameraState = _TestLiveData<CameraState>(
        type: LiveDataSupportedType.cameraState,
        pigeon_binaryMessenger: messenger,
      );
      _addHostCreatedInstance(liveCameraState);
      messenger.replies['$channelPrefix.CameraInfo.getCameraState'] = liveCameraState;

      await _createCameraInfo(messenger).pigeon_copy().getCameraState();

      expect(messenger.sentChannels, <String>['$channelPrefix.CameraInfo.getCameraState']);
    });

    test('getCameraState returns a LiveData typed with CameraState', () async {
      final liveCameraState = _TestLiveData<CameraState>(
        type: LiveDataSupportedType.cameraState,
        pigeon_binaryMessenger: messenger,
      );
      final int identifier = _addHostCreatedInstance(liveCameraState);
      messenger.replies['$channelPrefix.CameraInfo.getCameraState'] = liveCameraState;

      final LiveData<CameraState> result = await _createCameraInfo(messenger).getCameraState();

      expect(PigeonInstanceManager.instance.getIdentifier(result), identifier);
      expect(result.type, LiveDataSupportedType.cameraState);
      expect(messenger.sentChannels, <String>['$channelPrefix.CameraInfo.getCameraState']);
    });

    test('getZoomState returns a LiveData typed with ZoomState', () async {
      final liveZoomState = _TestLiveData<ZoomState>(
        type: LiveDataSupportedType.zoomState,
        pigeon_binaryMessenger: messenger,
      );
      final int identifier = _addHostCreatedInstance(liveZoomState);
      messenger.replies['$channelPrefix.CameraInfo.getZoomState'] = liveZoomState;

      final LiveData<ZoomState> result = await _createCameraInfo(messenger).getZoomState();

      expect(PigeonInstanceManager.instance.getIdentifier(result), identifier);
      expect(result.type, LiveDataSupportedType.zoomState);
      expect(messenger.sentChannels, <String>['$channelPrefix.CameraInfo.getZoomState']);
    });
  });

  group('LiveData', () {
    test('pigeon_copy returns a LiveData with the same type argument and values', () {
      final liveData = _TestLiveData<CameraState>(
        type: LiveDataSupportedType.cameraState,
        pigeon_binaryMessenger: messenger,
      );

      final LiveData<CameraState> copy = liveData.pigeon_copy();

      expect(copy, isNot(isA<_TestLiveData<CameraState>>()));
      expect(copy.type, LiveDataSupportedType.cameraState);
    });

    test('pigeon_copy returns a LiveData that uses the same BinaryMessenger', () async {
      final liveData = _TestLiveData<ZoomState>(
        type: LiveDataSupportedType.zoomState,
        pigeon_binaryMessenger: messenger,
      );

      await liveData.pigeon_copy().getValue();

      expect(messenger.sentChannels, <String>['$channelPrefix.LiveData.getValue']);
    });

    test('observe sends the observer to the native side', () async {
      final liveData = _TestLiveData<CameraState>(
        type: LiveDataSupportedType.cameraState,
        pigeon_binaryMessenger: messenger,
      );
      final observer = Observer<CameraState>.detached(
        onChanged: (_, _) {},
        pigeon_binaryMessenger: messenger,
      );
      final int liveDataIdentifier = _addHostCreatedInstance(liveData);
      final int observerIdentifier = PigeonInstanceManager.instance.addDartCreatedInstance(
        observer,
      );

      await liveData.observe(observer);

      expect(messenger.sentChannels, <String>['$channelPrefix.LiveData.observe']);
      expect(messenger.sentMessages, <Object?>[
        <Object?>[liveDataIdentifier, observerIdentifier],
      ]);
    });

    test('getValue returns the value typed with the type argument', () async {
      final zoomState = ZoomState.pigeon_detached(
        minZoomRatio: 1,
        maxZoomRatio: 2,
        pigeon_binaryMessenger: messenger,
      );
      _addHostCreatedInstance(zoomState);
      messenger.replies['$channelPrefix.LiveData.getValue'] = zoomState;
      final liveData = _TestLiveData<ZoomState>(
        type: LiveDataSupportedType.zoomState,
        pigeon_binaryMessenger: messenger,
      );

      final ZoomState? value = await liveData.getValue();

      expect(value!.minZoomRatio, zoomState.minZoomRatio);
      expect(value.maxZoomRatio, zoomState.maxZoomRatio);
    });

    test('getValue returns null when the native side has no value', () async {
      messenger.replies['$channelPrefix.LiveData.getValue'] = null;
      final liveData = _TestLiveData<ZoomState>(
        type: LiveDataSupportedType.zoomState,
        pigeon_binaryMessenger: messenger,
      );

      expect(await liveData.getValue(), isNull);
    });
  });

  group('Observer', () {
    test('factory creates the native Observer when it is not overridden', () async {
      final values = <String>[];
      final observer = Observer<String>(
        onChanged: (_, String value) => values.add(value),
        binaryMessenger: messenger,
      );
      // Let the call to create the native Observer complete.
      await pumpEventQueue();

      const value = 'value';
      observer.onChanged(observer, value);

      expect(values, <String>[value]);
      expect(messenger.sentChannels, <String>['$channelPrefix.Observer.pigeon_defaultConstructor']);
    });

    test('factory uses GenericsPigeonOverrides.observerNew when it is set', () {
      final overrideObserver = Observer<String>.detached(onChanged: (_, _) {});
      GenericsPigeonOverrides.observerNew =
          <T>({required void Function(Observer<T>, T) onChanged}) =>
              overrideObserver as Observer<T>;

      final observer = Observer<String>(onChanged: (_, _) {}, binaryMessenger: messenger);

      expect(observer, same(overrideObserver));
      expect(messenger.sentChannels, isEmpty);
    });

    test('pigeon_copy returns an Observer that calls the same typed callback', () {
      final values = <String>[];
      final observer = Observer<String>.detached(
        onChanged: (_, String value) => values.add(value),
        pigeon_binaryMessenger: messenger,
      );

      final Observer<String> copy = observer.pigeon_copy();
      const value = 'value';
      copy.onChanged(copy, value);

      expect(copy, isNot(same(observer)));
      expect(values, <String>[value]);
    });
  });
}

/// A [LiveData] that can be constructed by tests.
///
/// [LiveData.detached] is protected, so tests use this subclass to create
/// instances.
class _TestLiveData<T> extends LiveData<T> {
  _TestLiveData({
    required super.type,
    // ignore: non_constant_identifier_names
    super.pigeon_binaryMessenger,
  }) : super.detached();
}

/// The identifier of the next instance added by [_addHostCreatedInstance].
///
/// Native-created instances use identifiers starting at 2^16.
int _nextHostIdentifier = 65536;

/// Adds [instance] to the default [PigeonInstanceManager] as if it was created
/// by the native side, so that native replies can refer to it.
///
/// Returns the identifier of [instance].
int _addHostCreatedInstance(PigeonInternalProxyApiBaseClass instance) {
  final int identifier = _nextHostIdentifier++;
  PigeonInstanceManager.instance.addHostCreatedInstance(instance, identifier);
  return identifier;
}

/// Sends a Pigeon Flutter API message on [channel] as if it came from the
/// native side, and fails if the Dart handler replies with an error.
///
/// [setUpGenerics] registers its handlers on the default [BinaryMessenger], so
/// the message is sent there.
Future<void> _sendFromNative(String channel, List<Object?> args) async {
  const MessageCodec<Object?> codec = _ProxyApiTestCodec();
  ByteData? reply;
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
    channel,
    codec.encodeMessage(args),
    (ByteData? data) => reply = data,
  );
  expect(codec.decodeMessage(reply), isEmpty, reason: 'Reply from $channel was an error.');
}

ExposureState _createExposureState() {
  return ExposureState.pigeon_detached(
    exposureCompensationRange: CameraIntegerRange.pigeon_detached(lower: -1, upper: 1),
    exposureCompensationStep: 1,
  );
}

CameraInfo _createCameraInfo(BinaryMessenger messenger) {
  return CameraInfo.detached(
    sensorRotationDegrees: 0,
    lensFacing: LensFacing.back,
    exposureState: _createExposureState(),
    pigeon_binaryMessenger: messenger,
  );
}

/// A [BinaryMessenger] that replies to Pigeon host API calls with values from
/// [replies] and records the messages that were sent.
class _FakeBinaryMessenger extends BinaryMessenger {
  /// The value to reply with for each channel.
  ///
  /// Channels without an entry are replied to with null, which is the reply
  /// for host API methods that return void.
  final Map<String, Object?> replies = <String, Object?>{};

  /// The channels that messages were sent on, in order.
  final List<String> sentChannels = <String>[];

  /// The decoded messages that were sent, in order.
  ///
  /// ProxyApi instances in a message are decoded as their identifiers.
  final List<Object?> sentMessages = <Object?>[];

  static const MessageCodec<Object?> _codec = _ProxyApiTestCodec();

  @override
  Future<ByteData?>? send(String channel, ByteData? message) async {
    sentChannels.add(channel);
    sentMessages.add(_codec.decodeMessage(message));
    return _codec.encodeMessage(<Object?>[replies[channel]]);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) {}

  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    ui.PlatformMessageResponseCallback? callback,
  ) async {}
}

/// Encodes and decodes messages the way the native side of a Pigeon ProxyApi
/// does.
///
/// ProxyApi instances are sent as the marker 128 followed by their identifier
/// in the [PigeonInstanceManager]. When encoding a reply or a message from the
/// native side, the generated Dart codec decodes the identifier back into the
/// instance. When decoding a message sent by the generated Dart code, this
/// codec returns the identifier.
///
/// Only the enums that tests send from the native side are supported.
class _ProxyApiTestCodec extends StandardMessageCodec {
  const _ProxyApiTestCodec();

  static const int _proxyApiInstanceMarker = 128;

  // These must match the type markers that `_PigeonCodec` in
  // camerax_library.g.dart uses for each enum.
  static const int _liveDataSupportedTypeMarker = 132;
  static const int _lensFacingMarker = 135;

  @override
  void writeValue(WriteBuffer buffer, Object? value) {
    if (value is PigeonInternalProxyApiBaseClass) {
      buffer.putUint8(_proxyApiInstanceMarker);
      writeValue(buffer, PigeonInstanceManager.instance.getIdentifier(value));
    } else if (value is LiveDataSupportedType) {
      buffer.putUint8(_liveDataSupportedTypeMarker);
      writeValue(buffer, value.index);
    } else if (value is LensFacing) {
      buffer.putUint8(_lensFacingMarker);
      writeValue(buffer, value.index);
    } else {
      super.writeValue(buffer, value);
    }
  }

  @override
  Object? readValueOfType(int type, ReadBuffer buffer) {
    if (type == _proxyApiInstanceMarker) {
      return readValue(buffer);
    }
    return super.readValueOfType(type, buffer);
  }
}
