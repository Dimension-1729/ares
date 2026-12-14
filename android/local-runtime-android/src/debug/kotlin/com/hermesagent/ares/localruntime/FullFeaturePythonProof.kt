package com.hermesagent.ares.localruntime

import android.content.Context
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import org.json.JSONObject
import java.io.File

/** No model weights, network, service start or provider credentials required. */
object FullFeaturePythonProof {
    @JvmStatic fun run(context: Context): Map<String, Any?> {
        check(context.packageName == "com.hermesagent.ares.localdebug")
        if (!Python.isStarted()) Python.start(AndroidPlatform(context))
        val dir = File(context.filesDir, "full-feature-proof").apply { mkdirs() }
        for (name in listOf("hermes-mobile-runtime.tgz", "hermes-mobile-runtime.manifest.json")) {
            context.assets.open("local-runtime/$name").use { input -> File(dir, name).outputStream().use { input.copyTo(it) } }
        }
        val python = Python.getInstance()
        val module = python.getModule("ares_local_runtime.full_feature_proof")
        val json = JSONObject(module.callAttr("run", dir.absolutePath,
            File(context.applicationInfo.nativeLibraryDir, "libares_llama.so").absolutePath,
            context.applicationInfo.sourceDir, context.applicationInfo.nativeLibraryDir).toString())
        return json.keys().asSequence().associateWith { key -> plain(json.get(key)) }
    }

    private fun plain(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONObject -> value.keys().asSequence().associateWith { plain(value.get(it)) }
        is org.json.JSONArray -> (0 until value.length()).map { plain(value.get(it)) }
        else -> value
    }
}
