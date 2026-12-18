package com.hermesagent.hermes_android

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper

/** Android Auto projection state, read the way androidx.car.app's
 * `CarConnection` does (its documented provider and update broadcast) without
 * adding the library. Play phone builds carry no car path and always report
 * false. Reads no content beyond the single connection-type integer. */
internal object CarProjection {
    const val ACTION_UPDATED = "androidx.car.app.connection.action.CAR_CONNECTION_UPDATED"
    private const val AUTHORITY = "androidx.car.app.connection"
    private const val STATE = "CarConnectionState"
    /** CarConnection.CONNECTION_TYPE_PROJECTION; NATIVE (1) is Automotive OS. */
    const val PROJECTION = 2

    /** Parses one provider row; anything missing or unexpected is "not connected". */
    fun projecting(state: Int?): Boolean = state == PROJECTION

    /** Blocking provider read: call off the main thread. */
    fun connected(c: Context): Boolean {
        if (BuildConfig.PLAY_BUILD) return false
        return runCatching {
            c.contentResolver.query(Uri.parse("content://$AUTHORITY"), arrayOf(STATE), null, null, null)?.use { cursor ->
                val column = cursor.getColumnIndex(STATE)
                projecting(if (column >= 0 && cursor.moveToFirst()) cursor.getInt(column) else null)
            } ?: false
        }.getOrDefault(false)
    }

    /** Reads off the main thread and delivers the answer on it. */
    fun read(c: Context, deliver: (Boolean) -> Unit) {
        val main = Handler(Looper.getMainLooper())
        Thread { val value = connected(c); main.post { deliver(value) } }.start()
    }

    /** Re-reads on every Android Auto connection broadcast. Returns null when
     * this build has no car path. */
    fun watch(c: Context, onChange: (Boolean) -> Unit): BroadcastReceiver? {
        if (BuildConfig.PLAY_BUILD) return null
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) { read(context.applicationContext, onChange) }
        }
        val filter = IntentFilter(ACTION_UPDATED)
        return runCatching {
            // Sent by the Android Auto host app, so it must be exported.
            if (Build.VERSION.SDK_INT >= 33) c.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
            else c.registerReceiver(receiver, filter)
            receiver
        }.getOrNull()
    }
}
