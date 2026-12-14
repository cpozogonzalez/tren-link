package es.trenlink.interventor

import es.trenlink.pa.Fragments
import es.trenlink.pa.TrainState
import es.trenlink.pa.TrainStatus
import es.trenlink.pa.decodeNotice
import es.trenlink.pa.decodeTrainStatus
import es.trenlink.pa.encodeTrainStatus
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PaProtocolRoundtripTest {

    @Test
    fun encodeAndDecodeThroughSimulatedPico2WFrames() {
        val template = EditorialRules.translateTemplate("Próxima parada, Córdoba.")
        assertNotNull(template)

        val encoded = PaPacketEncoder.encode(template!!, timestampNanos = 123456789L)
        assertTrue("Expected Success, got $encoded", encoded is PaPacketEncoder.EncodeResult.Success)
        val payload = (encoded as PaPacketEncoder.EncodeResult.Success).payload

        // Simulate megafonia/pico/main.py framing:
        // body = b'\xff\xffTL\x02\x04' + payload[:4] + bytes((i, count)) + part
        // Android BLE scan strips the 2-byte manufacturer ID (0xFFFF), so Fragments.accept()
        // receives: TL\x02\x04 + crc(4) + index(1) + count(1) + part(<=14)
        val crc = payload.copyOfRange(0, 4)
        val body = payload.copyOfRange(4, payload.size)
        val count = (body.size + 13) / 14
        val assembler = Fragments()
        var decoded: Pair<Long, String>? = null

        for (i in 0 until count) {
            val part = body.copyOfRange(i * 14, minOf((i + 1) * 14, body.size))
            val frame = byteArrayOf('T'.code.toByte(), 'L'.code.toByte(), 2, 4) +
                crc +
                byteArrayOf(i.toByte(), count.toByte()) +
                part
            decoded = assembler.accept(frame)
        }

        assertNotNull("Fragments should reassemble complete payload", decoded)
        val map = decodeNotice(decoded!!.second)
        assertNotNull("decodeNotice should parse 6-language JSON", map)
        assertEquals(template, map)
    }

    @Test
    fun editorialRulesNormalizeAndTemplates() {
        assertEquals(
            "Transbordo en Córdoba, coche 5.",
            EditorialRules.normalize("transvío en Córdoba, vagón 5."),
        )

        val dep = EditorialRules.translateTemplate(
            "El tren con destino a Madrid Atocha saldrá por la vía 4 a las 11:30 por obras",
        )
        assertNotNull(dep)
        assertEquals(
            "O tren con destino a Madrid Atocha sairá pola vía 4 ás 11:30 por obras.",
            dep!!["gl"],
        )
        assertEquals(
            "Madrid Atocha 行きの列車は 4 番線から発車します（11:30）（工事のため）。",
            dep["ja"],
        )
    }

    @Test
    fun editorialChecksDetectNumberMismatchAndLength() {
        val badTexts = mapOf(
            "es" to "Retraso de 15 minutos en Córdoba.",
            "gl" to "Atraso de 20 minutos en Córdoba.",
            "ja" to "コルドバで15分の遅れです。",
        )
        val alerts = EditorialRules.checks("Retraso de 15 minutos en Córdoba.", badTexts)
        assertTrue(alerts.any { "cifras" in it })

        val tooLong = PaPacketEncoder.encode(
            PaPacketEncoder.REQUIRED_LANGUAGES.associateWith { "a".repeat(181) },
        )
        assertTrue(tooLong is PaPacketEncoder.EncodeResult.Error)
    }

    @Test
    fun llmPromptTemplatesAndTranslationParserHandleGemmaAndQwen() {
        assertEquals(PromptFamily.GEMMA, LocalLlmEngine.detectPromptFamily("gemma3-1b-it-int4.task"))
        assertEquals(PromptFamily.QWEN, LocalLlmEngine.detectPromptFamily("Qwen2.5-1.5B-Instruct_multi-prefill-seq_q8_ekv4096.task"))

        val gemmaPrompt = LocalLlmEngine.formatPrompt(PromptFamily.GEMMA, "Hola", "Sistema")
        assertTrue(gemmaPrompt.startsWith("<start_of_turn>user\n"))
        assertTrue(gemmaPrompt.endsWith("<end_of_turn>\n<start_of_turn>model\n"))

        val qwenPrompt = LocalLlmEngine.formatPrompt(PromptFamily.QWEN, "Hola", "Sistema")
        assertTrue(qwenPrompt.contains("<|im_start|>system\nSistema<|im_end|>"))
        assertTrue(qwenPrompt.endsWith("<|im_end|>\n<|im_start|>assistant\n"))

        val tagged = """
            gl: Atraso de 15 minutos en Granada.
            - **ja**: グラナダ行きは15分遅れています。<end_of_turn>
        """.trimIndent()
        val parsed = LocalLlmEngine.parseTranslations(tagged)
        assertEquals(2, parsed.size)
        assertEquals("Atraso de 15 minutos en Granada.", parsed["gl"])
        assertEquals("グラナダ行きは15分遅れています。", parsed["ja"])

        assertEquals(
            "Por obras en la vía, llegaremos a Granada con 15 minutos de retraso.",
            LocalLlmEngine.cleanSingleLineOutput("Aviso: «Por obras en la vía, llegaremos a Granada con 15 minutos de retraso.»<end_of_turn>"),
        )
    }

    @Test
    fun trainStatusEncodeDecodeAndCrcValidation() {
        val status = TrainStatus(
            seq = 42,
            state = TrainState.DETENIDO_INCIDENCIA,
            speedKmh = 0,
            delayMinutes = 15,
            flags = TrainStatus.FLAG_TUNNEL or TrainStatus.FLAG_TSR,
            nextStopIndex = 2,
        )
        val frame = encodeTrainStatus(status)
        assertEquals(15, frame.size)
        val decoded = decodeTrainStatus(frame)
        assertEquals(status, decoded)
        assertTrue(decoded!!.inTunnel)
        assertTrue(decoded.hasSpeedRestriction)
        assertTrue(!decoded.doorsOpen)

        val corrupted = frame.copyOf().also { it[7] = (it[7].toInt() xor 0xFF).toByte() }
        assertNull("Corrupted CRC must be rejected", decodeTrainStatus(corrupted))
    }

    @Test
    fun localBleBroadcasterFramesMatchPassengerDecoder() {
        val sample = mapOf(
            "es" to "Por obras en la vía, llegaremos a Granada con 15 minutos de retraso.",
            "gl" to "Por obras na vía, chegaremos a Granada con 15 minutos de atraso.",
            "ja" to "線路工事のため、グラナダへの到着は15分遅れる見込みです。",
        )
        val encoded = PaPacketEncoder.encode(sample, timestampNanos = 987654321L) as PaPacketEncoder.EncodeResult.Success
        val frames = LocalBleBroadcaster.buildPaFrames(encoded.payload)
        assertTrue(frames.isNotEmpty())
        assertTrue(frames.all { it.size in 11..24 })

        val assembler = Fragments()
        var decoded: Pair<Long, String>? = null
        for (frame in frames) {
            decoded = assembler.accept(frame)
        }
        assertNotNull("Passenger Fragments decoder must reassemble LocalBleBroadcaster frames", decoded)
        assertEquals(sample, decodeNotice(decoded!!.second))
    }
}
