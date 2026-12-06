package ph.rentacar.rentacarph_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootSyncReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        try {
            synchronized(BackgroundNotificationSync.lock) {
                if (BackgroundNotificationSync.credentials(context) != null) {
                    BackgroundNotificationSync.ensureScheduled(context)
                }
            }
        } catch (error: Exception) {
            Log.w("RentalUpdates", "Could not restore the notification schedule", error)
        }
    }
}
