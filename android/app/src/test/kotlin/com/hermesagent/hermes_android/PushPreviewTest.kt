package com.hermesagent.hermes_android

import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.unifiedpush.android.connector.data.PushMessage
import javax.crypto.KeyGenerator

/** Opt-in reply previews (docs/push-previews.md): off by default, lock screen
 * only with its own opt-in. JVM evidence only; device delivery is unverified. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class PushPreviewTest {
    private lateinit var context: Context
    private lateinit var manager: NotificationManager
    private val generic = "Server activity is available. Open Hermes to check."
    private val expiry get() = System.currentTimeMillis() / 1000 + 3600

    @Before fun setup() {
        context = RuntimeEnvironment.getApplication()
        val key = KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()
        MobilePushStore.keyProvider = { key }
        manager = context.getSystemService(NotificationManager::class.java)
        context.getSharedPreferences("mobile_push_sealed", Context.MODE_PRIVATE).edit().clear().commit()
        manager.cancelAll()
        MobilePushBridge.detach()
    }

    private fun save(previews: Boolean? = null, lock: Boolean = false) {
        val state = JSONObject().put("registration_fence", 1).put("enabled", true).put("active", true)
            .put("installation", "i").put("nonce", "private-nonce").put("revision", 2)
            .put("generation", 3).put("connection", "c").put("master", true)
            .put("sessions", JSONArray(listOf("durable-session")))
            .put("kinds", JSONArray(listOf("turn_done", "turn_error")))
            .put("endpoint", "https://distributor.invalid/private-endpoint")
            .put("keys", JSONObject().put("p256dh", "fixture-public").put("auth", "private-auth-secret"))
        if (previews != null) state.put("previews", previews).put("lock_previews", lock)
        MobilePushStore.write(context, state)
    }

    private fun hint(kind: String = "turn_done", preview: String? = "Done: all 18 tests pass.", event: String = "event") =
        JSONObject().put("schema", 1).put("event_id", event).put("kind", kind).put("generation", 3)
            .put("registration_nonce", "private-nonce").put("expires_at", expiry)
            .apply { if (preview != null) put("preview", preview) }

    private fun deliver(value: JSONObject) {
        val service = Robolectric.buildService(MobilePushService::class.java).create().get()
        service.onMessage(PushMessage(value.toString().toByteArray(), true), "i")
        service.onDestroy()
    }

    private fun posted(): Notification = manager.activeNotifications.single().notification

    @Test fun previewsAreOffByDefaultEvenWhenAServerSendsText() {
        save() // state from before this feature: no previews key at all
        deliver(hint())
        assertEquals(generic, posted().extras.getString("android.text"))
        assertEquals(Notification.VISIBILITY_SECRET, posted().visibility)
        save(previews = false, lock = true) // lock-screen opt-in alone shows nothing
        manager.cancelAll()
        deliver(hint(event = "event-2"))
        assertEquals(generic, posted().extras.getString("android.text"))
        assertEquals(Notification.VISIBILITY_SECRET, posted().visibility)
    }

    @Test fun previewShowsInsideTheShadeWithARedactedLockScreenVersion() {
        save(previews = true)
        deliver(hint())
        val notification = posted()
        assertEquals("Done: all 18 tests pass.", notification.extras.getString("android.text"))
        assertEquals(Notification.VISIBILITY_PRIVATE, notification.visibility)
        assertEquals(generic, notification.publicVersion!!.extras.getString("android.text"))
        // Shown, never stored in the sealed native state.
        assertFalse(MobilePushStore.read(context).toString().contains("18 tests"))
    }

    @Test fun lockScreenOptInMakesThePreviewPublic() {
        save(previews = true, lock = true)
        deliver(hint())
        assertEquals("Done: all 18 tests pass.", posted().extras.getString("android.text"))
        assertEquals(Notification.VISIBILITY_PUBLIC, posted().visibility)
    }

    @Test fun onlyBoundedCompletedReplyTextIsEverShown() {
        val on = JSONObject().put("previews", true)
        assertNull(MobilePushPolicy.preview(on, hint(kind = "turn_error")))
        assertNull(MobilePushPolicy.preview(on, hint(kind = "input")))
        assertNull(MobilePushPolicy.preview(on, hint(preview = null)))
        assertNull(MobilePushPolicy.preview(on, hint(preview = "x".repeat(241))))
        assertNull(MobilePushPolicy.preview(on, hint(preview = " \u0000\u202e ")))
        assertEquals("a b", MobilePushPolicy.preview(on, hint(preview = "a\u202e\nb")))
        assertEquals("x".repeat(240), MobilePushPolicy.preview(on, hint(preview = "x".repeat(240))))
        assertNull(MobilePushPolicy.preview(JSONObject(), hint()))
    }

    @Test fun connectorPreviewPolicyDefaultsOnAndNeedsBothSwitchesForTheLockScreen() {
        assertEquals(ConnectorPush.PreviewPolicy(true, false), ConnectorPush.previewPolicy(null))
        assertEquals(ConnectorPush.PreviewPolicy(true, false), ConnectorPush.previewPolicy("not json"))
        assertEquals(ConnectorPush.PreviewPolicy(true, false), ConnectorPush.previewPolicy("{\"enabled\":true}"))
        assertEquals(ConnectorPush.PreviewPolicy(false, false), ConnectorPush.previewPolicy("{\"pushPreviews\":false}"))
        assertEquals(ConnectorPush.PreviewPolicy(false, false),
            ConnectorPush.previewPolicy("{\"pushPreviews\":false,\"pushPreviewsLockScreen\":true}"))
        assertEquals(ConnectorPush.PreviewPolicy(true, true),
            ConnectorPush.previewPolicy("{\"pushPreviewsLockScreen\":true}"))
        assertEquals(ConnectorPush.PreviewPolicy(true, false), ConnectorPush.previewPolicy("{\"pushPreviews\":true}"))
        val both = ConnectorPush.previewPolicy("{\"pushPreviews\":true,\"pushPreviewsLockScreen\":true}")
        assertTrue(both.show && both.lockScreen)
    }
}
