package es.trenlink.enruta

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle

internal object JourneyLiveUpdate {
    const val notificationPermission = Manifest.permission.POST_NOTIFICATIONS
    private const val channel = "ave_progress"
    private const val identifier = 602

    fun allowed(context: Context): Boolean =
        (Build.VERSION.SDK_INT < 33 || context.checkSelfPermission(notificationPermission) == PackageManager.PERMISSION_GRANTED) &&
            context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    fun publish(context: Context, progress: JourneyReading.Progress, announcement: String?, langIndex: Int = 0) {
        val next = progress.nextStop ?: return
        if (!allowed(context)) return
        val s = stringsFor(langIndex)
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(channel, "Trayecto AVE de demostración", NotificationManager.IMPORTANCE_DEFAULT).apply {
            setSound(null, null)
        })
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val description = "${progress.minutesToNext} ${s.minToStationFmt} ${next.name} · ${s.arrivalShort} ${progress.timeAt(stops.last())}"
        val builder = Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_train_front)
            .setContentTitle("AVE Madrid → Granada")
            .setContentText(announcement ?: description)
            .setSubText("Demo")
            .setContentIntent(open)
            .setCategory(Notification.CATEGORY_NAVIGATION)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
        val current = (progress.fraction * 100).toInt()
        if (Build.VERSION.SDK_INT >= 36) {
            val accent = 0xFF5B064B.toInt()
            builder.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
                .setShortCriticalText("${progress.minutesToNext} min")
                .setStyle(Notification.ProgressStyle()
                    .setStyledByProgress(true)
                    .setProgressSegments(listOf(Notification.ProgressStyle.Segment(100).setColor(accent)))
                    .setProgressTrackerIcon(Icon.createWithResource(context, R.drawable.ic_train_front).setTint(accent))
                    .setProgress(current))
        } else {
            builder.setProgress(100, current, false)
        }
        manager.notify(identifier, builder.build())
    }

    fun cancel(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(identifier)
    }
}
