package com.hermesagent.hermes_android

import android.graphics.Bitmap
import android.util.Base64
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.ByteArrayOutputStream

/** Agent avatars are decoded within fixed bounds; anything else is null so
 * the bubble falls back to the launcher icon. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class AvatarIconDecoderTest {
    private fun png(width: Int, height: Int): String {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(0xFF3366CC.toInt())
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
        bitmap.recycle()
        return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    }

    @Test
    fun smallAvatarDecodesAtItsOwnSize() {
        val bitmap = AvatarIconDecoder.decode(png(64, 48))
        assertNotNull(bitmap)
        assertEquals(64, bitmap!!.width)
        assertEquals(48, bitmap.height)
    }

    @Test
    fun largeAvatarIsSampledAndScaledDown() {
        val bitmap = AvatarIconDecoder.decode(png(2048, 1024))
        assertNotNull(bitmap)
        assertTrue(bitmap!!.width <= AvatarIconDecoder.MAX_ICON_SIDE)
        assertTrue(bitmap.height <= AvatarIconDecoder.MAX_ICON_SIDE)
        assertTrue(bitmap.width > 0 && bitmap.height > 0)
    }

    @Test
    fun oversizedDimensionsAreRefusedBeforeDecoding() {
        assertNull(AvatarIconDecoder.decode(png(AvatarIconDecoder.MAX_SOURCE_SIDE + 1, 2)))
    }

    @Test
    fun oversizedBase64IsRefused() {
        val tooLong = "A".repeat(AvatarIconDecoder.MAX_BASE64_CHARS + 4)
        assertNull(AvatarIconDecoder.decode(tooLong))
    }

    @Test
    fun missingOrInvalidDataFallsBack() {
        assertNull(AvatarIconDecoder.decode(null))
        assertNull(AvatarIconDecoder.decode("   "))
        assertNull(AvatarIconDecoder.decode("not base64 at all!!"))
        assertNull(
            AvatarIconDecoder.decode(
                Base64.encodeToString("plain text".toByteArray(), Base64.NO_WRAP),
            ),
        )
    }

    @Test
    fun sampleSizeKeepsTheLongestSideAtLeastTheIconSide() {
        assertEquals(1, AvatarIconDecoder.sampleSize(512, 512))
        assertEquals(1, AvatarIconDecoder.sampleSize(1023, 10))
        assertEquals(2, AvatarIconDecoder.sampleSize(1024, 10))
        assertEquals(8, AvatarIconDecoder.sampleSize(10, 4096))
        for (longest in 1..AvatarIconDecoder.MAX_SOURCE_SIDE) {
            val sample = AvatarIconDecoder.sampleSize(1, longest)
            assertTrue(sample > 0 && (sample and (sample - 1)) == 0)
            if (longest >= AvatarIconDecoder.MAX_ICON_SIDE) {
                assertTrue(longest / sample >= AvatarIconDecoder.MAX_ICON_SIDE)
            }
            assertTrue(longest / (sample * 2) < AvatarIconDecoder.MAX_ICON_SIDE)
        }
        assertEquals(16, AvatarIconDecoder.sampleSize(8192, 8192))
    }
}
