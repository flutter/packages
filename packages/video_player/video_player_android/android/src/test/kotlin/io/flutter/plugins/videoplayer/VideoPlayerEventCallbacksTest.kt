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
import org.mockito.ArgumentCaptor
import org.mockito.ArgumentMatchers
import org.mockito.Captor
import org.mockito.Mock
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests [VideoPlayerEventCallbacks].
 * 
 * 
 * This test suite *narrowly verifies* that calling the provided event callbacks, such as
 * [VideoPlayerEventCallbacks.onPlaybackStateChanged], produces the
 * expected data as an encoded [Map].
 * 
 * 
 * In other words, this tests that "the Java-side of the event channel works as expected".
 */
@RunWith(RobolectricTestRunner::class)
class VideoPlayerEventCallbacksTest {
    private var eventCallbacks: VideoPlayerEventCallbacks? = null

    @Mock
    private val mockEventSink: QueuingEventSink? = null

    @Captor
    private val eventCaptor: ArgumentCaptor<PlatformVideoEvent?>? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    @Before
    fun setUp() {
        eventCallbacks = VideoPlayerEventCallbacks.Companion.withSink(mockEventSink!!)
    }

    @Test
    fun onInitializedSendsExpectedArguments() {
        val width = 800
        val height = 600
        val duration = 10L
        val rotation = 180
        eventCallbacks!!.onInitialized(width, height, duration, rotation)

        Mockito.verify<QueuingEventSink?>(mockEventSink).success(eventCaptor!!.capture()!!)

        val actual = eventCaptor.getValue()
        val expected =
            InitializationEvent(duration, width.toLong(), height.toLong(), rotation.toLong())
        Assert.assertEquals(expected, actual)
    }

    @Test
    fun onPlaybackStateChanged() {
        val state = PlatformPlaybackState.READY
        eventCallbacks!!.onPlaybackStateChanged(state)

        Mockito.verify<QueuingEventSink?>(mockEventSink).success(eventCaptor!!.capture()!!)

        val actual = eventCaptor.getValue()
        val expected = PlaybackStateChangeEvent(state)
        Assert.assertEquals(expected, actual)
    }

    @Test
    fun onError() {
        eventCallbacks!!.onError("code", "message", "details")

        Mockito.verify<QueuingEventSink?>(mockEventSink).error(
            ArgumentMatchers.eq<String?>("code"),
            ArgumentMatchers.eq<String?>("message"),
            ArgumentMatchers.eq<String?>("details")
        )
    }

    @Test
    fun onIsPlayingStateUpdate() {
        eventCallbacks!!.onIsPlayingStateUpdate(true)

        Mockito.verify<QueuingEventSink?>(mockEventSink).success(eventCaptor!!.capture()!!)

        val actual = eventCaptor.getValue()
        val expected = IsPlayingStateEvent(true)
        Assert.assertEquals(expected, actual)
    }

    @Test
    fun onAudioTrackChanged() {
        val trackId = "0_1"
        eventCallbacks!!.onAudioTrackChanged(trackId)

        Mockito.verify<QueuingEventSink?>(mockEventSink).success(eventCaptor!!.capture()!!)

        val actual = eventCaptor.getValue()
        val expected = AudioTrackChangedEvent(trackId)
        Assert.assertEquals(expected, actual)
    }

    @Test
    fun onVideoTrackChanged() {
        val trackId = "0_2"
        eventCallbacks!!.onVideoTrackChanged(trackId)

        Mockito.verify<QueuingEventSink?>(mockEventSink).success(eventCaptor!!.capture()!!)

        val actual = eventCaptor.getValue()
        val expected = VideoTrackChangedEvent(trackId)
        Assert.assertEquals(expected, actual)
    }

    @Test
    fun dispose_removesHandlerFromEventChannel() {
        val mockMessenger = Mockito.mock<BinaryMessenger>(BinaryMessenger::class.java)
        val mockEventChannel =
            Mockito.mock<VideoEventsEventChannel?>(VideoEventsEventChannel::class.java)
        val callbacks =
            bindTo(
                mockMessenger, "1"
            ) { messenger: BinaryMessenger?, handler: VideoEventsStreamHandler?, identifier: String? -> mockEventChannel!! }

        callbacks.onDisposed()

        // Disposing the callback handler should unregister it as the stream handler to avoid leaking.
        Mockito.verify<VideoEventsEventChannel?>(mockEventChannel).setStreamHandler(null)
    }
}
