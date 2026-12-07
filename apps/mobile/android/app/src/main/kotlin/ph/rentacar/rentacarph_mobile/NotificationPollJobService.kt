package ph.rentacar.rentacarph_mobile

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.time.Instant

internal object BackgroundNotificationSync {
    const val jobId = 7001
    const val channel = "renter_updates"
    const val epoch = "1970-01-01T00:00:00Z"
    val lock = Any()
    private var generation = 0
    @Volatile var foreground = false

    data class Credentials(
        val supabaseUrl: String,
        val anonKey: String,
        val accessToken: String,
        val refreshToken: String,
        val userId: String,
        val generation: Int = 0
    )

    data class Cursor(val iso: String, val id: String?)

    private fun prefs(context: Context) =
        context.getSharedPreferences("rentacarph_bg_sync", Context.MODE_PRIVATE)

    fun credentials(context: Context): Credentials? = synchronized(lock) {
        val prefs = prefs(context)
        Credentials(
            prefs.getString("supabaseUrl", "").orEmpty(),
            prefs.getString("anonKey", "").orEmpty(),
            prefs.getString("accessToken", "").orEmpty(),
            prefs.getString("refreshToken", "").orEmpty(),
            prefs.getString("userId", "").orEmpty(),
            generation
        ).takeIf {
            it.supabaseUrl.isNotBlank() && it.anonKey.isNotBlank() &&
                it.accessToken.isNotBlank() && it.userId.isNotBlank()
        }
    }

    fun writeCredentials(context: Context, credentials: Credentials) = synchronized(lock) {
        val prefs = prefs(context)
        val sameAccount = prefs.getString("userId", null) == credentials.userId &&
            prefs.getString("supabaseUrl", null) == credentials.supabaseUrl
        val edit = prefs.edit()
        if (!sameAccount) {
            generation++
            edit.clear()
        }
        // A replayed Flutter session must not replace tokens already rotated by the job.
        if (!sameAccount || prefs.getString("flutterAccessToken", null) != credentials.accessToken) {
            edit.putString("accessToken", credentials.accessToken)
                .putString("refreshToken", credentials.refreshToken)
                .putString("flutterAccessToken", credentials.accessToken)
        }
        edit.putString("supabaseUrl", credentials.supabaseUrl.trimEnd('/'))
            .putString("anonKey", credentials.anonKey)
            .putString("userId", credentials.userId)
            .apply()
        ensureScheduled(context)
    }

    fun clear(context: Context) = synchronized(lock) {
        generation++
        prefs(context).edit().clear().apply()
        context.getSystemService(JobScheduler::class.java).cancel(jobId)
    }

    fun rotatedTokens(context: Context, uid: String, accessToken: String): Map<String, String>? =
        synchronized(lock) {
            val prefs = prefs(context)
            val active = credentials(context) ?: return null
            if (active.userId != uid || active.accessToken == accessToken ||
                prefs.getString("flutterAccessToken", null) != accessToken) return null
            mapOf("accessToken" to active.accessToken, "refreshToken" to active.refreshToken)
        }

    fun ensureScheduled(context: Context) {
        val scheduler = context.getSystemService(JobScheduler::class.java)
        if (scheduler.getPendingJob(jobId) != null) return
        val job = JobInfo.Builder(jobId, ComponentName(context, NotificationPollJobService::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setPersisted(true)
            .setPeriodic(15 * 60 * 1000L)
            .build()
        check(scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS) {
            "Android could not schedule rental updates."
        }
    }

    fun cursor(context: Context, uid: String): Cursor? = synchronized(lock) {
        val prefs = prefs(context)
        if (prefs.getString("userId", null) != uid) return null
        Cursor(prefs.getString("lastNotifiedIso", epoch) ?: epoch, prefs.getString("lastNotifiedId", null))
    }

    fun advance(context: Context, uid: String, next: Cursor) = synchronized(lock) {
        val previous = cursor(context, uid) ?: return@synchronized
        val order = Instant.parse(next.iso).compareTo(Instant.parse(previous.iso))
        if (order < 0 || (order == 0 && previous.id == null) ||
            (order == 0 && next.id != null && next.id <= previous.id.orEmpty())) return@synchronized
        prefs(context).edit().putString("lastNotifiedIso", next.iso)
            .putString("lastNotifiedId", next.id).apply()
    }

    fun replaceTokens(context: Context, previous: Credentials, data: JSONObject): Credentials? =
        synchronized(lock) {
            val active = credentials(context) ?: return null
            if (active.generation != previous.generation) return null
            if (active.accessToken != previous.accessToken) return active
            val accessToken = data.getString("access_token")
            val refreshToken = data.optString("refresh_token", previous.refreshToken)
            prefs(context).edit().putString("accessToken", accessToken)
                .putString("refreshToken", refreshToken).apply()
            active.copy(accessToken = accessToken, refreshToken = refreshToken)
        }
}

class NotificationPollJobService : JobService() {
    private var activeJob: JobParameters? = null

    override fun onStartJob(params: JobParameters): Boolean {
        synchronized(BackgroundNotificationSync.lock) { activeJob = params }
        Thread {
            try {
                poll(params)
            } catch (error: Exception) {
                Log.w("RentalUpdates", "Notification poll failed (${error.javaClass.simpleName})")
            } finally {
                synchronized(BackgroundNotificationSync.lock) {
                    if (activeJob === params) {
                        activeJob = null
                        jobFinished(params, false)
                    }
                }
            }
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        synchronized(BackgroundNotificationSync.lock) {
            if (activeJob === params) activeJob = null
        }
        return false
    }

    private fun poll(params: JobParameters) {
        val sync = BackgroundNotificationSync
        if (sync.foreground) return
        var credentials = sync.credentials(this) ?: return
        val uid = credentials.userId
        val cursor = sync.cursor(this, uid) ?: return
        val manager = NotificationManagerCompat.from(this)
        if ((Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) ||
            !manager.areNotificationsEnabled()) return

        val timestamp = encode(cursor.iso)
        val filter = if (cursor.id == null) "&created_at=gt.$timestamp"
            else "&or=(created_at.gt.$timestamp,and(created_at.eq.$timestamp,id.gt.${encode(cursor.id)}))"
        val path = "/rest/v1/notifications?user_id=eq.${encode(uid)}&is_read=eq.false" +
            "$filter&order=created_at.asc,id.asc&limit=10&category=neq.message"
        var response = request(credentials, path)
        if (response.first == 401 && credentials.refreshToken.isNotEmpty() && !sync.foreground) {
            val refresh = request(
                credentials, "/auth/v1/token?grant_type=refresh_token",
                JSONObject().put("refresh_token", credentials.refreshToken)
            )
            if (refresh.first != 200) return
            credentials = sync.replaceTokens(this, credentials, JSONObject(refresh.second)) ?: return
            response = request(credentials, path)
        }
        if (response.first != 200) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channels = getSystemService(NotificationManager::class.java)
            channels.createNotificationChannel(NotificationChannel(
                sync.channel, "Rental updates", NotificationManager.IMPORTANCE_HIGH
            ))
            if (channels.getNotificationChannel(sync.channel)?.importance == NotificationManager.IMPORTANCE_NONE) return
        }
        val rows = JSONArray(response.second)
        for (index in 0 until rows.length()) {
            val row = rows.getJSONObject(index)
            val id = row.getString("id")
            val created = row.getString("created_at")
            synchronized(sync.lock) {
                if (activeJob !== params || sync.foreground ||
                    sync.credentials(this)?.generation != credentials.generation) return
                val latest = sync.cursor(this, uid) ?: return
                val order = Instant.parse(created).compareTo(Instant.parse(latest.iso))
                if (order < 0 || (order == 0 && (latest.id == null || id <= latest.id))) {
                    return@synchronized
                }
                val category = row.optString("category")
                if (category.equals("message", ignoreCase = true) ||
                    category.equals("messages", ignoreCase = true) ||
                    category.equals("chat", ignoreCase = true)) {
                    sync.advance(this, uid, BackgroundNotificationSync.Cursor(created, id))
                    return@synchronized
                }
                val title = row.getString("title")
                val body = row.getString("body")
                val key = if (!row.isNull("booking_id") && title.contains("booking confirmed", ignoreCase = true))
                    "confirmed-${row.getString("booking_id")}" else id
                val notificationId = key.hashCode() and Int.MAX_VALUE
                val intent = Intent(this, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                val pending = PendingIntent.getActivity(
                    this, notificationId, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                )
                manager.notify(notificationId, NotificationCompat.Builder(this, sync.channel)
                    .setSmallIcon(R.drawable.ic_rental_notification)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                    .setContentIntent(pending)
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setAutoCancel(true)
                    .setOnlyAlertOnce(true)
                    .build())
                sync.advance(this, uid, BackgroundNotificationSync.Cursor(created, id))
            }
        }
    }

    private fun request(
        credentials: BackgroundNotificationSync.Credentials,
        path: String,
        payload: JSONObject? = null
    ): Pair<Int, String> {
        val connection = URL(credentials.supabaseUrl + path).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10000
            connection.readTimeout = 10000
            connection.instanceFollowRedirects = false
            connection.setRequestProperty("apikey", credentials.anonKey)
            if (payload == null) {
                connection.setRequestProperty("Authorization", "Bearer ${credentials.accessToken}")
            } else {
                connection.requestMethod = "POST"
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
            }
            val status = connection.responseCode
            val body = if (status == 200) connection.inputStream.bufferedReader().use { it.readText() } else ""
            return status to body
        } finally {
            connection.disconnect()
        }
    }

    private fun encode(value: String): String = URLEncoder.encode(value, "UTF-8")
}
