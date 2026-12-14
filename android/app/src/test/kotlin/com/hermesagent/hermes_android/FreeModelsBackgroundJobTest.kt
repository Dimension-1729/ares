package com.hermesagent.hermes_android

import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.content.Context
import android.content.SharedPreferences
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.nio.ByteBuffer
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class FreeModelsBackgroundJobTest {
    private lateinit var context: Context
    private lateinit var scheduler: JobScheduler
    private lateinit var prefs: SharedPreferences

    private class TestMessenger : BinaryMessenger {
        val handlers = mutableMapOf<String, BinaryMessenger.BinaryMessageHandler>()
        override fun send(channel: String, message: ByteBuffer?) {}
        override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) {
            callback?.reply(null)
        }
        override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {
            if (handler == null) handlers.remove(channel) else handlers[channel] = handler
        }
        override fun makeBackgroundTaskQueue(options: BinaryMessenger.TaskQueueOptions): BinaryMessenger.TaskQueue =
            object : BinaryMessenger.TaskQueue {}
        override fun setMessageHandler(
            channel: String,
            handler: BinaryMessenger.BinaryMessageHandler?,
            taskQueue: BinaryMessenger.TaskQueue?,
        ) = setMessageHandler(channel, handler)
    }

    private fun invokeChannel(
        messenger: TestMessenger,
        method: String,
        args: Map<String, Any> = emptyMap(),
    ): Any? {
        val handler = messenger.handlers.getValue(FreeModelsBackgroundPlatform.CHANNEL)
        val codec = StandardMethodCodec.INSTANCE
        val input = codec.encodeMethodCall(MethodCall(method, args)).apply { flip() }
        var replyValue: Any? = null
        var failure: Throwable? = null
        handler.onMessage(input) { reply ->
            try {
                replyValue = codec.decodeEnvelope(reply!!.apply { flip() })
            } catch (t: Throwable) {
                failure = t
            }
        }
        failure?.let { throw it }
        return replyValue
    }

    @Before
    fun setup() {
        context = RuntimeEnvironment.getApplication()
        scheduler = context.getSystemService(JobScheduler::class.java)
        scheduler.cancelAll()
        prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        prefs.edit().clear().commit()
    }

    @After
    fun teardown() {
        scheduler.cancelAll()
    }

    @Test
    fun `schedules persisted network-constrained periodic job and cancels cleanly`() {
        val messenger = TestMessenger()
        FreeModelsBackgroundPlatform.install(context, messenger)

        if (BuildConfig.PARKED_AUTOMOTIVE) {
            val ok = invokeChannel(messenger, "schedulePeriodic", mapOf("intervalMinutes" to 60)) as Boolean
            assertFalse(ok)
            assertFalse(FreeModelsBackgroundPlatform.isScheduled(context))
            return
        }

        val ok = invokeChannel(messenger, "schedulePeriodic", mapOf("intervalMinutes" to 60)) as Boolean
        assertTrue(ok)
        assertEquals(true, invokeChannel(messenger, "isScheduled"))

        val job = scheduler.allPendingJobs.single { it.id == FreeModelsBackgroundPlatform.JOB_ID }
        assertTrue(job.isPersisted)
        assertEquals(JobInfo.NETWORK_TYPE_ANY, job.networkType)
        assertTrue(job.isPeriodic)
        assertEquals(60 * 60_000L, job.intervalMillis)

        invokeChannel(messenger, "cancelPeriodic")
        assertEquals(false, invokeChannel(messenger, "isScheduled"))
        assertTrue(scheduler.allPendingJobs.none { it.id == FreeModelsBackgroundPlatform.JOB_ID })
    }

    @Test
    fun `preflight requires master enabled, at least one free model kind, and catalog consent`() {
        assertFalse(FreeModelsBackgroundPlatform.shouldRunHeadless(context))

        prefs.edit()
            .putString(
                "flutter.hermes_notification_prefs",
                JSONObject()
                    .put("enabled", true)
                    .put(
                        "kinds",
                        JSONObject()
                            .put("newFreeModels", true)
                            .put("assignedFreeModelUnavailable", false),
                    )
                    .toString(),
            )
            .putBoolean("flutter.hermes_free_models_monitor.catalog_consent", false)
            .commit()
        assertFalse(FreeModelsBackgroundPlatform.shouldRunHeadless(context))

        prefs.edit()
            .putBoolean("flutter.hermes_free_models_monitor.catalog_consent", true)
            .commit()
        if (BuildConfig.PARKED_AUTOMOTIVE) {
            assertFalse(FreeModelsBackgroundPlatform.shouldRunHeadless(context))
        } else {
            assertTrue(FreeModelsBackgroundPlatform.shouldRunHeadless(context))
        }

        // Turning master OFF immediately blocks headless execution.
        prefs.edit()
            .putString(
                "flutter.hermes_notification_prefs",
                JSONObject()
                    .put("enabled", false)
                    .put(
                        "kinds",
                        JSONObject()
                            .put("newFreeModels", true)
                            .put("assignedFreeModelUnavailable", true),
                    )
                    .toString(),
            )
            .commit()
        assertFalse(FreeModelsBackgroundPlatform.shouldRunHeadless(context))
    }

    @Test
    fun `job service returns false without starting engine when opted out`() {
        FreeModelsBackgroundPlatform.schedulePeriodic(context, 60)
        val service = org.robolectric.Robolectric.buildService(FreeModelsMonitorJobService::class.java).create().get()
        assertFalse(service.onStartJob(null))
        assertTrue(scheduler.allPendingJobs.none { it.id == FreeModelsBackgroundPlatform.JOB_ID })
    }

    @Test
    fun `commit lease excludes sibling engines and only its owner can release`() {
        val a = TestMessenger()
        val b = TestMessenger()
        FreeModelsBackgroundPlatform.install(context, a)
        FreeModelsBackgroundPlatform.install(context, b)
        assertEquals(true, invokeChannel(a, "acquireCommit"))
        assertEquals(false, invokeChannel(b, "acquireCommit"))
        invokeChannel(b, "releaseCommit")
        assertEquals(false, invokeChannel(b, "acquireCommit"))
        invokeChannel(a, "releaseCommit")
        assertEquals(true, invokeChannel(b, "acquireCommit"))
        FreeModelsBackgroundPlatform.releaseCommit(b)
        assertEquals(true, invokeChannel(a, "acquireCommit"))
        FreeModelsBackgroundPlatform.releaseCommit(a)
    }

    @Test
    fun `headless storage owner detaches cleanly without breaking MobilePushBridge`() {
        val foregroundOwner = MobilePushBridge.EngineOwner()
        val headlessOwner = MobilePushBridge.EngineOwner()
        val messenger = TestMessenger()
        val binding = FlutterPlugin.FlutterPluginBinding::class.java.constructors.single()
            .newInstance(context, null, messenger, null, null, null, null) as FlutterPlugin.FlutterPluginBinding
        val fgPrefs = EngineScopedPreferencesPlugin(foregroundOwner)
        val bgPrefs = EngineScopedPreferencesPlugin(headlessOwner)
        fgPrefs.onAttachedToEngine(binding)
        bgPrefs.onAttachedToEngine(binding)

        val done = MobilePushBridge.beginStorage(headlessOwner)
        done()
        bgPrefs.onDetachedFromEngine(binding)
        MobilePushBridge.detachEngine(headlessOwner)

        // Foreground storage remains completely usable with zero abandoned headless owners.
        val fgDone = MobilePushBridge.beginStorage(foregroundOwner)
        fgDone()
        fgPrefs.onDetachedFromEngine(binding)
        MobilePushBridge.detachEngine(foregroundOwner)
    }
}
