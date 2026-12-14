package com.hermesagent.hermes_android

import android.app.Activity
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Debug-only, isolated-package proof hook. No release class or remote endpoint. */
object FullFeatureProofHost {
    @JvmStatic fun install(activity: Activity, engine: FlutterEngine) {
        if (!BuildConfig.LOCAL_RUNTIME_ENABLED || !BuildConfig.EMBEDDED_TAILSCALE_ENABLED ||
            activity.packageName != "com.hermesagent.ares.localdebug") return
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.hermesagent.ares/full_feature_proof")
            .setMethodCallHandler { call, result ->
                if (call.method != "pythonSelfTest") { result.notImplemented(); return@setMethodCallHandler }
                Thread {
                    val reply = try {
                        @Suppress("UNCHECKED_CAST")
                        Class.forName("com.hermesagent.ares.localruntime.FullFeaturePythonProof")
                            .getMethod("run", android.content.Context::class.java)
                            .invoke(null, activity.applicationContext) as Map<String, Any?>
                    } catch (t: Throwable) {
                        mapOf("ok" to false, "errorType" to t.javaClass.simpleName)
                    }
                    Handler(Looper.getMainLooper()).post { result.success(reply) }
                }.start()
            }
    }
}
