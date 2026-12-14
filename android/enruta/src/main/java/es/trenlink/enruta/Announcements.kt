package es.trenlink.enruta

import android.Manifest.permission.*
import android.annotation.SuppressLint
import android.app.*
import android.bluetooth.BluetoothManager
import android.bluetooth.le.*
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import es.trenlink.pa.*

internal class Announcements(
    private val context: Context,
) {
    companion object {
        private var instance: Announcements? = null
        fun get(context: Context) = instance ?: Announcements(context.applicationContext).also { instance = it }
    }
    var requestStart: () -> Unit = {}
    var updateTrip: (String?) -> Unit = {}
    fun listen(enabled: Boolean) {
        prefs.edit().putBoolean("enabled", enabled).apply()
        val intent = Intent(context, TrenLinkService::class.java)
        if (enabled) context.startForegroundService(intent)
        else context.stopService(intent)
    }
    val enabled get() = prefs.getBoolean("enabled", true)
    private val prefs = context.getSharedPreferences("announcements", Context.MODE_PRIVATE)
    private val initial = prefs.getString("language", context.resources.configuration.locales[0].language)
    var language by mutableIntStateOf(languageCodes.indexOf(initial).coerceAtLeast(0))
        private set
    var status by mutableStateOf("Preparando TrenLink")
    var listening by mutableStateOf(false)
    private val messages = mutableStateListOf<Pair<Long, Map<String,String>>>()
    val captions get() = messages.mapNotNull { it.second[languageCodes[language]] }
    val latest get() = captions.firstOrNull()

    fun select(index: Int) {
        language = index
        prefs.edit().putString("language",languageCodes[index]).apply()
        updateTrip(latest)
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.activeNotifications.filter { it.id == 603 }.forEach { manager.cancel(it.tag, it.id) }
    }

    fun receive(item: Pair<Long,String>) {
        if (messages.firstOrNull()?.first == item.first || prefs.getLong("last", -1) == item.first) return
        val translations = decodeNotice(item.second) ?: return
        messages.add(0,item.first to translations)
        if (messages.size > 20) messages.removeAt(messages.lastIndex)
        status = "TrenLink conectado"
        prefs.edit().putLong("last", item.first).apply()
        notifyPassenger(item.first)
    }

    @SuppressLint("MissingPermission")
    private fun notifyPassenger(id: Long) {
        updateTrip(latest)
        val manager = context.getSystemService(NotificationManager::class.java)
        val text = latest ?: return manager.cancel(603)
        if (!JourneyLiveUpdate.allowed(context)) return
        manager.createNotificationChannel(NotificationChannel("ave_pa_alerts","Megafonía del AVE",NotificationManager.IMPORTANCE_HIGH).apply { enableVibration(true) })
        val open = PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        manager.notify(id.toString(),603,Notification.Builder(context,"ave_pa_alerts")
            .setSmallIcon(R.drawable.ic_train_front).setColor(0xff5b064b.toInt())
            .setContentTitle("AVE 02076 · ${titles[language]}")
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
            pa.listen(true)
        } else pa.status = "Autoriza los dispositivos cercanos"
    }
    DisposableEffect(request) {
        pa.requestStart = { request.launch(permissions) }
        onDispose { pa.requestStart = {} }
    }
    LaunchedEffect(Unit) {
        if (pa.enabled) request.launch(permissions) else pa.status = "Escucha pausada"
    }
    return pa
}

@Composable internal fun AnnouncementPanel(pa:Announcements) {
    var menu by remember { mutableStateOf(false) }
    var expanded by remember { mutableStateOf(false) }
    Panel {
        Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
            Text(titles[pa.language],Modifier.weight(1f),style=MaterialTheme.typography.titleMedium,fontWeight=FontWeight.Bold)
            Box {
                TextButton(onClick={menu=true}) { Text(languageNames[pa.language]+" ▾") }
                DropdownMenu(expanded=menu,onDismissRequest={menu=false}) {
                    languageNames.forEachIndexed { index,name ->
                        DropdownMenuItem(text={Text(name)},onClick={pa.select(index);menu=false})
                    }
                }
            }
        }
        Text(pa.status,color=MaterialTheme.colorScheme.primary,style=MaterialTheme.typography.labelLarge)
        TextButton(onClick={ if (pa.listening) pa.listen(false) else pa.requestStart() }) {
            Text(if (pa.listening) "Pausar escucha" else "Activar escucha")
        }
        pa.latest?.let { Text(it,style=MaterialTheme.typography.bodyLarge) }
        if (pa.captions.size>1) {
            TextButton(onClick={expanded=!expanded}) { Text(if(expanded)"Ocultar anteriores" else "Avisos anteriores") }
            if (expanded) pa.captions.drop(1).forEach { HorizontalDivider(); Text(it) }
        }
    }
}
