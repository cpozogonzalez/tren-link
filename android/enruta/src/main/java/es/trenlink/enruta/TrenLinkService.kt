package es.trenlink.enruta

import android.annotation.SuppressLint
import android.app.*
import android.bluetooth.BluetoothManager
import android.bluetooth.le.*
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import es.trenlink.pa.Fragments
import es.trenlink.pa.decodeTrainStatus

@SuppressLint("MissingPermission")
class TrenLinkService : Service() {
    private val pa by lazy { Announcements.get(this) }
    private val handler = Handler(Looper.getMainLooper())
    private var scanner: BluetoothLeScanner? = null
    private var scanStartedAt = 0L
    private val decoder = Fragments()
    private val callback = object : ScanCallback() {
        override fun onScanResult(type: Int, result: ScanResult) {
            val packet = result.scanRecord?.getManufacturerSpecificData(65535) ?: return
            if (!pa.listening) return
            if (packet.size >= 4 && packet[0] == 84.toByte() && packet[1] == 76.toByte() && packet[2] == 2.toByte()) {
                pa.markPacketDetected()
            }
            decodeTrainStatus(packet)?.let(pa::receiveStatus)
            decoder.accept(packet)?.let(pa::receive)
        }
        override fun onBatchScanResults(results: MutableList<ScanResult>) {
            for (result in results) onScanResult(ScanSettings.CALLBACK_TYPE_ALL_MATCHES, result)
        }
        override fun onScanFailed(code: Int) {
            scanner = null
            pa.status = "Reconectando ($code)"
        }
    }
    private val monitor = object : Runnable {
        override fun run() {
            if (!pa.listening) return
            try {
                val current = getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeScanner
                val needsRefresh = scanner != null && (SystemClock.elapsedRealtime() - scanStartedAt) > 20 * 60_000L
                if (current == null) {
                    scanner = null
                    pa.status = "Activa los dispositivos cercanos"
                } else if (scanner == null || needsRefresh) {
                    if (needsRefresh) runCatching { scanner?.stopScan(callback) }
                    val filter = ScanFilter.Builder().setManufacturerData(65535, byteArrayOf(84,76,2)).build()
                    val settings = ScanSettings.Builder()
                        .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                        .setCallbackType(ScanSettings.CALLBACK_TYPE_ALL_MATCHES)
                        .setMatchMode(ScanSettings.MATCH_MODE_AGGRESSIVE)
                        .setNumOfMatches(ScanSettings.MATCH_NUM_MAX_ADVERTISEMENT)
                        .build()
                    current.startScan(listOf(filter), settings, callback)
                    scanner = current
                    scanStartedAt = SystemClock.elapsedRealtime()
                    pa.status = null
                }
            } catch (_: SecurityException) {
                stopSelf()
                return
            } catch (_: IllegalStateException) {
                scanner = null
            }
            handler.postDelayed(this, 10000)
        }
    }
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val channel = "trenlink_listener"
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(channel, "Recepción TrenLink", NotificationManager.IMPORTANCE_LOW))
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        startForeground(604, Notification.Builder(this, channel).setSmallIcon(R.drawable.ic_live_broadcast).setColor(0xff08783f.toInt())
            .setContentTitle("Madrid → Granada").setContentText("Recepción de avisos activa")
            .setOngoing(true).setContentIntent(open).build())
        if (!pa.listening || scanner == null) {
            pa.listening = true
            handler.removeCallbacks(monitor)
            monitor.run()
        }
        return START_STICKY
    }
    override fun onDestroy() {
        handler.removeCallbacks(monitor)
        pa.listening = false
        runCatching { scanner?.stopScan(callback) }
        pa.status = "Escucha pausada"
        super.onDestroy()
    }
}
