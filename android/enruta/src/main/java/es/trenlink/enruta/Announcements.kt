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

internal class Announcements(private val context: Context) {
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
        notifyPassenger()
    }

    fun receive(item: Pair<Long,String>) {
        if (messages.firstOrNull()?.first == item.first) return
        val translations = decodeNotice(item.second) ?: return
        messages.add(0,item.first to translations)
        if (messages.size > 20) messages.removeAt(messages.lastIndex)
        status = "TrenLink conectado"
        notifyPassenger()
    }

    @SuppressLint("MissingPermission")
    private fun notifyPassenger() {
        val manager = context.getSystemService(NotificationManager::class.java)
        val text = latest ?: return manager.cancel(603)
        if (!JourneyLiveUpdate.allowed(context)) return
        manager.createNotificationChannel(NotificationChannel("ave_pa","Megafonía del AVE",NotificationManager.IMPORTANCE_HIGH))
        val open = PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        manager.notify(603,Notification.Builder(context,"ave_pa")
            .setSmallIcon(R.drawable.ic_train_front).setColor(0xff5b064b.toInt())
            .setContentTitle("AVE 02076 · ${titles[language]}")
            .setContentText(text).setStyle(Notification.BigTextStyle().bigText(text)
                .setSummaryText("Madrid → Granada · Demo"))
            .setVisibility(Notification.VISIBILITY_PUBLIC).setContentIntent(open)
            .setAutoCancel(true).build())
    }
}

@SuppressLint("MissingPermission")
@Composable internal fun rememberAnnouncements(): Announcements {
    val context = LocalContext.current
    val pa = remember { Announcements(context.applicationContext) }
    val request = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        pa.listening = result.filterKeys { it != POST_NOTIFICATIONS }.values.all { it }
        if (!pa.listening) pa.status = "Autoriza los dispositivos cercanos"
    }
    LaunchedEffect(Unit) {
        request.launch(when {
            Build.VERSION.SDK_INT >= 33 -> arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT,POST_NOTIFICATIONS)
            Build.VERSION.SDK_INT >= 31 -> arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT)
            else -> arrayOf(ACCESS_FINE_LOCATION)
        })
    }
    DisposableEffect(pa.listening) {
        if (!pa.listening) return@DisposableEffect onDispose {}
        val scanner = context.getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeScanner
        val decoder = Fragments()
        val callback = object:ScanCallback() {
            override fun onScanResult(type:Int,result:ScanResult) {
                val packet = result.scanRecord?.getManufacturerSpecificData(65535) ?: return
                decoder.accept(packet)?.let(pa::receive)
            }
            override fun onScanFailed(code:Int) { pa.status = "Error de recepción ($code)" }
        }
        val filter = ScanFilter.Builder().setManufacturerData(65535,byteArrayOf(84,76,2,4)).build()
        pa.status = if (scanner == null) "Activa los dispositivos cercanos" else "Escuchando TrenLink"
        runCatching { scanner?.startScan(listOf(filter),ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),callback) }
            .onFailure { pa.status = "Revisa los permisos de TrenLink" }
        onDispose { runCatching { scanner?.stopScan(callback) } }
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
        pa.latest?.let { Text(it,style=MaterialTheme.typography.bodyLarge) }
        if (pa.captions.size>1) {
            TextButton(onClick={expanded=!expanded}) { Text(if(expanded)"Ocultar anteriores" else "Avisos anteriores") }
            if (expanded) pa.captions.drop(1).forEach { HorizontalDivider(); Text(it) }
        }
    }
}
