package com.hermesagent.hermes_android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.atomic.AtomicInteger

/** The wake loop must not ask the platform about the mic on every empty poll. */
class VoiceWakeWorkerThrottleTest {
    private class CountingCapture : WakeCapture {
        val usableChecks = AtomicInteger()
        val reads = AtomicInteger()
        override fun start() {}
        override fun checkUsable() { usableChecks.incrementAndGet() }
        override fun read(samples: ShortArray): Int {
            val n = reads.incrementAndGet()
            // Mostly empty polls, with a full frame now and then.
            return if (n % 4 == 0) samples.size else 0
        }
        override fun close() {}
    }

    private class FrameDetector(private val detectAfter: Int) : WakeDetector {
        val sizes = mutableListOf<Int>()
        val arrays = mutableSetOf<Int>()
        override fun accept(samples: FloatArray): Boolean {
            sizes += samples.size
            arrays += System.identityHashCode(samples)
            return sizes.size >= detectAfter
        }
        override fun close() {}
    }

    @Test fun usabilityIsCheckedFarLessOftenThanTheMicIsPolled() {
        val capture = CountingCapture()
        val detector = FrameDetector(detectAfter = 6)
        val outcome = VoiceWakeWorker({ detector }, { capture }, {}).run()
        assertTrue(outcome.detected)
        assertEquals(null, outcome.failure)
        // 24 reads with 18 parks of 25 ms is about 450 ms: two or three checks
        // at most (the first one runs before any read).
        assertTrue("checks=${capture.usableChecks.get()}", capture.usableChecks.get() <= 4)
        assertTrue(capture.reads.get() >= 24)
        assertTrue(detector.sizes.all { it == VoiceWakeWorker.FRAME_SAMPLES })
        assertEquals("full frames reuse one buffer", 1, detector.arrays.size)
    }

    @Test fun aSilencedMicIsStillNoticedOnTheFirstCheck() {
        val capture = object : WakeCapture {
            override fun start() {}
            override fun checkUsable() { throw VoiceFailure("captureSilenced", "silenced") }
            override fun read(samples: ShortArray): Int = 0
            override fun close() {}
        }
        val outcome = VoiceWakeWorker({ FrameDetector(1) }, { capture }, {}).run()
        assertFalse(outcome.detected)
        assertEquals("captureSilenced", outcome.failure?.code)
    }
}
