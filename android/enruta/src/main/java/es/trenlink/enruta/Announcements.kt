package es.trenlink.enruta

import android.Manifest.permission.*
import android.annotation.SuppressLint
import android.app.*
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import es.trenlink.pa.*

private val alertTitles = listOf("Avisos", "Avisos", "お知らせ")

internal class Announcements(
    private val context: Context,
) {
    companion object {
        private var instance: Announcements? = null
        fun get(context: Context) = instance ?: Announcements(context.applicationContext).also { instance = it }
    }
    var updateTrip: (String?) -> Unit = {}
    fun startListening() {
        context.startForegroundService(Intent(context, TrenLinkService::class.java))
    }
    private val prefs = context.getSharedPreferences("announcements", Context.MODE_PRIVATE)
    private val initial = prefs.getString("language", context.resources.configuration.locales[0].language)
    var language by mutableIntStateOf(languageCodes.indexOf(initial).coerceAtLeast(0))
        private set
    var status by mutableStateOf<String?>(null)
    var listening by mutableStateOf(false)
    var trainStatus by mutableStateOf<TrainStatus?>(null)
        private set
    private var lastStatusSeq = -1
    private val messages = mutableStateListOf<Pair<Long, Map<String,String>>>()
    val captions get() = messages.mapNotNull { it.second[languageCodes[language]] }
    val latest get() = captions.firstOrNull()
    val latestEs get() = messages.firstOrNull()?.second?.get("es")
    val latestId get() = messages.firstOrNull()?.first

    fun receiveStatus(next: TrainStatus) {
        if (next.seq == lastStatusSeq && trainStatus == next) return
        val prevState = trainStatus?.state
        lastStatusSeq = next.seq
        trainStatus = next
        status = null
        updateTrip(latest)
        if (prevState != next.state && (next.state == TrainState.PARADO || next.state == TrainState.DETENIDO_INCIDENCIA)) {
            notifyStatusAlert(next)
        }
    }

    @SuppressLint("MissingPermission")
    private fun notifyStatusAlert(ts: TrainStatus) {
        if (!JourneyLiveUpdate.allowed(context)) return
        val s = stringsFor(language)
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel("ave_pa_alerts","Avisos del AVE",NotificationManager.IMPORTANCE_HIGH).apply { enableVibration(true) })
        val open = PendingIntent.getActivity(context, 2, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val detail = buildString {
            append("${localizedTrainState(ts.state, language)} · ${ts.speedKmh} km/h")
            if (ts.delayMinutes > 0) append(" · +${ts.delayMinutes} min")
            if (ts.inTunnel) append(" · ${s.flagTunnel}")
            if (ts.hasSpeedRestriction) append(" · ${s.flagTsr}")
        }
        manager.notify("status-${ts.seq}", 605, Notification.Builder(context, "ave_pa_alerts")
            .setSmallIcon(R.drawable.ic_train_front).setColor(0xff5b064b.toInt())
            .setContentTitle(s.statusAlertTitle)
            .setContentText(detail)
            .setVisibility(Notification.VISIBILITY_PUBLIC).setContentIntent(open)
            .setAutoCancel(true).build())
    }

    fun select(index: Int) {
        language = index
        prefs.edit().putString("language",languageCodes[index]).apply()
        updateTrip(latest)
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.activeNotifications.filter { it.id == 603 }.forEach { manager.cancel(it.tag, it.id) }
    }

    fun receive(item: Pair<Long,String>) {
        if (messages.any { it.first == item.first } || prefs.getLong("last", -1) == item.first) return
        val translations = decodeNotice(item.second) ?: return
        messages.add(0,item.first to translations)
        if (messages.size > 20) messages.removeAt(messages.lastIndex)
        status = null
        prefs.edit().putLong("last", item.first).apply()
        notifyPassenger(item.first)
    }

    @SuppressLint("MissingPermission")
    private fun notifyPassenger(id: Long) {
        updateTrip(latest)
        val manager = context.getSystemService(NotificationManager::class.java)
        val text = latest ?: return manager.cancel(603)
        if (!JourneyLiveUpdate.allowed(context)) return
        manager.createNotificationChannel(NotificationChannel("ave_pa_alerts","Avisos del AVE",NotificationManager.IMPORTANCE_HIGH).apply { enableVibration(true) })
        val open = PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        manager.notify(id.toString(),603,Notification.Builder(context,"ave_pa_alerts")
            .setSmallIcon(R.drawable.ic_train_front).setColor(0xff5b064b.toInt())
            .setContentTitle("AVE 02076 · ${alertTitles[language]}")
            .setContentText(text).setStyle(Notification.BigTextStyle().bigText(text)
                .setSummaryText("Madrid → Granada · Demo"))
            .setVisibility(Notification.VISIBILITY_PUBLIC).setContentIntent(open)
            .setAutoCancel(true).build())
    }
}

@SuppressLint("MissingPermission")
@Composable internal fun rememberAnnouncements(updateTrip: (String?) -> Unit): Announcements {
    val context = LocalContext.current
    val currentUpdate by rememberUpdatedState(updateTrip)
    val pa = Announcements.get(context)
    DisposableEffect(pa) {
        pa.updateTrip = { currentUpdate(it) }
        onDispose { pa.updateTrip = {} }
    }
    val permissions = when {
        Build.VERSION.SDK_INT >= 33 -> arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT,POST_NOTIFICATIONS)
        Build.VERSION.SDK_INT >= 31 -> arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT)
        else -> arrayOf(ACCESS_FINE_LOCATION)
    }
    val request = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        if (JourneyLiveUpdate.allowed(context)) currentUpdate(pa.latest)
        if (permissions.filter { it != POST_NOTIFICATIONS }.all { context.checkSelfPermission(it) == 0 }) {
            pa.startListening()
        } else pa.status = "Autoriza los dispositivos cercanos"
    }
    LaunchedEffect(Unit) { request.launch(permissions) }
    return pa
}

@Composable internal fun AnnouncementPanel(pa:Announcements) {
    val s = stringsFor(pa.language)
    var menu by remember { mutableStateOf(false) }
    var expanded by rememberSaveable { mutableStateOf(false) }
    Panel {
        Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
            Text(s.alertsTitle,Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,fontWeight=FontWeight.Bold)
            Box {
                TextButton(onClick={menu=true}) { Text(languageNames[pa.language]+" ▾") }
                DropdownMenu(expanded=menu,onDismissRequest={menu=false}) {
                    languageNames.forEachIndexed { index,name ->
                        DropdownMenuItem(text={Text(name)},onClick={pa.select(index);menu=false})
                    }
                }
            }
        }
        pa.trainStatus?.let { ts ->
            val tags = buildList {
                add("${ts.speedKmh} km/h")
                if (ts.delayMinutes > 0) add("+${ts.delayMinutes} min")
                if (ts.inTunnel) add(s.flagTunnel)
                if (ts.hasSpeedRestriction) add(s.flagTsr)
                if (ts.doorsOpen) add(s.flagDoorsOpen)
            }.joinToString(" · ")
            Surface(
                color = MaterialTheme.colorScheme.secondaryContainer,
                shape = MaterialTheme.shapes.medium,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        "${s.liveStatusPrefix} · ${localizedTrainState(ts.state, pa.language)}",
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onSecondaryContainer,
                    )
                    Text(
                        tags,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSecondaryContainer,
                    )
                }
            }
        }
        pa.status?.let {
            Text(it, color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelLarge)
        }
        if (!expanded) pa.latest?.let { Text(it,style=MaterialTheme.typography.bodyLarge) }
        TextButton(onClick = { expanded = !expanded }) {
            Text(if (expanded) s.hideHistory else s.showHistory)
        }
        if (expanded) {
            if (pa.captions.isEmpty()) Text(s.noAnnouncementsYet)
            pa.captions.forEach {
                HorizontalDivider()
                Text(it)
            }
        }
    }
}
