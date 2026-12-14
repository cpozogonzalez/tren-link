package es.trenlink.enruta

import android.annotation.SuppressLint
import android.app.*
import android.bluetooth.BluetoothManager
import android.bluetooth.le.*
import android.content.Intent
import android.os.Handler
import android.os.Looper
import es.trenlink.pa.Fragments

@SuppressLint("MissingPermission")
class TrenLinkService : Service() {
    private val pa by lazy { Announcements.get(this) }
    private val handler = Handler(Looper.getMainLooper())
    private var scanner: BluetoothLeScanner? = null
    private val decoder = Fragments()
    private val callback = object : ScanCallback() {
        override fun onScanResult(type: Int, result: ScanResult) {
            val packet = result.scanRecord?.getManufacturerSpecificData(65535) ?: return
            if (pa.listening) decoder.accept(packet)?.let(pa::receive)
        }
        override fun onScanFailed(code: Int) {
            scanner = null
            pa.status = "Reconectando TrenLink ($code)"
        }
    }
    private val monitor = object : Runnable {
        override fun run() {
            if (!pa.listening) return
            try {
                val current = getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeScanner
                if (current == null) {
                    scanner = null
                    pa.status = "Activa los dispositivos cercanos"
                } else if (scanner == null) {
                    val filter = ScanFilter.Builder().setManufacturerData(65535, byteArrayOf(84,76,2,4)).build()
                    current.startScan(listOf(filter), ScanSettings.Builder()
                        .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), callback)
                    scanner = current
                    pa.status = "Escuchando TrenLink"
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
        startForeground(604, Notification.Builder(this, channel).setSmallIcon(R.drawable.ic_train_front)
            .setContentTitle("TrenLink · Madrid → Granada").setContentText("Escucha de megafonía activa")
            .setOngoing(true).setContentIntent(open).build())
        if (!pa.listening) {
            pa.listening = true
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
