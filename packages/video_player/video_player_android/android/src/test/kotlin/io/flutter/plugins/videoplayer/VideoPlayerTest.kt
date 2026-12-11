// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackGroup
import androidx.media3.common.Tracks
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import com.google.common.collect.ImmutableList
import io.flutter.plugins.videoplayer.platformview.PlatformViewExoPlayerEventListener
import io.flutter.view.TextureRegistry.SurfaceProducer
import java.util.concurrent.TimeUnit
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.function.ThrowingRunnable
import org.junit.runner.RunWith
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.mockito.kotlin.any
import org.mockito.kotlin.argumentCaptor
import org.mockito.kotlin.atLeastOnce
import org.mockito.kotlin.doThrow
import org.mockito.kotlin.eq
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowLooper

/**
 * Unit tests for [VideoPlayer].
 *
 * This test suite *narrowly verifies* that [VideoPlayer] interfaces with the [ ] interface
 * *exactly* as it did when the test suite was created. That is, if the behavior changes, this test
 * will need to change. However, this suite should catch bugs related to *"this is a safe refactor
 * with no behavior changes"*.
 *
 * It's hypothetically possible to write better tests using [ ], but you really need a PhD in the
 * Android media APIs in order to figure out how to set everything up so the player "works".
 */
@RunWith(RobolectricTestRunner::class)
class VideoPlayerTest {
  private lateinit var fakeVideoAsset: FakeVideoAsset

  private val mockEvents: VideoPlayerCallbacks = mock()

  private val mockExoPlayer: ExoPlayer = mock()

  @get:Rule var initRule: MockitoRule = MockitoJUnit.rule()

  /** A test subclass of [VideoPlayer] that exposes the abstract class for testing. */
  private inner class TestVideoPlayer(
      events: VideoPlayerCallbacks,
      mediaItem: MediaItem,
      options: VideoPlayerOptions,
      surfaceProducer: SurfaceProducer?,
      exoPlayerProvider: () -> ExoPlayer
  ) : VideoPlayer(events, mediaItem, options, surfaceProducer, exoPlayerProvider) {
    override fun createExoPlayerEventListener(
        exoPlayer: ExoPlayer,
        surfaceProducer: SurfaceProducer?
    ): ExoPlayerEventListener {
      // Use platform view implementation for testing.
      return PlatformViewExoPlayerEventListener(exoPlayer, mockEvents)
    }
  }

  @Before
  fun setUp() {
    fakeVideoAsset = FakeVideoAsset(FAKE_ASSET_URL)
  }

  private fun createVideoPlayer(options: VideoPlayerOptions = VideoPlayerOptions()): VideoPlayer {
    return TestVideoPlayer(mockEvents, fakeVideoAsset.mediaItem, options, null) { mockExoPlayer }
  }

  @Test
  fun loadsAndPreparesProvidedMediaEnablesAudioFocusByDefault() {
    val videoPlayer = createVideoPlayer()

    verify(mockExoPlayer).setMediaItem(fakeVideoAsset.mediaItem)
    verify(mockExoPlayer).prepare()

    val attributesCaptor = argumentCaptor<AudioAttributes>()
    verify(mockExoPlayer).setAudioAttributes(attributesCaptor.capture(), eq(true))
    Assert.assertEquals(
        C.AUDIO_CONTENT_TYPE_MOVIE.toLong(), attributesCaptor.firstValue.contentType.toLong())

    videoPlayer.dispose()
  }

  @Test
  fun loadsAndPreparesProvidedMediaDisablesAudioFocusWhenMixModeSet() {
    val options = VideoPlayerOptions()
    options.mixWithOthers = true

    val videoPlayer = createVideoPlayer(options)

    val attributesCaptor = argumentCaptor<AudioAttributes>()
    verify(mockExoPlayer).setAudioAttributes(attributesCaptor.capture(), eq(false))
    Assert.assertEquals(
        C.AUDIO_CONTENT_TYPE_MOVIE.toLong(), attributesCaptor.firstValue.contentType.toLong())

    videoPlayer.dispose()
  }

  @Test
  fun playsAndPausesProvidedMedia() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.play()
    verify(mockExoPlayer).play()

    videoPlayer.pause()
    verify(mockExoPlayer).pause()

    videoPlayer.dispose()
  }

  @Test
  fun togglesLoopingEnablesAndDisablesRepeatMode() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.setLooping(true)
    verify(mockExoPlayer).setRepeatMode(Player.REPEAT_MODE_ALL)

    videoPlayer.setLooping(false)
    verify(mockExoPlayer).setRepeatMode(Player.REPEAT_MODE_OFF)

    videoPlayer.dispose()
  }

  @Test
  fun setVolumeIsClampedBetween0and1() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.setVolume(-1.0)
    verify(mockExoPlayer).setVolume(0f)

    videoPlayer.setVolume(2.0)
    verify(mockExoPlayer).setVolume(1f)

    videoPlayer.setVolume(0.5)
    verify(mockExoPlayer).setVolume(0.5f)

    videoPlayer.dispose()
  }

  @Test
  fun setPlaybackSpeedSetsPlaybackParametersWithValue() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.setPlaybackSpeed(2.5)
    verify(mockExoPlayer).setPlaybackParameters(PlaybackParameters(2.5f))

    videoPlayer.dispose()
  }

  @Test
  fun seekTo() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.seekTo(10L)
    verify(mockExoPlayer).seekTo(10)

    videoPlayer.dispose()
  }

  @Test
  fun getCurrentPosition() {
    val videoPlayer = createVideoPlayer()

    val playbackPosition = 20L
    whenever(mockExoPlayer.getCurrentPosition()).thenReturn(playbackPosition)

    val position = videoPlayer.getCurrentPosition()
    Assert.assertEquals(playbackPosition, position)

    videoPlayer.dispose()
  }

  @Test
  fun getBufferedPosition() {
    val videoPlayer = createVideoPlayer()

    val bufferedPosition = 10L
    whenever(mockExoPlayer.getBufferedPosition()).thenReturn(bufferedPosition)

    val position = videoPlayer.getBufferedPosition()
    Assert.assertEquals(bufferedPosition, position)

    videoPlayer.dispose()
  }

  @Test
  fun onInitializedCalledWhenVideoPlayerInitiallyAvailable() {
    val videoPlayer = createVideoPlayer()

    // Pretend we have a video, and capture the registered event listener.
    whenever(mockExoPlayer.getVideoFormat())
        .thenReturn(Format.Builder().setWidth(300).setHeight(200).setRotationDegrees(0).build())
    val listenerCaptor = argumentCaptor<Player.Listener>()
    verify(mockExoPlayer).addListener(listenerCaptor.capture())
    val listener = listenerCaptor.firstValue

    // Trigger an event that would trigger onInitialized.
    listener.onPlaybackStateChanged(Player.STATE_READY)
    verify(mockEvents).onInitialized(any(), any(), any(), any())

    videoPlayer.dispose()
  }

  @Test
  fun disposeReleasesExoPlayer() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.dispose()

    verify(mockExoPlayer).release()
  }

  // Helper method to set the length field on a mocked Tracks.Group
  private fun setGroupLength(group: Tracks.Group, length: Int) {
    try {
      val lengthField = group.javaClass.getDeclaredField("length")
      lengthField.setAccessible(true)
      lengthField.setInt(group, length)
    } catch (e: Exception) {
      throw RuntimeException("Failed to set length field", e)
    }
  }

  @Test
  fun testGetAudioTracks_withMultipleAudioTracks() {
    val mockTracks = mock<Tracks>()
    val mockAudioGroup1 = mock<Tracks.Group>()
    val mockAudioGroup2 = mock<Tracks.Group>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Create mock formats for audio tracks
    val audioFormat1 =
        Format.Builder()
            .setId("audio_track_1")
            .setLabel("English")
            .setLanguage("en")
            .setAverageBitrate(128000)
            .setSampleRate(48000)
            .setChannelCount(2)
            .setCodecs("mp4a.40.2")
            .build()

    val audioFormat2 =
        Format.Builder()
            .setId("audio_track_2")
            .setLabel("Español")
            .setLanguage("es")
            .setAverageBitrate(96000)
            .setSampleRate(44100)
            .setChannelCount(2)
            .setCodecs("mp4a.40.2")
            .build()

    // Mock audio groups and set length field
    setGroupLength(mockAudioGroup1, 1)
    setGroupLength(mockAudioGroup2, 1)

    whenever(mockAudioGroup1.getType()).thenReturn(C.TRACK_TYPE_AUDIO)
    whenever(mockAudioGroup1.getTrackFormat(0)).thenReturn(audioFormat1)
    whenever(mockAudioGroup1.isTrackSelected(0)).thenReturn(true)

    whenever(mockAudioGroup2.getType()).thenReturn(C.TRACK_TYPE_AUDIO)
    whenever(mockAudioGroup2.getTrackFormat(0)).thenReturn(audioFormat2)
    whenever(mockAudioGroup2.isTrackSelected(0)).thenReturn(false)

    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)

    // Mock tracks
    val groups = ImmutableList.of(mockAudioGroup1, mockAudioGroup2, mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getAudioTracks()
    val result: List<ExoPlayerAudioTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(2, result!!.size.toLong())

    // Verify first track
    val track1 = result.get(0)
    Assert.assertEquals(0L, track1.groupIndex)
    Assert.assertEquals(0L, track1.trackIndex)
    Assert.assertEquals("English", track1.label)
    Assert.assertEquals("en", track1.language)
    Assert.assertTrue(track1.isSelected)
    Assert.assertEquals(128000, track1.bitrate)
    Assert.assertEquals(48000, track1.sampleRate)
    Assert.assertEquals(2, track1.channelCount)
    Assert.assertEquals("mp4a.40.2", track1.codec)

    // Verify second track
    val track2 = result.get(1)
    Assert.assertEquals(1L, track2.groupIndex)
    Assert.assertEquals(0L, track2.trackIndex)
    Assert.assertEquals("Español", track2.label)
    Assert.assertEquals("es", track2.language)
    Assert.assertFalse(track2.isSelected)
    Assert.assertEquals(96000, track2.bitrate)
    Assert.assertEquals(44100, track2.sampleRate)
    Assert.assertEquals(2, track2.channelCount)
    Assert.assertEquals("mp4a.40.2", track2.codec)

    videoPlayer.dispose()
  }

  @Test
  fun testGetAudioTracks_withNoAudioTracks() {
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Mock video group only (no audio tracks)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getAudioTracks()
    val result: List<ExoPlayerAudioTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(0, result!!.size.toLong())

    videoPlayer.dispose()
  }

  @Test
  fun testGetAudioTracks_withNullValues() {
    val mockTracks = mock<Tracks>()
    val mockAudioGroup1 = mock<Tracks.Group>()

    // Create format with null/missing values
    val audioFormat =
        Format.Builder()
            .setId("audio_track_null")
            .setLabel(null) // Null label
            .setLanguage(null) // Null language
            .setAverageBitrate(Format.NO_VALUE) // No bitrate
            .setSampleRate(Format.NO_VALUE) // No sample rate
            .setChannelCount(Format.NO_VALUE) // No channel count
            .setCodecs(null) // Null codec
            .build()

    // Mock audio group and set length field
    setGroupLength(mockAudioGroup1, 1)
    whenever(mockAudioGroup1.getType()).thenReturn(C.TRACK_TYPE_AUDIO)
    whenever(mockAudioGroup1.getTrackFormat(0)).thenReturn(audioFormat)
    whenever(mockAudioGroup1.isTrackSelected(0)).thenReturn(false)

    val groups = ImmutableList.of(mockAudioGroup1)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getAudioTracks()
    val result: List<ExoPlayerAudioTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(1, result!!.size.toLong())

    val track = result.get(0)
    Assert.assertEquals(0L, track.groupIndex)
    Assert.assertEquals(0L, track.trackIndex)
    Assert.assertNull(track.label) // Null values should be preserved
    Assert.assertNull(track.language) // Null values should be preserved
    Assert.assertFalse(track.isSelected)
    Assert.assertNull(track.bitrate)
    Assert.assertNull(track.sampleRate)
    Assert.assertNull(track.channelCount)
    Assert.assertNull(track.codec)

    videoPlayer.dispose()
  }

  @Test
  fun testGetAudioTracks_withMultipleTracksInSameGroup() {
    val mockTracks = mock<Tracks>()
    val mockAudioGroup1 = mock<Tracks.Group>()

    // Create format for group with multiple tracks
    val audioFormat1 =
        Format.Builder()
            .setId("audio_track_1")
            .setLabel("Track 1")
            .setLanguage("en")
            .setAverageBitrate(128000)
            .build()

    val audioFormat2 =
        Format.Builder()
            .setId("audio_track_2")
            .setLabel("Track 2")
            .setLanguage("en")
            .setAverageBitrate(192000)
            .build()

    // Mock audio group with multiple tracks
    setGroupLength(mockAudioGroup1, 2)
    whenever(mockAudioGroup1.getType()).thenReturn(C.TRACK_TYPE_AUDIO)
    whenever(mockAudioGroup1.getTrackFormat(0)).thenReturn(audioFormat1)
    whenever(mockAudioGroup1.getTrackFormat(1)).thenReturn(audioFormat2)
    whenever(mockAudioGroup1.isTrackSelected(0)).thenReturn(true)
    whenever(mockAudioGroup1.isTrackSelected(1)).thenReturn(false)

    val groups = ImmutableList.of(mockAudioGroup1)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getAudioTracks()
    val result: List<ExoPlayerAudioTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(2, result!!.size.toLong())

    // Verify track indices are correct
    val track1 = result.get(0)
    val track2 = result.get(1)
    Assert.assertEquals(0L, track1.groupIndex)
    Assert.assertEquals(0L, track1.trackIndex)
    Assert.assertEquals(0L, track2.groupIndex)
    Assert.assertEquals(1L, track2.trackIndex)
    // Tracks have same group but different track indices
    Assert.assertEquals(track1.groupIndex, track2.groupIndex)
    Assert.assertNotEquals(track1.trackIndex, track2.trackIndex)

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_validIndices() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockParameters = mock<DefaultTrackSelector.Parameters>()
    val mockBuilder = mock<DefaultTrackSelector.Parameters.Builder>()

    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    val audioFormat =
        Format.Builder().setId("audio_track_1").setLabel("English").setLanguage("en").build()

    // Create a real TrackGroup with the format
    val trackGroup = TrackGroup(audioFormat)

    // Mock audio group with 2 tracks
    setGroupLength(mockAudioGroup, 2)
    whenever(mockAudioGroup.getType()).thenReturn(C.TRACK_TYPE_AUDIO)
    whenever(mockAudioGroup.getMediaTrackGroup()).thenReturn(trackGroup)

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)

    // Set up track selector BEFORE creating VideoPlayer
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockTrackSelector.buildUponParameters()).thenReturn(mockBuilder)
    whenever(mockBuilder.setOverrideForType(any())).thenReturn(mockBuilder)
    whenever(mockBuilder.build()).thenReturn(mockParameters)

    val videoPlayer = createVideoPlayer()

    // Test selecting a valid audio track
    videoPlayer.selectAudioTrack(0, 0)

    // Verify track selector was called
    verify(mockTrackSelector).buildUponParameters()
    verify(mockBuilder).setOverrideForType(any())
    verify(mockBuilder).build()
    verify(mockTrackSelector).setParameters(mockParameters)

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_nullTrackSelector() {
    // Track selector is null by default in mock
    val videoPlayer = createVideoPlayer()

    Assert.assertThrows<IllegalStateException?>(
        IllegalStateException::class.java, ThrowingRunnable { videoPlayer.selectAudioTrack(0, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_invalidGroupIndex() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    val audioFormat =
        Format.Builder().setId("audio_track_1").setLabel("English").setLanguage("en").build()

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with invalid group index (only 1 group exists at index 0)
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectAudioTrack(5, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_invalidTrackIndex() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    val audioFormat =
        Format.Builder().setId("audio_track_1").setLabel("English").setLanguage("en").build()

    // Mock audio group with only 1 track
    setGroupLength(mockAudioGroup, 1)
    whenever(mockAudioGroup.getType()).thenReturn(C.TRACK_TYPE_AUDIO)

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with invalid track index (only 1 track exists at index 0)
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectAudioTrack(0, 5) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_nonAudioGroup() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Mock video group (not audio)
    setGroupLength(mockVideoGroup, 1)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test selecting from a non-audio group
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectAudioTrack(0, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectAudioTrack_negativeIndices() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    val audioFormat =
        Format.Builder().setId("audio_track_1").setLabel("English").setLanguage("en").build()

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with negative indices - should be caught by bounds checking
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectAudioTrack(-1, 0) })

    videoPlayer.dispose()
  }

  // ==================== Video Track Tests ====================
  @Test
  fun testGetVideoTracks_withMultipleVideoTracks() {
    val mockTracks = mock<Tracks>()
    val mockVideoGroup1 = mock<Tracks.Group>()
    val mockVideoGroup2 = mock<Tracks.Group>()
    val mockAudioGroup = mock<Tracks.Group>()

    // Create mock formats for video tracks
    val videoFormat1 =
        Format.Builder()
            .setId("video_track_1")
            .setLabel("1080p")
            .setAverageBitrate(5000000)
            .setWidth(1920)
            .setHeight(1080)
            .setFrameRate(30.0f)
            .setCodecs("avc1.64001f")
            .build()

    val videoFormat2 =
        Format.Builder()
            .setId("video_track_2")
            .setLabel("720p")
            .setAverageBitrate(2500000)
            .setWidth(1280)
            .setHeight(720)
            .setFrameRate(24.0f)
            .setCodecs("avc1.4d401f")
            .build()

    // Mock video groups and set length field
    setGroupLength(mockVideoGroup1, 1)
    setGroupLength(mockVideoGroup2, 1)

    whenever(mockVideoGroup1.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup1.getTrackFormat(0)).thenReturn(videoFormat1)
    whenever(mockVideoGroup1.isTrackSelected(0)).thenReturn(true)

    whenever(mockVideoGroup2.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup2.getTrackFormat(0)).thenReturn(videoFormat2)
    whenever(mockVideoGroup2.isTrackSelected(0)).thenReturn(false)

    whenever(mockAudioGroup.getType()).thenReturn(C.TRACK_TYPE_AUDIO)

    // Mock tracks
    val groups = ImmutableList.of(mockVideoGroup1, mockVideoGroup2, mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getVideoTracks()
    val result: List<ExoPlayerVideoTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(2, result!!.size.toLong())

    // Verify first track
    val track1 = result.get(0)
    Assert.assertEquals(0L, track1.groupIndex)
    Assert.assertEquals(0L, track1.trackIndex)
    Assert.assertEquals("1080p", track1.label)
    Assert.assertTrue(track1.isSelected)
    Assert.assertEquals(5000000, track1.bitrate)
    Assert.assertEquals(1920, track1.width)
    Assert.assertEquals(1080, track1.height)
    Assert.assertEquals(30.0, track1.frameRate)
    Assert.assertEquals("avc1.64001f", track1.codec)

    // Verify second track
    val track2 = result.get(1)
    Assert.assertEquals(1L, track2.groupIndex)
    Assert.assertEquals(0L, track2.trackIndex)
    Assert.assertEquals("720p", track2.label)
    Assert.assertFalse(track2.isSelected)
    Assert.assertEquals(2500000, track2.bitrate)
    Assert.assertEquals(1280, track2.width)
    Assert.assertEquals(720, track2.height)
    Assert.assertEquals(24.0, track2.frameRate)
    Assert.assertEquals("avc1.4d401f", track2.codec)

    videoPlayer.dispose()
  }

  @Test
  fun testGetVideoTracks_withNoVideoTracks() {
    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    // Mock audio group only (no video tracks)
    whenever(mockAudioGroup.getType()).thenReturn(C.TRACK_TYPE_AUDIO)

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getVideoTracks()
    val result: List<ExoPlayerVideoTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(0, result!!.size.toLong())

    videoPlayer.dispose()
  }

  @Test
  fun testGetVideoTracks_withNullValues() {
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Create format with null/missing values
    val videoFormat =
        Format.Builder()
            .setId("video_track_null")
            .setLabel(null) // Null label
            .setAverageBitrate(Format.NO_VALUE) // No bitrate
            .setWidth(Format.NO_VALUE) // No width
            .setHeight(Format.NO_VALUE) // No height
            .setFrameRate(Format.NO_VALUE.toFloat()) // No frame rate
            .setCodecs(null) // Null codec
            .build()

    // Mock video group and set length field
    setGroupLength(mockVideoGroup, 1)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup.getTrackFormat(0)).thenReturn(videoFormat)
    whenever(mockVideoGroup.isTrackSelected(0)).thenReturn(false)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getVideoTracks()
    val result: List<ExoPlayerVideoTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(1, result!!.size.toLong())

    val track = result.get(0)
    Assert.assertEquals(0L, track.groupIndex)
    Assert.assertEquals(0L, track.trackIndex)
    Assert.assertNull(track.label) // Null values should be preserved
    Assert.assertFalse(track.isSelected)
    Assert.assertNull(track.bitrate)
    Assert.assertNull(track.width)
    Assert.assertNull(track.height)
    Assert.assertNull(track.frameRate)
    Assert.assertNull(track.codec)

    videoPlayer.dispose()
  }

  @Test
  fun testGetVideoTracks_withMultipleTracksInSameGroup() {
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Create formats for group with multiple tracks (adaptive streaming scenario)
    val videoFormat1 =
        Format.Builder()
            .setId("video_track_1")
            .setLabel("1080p")
            .setWidth(1920)
            .setHeight(1080)
            .setAverageBitrate(5000000)
            .build()

    val videoFormat2 =
        Format.Builder()
            .setId("video_track_2")
            .setLabel("720p")
            .setWidth(1280)
            .setHeight(720)
            .setAverageBitrate(2500000)
            .build()

    // Mock video group with multiple tracks
    setGroupLength(mockVideoGroup, 2)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup.getTrackFormat(0)).thenReturn(videoFormat1)
    whenever(mockVideoGroup.getTrackFormat(1)).thenReturn(videoFormat2)
    whenever(mockVideoGroup.isTrackSelected(0)).thenReturn(true)
    whenever(mockVideoGroup.isTrackSelected(1)).thenReturn(false)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)

    val videoPlayer = createVideoPlayer()

    // Test the method
    val nativeData = videoPlayer.getVideoTracks()
    val result: List<ExoPlayerVideoTrackData>? = nativeData.exoPlayerTracks

    // Verify results
    Assert.assertNotNull(result)
    Assert.assertEquals(2, result!!.size.toLong())

    // Verify track indices are correct
    val track1 = result.get(0)
    val track2 = result.get(1)
    Assert.assertEquals(0L, track1.groupIndex)
    Assert.assertEquals(0L, track1.trackIndex)
    Assert.assertEquals(0L, track2.groupIndex)
    Assert.assertEquals(1L, track2.trackIndex)
    // Tracks have same group but different track indices
    Assert.assertEquals(track1.groupIndex, track2.groupIndex)
    Assert.assertNotEquals(track1.trackIndex, track2.trackIndex)

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_validIndices() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockParameters = mock<DefaultTrackSelector.Parameters>()
    val mockBuilder = mock<DefaultTrackSelector.Parameters.Builder>()

    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    val videoFormat =
        Format.Builder()
            .setId("video_track_1")
            .setLabel("1080p")
            .setWidth(1920)
            .setHeight(1080)
            .build()

    // Create a real TrackGroup with the format
    val trackGroup = TrackGroup(videoFormat)

    // Mock video group with 2 tracks
    setGroupLength(mockVideoGroup, 2)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup.getMediaTrackGroup()).thenReturn(trackGroup)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)

    // Set up track selector BEFORE creating VideoPlayer
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getVideoFormat()).thenReturn(videoFormat)
    whenever(mockTrackSelector.buildUponParameters()).thenReturn(mockBuilder)
    whenever(mockBuilder.setOverrideForType(any())).thenReturn(mockBuilder)
    whenever(mockBuilder.setTrackTypeDisabled(any(), any())).thenReturn(mockBuilder)
    whenever(mockBuilder.build()).thenReturn(mockParameters)

    val videoPlayer = createVideoPlayer()

    // Test selecting a valid video track
    videoPlayer.selectVideoTrack(0, 0)

    // Verify track selector was called
    verify(mockTrackSelector, atLeastOnce()).buildUponParameters()
    verify(mockBuilder, atLeastOnce()).build()
    verify(mockTrackSelector, atLeastOnce()).setParameters(mockParameters)

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_disposeDuringDimensionChangeDelayDoesNotCrash() {
    // Regression test: disposing the player during the 150ms postDelayed
    // dimension-change workaround used to call seekTo()/play() on a released
    // ExoPlayer, throwing IllegalStateException. After the fix, dispose()
    // cancels the pending callback (and sets isDisposed) so the runnable
    // becomes a no-op.
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockParameters = mock<DefaultTrackSelector.Parameters>()
    val mockBuilder = mock<DefaultTrackSelector.Parameters.Builder>()

    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Current playing format: 720p. New selected track: 1080p — triggers the
    // dimension-change branch that posts the delayed re-enable callback.
    val currentFormat = Format.Builder().setId("cur").setWidth(1280).setHeight(720).build()
    val newFormat = Format.Builder().setId("new").setWidth(1920).setHeight(1080).build()

    val trackGroup = TrackGroup(newFormat)
    setGroupLength(mockVideoGroup, 1)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup.getMediaTrackGroup()).thenReturn(trackGroup)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)

    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getVideoFormat()).thenReturn(currentFormat)
    whenever(mockExoPlayer.isPlaying()).thenReturn(true)
    whenever(mockExoPlayer.getCurrentPosition()).thenReturn(1234L)
    whenever(mockTrackSelector.buildUponParameters()).thenReturn(mockBuilder)
    whenever(mockBuilder.setOverrideForType(any())).thenReturn(mockBuilder)
    whenever(mockBuilder.setTrackTypeDisabled(any(), any())).thenReturn(mockBuilder)
    whenever(mockBuilder.build()).thenReturn(mockParameters)

    val videoPlayer = createVideoPlayer()

    // Schedule the delayed renderer-reset callback.
    videoPlayer.selectVideoTrack(0, 0)

    // Simulate the player being disposed before the 150ms timer fires.
    videoPlayer.dispose()

    // Releasing the player makes further calls on it throw — model that on
    // the mock so a stray seekTo/play after dispose would surface.
    doThrow(IllegalStateException("Player released")).whenever(mockExoPlayer).seekTo(any())
    doThrow(IllegalStateException("Player released")).whenever(mockExoPlayer).play()

    // Advance the main looper past the 150ms delay. Without the fix this
    // throws IllegalStateException; with the fix the callback is cancelled.
    ShadowLooper.shadowMainLooper().idleFor(200, TimeUnit.MILLISECONDS)

    verify(mockExoPlayer, never()).seekTo(any())
    verify(mockExoPlayer, never()).play()
  }

  @Test
  fun testSelectVideoTrack_nullCurrentFormatStillUsesRendererResetWorkaround() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockParameters = mock<DefaultTrackSelector.Parameters>()
    val mockBuilder = mock<DefaultTrackSelector.Parameters.Builder>()

    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    val newFormat = Format.Builder().setId("new").setWidth(1920).setHeight(1080).build()

    val trackGroup = TrackGroup(newFormat)
    setGroupLength(mockVideoGroup, 1)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)
    whenever(mockVideoGroup.getMediaTrackGroup()).thenReturn(trackGroup)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)

    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getVideoFormat()).thenReturn(null)
    whenever(mockExoPlayer.isPlaying()).thenReturn(false)
    whenever(mockExoPlayer.getCurrentPosition()).thenReturn(1234L)
    whenever(mockTrackSelector.buildUponParameters()).thenReturn(mockBuilder)
    whenever(mockBuilder.setOverrideForType(any())).thenReturn(mockBuilder)
    whenever(mockBuilder.setTrackTypeDisabled(any(), any())).thenReturn(mockBuilder)
    whenever(mockBuilder.build()).thenReturn(mockParameters)

    val videoPlayer = createVideoPlayer()

    videoPlayer.selectVideoTrack(0, 0)

    verify(mockBuilder).setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, true)

    ShadowLooper.shadowMainLooper().idleFor(200, TimeUnit.MILLISECONDS)

    verify(mockBuilder).setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, false)
    verify(mockBuilder, atLeastOnce()).setOverrideForType(any())

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_nullTrackSelector() {
    // Track selector is null by default in mock
    val videoPlayer = createVideoPlayer()

    Assert.assertThrows<IllegalStateException>(
        IllegalStateException::class.java, ThrowingRunnable { videoPlayer.selectVideoTrack(0, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_invalidGroupIndex() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with invalid group index (only 1 group exists at index 0)
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectVideoTrack(5, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_invalidTrackIndex() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    // Mock video group with only 1 track
    setGroupLength(mockVideoGroup, 1)
    whenever(mockVideoGroup.getType()).thenReturn(C.TRACK_TYPE_VIDEO)

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with invalid track index (only 1 track exists at index 0)
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectVideoTrack(0, 5) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_nonVideoGroup() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockAudioGroup = mock<Tracks.Group>()

    // Mock audio group (not video)
    setGroupLength(mockAudioGroup, 1)
    whenever(mockAudioGroup.getType()).thenReturn(C.TRACK_TYPE_AUDIO)

    val groups = ImmutableList.of(mockAudioGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test selecting from a non-video group
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectVideoTrack(0, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testSelectVideoTrack_negativeIndices() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockTracks = mock<Tracks>()
    val mockVideoGroup = mock<Tracks.Group>()

    val groups = ImmutableList.of(mockVideoGroup)
    whenever(mockTracks.getGroups()).thenReturn(groups)
    whenever(mockExoPlayer.getCurrentTracks()).thenReturn(mockTracks)
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)

    val videoPlayer = createVideoPlayer()

    // Test with negative group index only (not both -1)
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { videoPlayer.selectVideoTrack(-1, 0) })

    videoPlayer.dispose()
  }

  @Test
  fun testEnableAutoVideoQuality() {
    val mockTrackSelector = mock<DefaultTrackSelector>()
    val mockParameters = mock<DefaultTrackSelector.Parameters>()
    val mockBuilder = mock<DefaultTrackSelector.Parameters.Builder>()

    // Set up track selector
    whenever(mockExoPlayer.getTrackSelector()).thenReturn(mockTrackSelector)
    whenever(mockTrackSelector.buildUponParameters()).thenReturn(mockBuilder)
    whenever(mockBuilder.clearOverridesOfType(C.TRACK_TYPE_VIDEO)).thenReturn(mockBuilder)
    whenever(mockBuilder.build()).thenReturn(mockParameters)

    val videoPlayer = createVideoPlayer()

    // Test enabling auto quality
    videoPlayer.enableAutoVideoQuality()

    // Verify track selector cleared video overrides
    verify(mockTrackSelector).buildUponParameters()
    verify(mockBuilder).clearOverridesOfType(C.TRACK_TYPE_VIDEO)
    verify(mockBuilder).build()
    verify(mockTrackSelector).setParameters(mockParameters)

    videoPlayer.dispose()
  }

  companion object {
    private const val FAKE_ASSET_URL = "https://flutter.dev/movie.mp4"
  }
}
