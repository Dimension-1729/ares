package com.hermesagent.hermes_android

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

internal object FreeModelsBackgroundPlatform {
    const val CHANNEL = "com.hermesagent.ares/free_models_bg"
    const val JOB_ID = 47291
    const val DEFAULT_INTERVAL_MINUTES = 60
    const val MIN_INTERVAL_MINUTES = 15
    const val JOB_BUDGET_MS = 45_000L

    // All Flutter engines share this JVM owner. A busy sibling skips its
    // commit; it must never compare/write against a stale preferences cache.
    private var commitOwner: Any? = null

    @Synchronized fun acquireCommit(owner: Any): Boolean {
        if (commitOwner != null) return false
        commitOwner = owner
        return true
    }

    @Synchronized fun releaseCommit(owner: Any) {
        if (commitOwner === owner) commitOwner = null
    }

    @Volatile
    internal var activeService: FreeModelsMonitorJobService? = null

    fun install(context: Context, messenger: BinaryMessenger) {
        val appContext = context.applicationContext
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "acquireCommit" -> result.success(acquireCommit(messenger))
                "releaseCommit" -> {
                    releaseCommit(messenger)
                    result.success(null)
                }
                "schedulePeriodic" -> {
                    val minutes = (call.argument<Number>("intervalMinutes")?.toInt())
                        ?: DEFAULT_INTERVAL_MINUTES
                    result.success(schedulePeriodic(appContext, minutes))
                }
                "cancelPeriodic" -> {
                    cancelPeriodic(appContext)
                    result.success(true)
                }
                "isScheduled" -> {
                    result.success(isScheduled(appContext))
                }
                "completeJob" -> {
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun schedulePeriodic(context: Context, intervalMinutes: Int = DEFAULT_INTERVAL_MINUTES): Boolean {
        if (BuildConfig.PARKED_AUTOMOTIVE) {
            cancelPeriodic(context)
            return false
        }
        val scheduler = context.getSystemService(JobScheduler::class.java) ?: return false
        val effectiveMinutes = maxOf(MIN_INTERVAL_MINUTES, intervalMinutes)
        val component = ComponentName(context, FreeModelsMonitorJobService::class.java)
        val existing = scheduler.getPendingJob(JOB_ID)
        if (existing != null && existing.intervalMillis == effectiveMinutes * 60_000L) return true
        val job = JobInfo.Builder(JOB_ID, component)
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setPeriodic(effectiveMinutes * 60_000L)
            .setPersisted(true)
            .build()
        return scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS
    }

    fun cancelPeriodic(context: Context) {
        context.getSystemService(JobScheduler::class.java)?.cancel(JOB_ID)
        activeService?.cancelFromOptOut()
    }

    fun isScheduled(context: Context): Boolean {
        val scheduler = context.getSystemService(JobScheduler::class.java) ?: return false
        return scheduler.allPendingJobs.any { it.id == JOB_ID }
    }

    /** Preflight check against persisted device preferences so an opted-out job
     * exits immediately without starting a headless FlutterEngine. */
    fun shouldRunHeadless(context: Context): Boolean {
        if (BuildConfig.PARKED_AUTOMOTIVE) return false
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.hermes_notification_prefs", null) ?: return false
        return runCatching {
            val json = JSONObject(raw)
            if (!json.optBoolean("enabled", false)) return@runCatching false
            val kinds = json.optJSONObject("kinds") ?: return@runCatching false
            val newOn = kinds.optBoolean("newFreeModels", false)
            val unavailOn = kinds.optBoolean("assignedFreeModelUnavailable", false)
            if (!newOn && !unavailOn) return@runCatching false
            val consent = prefs.getBoolean("flutter.hermes_free_models_monitor.catalog_consent", false)
            consent
        }.getOrDefault(false)
    }
}

class FreeModelsMonitorJobService : JobService() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var caStore: AndroidUserCaStore? = null
    private var channel: MethodChannel? = null
    private var currentParams: JobParameters? = null
    private var timeoutRunnable: Runnable? = null
    private var cleanedUp = false

    override fun onStartJob(params: JobParameters?): Boolean {
        if (params == null || !FreeModelsBackgroundPlatform.shouldRunHeadless(applicationContext)) {
            if (!FreeModelsBackgroundPlatform.shouldRunHeadless(applicationContext)) {
                FreeModelsBackgroundPlatform.cancelPeriodic(applicationContext)
            }
            return false
        }

        cleanedUp = false
        if (BuildConfig.DEBUG) android.util.Log.i("AresFreeModels", "JobScheduler headless start")
        currentParams = params
        FreeModelsBackgroundPlatform.activeService = this

        val watchdog = Runnable {
            cleanup(needsReschedule = true)
        }
        timeoutRunnable = watchdog
        mainHandler.postDelayed(watchdog, FreeModelsBackgroundPlatform.JOB_BUDGET_MS)

        mainHandler.post {
            if (cleanedUp) return@post
            runCatching {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(applicationContext)
                loader.ensureInitializationComplete(applicationContext, null)

                val headless = FlutterEngine(applicationContext)
                // Preserve MobilePushBridge's EngineOwner storage isolation so
                // headless reads never leak an orphaned storage owner or bypass
                // preference/account fences.
                MobilePushPlugin.install(headless)
                caStore = AndroidUserCaStore(headless.dartExecutor.binaryMessenger)
                channel = MethodChannel(
                    headless.dartExecutor.binaryMessenger,
                    FreeModelsBackgroundPlatform.CHANNEL,
                ).also { ch ->
                    ch.setMethodCallHandler { call, result ->
                        when (call.method) {
                            "acquireCommit" -> result.success(FreeModelsBackgroundPlatform.acquireCommit(this))
                            "releaseCommit" -> {
                                FreeModelsBackgroundPlatform.releaseCommit(this)
                                result.success(null)
                            }
                            "completeJob" -> {
                                result.success(null)
                                cleanup(needsReschedule = false)
                            }
                            "cancelPeriodic" -> {
                                FreeModelsBackgroundPlatform.cancelPeriodic(applicationContext)
                                result.success(true)
                            }
                            "schedulePeriodic" -> {
                                val mins = (call.argument<Number>("intervalMinutes")?.toInt())
                                    ?: FreeModelsBackgroundPlatform.DEFAULT_INTERVAL_MINUTES
                                result.success(FreeModelsBackgroundPlatform.schedulePeriodic(applicationContext, mins))
                            }
                            "isScheduled" -> {
                                result.success(FreeModelsBackgroundPlatform.isScheduled(applicationContext))
                            }
                            else -> result.notImplemented()
                        }
                    }
                }
                engine = headless
                headless.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "freeModelsBackgroundMain",
                    ),
                )
            }.onFailure {
                cleanup(needsReschedule = true)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        cleanup(needsReschedule = true)
        return true
    }

    internal fun cancelFromOptOut() {
        mainHandler.post { cleanup(needsReschedule = false) }
    }

    private fun cleanup(needsReschedule: Boolean) {
        if (cleanedUp) return
        cleanedUp = true
        if (BuildConfig.DEBUG) android.util.Log.i("AresFreeModels", "Headless cleanup; reschedule=$needsReschedule")
        FreeModelsBackgroundPlatform.releaseCommit(this)
        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        timeoutRunnable = null
        if (FreeModelsBackgroundPlatform.activeService === this) {
            FreeModelsBackgroundPlatform.activeService = null
        }
        channel?.setMethodCallHandler(null)
        channel = null
        runCatching { caStore?.close() }
        caStore = null
        runCatching { engine?.destroy() }
        engine = null
        val params = currentParams
        currentParams = null
        if (params != null) {
            runCatching { jobFinished(params, needsReschedule) }
        }
    }
}
