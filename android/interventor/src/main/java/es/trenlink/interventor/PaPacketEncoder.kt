package es.trenlink.interventor

import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.util.zip.CRC32
import java.util.zip.Deflater

/**
 * Encodes multilingual PA announcements into the exact binary format expected by
 * `megafonia/pico/main.py` (USB CDC `PA <hex>`) and decoded by `es.trenlink.pa.Fragments`
 * in the passenger apps (`enruta` and `cercanias`).
 */
object PaPacketEncoder {
    val REQUIRED_LANGUAGES = listOf("es", "gl", "ja")
    const val MAX_CHARS_PER_LANGUAGE = 180
    private const val MAX_ES_BYTES = 448
    private const val MAX_LANG_BYTES = 900
    private const val MAX_RAW_BYTES = 1750
    private val MAGIC_TL6 = byteArrayOf('T'.code.toByte(), 'L'.code.toByte(), '6'.code.toByte())

    sealed interface EncodeResult {
        data class Success(
            val payload: ByteArray,
            val rawSize: Int,
            val frameCount: Int,
        ) : EncodeResult

        data class Error(val message: String) : EncodeResult
    }

    fun encode(
        texts: Map<String, String>,
        timestampNanos: Long = System.nanoTime(),
    ): EncodeResult {
        val esText = texts["es"]?.trim().orEmpty()
        val esBytes = esText.toByteArray(Charsets.UTF_8).size
        if (esBytes !in 1..MAX_ES_BYTES) {
            return EncodeResult.Error("El aviso en español debe ocupar entre 1 y $MAX_ES_BYTES bytes.")
        }

        if (texts.keys != REQUIRED_LANGUAGES.toSet()) {
            return EncodeResult.Error("Revisa las seis versiones antes de enviar.")
        }

        val cleaned = LinkedHashMap<String, String>(REQUIRED_LANGUAGES.size)
        for (lang in REQUIRED_LANGUAGES) {
            val value = texts[lang]?.trim().orEmpty()
            if (value.isEmpty() || value.toByteArray(Charsets.UTF_8).size > MAX_LANG_BYTES) {
                return EncodeResult.Error("Comprueba que todos los idiomas tengan un aviso breve.")
            }
            if (value.codePointCount(0, value.length) > MAX_CHARS_PER_LANGUAGE) {
                return EncodeResult.Error("Ajusta cada idioma a $MAX_CHARS_PER_LANGUAGE caracteres antes de emitir.")
            }
            cleaned[lang] = value
        }

        val json = JSONObject()
        for ((lang, value) in cleaned) {
            json.put(lang, value)
        }
        json.put("_id", timestampNanos)

        val compressed = zlibCompress(json.toString().toByteArray(Charsets.UTF_8))
        val raw = ByteArray(MAGIC_TL6.size + compressed.size)
        System.arraycopy(MAGIC_TL6, 0, raw, 0, MAGIC_TL6.size)
        System.arraycopy(compressed, 0, raw, MAGIC_TL6.size, compressed.size)

        if (raw.size > MAX_RAW_BYTES) {
            return EncodeResult.Error("Acorta el aviso para que quepa en la sonda (${raw.size}/$MAX_RAW_BYTES B).")
        }

        val crc = CRC32().apply { update(raw) }.value
        val payload = ByteArray(4 + raw.size)
        payload[0] = ((crc ushr 24) and 0xFF).toByte()
        payload[1] = ((crc ushr 16) and 0xFF).toByte()
        payload[2] = ((crc ushr 8) and 0xFF).toByte()
        payload[3] = (crc and 0xFF).toByte()
        System.arraycopy(raw, 0, payload, 4, raw.size)

        val frameCount = (raw.size + 13) / 14
        return EncodeResult.Success(payload = payload, rawSize = raw.size, frameCount = frameCount)
    }

    fun toHex(bytes: ByteArray): String {
        val hexChars = "0123456789abcdef"
        val out = CharArray(bytes.size * 2)
        for (i in bytes.indices) {
            val v = bytes[i].toInt() and 0xFF
            out[i * 2] = hexChars[v ushr 4]
            out[i * 2 + 1] = hexChars[v and 0x0F]
        }
        return String(out)
    }

    private fun zlibCompress(input: ByteArray): ByteArray {
        val deflater = Deflater(Deflater.BEST_COMPRESSION)
        deflater.setInput(input)
        deflater.finish()
        val output = ByteArrayOutputStream(input.size)
        val buffer = ByteArray(1024)
        while (!deflater.finished()) {
            val count = deflater.deflate(buffer)
            if (count > 0) output.write(buffer, 0, count)
        }
        deflater.end()
        return output.toByteArray()
    }
}
