package com.hermesagent.hermes_android

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap

data class BubbleChatMessage(
    val role: String,
    val text: String,
)

data class BubbleAgentState(
    val name: String,
    val title: String,
    val busy: Boolean,
    val error: String?,
    val messages: List<BubbleChatMessage>,
)

/**
 * Android 11+ (API 30+) native Bubbles API bridge for Ares Agent Bubbles.
 *
 * Play Store safe: uses system-managed Notification.BubbleMetadata +
 * ShortcutManagerCompat + an embedded BubbleChatActivity (no draw-over-other-apps permission).
 */
object AgentBubblesPlugin {
    private const val CHANNEL_NAME = "com.hermesagent.ares/agent_bubbles"
    private const val NOTIFICATION_CHANNEL_ID = "ares_agent_bubbles"
    private const val NOTIFICATION_ID_BASE = 41200

    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var methodChannel: MethodChannel? = null
    private val activeIds = ConcurrentHashMap.newKeySet<Int>()
    private val agentStates = ConcurrentHashMap<String, BubbleAgentState>()
    private val listeners = ConcurrentHashMap<String, (BubbleAgentState) -> Unit>()

    fun install(context: Context, flutterEngine: FlutterEngine) {
        val appContext = context.applicationContext
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getStatus" -> {
                    val nm = appContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        nm.bubblePreference != NotificationManager.BUBBLE_PREFERENCE_NONE
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        @Suppress("DEPRECATION")
                        nm.areBubblesAllowed()
                    } else {
                        false
                    }
                    result.success(
                        mapOf(
                            "supported" to supported,
                            "bubblesAllowed" to allowed,
                            "sdkInt" to Build.VERSION.SDK_INT,
                        )
                    )
                }
                "openBubbleSettings" -> {
                    val opened = openSystemBubbleSettings(appContext)
                    result.success(opened)
                }
                "showBubbles" -> {
                    val rawAgents = call.argument<List<Map<String, Any?>>>("agents").orEmpty()
                    showBubbles(appContext, rawAgents)
                    result.success(null)
                }
                "updateBubbleMessages" -> {
                    val agent = call.argument<String>("agent")
                    if (!agent.isNullOrBlank()) {
                        val title = call.argument<String>("title") ?: agent
                        val busy = call.argument<Boolean>("busy") ?: false
                        val error = call.argument<String>("error")
                        val rawMessages = call.argument<List<Map<String, Any?>>>("messages").orEmpty()
                        val parsed = rawMessages.mapNotNull { m ->
                            val text = m["text"] as? String ?: return@mapNotNull null
                            val role = m["role"] as? String ?: "assistant"
                            BubbleChatMessage(role = role, text = text)
                        }
                        val state = BubbleAgentState(
                            name = agent,
                            title = title,
                            busy = busy,
                            error = error,
                            messages = parsed,
                        )
                        agentStates[agent] = state
                        notifyListener(agent, state)
                    }
                    result.success(null)
                }
                "dismissBubbles" -> {
                    dismissAll(appContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun getState(agentName: String): BubbleAgentState? = agentStates[agentName]

    fun registerListener(agentName: String, listener: (BubbleAgentState) -> Unit) {
        listeners[agentName] = listener
        agentStates[agentName]?.let { state ->
            mainHandler.post { listener(state) }
        }
    }

    fun unregisterListener(agentName: String) {
        listeners.remove(agentName)
    }

    fun dispatchOpen(agentName: String) {
        mainHandler.post {
            runCatching {
                methodChannel?.invokeMethod("onBubbleOpen", mapOf("agent" to agentName))
            }
        }
    }

    fun dispatchSend(agentName: String, text: String) {
        mainHandler.post {
            runCatching {
                methodChannel?.invokeMethod(
                    "onBubbleSend",
                    mapOf("agent" to agentName, "text" to text),
                )
            }
        }
    }

    fun dispatchOpenMain(context: Context, agentName: String) {
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        runCatching { context.startActivity(intent) }
        mainHandler.post {
            runCatching {
                methodChannel?.invokeMethod("onBubbleOpenMain", mapOf("agent" to agentName))
            }
        }
    }

    private fun notifyListener(agentName: String, state: BubbleAgentState) {
        val listener = listeners[agentName] ?: return
        mainHandler.post { listener(state) }
    }

    private fun openSystemBubbleSettings(context: Context): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            Intent(Settings.ACTION_APP_NOTIFICATION_BUBBLE_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            }
        } else {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            }
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return runCatching {
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val existing = nm.getNotificationChannel(NOTIFICATION_CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL_ID,
            "Agent bubbles",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Floating chat bubbles for pinned Ares agents"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                setAllowBubbles(true)
            }
        }
        nm.createNotificationChannel(channel)
    }

    private fun decodeAvatarIcon(context: Context, base64Png: String?): IconCompat {
        // Bounded decode (size, dimensions, sampling); anything else falls
        // back to the launcher icon.
        val bitmap = AvatarIconDecoder.decode(base64Png)
        if (bitmap != null) return IconCompat.createWithAdaptiveBitmap(bitmap)
        return IconCompat.createWithResource(context, R.mipmap.ic_launcher)
    }

    private fun showBubbles(context: Context, rawAgents: List<Map<String, Any?>>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val keepIds = mutableSetOf<Int>()

        rawAgents.take(8).forEachIndexed { index, raw ->
            val name = (raw["name"] as? String)?.trim().orEmpty()
            if (name.isEmpty()) return@forEachIndexed
            val title = (raw["title"] as? String)?.takeIf { it.isNotBlank() } ?: name
            val busy = raw["busy"] == true
            val error = raw["error"] as? String
            val rawMessages = (raw["messages"] as? List<*>)
                ?.mapNotNull { it as? Map<*, *> }
                ?.mapNotNull { m ->
                    val text = m["text"] as? String ?: return@mapNotNull null
                    val role = m["role"] as? String ?: "assistant"
                    BubbleChatMessage(role = role, text = text)
                }
                .orEmpty()

            agentStates[name] = BubbleAgentState(
                name = name,
                title = title,
                busy = busy,
                error = error,
                messages = rawMessages,
            )

            val shortcutId = "ares_agent_bubble_$name"
            val notificationId = NOTIFICATION_ID_BASE + index
            keepIds.add(notificationId)

            val icon = decodeAvatarIcon(context, raw["iconPngBase64"] as? String)
            val person = Person.Builder()
                .setName(title)
                .setIcon(icon)
                .setImportant(true)
                .build()

            val shortcutIntent = Intent(context, BubbleChatActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                putExtra(BubbleChatActivity.EXTRA_AGENT_NAME, name)
                putExtra(BubbleChatActivity.EXTRA_AGENT_TITLE, title)
            }
            val shortcut = ShortcutInfoCompat.Builder(context, shortcutId)
                .setLongLived(true)
                .setShortLabel(title)
                .setIcon(icon)
                .setPerson(person)
                .setIntent(shortcutIntent)
                .build()
            ShortcutManagerCompat.pushDynamicShortcut(context, shortcut)

            val bubbleIntent = PendingIntent.getActivity(
                context,
                notificationId,
                shortcutIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
            )

            val bubbleMetadata = NotificationCompat.BubbleMetadata.Builder(bubbleIntent, icon)
                .setDesiredHeight(520)
                .setSuppressNotification(false)
                .build()

            val lastText = rawMessages.lastOrNull()?.text ?: "Tap to chat with $title"
            val style = NotificationCompat.MessagingStyle(person)
                .addMessage(lastText, System.currentTimeMillis(), person)

            val notification = NotificationCompat.Builder(context, NOTIFICATION_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_mobile_push)
                .setContentTitle(title)
                .setContentText(lastText)
                .setCategory(NotificationCompat.CATEGORY_MESSAGE)
                .setShortcutId(shortcutId)
                .setStyle(style)
                .addPerson(person)
                .setBubbleMetadata(bubbleMetadata)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .build()

            runCatching { nm.notify(notificationId, notification) }
            activeIds.add(notificationId)
        }

        val stale = activeIds.filter { it !in keepIds }
        for (id in stale) {
            runCatching { nm.cancel(id) }
            activeIds.remove(id)
        }
    }

    private fun dismissAll(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        for (id in activeIds.toList()) {
            runCatching { nm.cancel(id) }
            activeIds.remove(id)
        }
    }
}
