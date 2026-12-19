package com.hermesagent.hermes_android

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64

/**
 * Decodes an agent avatar sent over the method channel without trusting its
 * size: the Base64 text, the encoded image's dimensions and the decoded
 * bitmap are all bounded, and anything outside the bounds (or not an image)
 * returns null so the caller falls back to the launcher icon.
 */
internal object AvatarIconDecoder {
    /** Base64 characters: about 384 KB of compressed image. */
    const val MAX_BASE64_CHARS = 512 * 1024

    /** The encoded image may not claim more than this per side or in total. */
    const val MAX_SOURCE_SIDE = 8192
    const val MAX_SOURCE_PIXELS = 16L * 1024 * 1024

    /** The longest side of the decoded avatar. */
    const val MAX_ICON_SIDE = 512

    fun decode(base64Png: String?): Bitmap? {
        if (base64Png.isNullOrBlank() || base64Png.length > MAX_BASE64_CHARS) {
            return null
        }
        val bytes = runCatching { Base64.decode(base64Png, Base64.DEFAULT) }
            .getOrNull() ?: return null
        if (bytes.isEmpty()) return null
        // Bounds first: nothing is allocated for the pixels yet.
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        runCatching { BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds) }
        val width = bounds.outWidth
        val height = bounds.outHeight
        if (width <= 0 || height <= 0) return null
        if (width > MAX_SOURCE_SIDE || height > MAX_SOURCE_SIDE) return null
        if (width.toLong() * height.toLong() > MAX_SOURCE_PIXELS) return null
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSize(width, height)
        }
        val decoded = runCatching {
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        }.getOrNull() ?: return null
        val longest = maxOf(decoded.width, decoded.height)
        if (longest <= MAX_ICON_SIDE) return decoded
        val scale = MAX_ICON_SIDE.toDouble() / longest
        val scaled = runCatching {
            Bitmap.createScaledBitmap(
                decoded,
                maxOf(1, (decoded.width * scale).toInt()),
                maxOf(1, (decoded.height * scale).toInt()),
                true,
            )
        }.getOrNull()
        if (scaled !== decoded) decoded.recycle()
        return scaled
    }

    /** The largest power of two that keeps the longest side at or above
     *  [MAX_ICON_SIDE] after sampling. */
    fun sampleSize(width: Int, height: Int): Int {
        var sample = 1
        val longest = maxOf(width, height)
        while (longest / (sample * 2) >= MAX_ICON_SIDE) sample *= 2
        return sample
    }
}
