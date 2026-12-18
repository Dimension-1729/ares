package com.hermesagent.hermes_android

import android.app.NotificationManager
import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.pm.ProviderInfo
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import javax.crypto.KeyGenerator

/** #252: projection detection, the eager channel and the user switch. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class HermesAutoCarProjectionTest {
    private lateinit var context: Context
    private lateinit var manager: NotificationManager

    class FakeCarProvider : ContentProvider() {
        override fun onCreate() = true
        override fun query(uri: Uri, projection: Array<out String>?, selection: String?,
                           args: Array<out String>?, sort: String?): Cursor? {
            if (state == null) return null
            return MatrixCursor(arrayOf("CarConnectionState")).apply { addRow(arrayOf<Any>(state!!)) }
        }
        override fun getType(uri: Uri): String? = null
        override fun insert(uri: Uri, values: ContentValues?): Uri? = null
        override fun delete(uri: Uri, selection: String?, args: Array<out String>?) = 0
        override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<out String>?) = 0
        companion object { var state: Int? = null }
    }

    @Before fun setup() {
        context = RuntimeEnvironment.getApplication()
        manager = context.getSystemService(NotificationManager::class.java)
        val key = KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()
        MobilePushStore.keyProvider = { key }
        context.getSharedPreferences("mobile_push_sealed", 0).edit().clear().commit()
        context.getSharedPreferences("FlutterSharedPreferences", 0).edit().clear().commit()
        manager.cancelAll()
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
        val row = JSONObject().put("id", "c").put("gateway_profile", "profile-a").toString()
        context.getSharedPreferences("FlutterSharedPreferences", 0).edit().putString(
            EngineScopedPreferencesPlugin.SAVED_CONNECTIONS,
            EngineScopedPreferencesPlugin.JSON_LIST_PREFIX + org.json.JSONArray(listOf(row)).toString()).commit()
        FakeCarProvider.state = null
    }

    private fun post() = HermesAutoNotifications.post(context, mapOf("id" to 0x10000001, "connectionId" to "c",
        "sessionId" to "stored", "binding" to "credential-hash", "title" to "Chat",
        "body" to "Private assistant answer", "ticket" to MobilePushStore.read(context).optLong("auto_epoch"),
        "metadata" to mapOf("id" to "c", "gateway_profile" to "profile-a")))

    private fun switch(on: Boolean) = context.getSharedPreferences("FlutterSharedPreferences", 0).edit()
        .putBoolean(HermesAutoNotifications.ENABLED_KEY, on).commit()

    @Test fun onlyProjectionCountsAsACarConnection() {
        assertTrue(CarProjection.projecting(CarProjection.PROJECTION))
        assertFalse(CarProjection.projecting(0))
        assertFalse(CarProjection.projecting(1)) // Automotive OS, not projection
        assertFalse(CarProjection.projecting(null))
    }

    @Test fun noAndroidAutoProviderIsNotConnected() {
        assertFalse(CarProjection.connected(context))
    }

    @Test fun providerStateDrivesConnectionOutsidePlay() {
        Robolectric.buildContentProvider(FakeCarProvider::class.java)
            .create(ProviderInfo().apply { authority = "androidx.car.app.connection" })
        FakeCarProvider.state = 2
        assertEquals(!BuildConfig.PLAY_BUILD, CarProjection.connected(context))
        FakeCarProvider.state = 0
        assertFalse(CarProjection.connected(context))
        FakeCarProvider.state = null
        assertFalse(CarProjection.connected(context))
    }

    @Test fun channelIsCreatedEagerlyWithoutAnyPost() {
        assertNull(manager.getNotificationChannel("hermes_auto_messaging"))
        assertTrue(HermesAutoNotifications.ensureChannel(context, "Replies"))
        assertEquals("Replies", manager.getNotificationChannel("hermes_auto_messaging")!!.name)
        assertTrue(manager.activeNotifications.isEmpty())
    }

    @Test fun switchDefaultsOnAndOffStopsCarPostsButKeepsTheChannel() {
        assertTrue(HermesAutoNotifications.carEnabled(context))
        assertTrue(post())
        assertEquals(1, manager.activeNotifications.size)
        manager.cancelAll()
        switch(false)
        assertEquals(BuildConfig.PLAY_BUILD, HermesAutoNotifications.carEnabled(context))
        assertEquals(BuildConfig.PLAY_BUILD, post())
        if (!BuildConfig.PLAY_BUILD) {
            assertTrue(manager.activeNotifications.isEmpty())
            assertFalse(HermesAutoNotifications.ensureChannel(context, "Replies"))
        }
        // Off never deletes the channel created while on.
        assertNotNull(manager.getNotificationChannel("hermes_auto_messaging"))
        switch(true)
        assertTrue(post())
    }
}
