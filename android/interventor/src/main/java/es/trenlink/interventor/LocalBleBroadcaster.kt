package es.trenlink.interventor

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertisingSet
import android.bluetooth.le.AdvertisingSetCallback
import android.bluetooth.le.AdvertisingSetParameters
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

data class LocalBleStatus(
    val active: Boolean = false,
    val label: String = "Bluetooth del móvil listo (sin Pico 2 W)",
)

/**
 * Direct phone-to-phone BLE broadcaster that emulates the Raspberry Pi Pico 2 W (`megafonia/pico/main.py`)
 * using Android's `BluetoothLeAdvertiser.startAdvertisingSet` in legacy non-connectable mode.
 *
 * Emits byte-for-byte identical Manufacturer Specific Data (`0xFFFF`):
 * - `TL\x02\x04` + CRC32(4) + index(1) + count(1) + chunk(<=14)  (PA v2 fragments)
 * - `TL\x02\x05` + TrainStatus(11)                                (Train Status v2 single-frame)
 */
class LocalBleBroadcaster(private val context: Context) {

    companion object {
        private const val TAG = "TrenLinkLocalBLE"
        private const val MANUFACTURER_ID = 0xFFFF
        private const val FRAME_DWELL_MS = 140L
        private const val STATUS_DWELL_MS = 180L
        private const val PASS_JITTER_MS = 35L
        private const val PA_BROADCAST_MS = 120_000L
        private const val STATUS_BROADCAST_MS = 600_000L
        private const val STATUS_EVERY_N_PA_FRAMES = 4

        internal fun buildPaFrames(payload: ByteArray): List<ByteArray> {
            if (payload.size <= 4 || payload.size > 1754) return emptyList()
            val crc = payload.copyOfRange(0, 4)
            val bodySize = payload.size - 4
            val count = (bodySize + 13) / 14
            if (count !in 1..125) return emptyList()
            return List(count) { i ->
                val start = 4 + i * 14
                val end = minOf(start + 14, payload.size)
                val partLen = end - start
                ByteArray(10 + partLen).apply {
                    this[0] = 84 // 'T'
                    this[1] = 76 // 'L'
                    this[2] = 2
                    this[3] = 4
                    System.arraycopy(crc, 0, this, 4, 4)
                    this[8] = i.toByte()
                    this[9] = count.toByte()
                    System.arraycopy(payload, start, this, 10, partLen)
                }
            }
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val _status = MutableStateFlow(LocalBleStatus())
    val status: StateFlow<LocalBleStatus> = _status.asStateFlow()

    @Volatile
    private var paFrames: List<ByteArray> = emptyList()

    @Volatile
    private var paDeadlineMs: Long = 0L

    @Volatile
    private var statusFrame: ByteArray? = null

    @Volatile
    private var statusDeadlineMs: Long = 0L

    @Volatile
    private var statusSummary: String = ""

    private var broadcastJob: Job? = null
    private var currentSet: AdvertisingSet? = null
    private var currentCallback: AdvertisingSetCallback? = null
    private var currentAdvertiser: BluetoothLeAdvertiser? = null

    fun hasAdvertisePermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_ADVERTISE) == PackageManager.PERMISSION_GRANTED
    }

    fun isBluetoothReady(): Boolean {
        val adapter = context.getSystemService(BluetoothManager::class.java)?.adapter
        return adapter != null && adapter.isEnabled && adapter.bluetoothLeAdvertiser != null
    }

    fun publishPa(payload: ByteArray): Result<Int> {
        val frames = buildPaFrames(payload)
        if (frames.isEmpty()) {
            return Result.failure(IllegalArgumentException("Paquete de megafonía inválido."))
        }
        val check = verifyRadioReady()
        if (check.isFailure) return Result.failure(check.exceptionOrNull()!!)

        paFrames = frames
        paDeadlineMs = SystemClock.elapsedRealtime() + PA_BROADCAST_MS
        ensureLoopRunning()
        _status.value = LocalBleStatus(
            active = true,
            label = "Emitiendo desde el móvil (${frames.size} tramas · 120 s)",
        )
        return Result.success(frames.size)
    }

    fun stopPa(): Result<Boolean> {
        paFrames = emptyList()
        paDeadlineMs = 0L
        if (statusFrame == null) {
            stopRadio()
            _status.value = LocalBleStatus(active = false, label = "Emisión detenida · Bluetooth del móvil listo")
        } else {
            _status.value = LocalBleStatus(active = true, label = "Estado BLE desde el móvil · $statusSummary")
        }
        return Result.success(true)
    }

    fun publishStatus(frame: ByteArray, summary: String): Result<Boolean> {
        if (frame.size !in 10..24 || !frame.copyOfRange(0, 4).contentEquals(byteArrayOf(84, 76, 2, 5))) {
            return Result.failure(IllegalArgumentException("Trama de estado inválida."))
        }
        val check = verifyRadioReady()
        if (check.isFailure) return Result.failure(check.exceptionOrNull()!!)

        statusFrame = frame.copyOf()
        statusSummary = summary
        statusDeadlineMs = SystemClock.elapsedRealtime() + STATUS_BROADCAST_MS
        ensureLoopRunning()
        _status.value = LocalBleStatus(
            active = true,
            label = "Estado BLE desde el móvil · $summary",
        )
        return Result.success(true)
    }

    fun stopStatus(): Result<Boolean> {
        statusFrame = null
        statusSummary = ""
        statusDeadlineMs = 0L
        if (paFrames.isEmpty()) {
            stopRadio()
            _status.value = LocalBleStatus(active = false, label = "Estado detenido · Bluetooth del móvil listo")
        } else {
            _status.value = LocalBleStatus(
                active = true,
                label = "Emitiendo desde el móvil (${paFrames.size} tramas)",
            )
        }
        return Result.success(true)
    }

    fun stopAll() {
        paFrames = emptyList()
        paDeadlineMs = 0L
        statusFrame = null
        statusDeadlineMs = 0L
        stopRadio()
        _status.value = LocalBleStatus(active = false, label = "Bluetooth del móvil listo (sin Pico 2 W)")
    }

    fun release() {
        stopAll()
        scope.cancel()
    }

    private fun verifyRadioReady(): Result<Unit> {
        if (!hasAdvertisePermission()) {
            return Result.failure(IllegalStateException("Concede permiso de Bluetooth (dispositivos cercanos) para emitir sin Pico."))
        }
        val adapter = context.getSystemService(BluetoothManager::class.java)?.adapter
            ?: return Result.failure(IllegalStateException("Este dispositivo no tiene radio Bluetooth."))
        if (!adapter.isEnabled) {
            return Result.failure(IllegalStateException("Activa el Bluetooth del móvil para emitir sin Pico 2 W."))
        }
        if (adapter.bluetoothLeAdvertiser == null) {
            return Result.failure(IllegalStateException("Este móvil no soporta emisión BLE (BluetoothLeAdvertiser)."))
        }
        return Result.success(Unit)
    }

    @SuppressLint("MissingPermission")
    private fun ensureLoopRunning() {
        if (broadcastJob?.isActive == true) return
        broadcastJob = scope.launch {
            var position = 0
            var passNum = 0
            var txCounter = 0
            var lastPayloadSent: ByteArray? = null

            try {
                while (isActive) {
                    val now = SystemClock.elapsedRealtime()
                    if (paFrames.isNotEmpty() && now >= paDeadlineMs) {
                        paFrames = emptyList()
                    }
                    if (statusFrame != null && now >= statusDeadlineMs) {
                        statusFrame = null
                    }

                    val activePa = paFrames
                    val activeStatus = statusFrame
                    if (activePa.isEmpty() && activeStatus == null) {
                        stopRadioInternal()
                        _status.value = LocalBleStatus(active = false, label = "Bluetooth del móvil listo (sin Pico 2 W)")
                        break
                    }

                    val sendStatusNow = (activeStatus != null) && (
                        activePa.isEmpty() || (txCounter % (STATUS_EVERY_N_PA_FRAMES + 1) == 0)
                    )
                    txCounter++

                    val frameToSend: ByteArray
                    val dwellMs: Long
                    if (sendStatusNow && activeStatus != null) {
                        frameToSend = activeStatus
                        dwellMs = if (activePa.isEmpty()) 400L else STATUS_DWELL_MS
                    } else {
                        val count = activePa.size
                        if (position >= count) position = 0
                        val idx = if ((passNum and 1) == 0) position else (count - 1 - position)
                        frameToSend = activePa[idx]
                        position++
                        if (position >= count) {
                            position = 0
                            passNum++
                            dwellMs = FRAME_DWELL_MS + PASS_JITTER_MS
                        } else {
                            dwellMs = FRAME_DWELL_MS
                        }
                    }

                    if (lastPayloadSent == null || !lastPayloadSent.contentEquals(frameToSend) || currentSet == null) {
                        updateAdvertisingFrame(frameToSend)
                        lastPayloadSent = frameToSend
                    }
                    delay(dwellMs)
                }
            } finally {
                stopRadioInternal()
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun updateAdvertisingFrame(manufacturerPayload: ByteArray) {
        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .addManufacturerData(MANUFACTURER_ID, manufacturerPayload)
            .build()

        val activeSet = currentSet
        if (activeSet != null) {
            runCatching { activeSet.setAdvertisingData(data) }
                .onFailure { err ->
                    Log.w(TAG, "setAdvertisingData failed, restarting set: ${err.message}")
                    stopRadioInternal()
                }
            if (currentSet != null) return
        }

        val advertiser = context.getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeAdvertiser ?: return
        val params = AdvertisingSetParameters.Builder()
            .setLegacyMode(true)
            .setConnectable(false)
            .setScannable(false)
            .setInterval(AdvertisingSetParameters.INTERVAL_MIN)
            .setTxPowerLevel(AdvertisingSetParameters.TX_POWER_HIGH)
            .build()

        val cb = object : AdvertisingSetCallback() {
            override fun onAdvertisingSetStarted(advertisingSet: AdvertisingSet?, txPower: Int, status: Int) {
                if (status == ADVERTISE_SUCCESS && advertisingSet != null) {
                    currentSet = advertisingSet
                } else {
                    Log.w(TAG, "onAdvertisingSetStarted failed with status=$status")
                    currentSet = null
                }
            }

            override fun onAdvertisingSetStopped(advertisingSet: AdvertisingSet?) {
                if (currentSet == advertisingSet) {
                    currentSet = null
                }
            }
        }
        currentAdvertiser = advertiser
        currentCallback = cb
        runCatching {
            advertiser.startAdvertisingSet(params, data, null, null, null, cb)
        }.onFailure { err ->
            Log.w(TAG, "startAdvertisingSet failed: ${err.message}")
            currentCallback = null
        }
    }

    private fun stopRadio() {
        broadcastJob?.cancel()
        broadcastJob = null
        stopRadioInternal()
    }

    @SuppressLint("MissingPermission")
    private fun stopRadioInternal() {
        val adv = currentAdvertiser
        val cb = currentCallback
        currentSet = null
        currentCallback = null
        currentAdvertiser = null
        if (adv != null && cb != null) {
            runCatching { adv.stopAdvertisingSet(cb) }
        }
    }
}
