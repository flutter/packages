// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugins.videoplayer.VideoPlayerEventCallbacks.Companion.bindTo
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.mockito.kotlin.argumentCaptor
import org.mockito.kotlin.eq
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests [VideoPlayerEventCallbacks].
 *
 * This test suite *narrowly verifies* that calling the provided event callbacks, such as
 * [VideoPlayerEventCallbacks.onPlaybackStateChanged], produces the expected data as an encoded
 * [Map].
 *
 * In other words, this tests that "the Java-side of the event channel works as expected".
 */
@RunWith(RobolectricTestRunner::class)
class VideoPlayerEventCallbacksTest {
  private lateinit var eventCallbacks: VideoPlayerEventCallbacks

  private val mockEventSink: QueuingEventSink = mock()

  @get:Rule var initRule: MockitoRule = MockitoJUnit.rule()

  @Before
  fun setUp() {
    eventCallbacks = VideoPlayerEventCallbacks.Companion.withSink(mockEventSink)
  }

  @Test
  fun onInitializedSendsExpectedArguments() {
    val width = 800
    val height = 600
    val duration = 10L
    val rotation = 180
    eventCallbacks.onInitialized(width, height, duration, rotation)

    val eventCaptor = argumentCaptor<PlatformVideoEvent>()
    verify(mockEventSink).success(eventCaptor.capture())

    val expected = InitializationEvent(duration, width.toLong(), height.toLong(), rotation.toLong())
    Assert.assertEquals(expected, eventCaptor.firstValue)
  }

  @Test
  fun onPlaybackStateChanged() {
    val state = PlatformPlaybackState.READY
    eventCallbacks.onPlaybackStateChanged(state)

    val eventCaptor = argumentCaptor<PlatformVideoEvent>()
    verify(mockEventSink).success(eventCaptor.capture())

    val expected = PlaybackStateChangeEvent(state)
    Assert.assertEquals(expected, eventCaptor.firstValue)
  }

  @Test
  fun onError() {
    eventCallbacks.onError("code", "message", "details")

    verify(mockEventSink).error(eq("code"), eq("message"), eq("details"))
  }

  @Test
  fun onIsPlayingStateUpdate() {
    eventCallbacks.onIsPlayingStateUpdate(true)

    val eventCaptor = argumentCaptor<PlatformVideoEvent>()
    verify(mockEventSink).success(eventCaptor.capture())

    val expected = IsPlayingStateEvent(true)
    Assert.assertEquals(expected, eventCaptor.firstValue)
  }

  @Test
  fun onAudioTrackChanged() {
    val trackId = "0_1"
    eventCallbacks.onAudioTrackChanged(trackId)

    val eventCaptor = argumentCaptor<PlatformVideoEvent>()
    verify(mockEventSink).success(eventCaptor.capture())

    val expected = AudioTrackChangedEvent(trackId)
    Assert.assertEquals(expected, eventCaptor.firstValue)
  }

  @Test
  fun onVideoTrackChanged() {
    val trackId = "0_2"
    eventCallbacks.onVideoTrackChanged(trackId)

    val eventCaptor = argumentCaptor<PlatformVideoEvent>()
    verify(mockEventSink).success(eventCaptor.capture())

    val expected = VideoTrackChangedEvent(trackId)
    Assert.assertEquals(expected, eventCaptor.firstValue)
  }

  @Test
  fun dispose_removesHandlerFromEventChannel() {
    val mockMessenger = mock<BinaryMessenger>()
    val mockEventChannel = mock<VideoEventsEventChannel>()
    val callbacks =
        bindTo(mockMessenger, "1") {
            messenger: BinaryMessenger?,
            handler: VideoEventsStreamHandler?,
            identifier: String? ->
          mockEventChannel
        }

    callbacks.onDisposed()

    // Disposing the callback handler should unregister it as the stream handler to avoid leaking.
    verify(mockEventChannel).setStreamHandler(null)
  }
}
