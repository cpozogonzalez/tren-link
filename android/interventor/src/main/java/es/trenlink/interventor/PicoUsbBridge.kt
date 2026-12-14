package es.trenlink.interventor

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream

enum class PicoConnectionState {
    DISCONNECTED,
    NEEDS_PERMISSION,
    READY,
    ERROR,
}

data class PicoStatus(
    val state: PicoConnectionState = PicoConnectionState.DISCONNECTED,
    val label: String = "Sonda Pico 2 W no conectada",
    val deviceName: String? = null,
)

/**
 * Direct USB-OTG CDC-ACM transport to the Raspberry Pi Pico 2 W running `megafonia/pico/main.py`.
 *
 * Uses the exact same serial protocol as `megafonia/server.py`:
 * - Handshake: `TL?\n` -> `TL2`
 * - Broadcast: `PA <hex>\n` (sent in 48-byte chunks spaced 15 ms apart) -> `OK`
 * - Clear: `STOP\n` -> `OK`
 */
class PicoUsbBridge(private val context: Context) {

    companion object {
        private const val PICO_VID = 0x2E8A
        private const val PICO_PID = 0x0005
        private const val ACTION_USB_PERMISSION = "es.trenlink.interventor.USB_PERMISSION"

        // USB CDC-ACM control request constants
        private const val REQ_TYPE_HOST_TO_INTERFACE = 0x21
        private const val CDC_SET_LINE_CODING = 0x20
        private const val CDC_SET_CONTROL_LINE_STATE = 0x22
        private const val CHUNK_SIZE = 48
        private const val CHUNK_DELAY_MS = 10L
        private const val IO_TIMEOUT_MS = 2000
        private const val MAX_SEND_ATTEMPTS = 3
        private const val RETRY_DELAY_MS = 150L
    }

    private val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
    private val ioMutex = Mutex()
    private val _status = MutableStateFlow(PicoStatus())
    val status: StateFlow<PicoStatus> = _status.asStateFlow()

    private var registered = false

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            when (intent?.action) {
                ACTION_USB_PERMISSION,
                UsbManager.ACTION_USB_DEVICE_ATTACHED,
                UsbManager.ACTION_USB_DEVICE_DETACHED,
                -> {
                    refreshDeviceState()
                }
            }
        }
    }

    fun startMonitoring() {
        if (!registered) {
            val filter = IntentFilter().apply {
                addAction(ACTION_USB_PERMISSION)
                addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
                addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(usbReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                context.registerReceiver(usbReceiver, filter)
            }
            registered = true
        }
        refreshDeviceState()
    }

    fun stopMonitoring() {
        if (registered) {
            runCatching { context.unregisterReceiver(usbReceiver) }
            registered = false
        }
    }

    fun refreshDeviceState(): PicoStatus {
        val device = findCandidateDevice()
        val next = when {
            device == null -> PicoStatus(
                state = PicoConnectionState.DISCONNECTED,
                label = "Conecta la Pico 2 W por USB-C / OTG",
            )
            !usbManager.hasPermission(device) -> PicoStatus(
                state = PicoConnectionState.NEEDS_PERMISSION,
                label = "Pulsa para autorizar acceso USB a la Pico 2 W",
                deviceName = device.displayLabel(),
            )
            else -> PicoStatus(
                state = PicoConnectionState.READY,
                label = "Pico 2 W lista por USB (${device.displayLabel()})",
                deviceName = device.displayLabel(),
            )
        }
        _status.value = next
        return next
    }

    fun requestPermission(): Boolean {
        val device = findCandidateDevice() ?: run {
            refreshDeviceState()
            return false
        }
        if (usbManager.hasPermission(device)) {
            refreshDeviceState()
            return true
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val intent = Intent(ACTION_USB_PERMISSION).setPackage(context.packageName)
        val pendingIntent = PendingIntent.getBroadcast(context, 0, intent, flags)
        usbManager.requestPermission(device, pendingIntent)
        return false
    }

    suspend fun verifyHandshake(): Result<Boolean> = ioMutex.withLock {
        withContext(Dispatchers.IO) {
            withCdcSession { session ->
                val ok = session.handshake()
                if (ok) {
                    _status.value = PicoStatus(
                        state = PicoConnectionState.READY,
                        label = "Sonda TrenLink verificada (TL2)",
                        deviceName = session.deviceLabel,
                    )
                } else {
                    _status.value = PicoStatus(
                        state = PicoConnectionState.ERROR,
                        label = "Dispositivo USB conectado, pero no responde TL2",
                        deviceName = session.deviceLabel,
                    )
                }
                ok
            }
        }
    }

    suspend fun publish(payload: ByteArray): Result<Boolean> = ioMutex.withLock {
        withContext(Dispatchers.IO) {
            var lastFailure: Result<Boolean>? = null
            for (attempt in 1..MAX_SEND_ATTEMPTS) {
                val res = withCdcSession { session ->
                    if (!session.handshake()) {
                        throw IllegalStateException("La sonda Pico 2 W no respondió al saludo TL?.")
                    }
                    val command = ("PA " + PaPacketEncoder.toHex(payload)).toByteArray(Charsets.US_ASCII)
                    session.writeChunked(command)
                    session.writeRaw(byteArrayOf('\n'.code.toByte()))
                    val reply = session.readLine(timeoutMs = 2500)
                    if (reply == "OK") {
                        _status.value = PicoStatus(
                            state = PicoConnectionState.READY,
                            label = "Sonda TrenLink emitiendo por BLE (120 s)",
                            deviceName = session.deviceLabel,
                        )
                        true
                    } else {
                        throw IllegalStateException("Respuesta inesperada de la sonda: ${reply ?: "sin respuesta"}")
                    }
                }
                if (res.isSuccess) return@withContext res
                lastFailure = res
                if (attempt < MAX_SEND_ATTEMPTS) delay(RETRY_DELAY_MS)
            }
            lastFailure ?: Result.failure(IllegalStateException("No se pudo enviar el aviso a la sonda."))
        }
    }

    suspend fun stopBroadcast(): Result<Boolean> = ioMutex.withLock {
        withContext(Dispatchers.IO) {
            var lastFailure: Result<Boolean>? = null
            for (attempt in 1..MAX_SEND_ATTEMPTS) {
                val res = withCdcSession { session ->
                    if (!session.handshake()) {
                        throw IllegalStateException("La sonda Pico 2 W no respondió al saludo TL?.")
                    }
                    session.writeRaw("STOP\n".toByteArray(Charsets.US_ASCII))
                    val reply = session.readLine(timeoutMs = 2000)
                    if (reply == "OK") {
                        _status.value = PicoStatus(
                            state = PicoConnectionState.READY,
                            label = "Emisión detenida · Pico 2 W lista",
                            deviceName = session.deviceLabel,
                        )
                        true
                    } else {
                        throw IllegalStateException("No se pudo confirmar STOP: ${reply ?: "sin respuesta"}")
                    }
                }
                if (res.isSuccess) return@withContext res
                lastFailure = res
                if (attempt < MAX_SEND_ATTEMPTS) delay(RETRY_DELAY_MS)
            }
            lastFailure ?: Result.failure(IllegalStateException("No se pudo detener la emisión en la sonda."))
        }
    }

    suspend fun publishStatus(frame: ByteArray, summary: String): Result<Boolean> = ioMutex.withLock {
        withContext(Dispatchers.IO) {
            var lastFailure: Result<Boolean>? = null
            for (attempt in 1..MAX_SEND_ATTEMPTS) {
                val res = withCdcSession { session ->
                    if (!session.handshake()) {
                        throw IllegalStateException("La sonda Pico 2 W no respondió al saludo TL?.")
                    }
                    val command = ("TS " + PaPacketEncoder.toHex(frame) + "\n").toByteArray(Charsets.US_ASCII)
                    session.writeRaw(command)
                    val reply = session.readLine(timeoutMs = 2000)
                    if (reply == "OK") {
                        _status.value = PicoStatus(
                            state = PicoConnectionState.READY,
                            label = "Estado BLE emitido · $summary",
                            deviceName = session.deviceLabel,
                        )
                        true
                    } else {
                        throw IllegalStateException("Respuesta inesperada al emitir estado: ${reply ?: "sin respuesta"}")
                    }
                }
                if (res.isSuccess) return@withContext res
                lastFailure = res
                if (attempt < MAX_SEND_ATTEMPTS) delay(RETRY_DELAY_MS)
            }
            lastFailure ?: Result.failure(IllegalStateException("No se pudo emitir el estado del tren en la sonda."))
        }
    }

    suspend fun stopStatus(): Result<Boolean> = ioMutex.withLock {
        withContext(Dispatchers.IO) {
            var lastFailure: Result<Boolean>? = null
            for (attempt in 1..MAX_SEND_ATTEMPTS) {
                val res = withCdcSession { session ->
                    if (!session.handshake()) {
                        throw IllegalStateException("La sonda Pico 2 W no respondió al saludo TL?.")
                    }
                    session.writeRaw("TSSTOP\n".toByteArray(Charsets.US_ASCII))
                    val reply = session.readLine(timeoutMs = 2000)
                    if (reply == "OK") {
                        _status.value = PicoStatus(
                            state = PicoConnectionState.READY,
                            label = "Estado del tren detenido · Pico 2 W lista",
                            deviceName = session.deviceLabel,
                        )
                        true
                    } else {
                        throw IllegalStateException("No se pudo confirmar TSSTOP: ${reply ?: "sin respuesta"}")
                    }
                }
                if (res.isSuccess) return@withContext res
                lastFailure = res
                if (attempt < MAX_SEND_ATTEMPTS) delay(RETRY_DELAY_MS)
            }
            lastFailure ?: Result.failure(IllegalStateException("No se pudo detener el estado del tren."))
        }
    }

    private fun findCandidateDevice(): UsbDevice? {
        val devices = usbManager.deviceList.values
        // 1. Exact match for Raspberry Pi Pico 2 W MicroPython USB CDC (2e8a:0005)
        devices.firstOrNull { it.vendorId == PICO_VID && it.productId == PICO_PID }?.let { return it }
        // 2. Any Raspberry Pi Pico VID with CDC data interface
        devices.firstOrNull { it.vendorId == PICO_VID && findCdcInterfaces(it) != null }?.let { return it }
        // 3. Any generic CDC-ACM serial device
        return devices.firstOrNull { findCdcInterfaces(it) != null }
    }

    private suspend fun <T> withCdcSession(block: suspend (CdcSession) -> T): Result<T> {
        val device = findCandidateDevice() ?: run {
            refreshDeviceState()
            return Result.failure(IllegalStateException("Conecta la sonda Pico 2 W por cable USB-C / OTG."))
        }
        if (!usbManager.hasPermission(device)) {
            requestPermission()
            refreshDeviceState()
            return Result.failure(IllegalStateException("Concede permiso USB a la Pico 2 W y vuelve a intentarlo."))
        }

        val interfaces = findCdcInterfaces(device)
            ?: return Result.failure(IllegalStateException("El dispositivo USB no expone un puerto serie CDC."))

        val connection = usbManager.openDevice(device)
            ?: return Result.failure(IllegalStateException("No se pudo abrir la conexión USB con la Pico 2 W."))

        val claimed = mutableListOf<UsbInterface>()
        return try {
            interfaces.controlInterface?.let {
                if (connection.claimInterface(it, true)) claimed += it
            }
            if (!connection.claimInterface(interfaces.dataInterface, true)) {
                return Result.failure(IllegalStateException("No se pudo reclamar la interfaz de datos USB."))
            }
            claimed += interfaces.dataInterface

            // Configure 115200 8N1 (little-endian 115200 = 0x0001C200)
            val lineCoding = byteArrayOf(
                0x00, 0xC2.toByte(), 0x01, 0x00,
                0x00, // 1 stop bit
                0x00, // no parity
                0x08, // 8 data bits
            )
            val controlIndex = interfaces.controlInterface?.id ?: 0
            connection.controlTransfer(
                REQ_TYPE_HOST_TO_INTERFACE,
                CDC_SET_LINE_CODING,
                0,
                controlIndex,
                lineCoding,
                lineCoding.size,
                IO_TIMEOUT_MS,
            )
            // Assert DTR (bit 0) and RTS (bit 1) so MicroPython USB CDC wakes up
            connection.controlTransfer(
                REQ_TYPE_HOST_TO_INTERFACE,
                CDC_SET_CONTROL_LINE_STATE,
                0x0003,
                controlIndex,
                null,
                0,
                IO_TIMEOUT_MS,
            )

            val session = CdcSession(
                connection = connection,
                inEndpoint = interfaces.inEndpoint,
                outEndpoint = interfaces.outEndpoint,
                deviceLabel = device.displayLabel(),
            )
            session.drainInput()
            Result.success(block(session))
        } catch (t: Throwable) {
            Result.failure(t)
        } finally {
            claimed.forEach { runCatching { connection.releaseInterface(it) } }
            runCatching { connection.close() }
        }
    }

    private data class CdcInterfaces(
        val controlInterface: UsbInterface?,
        val dataInterface: UsbInterface,
        val inEndpoint: UsbEndpoint,
        val outEndpoint: UsbEndpoint,
    )

    private fun findCdcInterfaces(device: UsbDevice): CdcInterfaces? {
        var control: UsbInterface? = null
        var data: UsbInterface? = null
        var epIn: UsbEndpoint? = null
        var epOut: UsbEndpoint? = null

        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_COMM && control == null) {
                control = intf
            }
            if (intf.interfaceClass == UsbConstants.USB_CLASS_CDC_DATA ||
                (intf.interfaceClass == UsbConstants.USB_CLASS_VENDOR_SPEC && data == null)
            ) {
                var candidateIn: UsbEndpoint? = null
                var candidateOut: UsbEndpoint? = null
                for (e in 0 until intf.endpointCount) {
                    val ep = intf.getEndpoint(e)
                    if (ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                        if (ep.direction == UsbConstants.USB_DIR_IN) candidateIn = ep
                        if (ep.direction == UsbConstants.USB_DIR_OUT) candidateOut = ep
                    }
                }
                if (candidateIn != null && candidateOut != null) {
                    data = intf
                    epIn = candidateIn
                    epOut = candidateOut
                    if (intf.interfaceClass == UsbConstants.USB_CLASS_CDC_DATA) break
                }
            }
        }
        return if (data != null && epIn != null && epOut != null) {
            CdcInterfaces(control, data, epIn, epOut)
        } else {
            null
        }
    }

    private class CdcSession(
        private val connection: android.hardware.usb.UsbDeviceConnection,
        private val inEndpoint: UsbEndpoint,
        private val outEndpoint: UsbEndpoint,
        val deviceLabel: String,
    ) {
        fun drainInput() {
            val buf = ByteArray(inEndpoint.maxPacketSize.coerceAtLeast(64))
            repeat(4) {
                val read = connection.bulkTransfer(inEndpoint, buf, buf.size, 40)
                if (read <= 0) return
            }
        }

        fun writeRaw(data: ByteArray) {
            var offset = 0
            while (offset < data.size) {
                val len = minOf(outEndpoint.maxPacketSize.coerceAtLeast(64), data.size - offset)
                val slice = if (offset == 0 && len == data.size) data else data.copyOfRange(offset, offset + len)
                val written = connection.bulkTransfer(outEndpoint, slice, slice.size, IO_TIMEOUT_MS)
                if (written <= 0) {
                    throw IllegalStateException("Error escribiendo en el puerto USB de la Pico 2 W.")
                }
                offset += written
            }
        }

        suspend fun writeChunked(data: ByteArray) {
            var offset = 0
            while (offset < data.size) {
                val end = minOf(offset + CHUNK_SIZE, data.size)
                writeRaw(data.copyOfRange(offset, end))
                offset = end
                delay(CHUNK_DELAY_MS)
            }
        }

        fun readLine(timeoutMs: Int = IO_TIMEOUT_MS): String? {
            val deadline = System.currentTimeMillis() + timeoutMs
            val line = ByteArrayOutputStream()
            val buf = ByteArray(inEndpoint.maxPacketSize.coerceAtLeast(64))
            while (System.currentTimeMillis() < deadline) {
                val remaining = (deadline - System.currentTimeMillis()).toInt().coerceAtLeast(50)
                val read = connection.bulkTransfer(inEndpoint, buf, buf.size, minOf(remaining, 250))
                if (read > 0) {
                    for (i in 0 until read) {
                        val b = buf[i]
                        if (b == '\n'.code.toByte()) {
                            return line.toString(Charsets.UTF_8.name()).trim()
                        }
                        if (b != '\r'.code.toByte()) {
                            line.write(b.toInt())
                        }
                    }
                }
            }
            val partial = line.toString(Charsets.UTF_8.name()).trim()
            return partial.ifEmpty { null }
        }

        fun handshake(): Boolean {
            writeRaw("\nTL?\n".toByteArray(Charsets.US_ASCII))
            repeat(3) {
                val line = readLine(900) ?: return@repeat
                if (line == "TL2") return true
            }
            // Retry once in case the first byte woke up the USB CDC buffer
            writeRaw("\nTL?\n".toByteArray(Charsets.US_ASCII))
            repeat(3) {
                val line = readLine(900) ?: return@repeat
                if (line == "TL2") return true
            }
            return false
        }
    }

    private fun UsbDevice.displayLabel(): String {
        val name = productName?.takeIf { it.isNotBlank() } ?: "USB"
        val vid = vendorId.toString(16).padStart(4, '0')
        val pid = productId.toString(16).padStart(4, '0')
        return "$name ($vid:$pid)"
    }
}
