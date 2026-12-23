// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.example.test_plugin

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.mockk.CapturingSlot
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.every
import io.mockk.mockk
import io.mockk.slot
import io.mockk.verify
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
internal class AsyncHandlersTest {

  @Before
  fun setUp() {
    Dispatchers.setMain(UnconfinedTestDispatcher())
  }

  @After
  fun tearDown() {
    Dispatchers.resetMain()
  }

  @Test
  fun testAsyncHost2Flutter() = runTest {
    val binaryMessenger = mockk<BinaryMessenger>()
    val api = FlutterIntegrationCoreApi(binaryMessenger)

    val value = "Test"

    every { binaryMessenger.send(any(), any(), any()) } answers
        {
          val codec = FlutterIntegrationCoreApi.codec
          val message = arg<ByteBuffer>(1)
          val reply = arg<BinaryMessenger.BinaryReply>(2)
          message.position(0)
          val replyData = codec.encodeMessage(listOf(value))
          replyData?.position(0)
          reply.reply(replyData)
        }

    val res = api.echoAsyncString(value)
    assertEquals(value, res)

    verify {
      binaryMessenger.send(
          "dev.flutter.pigeon.pigeon_integration_tests.FlutterIntegrationCoreApi.echoAsyncString",
          any(),
          any())
    }
  }

  @Test
  fun testAsyncFlutter2HostEcho() {
    val binaryMessenger = mockk<BinaryMessenger>()
    val api = mockk<HostSmallApi>()

    val handlerSlot = slot<BinaryMessenger.BinaryMessageHandler>()

    val input = "Test"
    val channelName = "dev.flutter.pigeon.pigeon_integration_tests.HostSmallApi.echo"

    every {
      binaryMessenger.setMessageHandler(
          "dev.flutter.pigeon.pigeon_integration_tests.HostSmallApi.voidVoid", any())
    } returns Unit
    every { binaryMessenger.setMessageHandler(channelName, capture(handlerSlot)) } returns Unit
    coEvery { api.echo(any()) } returns input

    HostSmallApi.setUp(binaryMessenger, api)

    val codec = HostSmallApi.codec
    val message = codec.encodeMessage(listOf(input))
    message?.rewind()
    handlerSlot.captured.onMessage(message) {
      assertNotNull(it)
      it?.rewind()
      @Suppress("UNCHECKED_CAST") val wrapped = codec.decodeMessage(it) as MutableList<Any>?
      assertNotNull(wrapped)
      wrapped?.let { assertEquals(input, wrapped.first()) }
    }

    verify { binaryMessenger.setMessageHandler(channelName, handlerSlot.captured) }
    coVerify { api.echo(input) }
  }

  @Test
  fun testAsyncFlutter2HostVoidVoid() {
    val binaryMessenger = mockk<BinaryMessenger>()
    val api = mockk<HostSmallApi>()

    val handlerSlot = slot<BinaryMessenger.BinaryMessageHandler>()

    val channelName = "dev.flutter.pigeon.pigeon_integration_tests.HostSmallApi.voidVoid"

    every { binaryMessenger.setMessageHandler(channelName, capture(handlerSlot)) } returns Unit
    every {
      binaryMessenger.setMessageHandler(
          "dev.flutter.pigeon.pigeon_integration_tests.HostSmallApi.echo", any())
    } returns Unit
    coEvery { api.voidVoid() } returns Unit

    HostSmallApi.setUp(binaryMessenger, api)

    val codec = HostSmallApi.codec
    val message = codec.encodeMessage(null)
    handlerSlot.captured.onMessage(message) {
      it?.rewind()
      @Suppress("UNCHECKED_CAST") val wrapped = codec.decodeMessage(it) as MutableList<Any>?
      assertNotNull(wrapped)
      assertNull(wrapped?.first())
    }

    verify { binaryMessenger.setMessageHandler(channelName, handlerSlot.captured) }
    coVerify { api.voidVoid() }
  }

  @Test
  fun testHostStreamFiniteFlowEmitsValuesAndDone() {
    val sentFrames = mutableListOf<List<Any?>>()
    val (binaryMessenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), sentFrames)
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(2L, 10L) } returns flowOf(10L, 11L)

    StreamHostTestApi.setUp(binaryMessenger, api)
    val numbersHandler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(numbersHandler, listOf("listen", 1L, 2L, 10L)))
    assertEquals(
        listOf(listOf(1L, 0L, 10L), listOf(1L, 0L, 11L), listOf(1L, 2L)),
        sentFrames,
    )

    StreamHostTestApi.setUp(binaryMessenger, null)
  }

  @Test
  fun testHostStreamNonSafeCollectorFlowStopsOnCancel() {
    val frames = mutableListOf<List<Any?>>()
    lateinit var handler: BinaryMessenger.BinaryMessageHandler
    val (messenger, slots) =
        mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames) { frame ->
          if (frame[1] == 0L && frames.size == 1) {
            sendStreamControl(handler, listOf("cancel", 42L))
          }
        }
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(3L, 10L) } returns flowOf(10L, 11L, 12L)

    StreamHostTestApi.setUp(messenger, api)
    handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 42L, 3L, 10L)))
    assertEquals(listOf(listOf(42L, 0L, 10L)), frames)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamTeardownCancelsActiveFlowAndCallback() {
    val sentFrames = mutableListOf<List<Any?>>()
    val (binaryMessenger, slots) =
        mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL, STREAM_CALLBACK_CHANNEL), sentFrames)
    val api = mockk<StreamHostTestApi>()

    var flowCancelled = false
    every { api.streamNumbers(99L, 0L) } returns
        flow {
          try {
            emit(0L)
            awaitCancellation()
          } finally {
            flowCancelled = true
          }
        }
    var callbackClosed = false
    every { api.streamViaCallback("p", 1L, any()) } answers
        {
          val sink = arg<EventChannelTestsPigeonEventSink<String>>(2)
          sink.success("p:0")
          AutoCloseable { callbackClosed = true }
        }

    StreamHostTestApi.setUp(binaryMessenger, api)
    val numbersHandler = slots[STREAM_NUMBERS_CHANNEL]!!.captured
    val callbackHandler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(numbersHandler, listOf("listen", 2L, 99L, 0L)))
    assertEquals(listOf(null), sendStreamControl(callbackHandler, listOf("listen", 3L, "p", 1L)))
    assertEquals(listOf(listOf(2L, 0L, 0L), listOf(3L, 0L, "p:0")), sentFrames)

    StreamHostTestApi.setUp(binaryMessenger, null)
    assertTrue(flowCancelled)
    assertTrue(callbackClosed)
    verify { binaryMessenger.setMessageHandler(STREAM_NUMBERS_CHANNEL, null) }
    verify { binaryMessenger.setMessageHandler(STREAM_CALLBACK_CHANNEL, null) }
  }

  @Test
  fun testHostStreamEmptyFlowEmitsOnlyDone() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(0L, 0L) } returns emptyFlow()

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 21L, 0L, 0L)))
    assertEquals(listOf(listOf(21L, 2L)), frames)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamUnknownControlActionReturnsInvalidActionError() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()
    StreamHostTestApi.setUp(messenger, api)

    val reply = sendStreamControl(slots[STREAM_NUMBERS_CHANNEL]!!.captured, listOf("bogus", 99L))
    assertEquals(3, reply.size)
    assertEquals("invalid-action", reply[0])
    assertTrue((reply[1] as String).contains("bogus"))
    assertTrue(frames.isEmpty())

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamMultiEngineIsolation() {
    val framesA = mutableListOf<List<Any?>>()
    val framesB = mutableListOf<List<Any?>>()
    val (messengerA, slotsA) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), framesA)
    val (messengerB, slotsB) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), framesB)
    val apiA = mockk<StreamHostTestApi>()
    val apiB = mockk<StreamHostTestApi>()

    var flowACancelled = false
    var flowBCancelled = false
    every { apiA.streamNumbers(10L, 0L) } returns
        flow {
          try {
            emit(1L)
            awaitCancellation()
          } finally {
            flowACancelled = true
          }
        }
    every { apiB.streamNumbers(10L, 0L) } returns
        flow {
          try {
            emit(2L)
            awaitCancellation()
          } finally {
            flowBCancelled = true
          }
        }

    StreamHostTestApi.setUp(messengerA, apiA)
    StreamHostTestApi.setUp(messengerB, apiB)

    val handlerA = slotsA[STREAM_NUMBERS_CHANNEL]!!.captured
    val handlerB = slotsB[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handlerA, listOf("listen", 0L, 10L, 0L)))
    assertEquals(listOf(null), sendStreamControl(handlerB, listOf("listen", 0L, 10L, 0L)))
    assertFalse(flowACancelled)
    assertFalse(flowBCancelled)
    assertEquals(listOf(listOf(0L, 0L, 1L)), framesA)
    assertEquals(listOf(listOf(0L, 0L, 2L)), framesB)

    // Tearing down messengerB must NOT cancel messengerA's active stream.
    StreamHostTestApi.setUp(messengerB, null)
    assertTrue(flowBCancelled)
    assertFalse(flowACancelled)

    StreamHostTestApi.setUp(messengerA, null)
  }

  @Test
  fun testHostStreamSupersedingSubscriptionCancelsOldFlow() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var oldFlowCancelled = false
    var replacementFlowCancelled = false
    every { api.streamNumbers(10L, 0L) } returns
        flow {
          try {
            emit(1L)
            awaitCancellation()
          } finally {
            oldFlowCancelled = true
          }
        }
    every { api.streamNumbers(10L, 50L) } returns
        flow {
          try {
            emit(50L)
            awaitCancellation()
          } finally {
            replacementFlowCancelled = true
          }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 0L, 10L, 0L)))
    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 0L, 10L, 50L)))
    assertTrue(oldFlowCancelled)
    assertFalse(replacementFlowCancelled)

    assertEquals(listOf(null), sendStreamControl(handler, listOf("cancel", 0L)))
    assertTrue(replacementFlowCancelled)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamExplicitCancelCancelsFlow() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var flowCancelled = false
    every { api.streamNumbers(10L, 0L) } returns
        flow {
          try {
            emit(1L)
            awaitCancellation()
          } finally {
            flowCancelled = true
          }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 0L, 10L, 0L)))
    assertFalse(flowCancelled)
    assertEquals(listOf(null), sendStreamControl(handler, listOf("cancel", 0L)))
    assertTrue(flowCancelled)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamHostCancellationExceptionSendsErrorFrame() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(1L, -1L) } returns
        flow { throw CancellationException("host cancelled") }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 5L, 1L, -1L)))
    assertEquals(1, frames.size)
    assertEquals(5, frames[0].size)
    assertEquals(5L, frames[0][0])
    assertEquals(1L, frames[0][1])
    assertEquals("CancellationException", frames[0][2])
    assertTrue((frames[0][3] as String).contains("host cancelled"))

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamFlowExceptionSendsErrorFrame() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(1L, -2L) } returns flow { throw IllegalStateException("flow boom") }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 9L, 1L, -2L)))
    assertEquals(1, frames.size)
    assertEquals(5, frames[0].size)
    assertEquals(9L, frames[0][0])
    assertEquals(1L, frames[0][1])
    assertEquals("IllegalStateException", frames[0][2])
    assertTrue((frames[0][3] as String).contains("flow boom"))

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamSyncThrowReturnsErrorReply() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_NUMBERS_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()
    every { api.streamNumbers(1L, -3L) } throws IllegalStateException("sync boom")

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_NUMBERS_CHANNEL]!!.captured

    val syncErrReply = sendStreamControl(handler, listOf("listen", 10L, 1L, -3L))
    assertEquals(3, syncErrReply.size)
    assertEquals("IllegalStateException", syncErrReply[0])
    assertTrue((syncErrReply[1] as String).contains("sync boom"))
    assertTrue(frames.isEmpty())

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackSinkErrorTerminatesAndIgnoresSubsequentCalls() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    var closeCount = 0
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          capturedSink = arg(2)
          AutoCloseable { closeCount++ }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 6L, "cb", 1L)))
    val errorSink = capturedSink!!
    errorSink.success("first")
    errorSink.error("err_code", "err_msg", "err_det")
    errorSink.success("ignored")
    errorSink.endOfStream()
    assertEquals(
        listOf(listOf(6L, 0L, "first"), listOf(6L, 1L, "err_code", "err_msg", "err_det")),
        frames,
    )
    assertEquals(1, closeCount)

    StreamHostTestApi.setUp(messenger, null)
    assertEquals(1, closeCount)
  }

  @Test
  fun testHostStreamCallbackSinkEndOfStreamTerminatesAndIgnoresSubsequentCalls() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    var closeCount = 0
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          capturedSink = arg(2)
          AutoCloseable { closeCount++ }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 7L, "cb", 1L)))
    val doneSink = capturedSink!!
    doneSink.endOfStream()
    doneSink.success("ignored-after-done")
    assertEquals(listOf(listOf(7L, 2L)), frames)
    assertEquals(1, closeCount)

    StreamHostTestApi.setUp(messenger, null)
    assertEquals(1, closeCount)
  }

  @Test
  fun testHostStreamCallbackSyncEndOfStreamInvokesCloseableOnce() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var closeCount = 0
    every { api.streamViaCallback("sync-done", 1L, any()) } answers
        {
          val sink = arg<EventChannelTestsPigeonEventSink<String>>(2)
          sink.endOfStream()
          AutoCloseable { closeCount++ }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 11L, "sync-done", 1L)))
    assertEquals(listOf(listOf(11L, 2L)), frames)
    assertEquals(1, closeCount)

    // Teardown must not invoke the closeable a second time.
    StreamHostTestApi.setUp(messenger, null)
    assertEquals(1, closeCount)
  }

  @Test
  fun testHostStreamCallbackCancelBeforeAttachClosesHandleImmediately() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    lateinit var handler: BinaryMessenger.BinaryMessageHandler
    var closed = false
    every { api.streamViaCallback("cancel-before-return", 1L, any()) } answers
        {
          assertEquals(listOf(null), sendStreamControl(handler, listOf("cancel", 16L)))
          AutoCloseable { closed = true }
        }

    StreamHostTestApi.setUp(messenger, api)
    handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(
        listOf(null),
        sendStreamControl(handler, listOf("listen", 16L, "cancel-before-return", 1L)),
    )
    assertTrue(closed)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackExplicitCancelInvokesCloseable() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    var callbackClosed = false
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          capturedSink = arg(2)
          AutoCloseable { callbackClosed = true }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 8L, "cb", 1L)))
    val cancelSink = capturedSink!!
    assertEquals(listOf(null), sendStreamControl(handler, listOf("cancel", 8L)))
    assertTrue(callbackClosed)
    cancelSink.success("ignored-after-cancel")
    assertTrue(frames.isEmpty())

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackExplicitCancelPropagatesThrowingCloseable() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    every { api.streamViaCallback("throw-close", 1L, any()) } answers
        {
          AutoCloseable { throw EventChannelTestsError("close_err", "close failed", null) }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 12L, "throw-close", 1L)))
    val cancelErrReply = sendStreamControl(handler, listOf("cancel", 12L))
    assertEquals(listOf("close_err", "close failed", null), cancelErrReply)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackSyncThrowReturnsWrappedErrorReply() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    every { api.streamViaCallback("throw-listen", 1L, any()) } answers
        {
          capturedSink = arg(2)
          throw EventChannelTestsError("cb_sync_err", "listen failed", null)
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    val syncThrowReply = sendStreamControl(handler, listOf("listen", 13L, "throw-listen", 1L))
    assertEquals(listOf("cb_sync_err", "listen failed", null), syncThrowReply)
    capturedSink!!.success("ignored-after-throw")
    assertTrue(frames.isEmpty())

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackTeardownIsolatesThrowingCloseable() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var callbackClosed = false
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          AutoCloseable { callbackClosed = true }
        }
    every { api.streamViaCallback("throw-close", 1L, any()) } answers
        {
          AutoCloseable { throw EventChannelTestsError("close_err", "close failed", null) }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 14L, "throw-close", 1L)))
    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 15L, "cb", 1L)))
    StreamHostTestApi.setUp(messenger, null)
    assertTrue(callbackClosed)
  }

  private fun mockInteropStreamEngine(id: Long): FlutterEngine {
    val executor = mockk<DartExecutor>()
    val engine = mockk<FlutterEngine>()
    every { engine.engineId } returns id
    every { engine.dartExecutor } returns executor
    return engine
  }

  private fun jniIntStreamCallback(
      onData: (Long) -> Unit = {},
      onError: (String, String?, ByteArray?) -> Unit = { _, _, _ -> },
      onDone: () -> Unit = {},
  ): NativeInteropTestsPigeonIntStreamCallback =
      object : NativeInteropTestsPigeonIntStreamCallback {
        override fun onData(value: Long) = onData(value)

        override fun onError(code: String, message: String?, encodedDetails: ByteArray?) =
            onError(code, message, encodedDetails)

        override fun onDone() = onDone()
      }

  private fun jniStringStreamCallback(
      onData: (String?) -> Unit = {},
      onError: (String, String?, ByteArray?) -> Unit = { _, _, _ -> },
      onDone: () -> Unit = {},
  ): NativeInteropTestsPigeonStringStreamCallback =
      object : NativeInteropTestsPigeonStringStreamCallback {
        override fun onData(value: String?) = onData(value)

        override fun onError(code: String, message: String?, encodedDetails: ByteArray?) =
            onError(code, message, encodedDetails)

        override fun onDone() = onDone()
      }

  @Test
  fun testJniHostStreamUnregisterCancelsActiveFlowAndCallbackStreams() {
    val api = mockk<NativeInteropStreamHostApi>()
    val flowDataLatch = CountDownLatch(1)
    val flowCancelledLatch = CountDownLatch(1)
    var callbackClosed = false
    every { api.streamNumbers(99L, 0L) } returns
        flow {
          try {
            emit(1L)
            awaitCancellation()
          } finally {
            flowCancelledLatch.countDown()
          }
        }
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          val sink = arg<NativeInteropTestsPigeonEventSink<String>>(2)
          sink.success("cb:0")
          AutoCloseable { callbackClosed = true }
        }

    val engine = mockInteropStreamEngine(9001L)
    val name = "test-jni-unregister-cancels"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9001L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    val dataCount = AtomicInteger(0)
    val flowCallback =
        jniIntStreamCallback(
            onData = {
              dataCount.incrementAndGet()
              flowDataLatch.countDown()
            },
        )
    val cbCallback = jniStringStreamCallback(onData = { dataCount.incrementAndGet() })

    resolved!!.streamNumbers(99L, 0L, flowCallback)
    resolved.streamViaCallback("cb", 1L, cbCallback)
    assertTrue(flowDataLatch.await(5, TimeUnit.SECONDS))
    assertEquals(2, dataCount.get())
    assertEquals(1L, flowCancelledLatch.count)
    assertFalse(callbackClosed)

    registrar.unregister(api, engine, name)
    assertTrue(flowCancelledLatch.await(5, TimeUnit.SECONDS))
    assertTrue(callbackClosed)
  }

  @Test
  fun testJniHostStreamUnregisterIsolatesThrowingCloseable() {
    val api = mockk<NativeInteropStreamHostApi>()
    var secondClosed = false
    every { api.streamViaCallback("throw-close", 1L, any()) } answers
        {
          AutoCloseable { throw NativeInteropTestsError("close_err", "close failed", null) }
        }
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          AutoCloseable { secondClosed = true }
        }

    val engine = mockInteropStreamEngine(9004L)
    val name = "test-jni-unregister-isolates-throw"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9004L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    val callback = jniStringStreamCallback()
    resolved!!.streamViaCallback("throw-close", 1L, callback)
    resolved.streamViaCallback("cb", 1L, callback)

    registrar.unregister(api, engine, name)
    assertTrue(secondClosed)
  }

  @Test
  fun testJniHostStreamOnUnregisteredRegistrarThrowsUnregisteredInstance() {
    val api = mockk<NativeInteropStreamHostApi>()
    val engine = mockInteropStreamEngine(9002L)
    val name = "test-jni-unregistered-throws"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9002L, Long.MIN_VALUE, name)
    assertNotNull(resolved)
    registrar.unregister(api, engine, name)

    var thrown: NativeInteropTestsError? = null
    try {
      resolved!!.streamNumbers(1L, 0L, jniIntStreamCallback())
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("unregistered-instance", thrown!!.code)
  }

  @Test
  fun testJniEventSinkErrorIsIdempotentWithoutAttachOnClosed() {
    val dataCount = AtomicInteger(0)
    val errorCodes = mutableListOf<String>()
    val doneCount = AtomicInteger(0)
    // Direct sink without attachOnClosed() must still deliver onError, invoke cleanup once, and
    // ignore subsequent calls.
    val closeCount = AtomicInteger(0)
    val errorSink =
        NativeInteropTestsPigeonEventSink<String>(
            onData = { dataCount.incrementAndGet() },
            onError = { code, _, encodedDetails ->
              errorCodes.add(code)
              assertNotNull(encodedDetails)
            },
            onDone = { doneCount.incrementAndGet() },
        )
    errorSink.attachCloseable(AutoCloseable { closeCount.incrementAndGet() })
    errorSink.success("first")
    errorSink.error("err_code", "err_msg", "err_details")
    errorSink.success("ignored")
    errorSink.error("ignored_err")
    errorSink.endOfStream()
    errorSink.close()
    assertEquals(1, dataCount.get())
    assertEquals(listOf("err_code"), errorCodes)
    assertEquals(0, doneCount.get())
    assertEquals(1, closeCount.get())
  }

  @Test
  fun testJniEventSinkEndOfStreamIsIdempotentWithoutAttachOnClosed() {
    val dataCount = AtomicInteger(0)
    val errorCount = AtomicInteger(0)
    val doneCount = AtomicInteger(0)
    // Direct sink without attachOnClosed() must still deliver onDone, invoke cleanup once, and
    // ignore subsequent calls.
    val closeCount = AtomicInteger(0)
    val doneSink =
        NativeInteropTestsPigeonEventSink<String>(
            onData = { dataCount.incrementAndGet() },
            onError = { _, _, _ -> errorCount.incrementAndGet() },
            onDone = { doneCount.incrementAndGet() },
        )
    doneSink.attachCloseable(AutoCloseable { closeCount.incrementAndGet() })
    doneSink.endOfStream()
    doneSink.success("ignored")
    doneSink.error("ignored_err")
    doneSink.endOfStream()
    doneSink.close()
    assertEquals(0, dataCount.get())
    assertEquals(0, errorCount.get())
    assertEquals(1, doneCount.get())
    assertEquals(1, closeCount.get())
  }

  @Test
  fun testJniEventSinkCancelBeforeAttachClosesImmediately() {
    val sink = NativeInteropTestsPigeonEventSink<String>({}, { _, _, _ -> }, {})
    sink.close()
    var closed = false
    sink.attachCloseable(AutoCloseable { closed = true })
    assertTrue(closed)
  }

  @Test
  fun testJniEventSinkErrorWithUnencodableDetailsReportsEncodeErrorAndClosesAutoCloseable() {
    var reportedCode: String? = null
    var reportedMessage: String? = null
    var reportedDetails: Any? = Any()
    val sink =
        NativeInteropTestsPigeonEventSink<String>(
            {},
            { code, message, details ->
              reportedCode = code
              reportedMessage = message
              reportedDetails = details
            },
            {},
        )
    var closed = false
    sink.attachCloseable(AutoCloseable { closed = true })
    sink.error("code", "msg", Any())
    assertEquals("IllegalArgumentException", reportedCode)
    assertNotNull(reportedMessage)
    assertNull(reportedDetails)
    assertTrue(closed)
  }

  @Test
  fun testJniEventSinkSuppressesThrowingAutoCloseableOnAttachAndTerminate() {
    val cancelledSink = NativeInteropTestsPigeonEventSink<String>({}, { _, _, _ -> }, {})
    cancelledSink.close()
    cancelledSink.attachCloseable(AutoCloseable { throw IllegalStateException("close boom") })

    var doneCount = 0
    val completedSink =
        NativeInteropTestsPigeonEventSink<String>({}, { _, _, _ -> }, { doneCount++ })
    completedSink.attachCloseable(AutoCloseable { throw IllegalStateException("close boom") })
    completedSink.endOfStream()
    assertEquals(1, doneCount)
  }

  @Test
  fun testJniEventSinkClosePropagatesThrowingAutoCloseable() {
    val explicitCancelSink = NativeInteropTestsPigeonEventSink<String>({}, { _, _, _ -> }, {})
    explicitCancelSink.attachCloseable(AutoCloseable { throw IllegalStateException("close boom") })
    var threw = false
    try {
      explicitCancelSink.close()
    } catch (_: IllegalStateException) {
      threw = true
    }
    assertTrue(threw)
  }

  @Test
  fun testJniCallbackUnregisterDuringStartClosesAndThrowsUnregisteredInstance() {
    val api = mockk<NativeInteropStreamHostApi>()
    val engine = mockInteropStreamEngine(9005L)
    val name = "test-jni-callback-unregister-during-start"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9005L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    var closed = false
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          registrar.unregister(api, engine, name)
          AutoCloseable { closed = true }
        }

    var thrown: NativeInteropTestsError? = null
    try {
      resolved!!.streamViaCallback("cb", 1L, jniStringStreamCallback())
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("unregistered-instance", thrown!!.code)
    assertTrue(closed)
  }

  @Test
  fun testJniFlowUnregisterDuringStartThrowsUnregisteredInstance() {
    val api = mockk<NativeInteropStreamHostApi>()
    val engine = mockInteropStreamEngine(9006L)
    val name = "test-jni-flow-unregister-during-start"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9006L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    var flowCollected = false
    every { api.streamNumbers(1L, 0L) } answers
        {
          registrar.unregister(api, engine, name)
          flow {
            flowCollected = true
            emit(1L)
          }
        }

    var thrown: NativeInteropTestsError? = null
    try {
      resolved!!.streamNumbers(1L, 0L, jniIntStreamCallback())
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("unregistered-instance", thrown!!.code)
    assertFalse(flowCollected)
  }

  @Test
  fun testJniFlowErrorWithUnencodableDetailsReportsError() {
    val api = mockk<NativeInteropStreamHostApi>()
    every { api.streamError(true) } returns
        flow { throw NativeInteropTestsError("code", "msg", Any()) }

    val engine = mockInteropStreamEngine(9004L)
    val name = "test-jni-flow-unencodable-error"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9004L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    val errorLatch = CountDownLatch(1)
    var reportedCode: String? = null
    val callback =
        jniIntStreamCallback(
            onError = { code, _, _ ->
              reportedCode = code
              errorLatch.countDown()
            },
        )

    resolved!!.streamError(true, callback)
    assertTrue(errorLatch.await(5, TimeUnit.SECONDS))
    assertEquals("IllegalArgumentException", reportedCode)

    registrar.unregister(api, engine, name)
  }

  @Test
  fun testJniCancelHandleIsIdempotent() {
    var cancelCalls = 0
    val handle = NativeInteropTestsPigeonStreamCancelHandle { cancelCalls++ }
    handle.cancel()
    handle.cancel()
    assertEquals(1, cancelCalls)
  }

  @Test
  fun testJniCancelHandleReencodesFlutterErrorDetails() {
    val throwingHandle = NativeInteropTestsPigeonStreamCancelHandle {
      throw NativeInteropTestsError("close_err", "close msg", "raw_details")
    }
    var thrown: NativeInteropTestsError? = null
    try {
      throwingHandle.cancel()
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("close_err", thrown!!.code)
    assertEquals("close msg", thrown.message)
    assertTrue(thrown.details is ByteArray)
    // Subsequent cancel() is a no-op even after a throw.
    throwingHandle.cancel()
  }

  @Test
  fun testJniCallbackSyncThrowCleansUpAndReencodesDetails() {
    val api = mockk<NativeInteropStreamHostApi>()
    var capturedSink: NativeInteropTestsPigeonEventSink<String>? = null
    every { api.streamViaCallback("throw", 1L, any()) } answers
        {
          capturedSink = arg(2)
          throw NativeInteropTestsError("sync_cb_err", "sync msg", "sync_details")
        }

    val engine = mockInteropStreamEngine(9003L)
    val name = "test-jni-sync-throw"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9003L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    val dataCount = AtomicInteger(0)
    val callback = jniStringStreamCallback(onData = { dataCount.incrementAndGet() })

    var thrown: NativeInteropTestsError? = null
    try {
      resolved!!.streamViaCallback("throw", 1L, callback)
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("sync_cb_err", thrown!!.code)
    assertTrue(thrown.details is ByteArray)

    // Verify the sink was closed on throw: further events are ignored and late closeables close
    // immediately.
    assertNotNull(capturedSink)
    capturedSink!!.success("ignored")
    assertEquals(0, dataCount.get())
    var lateClosed = false
    capturedSink!!.attachCloseable(AutoCloseable { lateClosed = true })
    assertTrue(lateClosed)

    registrar.unregister(api, engine, name)
  }

  @Test
  fun testJniFlowHostThrownCancellationExceptionReportsError() {
    val api = mockk<NativeInteropStreamHostApi>()
    every { api.streamError(false) } returns
        flow {
          emit(1L)
          throw CancellationException("host cancelled flow")
        }

    val engine = mockInteropStreamEngine(9004L)
    val name = "test-jni-flow-host-cancel-exception"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9004L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    val errorLatch = CountDownLatch(1)
    var reportedCode: String? = null
    val callback =
        jniIntStreamCallback(
            onError = { code, _, _ ->
              reportedCode = code
              errorLatch.countDown()
            },
        )

    resolved!!.streamError(false, callback)
    assertTrue(errorLatch.await(5, TimeUnit.SECONDS))
    assertEquals("CancellationException", reportedCode)

    registrar.unregister(api, engine, name)
  }

  @Test
  fun testJniFlowSyncThrowUntracksAndReencodesDetails() {
    val api = mockk<NativeInteropStreamHostApi>()
    every { api.streamNumbers(1L, 0L) } throws
        NativeInteropTestsError("sync_flow_err", "sync flow msg", "sync_flow_details")

    val engine = mockInteropStreamEngine(9005L)
    val name = "test-jni-flow-sync-throw"
    val registrar = NativeInteropStreamHostApiRegistrar()
    registrar.register(api, engine, name)
    val resolved =
        NativeInteropStreamHostApiRegistrar.pigeonResolveInstance(9005L, Long.MIN_VALUE, name)
    assertNotNull(resolved)

    var thrown: NativeInteropTestsError? = null
    try {
      resolved!!.streamNumbers(1L, 0L, jniIntStreamCallback())
    } catch (e: NativeInteropTestsError) {
      thrown = e
    }
    assertNotNull(thrown)
    assertEquals("sync_flow_err", thrown!!.code)
    assertEquals("sync flow msg", thrown.message)
    assertTrue(thrown.details is ByteArray)

    registrar.unregister(api, engine, name)
  }

  @Test
  fun testHostStreamCallbackTerminateClosesHandleWhenSendThrows() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    every { messenger.send(any(), any(), any()) } throws IllegalArgumentException("unencodable")
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    var closed = false
    every { api.streamViaCallback("cb", 1L, any()) } answers
        {
          capturedSink = arg(2)
          AutoCloseable { closed = true }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured
    assertEquals(listOf(null), sendStreamControl(handler, listOf("listen", 17L, "cb", 1L)))

    try {
      capturedSink!!.error("err_code", "err_msg", Any())
    } catch (_: IllegalArgumentException) {}
    assertTrue(closed)

    StreamHostTestApi.setUp(messenger, null)
  }

  @Test
  fun testHostStreamCallbackTerminateAndLateAttachIsolateThrowingCloseable() {
    val frames = mutableListOf<List<Any?>>()
    val (messenger, slots) = mockStreamMessenger(listOf(STREAM_CALLBACK_CHANNEL), frames)
    val api = mockk<StreamHostTestApi>()

    var capturedSink: EventChannelTestsPigeonEventSink<String>? = null
    every { api.streamViaCallback("sync-done-throw", 1L, any()) } answers
        {
          val sink = arg<EventChannelTestsPigeonEventSink<String>>(2)
          sink.endOfStream()
          AutoCloseable { throw IllegalStateException("late close failed") }
        }
    every { api.streamViaCallback("async-done-throw", 1L, any()) } answers
        {
          capturedSink = arg(2)
          AutoCloseable { throw IllegalStateException("terminate close failed") }
        }

    StreamHostTestApi.setUp(messenger, api)
    val handler = slots[STREAM_CALLBACK_CHANNEL]!!.captured

    assertEquals(
        listOf(null),
        sendStreamControl(handler, listOf("listen", 18L, "sync-done-throw", 1L)),
    )
    assertEquals(
        listOf(null), sendStreamControl(handler, listOf("listen", 19L, "async-done-throw", 1L)))
    capturedSink!!.endOfStream()
    assertEquals(listOf(listOf(18L, 2L), listOf(19L, 2L)), frames)

    StreamHostTestApi.setUp(messenger, null)
  }

  private fun sendStreamControl(
      handler: BinaryMessenger.BinaryMessageHandler,
      args: List<Any?>,
  ): List<Any?> {
    val codec = StreamHostTestApi.codec
    val encoded = codec.encodeMessage(args)
    encoded?.rewind()
    lateinit var decodedReply: List<Any?>
    handler.onMessage(encoded) { reply ->
      assertNotNull(reply)
      reply!!.rewind()
      @Suppress("UNCHECKED_CAST")
      decodedReply = codec.decodeMessage(reply) as List<Any?>
    }
    return decodedReply
  }

  private fun mockStreamMessenger(
      channels: List<String>,
      frames: MutableList<List<Any?>>,
      onFrame: ((List<Any?>) -> Unit)? = null,
  ): Pair<BinaryMessenger, Map<String, CapturingSlot<BinaryMessenger.BinaryMessageHandler>>> {
    val messenger = mockk<BinaryMessenger>(relaxed = true)
    val codec = StreamHostTestApi.codec
    val slots = channels.associateWith { slot<BinaryMessenger.BinaryMessageHandler>() }
    for ((channel, handlerSlot) in slots) {
      every { messenger.setMessageHandler(channel, capture(handlerSlot)) } returns Unit
    }
    every { messenger.send(any(), any(), any()) } answers
        {
          val buffer = arg<ByteBuffer>(1)
          buffer.rewind()
          @Suppress("UNCHECKED_CAST") val frame = codec.decodeMessage(buffer) as List<Any?>
          frames.add(frame)
          onFrame?.invoke(frame)
        }
    return messenger to slots
  }

  companion object {
    private const val STREAM_NUMBERS_CHANNEL =
        "dev.flutter.pigeon.pigeon_integration_tests.StreamHostTestApi.streamNumbers"
    private const val STREAM_CALLBACK_CHANNEL =
        "dev.flutter.pigeon.pigeon_integration_tests.StreamHostTestApi.streamViaCallback"
  }
}
