package com.hermesagent.hermes_android

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONObject
import org.unifiedpush.android.connector.UnifiedPush
import org.unifiedpush.android.connector.data.PushEndpoint
import org.unifiedpush.android.connector.data.PushMessage
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * hermes-mobile-app-connector notifications, delivered by the Ares push relay over
 * UnifiedPush. Runs with no Flutter engine: the connector seals each preview with
 * AES-256-GCM (AAD "hermes-preview-v1:<install_id>") and only this process holds the
 * preview key, wrapped by an Android Keystore key. The relay never sees plaintext.
 *
 * Wire message (Web Push plaintext, already decrypted by the UnifiedPush connector):
 *   {"v":1,"t":"notify","i":<install_id>,"e":<connector envelope>}
 *   {"v":1,"t":"wake","i":<install_id>,"d":<device id>}
 */
object ConnectorPush {
    const val INSTANCE = "hermes-connector"
    const val TAP_ACTION = "com.hermesagent.hermes_android.CONNECTOR_TAP"
    const val TAP_EXTRA = "hermes_connector_tap"
    private const val PREFS = "hermes_connector_push"
    private const val WRAP_ALIAS = "hermes_connector_preview_wrap"
    private const val TAG = "hermes_connector"
    private const val CH_REPLIES = "hermes_connector_replies"
    private const val CH_ATTENTION = "hermes_connector_attention"
    private val ATTENTION = setOf("approval", "clarify", "input", "sudo", "secret")

    @Volatile var pendingTap: String? = null
    @Volatile var onChanged: (() -> Unit)? = null

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun deviceId(context: Context): String {
        val p = prefs(context)
        return p.getString("device_id", null) ?: ("ares-" + UUID.randomUUID().toString()).also {
            p.edit().putString("device_id", it).apply()
        }
    }

    fun status(context: Context): Map<String, Any?> {
        val p = prefs(context)
        return mapOf(
            "deviceId" to deviceId(context),
            "registering" to p.getBoolean("registering", false),
            "endpoint" to p.getString("endpoint", null),
            "p256dh" to p.getString("p256dh", null),
            "auth" to p.getString("auth", null),
            "installId" to p.getString("install_id", null),
            "connectionId" to p.getString("connection_id", null),
            "paired" to (p.getString("install_id", null) != null && p.getString("preview_wrapped", null) != null &&
                p.getString("endpoint", null) != null),
            "lastError" to p.getString("last_error", null),
            "received" to p.getInt("received", 0),
            "shown" to p.getInt("shown", 0),
            "lastReceivedAt" to p.getLong("last_received_at", 0L),
        )
    }

    /** Ask the selected distributor for an endpoint. The endpoint arrives in [endpoint]. */
    fun register(context: Context, vapid: String) {
        val distributor = MobilePushTransport.select(context, "automatic")
        UnifiedPush.saveDistributor(context, distributor)
        prefs(context).edit().putBoolean("registering", true).remove("last_error").apply()
        UnifiedPush.register(context, instance = INSTANCE, messageForDistributor = "Hermes notifications", vapid = vapid)
    }

    fun endpoint(context: Context, endpoint: PushEndpoint) {
        val keys = endpoint.pubKeySet
        prefs(context).edit()
            .putString("endpoint", endpoint.url)
            .putString("p256dh", keys?.pubKey)
            .putString("auth", keys?.auth)
            .putBoolean("registering", false)
            .apply()
        onChanged?.invoke()
    }

    fun failure(context: Context, reason: String) {
        prefs(context).edit().putBoolean("registering", false).putString("last_error", reason).apply()
        onChanged?.invoke()
    }

    fun setPairing(context: Context, installId: String, previewKeyB64: String, connectionId: String?) {
        val key = Base64.decode(previewKeyB64, Base64.DEFAULT)
        require(key.size == 32) { "Invalid preview key" }
        require(Regex("^[0-9a-f]{64}$").matches(installId)) { "Invalid install id" }
        prefs(context).edit()
            .putString("install_id", installId)
            .putString("preview_wrapped", wrap(key))
            .putString("connection_id", connectionId)
            .apply()
        key.fill(0)
        onChanged?.invoke()
    }

    fun unpair(context: Context) {
        runCatching { UnifiedPush.unregister(context, INSTANCE) }
        val id = deviceId(context)
        prefs(context).edit().clear().putString("device_id", id).apply()
        cancelAll(context)
        onChanged?.invoke()
    }

    fun receive(context: Context, message: PushMessage) {
        if (!message.decrypted || message.content.size > 4096) return
        val p = prefs(context)
        val installId = p.getString("install_id", null) ?: return
        val wire = runCatching { JSONObject(String(message.content, Charsets.UTF_8)) }.getOrNull() ?: return
        if (wire.optInt("v") != 1 || wire.optString("i") != installId) return
        p.edit().putInt("received", p.getInt("received", 0) + 1)
            .putLong("last_received_at", System.currentTimeMillis()).apply()
        if (wire.optString("t") != "notify") return // "wake": Device Access is not implemented yet
        val envelope = wire.optJSONObject("e") ?: return
        val kind = envelope.optString("kind", "delivery")
        if (!kindAllowed(context, kind)) return
        // Ares on screen already shows replies and requests in-app.
        if (inForeground()) return

        // Opened for routing (session/thread) even when its text must not be shown.
        val opened = openPreview(context, envelope, installId)
        val policy = previewPolicy(notificationPrefs(context))
        val shown = opened?.takeIf { policy.show }
        val title = shown?.optString("title")?.takeIf { it.isNotBlank() } ?: "Hermes Agent"
        val subtitle = shown?.optString("subtitle")?.takeIf { it.isNotBlank() }
        val body = shown?.optString("body")?.takeIf { it.isNotBlank() } ?: "New activity. Open Ares to view."
        val meta = opened?.optJSONObject("hermes")
        val thread = opened?.optString("thread_id")?.takeIf { it.isNotBlank() }
            ?: envelope.optString("thread_id").takeIf { it.isNotBlank() }
        val sessionId = meta?.optString("session_id")?.takeIf { it.isNotBlank() }
            ?: envelope.optJSONObject("hermes")?.optString("session_id")?.takeIf { it.isNotBlank() }
        val eventId = envelope.optJSONObject("hermes")?.optString("event_id") ?: ""

        val tap = JSONObject().put("source", "connector").put("kind", kind)
        sessionId?.let { tap.put("sessionId", it) }
        p.getString("connection_id", null)?.let { tap.put("connectionId", it) }
        meta?.optString("profile")?.takeIf { it.isNotBlank() }?.let { tap.put("profile", it) }
        meta?.optString("request_id")?.takeIf { it.isNotBlank() }?.let { tap.put("requestId", it) }

        post(context, kind, title, subtitle, body, thread ?: sessionId ?: eventId, tap.toString(),
            lockScreen = shown != null && policy.lockScreen)
        p.edit().putInt("shown", p.getInt("shown", 0) + 1).apply()
    }

    /** Opens the connector's sealed preview; null = show the content-free notice. */
    internal fun openPreview(context: Context, envelope: JSONObject, installId: String): JSONObject? {
        val sealed = envelope.optJSONObject("hermes")?.optJSONObject("sealed") ?: return null
        if (sealed.optInt("v") != 1) return null
        val wrapped = prefs(context).getString("preview_wrapped", null) ?: return null
        val key = runCatching { unwrap(wrapped) }.getOrNull() ?: return null
        return try {
            decryptPreview(key, sealed.optString("data"), installId)
        } finally {
            key.fill(0)
        }
    }

    /** AES-256-GCM, nonce(12) || ciphertext || tag(16), AAD "hermes-preview-v1:<install_id>". */
    internal fun decryptPreview(key: ByteArray, dataB64: String, installId: String): JSONObject? = runCatching {
        val raw = Base64.decode(dataB64, Base64.DEFAULT)
        if (raw.size < 12 + 16) return null
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), GCMParameterSpec(128, raw, 0, 12))
        cipher.updateAAD("hermes-preview-v1:$installId".toByteArray(Charsets.UTF_8))
        JSONObject(String(cipher.doFinal(raw, 12, raw.size - 12), Charsets.UTF_8))
    }.getOrNull()

    /** Device switches from Settings > Notifications (docs/push-previews.md). */
    internal data class PreviewPolicy(val show: Boolean, val lockScreen: Boolean)

    /** Previews are on unless switched off; the lock-screen opt-in is off unless enabled and needs both. */
    internal fun previewPolicy(raw: String?): PreviewPolicy {
        val prefs = raw?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return PreviewPolicy(true, false)
        val show = prefs.optBoolean("pushPreviews", true)
        return PreviewPolicy(show, show && prefs.optBoolean("pushPreviewsLockScreen", false))
    }

    private fun notificationPrefs(context: Context): String? =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.hermes_notification_prefs", null)

    private fun kindAllowed(context: Context, kind: String): Boolean {
        // Same switches as Ares's own notification settings (shared_preferences legacy store).
        val raw = notificationPrefs(context) ?: return true
        val prefs = runCatching { JSONObject(raw) }.getOrNull() ?: return true
        if (!prefs.optBoolean("enabled", true)) return false
        val kinds = prefs.optJSONObject("kinds") ?: return true
        val mapped = when (kind) {
            "reply" -> "turnDone"
            "turn_error" -> "turnError"
            "approval" -> "approval"
            "clarify", "input", "sudo", "secret" -> "input"
            "credits" -> "credits"
            "delivery" -> "backgroundDone"
            else -> return true
        }
        return kinds.optBoolean(mapped, true)
    }

    private fun inForeground(): Boolean {
        val info = ActivityManager.RunningAppProcessInfo()
        ActivityManager.getMyMemoryState(info)
        return info.importance <= ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
    }

    private fun post(context: Context, kind: String, title: String, subtitle: String?, body: String,
                     thread: String, tapPayload: String, lockScreen: Boolean) {
        val manager = context.getSystemService(NotificationManager::class.java)
        val urgent = kind in ATTENTION
        val channel = if (urgent) CH_ATTENTION else CH_REPLIES
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CH_REPLIES, "Hermes replies (server push)",
                NotificationManager.IMPORTANCE_DEFAULT))
            manager.createNotificationChannel(NotificationChannel(CH_ATTENTION, "Hermes needs you (server push)",
                NotificationManager.IMPORTANCE_HIGH))
        }
        val launch = (context.packageManager.getLaunchIntentForPackage(context.packageName) ?: Intent())
            .setAction(TAP_ACTION)
            .putExtra(TAP_EXTRA, tapPayload)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val id = thread.hashCode()
        val pending = PendingIntent.getActivity(context, id, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun builder() = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channel)
            else @Suppress("DEPRECATION") Notification.Builder(context)
        val public = builder().setSmallIcon(R.drawable.ic_stat_mobile_push)
            .setContentTitle("Hermes Agent").setContentText("New activity").build()
        val notification = builder()
            .setSmallIcon(R.drawable.ic_stat_mobile_push)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .apply { subtitle?.let { setSubText(it) } }
            .setCategory(if (urgent) Notification.CATEGORY_MESSAGE else Notification.CATEGORY_STATUS)
            // PUBLIC only with the explicit lock-screen opt-in; otherwise the lock
            // screen gets the redacted public version.
            .setVisibility(if (lockScreen) Notification.VISIBILITY_PUBLIC else Notification.VISIBILITY_PRIVATE)
            .apply { if (!lockScreen) setPublicVersion(public) }
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        manager.notify(TAG, id, notification)
    }

    fun cancelAll(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.activeNotifications.filter { it.tag == TAG }.forEach { manager.cancel(it.tag, it.id) }
    }

    fun captureTap(intent: Intent?) {
        if (intent?.action != TAP_ACTION) return
        intent.getStringExtra(TAP_EXTRA)?.let { pendingTap = it }
        onChanged?.invoke()
    }

    fun takeTap(): String? = pendingTap.also { pendingTap = null }

    // --- Keystore wrapping of the preview key -------------------------------------------------

    private fun wrapKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getEntry(WRAP_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(WRAP_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build())
        return generator.generateKey()
    }

    private fun wrap(plain: ByteArray): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, wrapKey())
        val out = cipher.iv + cipher.doFinal(plain)
        return Base64.encodeToString(out, Base64.NO_WRAP)
    }

    private fun unwrap(wrapped: String): ByteArray {
        val raw = Base64.decode(wrapped, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, wrapKey(), GCMParameterSpec(128, raw, 0, 12))
        return cipher.doFinal(raw, 12, raw.size - 12)
    }
}
