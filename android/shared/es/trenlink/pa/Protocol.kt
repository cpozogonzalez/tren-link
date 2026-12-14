package es.trenlink.pa

import java.util.zip.CRC32
import java.util.zip.InflaterInputStream
import org.json.JSONObject

val languageCodes = listOf("es","gl","ja")
val languageNames = listOf("Español","Galego","日本語")
val titles = listOf("Megafonía","Megafonía","車内放送")

fun decodeNotice(payload:String):Map<String,String>? {
    if(!payload.startsWith("{")) return mapOf("es" to payload)
    return runCatching {
        val json=JSONObject(payload)
        val es = json.getString("es").also { require(it.isNotBlank()) }
        buildMap {
            for (code in languageCodes) {
                val value = json.optString(code, "").trim()
                put(code, if (value.isNotEmpty()) value else es)
            }
        }
    }.getOrNull()
}

class Fragments {
    private val buffers = LinkedHashMap<Long, Array<ByteArray?>>()
    fun accept(frame: ByteArray): Pair<Long,String>? {
        if (frame.size !in 11..24 || !frame.copyOfRange(0,4).contentEquals(byteArrayOf(84,76,2,4))) return null
        val id = (4..7).fold(0L){n,i -> n*256 + (frame[i].toInt() and 255)}
        val index = frame[8].toInt() and 0xFF
        val count = frame[9].toInt() and 0xFF
        if (count !in 1..125 || index !in 0 until count) return null
        val parts = buffers.getOrPut(id){arrayOfNulls(count)}
        if (buffers.size>8) buffers.remove(buffers.keys.first())
        if (parts.size!=count) return null
        parts[index]=frame.copyOfRange(10,frame.size)
        if (parts.any{it==null}) return null
        buffers.remove(id)
        val data=parts.filterNotNull().reduce{a,b->a+b}
        if (CRC32().apply{update(data)}.value!=id) return null
        val content = if(data.take(3)==listOf<Byte>(84,76,54)){
            runCatching {
                InflaterInputStream(data.inputStream(3,data.size-3)).use { stream ->
                    val bytes=ByteArray(8192)
                    var size=0
                    while(size<bytes.size){
                        val read=stream.read(bytes,size,bytes.size-size)
                        if(read<0)break
                        size+=read
                    }
                    require(size<bytes.size)
                    String(bytes,0,size,Charsets.UTF_8)
                }
            }.getOrNull() ?: return null
        }else data.toString(Charsets.UTF_8)
        return id to content
    }
}

enum class TrainState(val code: Int, val label: String, val defaultSpeedKmh: Int) {
    EN_MARCHA(0, "En marcha", 250),
    PARADO(1, "Parado", 0),
    DETENIDO_INCIDENCIA(2, "Detenido por incidencia", 0),
    LLEGANDO(3, "Llegando a estación", 60),
    EN_ESTACION(4, "En estación", 0),
    RETRASADO(5, "Circulando con retraso", 180);

    companion object {
        fun fromCode(code: Int): TrainState = entries.firstOrNull { it.code == code } ?: EN_MARCHA
    }
}

data class TrainStatus(
    val seq: Int,
    val state: TrainState,
    val speedKmh: Int,
    val delayMinutes: Int = 0,
    val flags: Int = 0,
    val nextStopIndex: Int = 255,
) {
    val hasSpeedRestriction: Boolean get() = (flags and FLAG_TSR) != 0
    val inTunnel: Boolean get() = (flags and FLAG_TUNNEL) != 0
    val doorsOpen: Boolean get() = (flags and FLAG_DOORS_OPEN) != 0

    companion object {
        const val FLAG_TSR = 1 shl 0
        const val FLAG_TUNNEL = 1 shl 1
        const val FLAG_DOORS_OPEN = 1 shl 2
    }
}

private fun crc16Ccitt(data: ByteArray, length: Int): Int {
    var crc = 0xFFFF
    for (i in 0 until length) {
        crc = crc xor ((data[i].toInt() and 0xFF) shl 8)
        repeat(8) {
            crc = if ((crc and 0x8000) != 0) ((crc shl 1) xor 0x1021) and 0xFFFF else (crc shl 1) and 0xFFFF
        }
    }
    return crc
}

fun encodeTrainStatus(status: TrainStatus): ByteArray {
    val frame = ByteArray(15)
    frame[0] = 84 // 'T'
    frame[1] = 76 // 'L'
    frame[2] = 2  // v2
    frame[3] = 5  // type 0x05 = Train Status
    val seq = status.seq and 0xFFFF
    frame[4] = ((seq ushr 8) and 0xFF).toByte()
    frame[5] = (seq and 0xFF).toByte()
    frame[6] = (status.state.code and 0xFF).toByte()
    val speed = status.speedKmh.coerceIn(0, 500)
    frame[7] = ((speed ushr 8) and 0xFF).toByte()
    frame[8] = (speed and 0xFF).toByte()
    val delay = status.delayMinutes.coerceIn(0, 999)
    frame[9] = ((delay ushr 8) and 0xFF).toByte()
    frame[10] = (delay and 0xFF).toByte()
    frame[11] = (status.flags and 0xFF).toByte()
    frame[12] = (status.nextStopIndex and 0xFF).toByte()
    val crc = crc16Ccitt(frame, 13)
    frame[13] = ((crc ushr 8) and 0xFF).toByte()
    frame[14] = (crc and 0xFF).toByte()
    return frame
}

fun decodeTrainStatus(frame: ByteArray): TrainStatus? {
    if (frame.size != 15 || !frame.copyOfRange(0, 4).contentEquals(byteArrayOf(84, 76, 2, 5))) return null
    val expectedCrc = ((frame[13].toInt() and 0xFF) shl 8) or (frame[14].toInt() and 0xFF)
    if (crc16Ccitt(frame, 13) != expectedCrc) return null
    val seq = ((frame[4].toInt() and 0xFF) shl 8) or (frame[5].toInt() and 0xFF)
    val state = TrainState.fromCode(frame[6].toInt() and 0xFF)
    val speed = ((frame[7].toInt() and 0xFF) shl 8) or (frame[8].toInt() and 0xFF)
    val delay = ((frame[9].toInt() and 0xFF) shl 8) or (frame[10].toInt() and 0xFF)
    val flags = frame[11].toInt() and 0xFF
    val nextStopIndex = frame[12].toInt() and 0xFF
    return TrainStatus(
        seq = seq,
        state = state,
        speedKmh = speed,
        delayMinutes = delay,
        flags = flags,
        nextStopIndex = nextStopIndex,
    )
}
