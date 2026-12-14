package com.hermesagent.hermes_android

import android.os.Build
import android.view.View
import android.view.WindowInsets

/** Re-dispatch actual OS insets after resume/intent and query live IME visibility. */
internal object WindowViewport {
    fun refresh(root: View) {
        root.post {
            if (root.isAttachedToWindow) {
                root.requestApplyInsets()
                root.requestLayout()
            }
        }
    }

    fun keyboardInsetState(root: View, density: Float): Map<String, Any>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        val insets = root.rootWindowInsets ?: return null
        val imeVisible = insets.isVisible(WindowInsets.Type.ime())
        val imeBottomPx = insets.getInsets(WindowInsets.Type.ime()).bottom
        val safeDensity = if (density > 0f) density else 1f
        val bottomInset = if (imeVisible && imeBottomPx > 0) imeBottomPx / safeDensity.toDouble() else 0.0
        return mapOf(
            "visible" to (imeVisible && bottomInset > 0.0),
            "bottomInset" to bottomInset,
        )
    }
}
