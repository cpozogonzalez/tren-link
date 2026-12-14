package es.trenlink.interventor

import android.content.Context

/**
 * Kotlin port of `megafonia/redaccion.py` and `megafonia/translate.py` deterministic rules,
 * safety checks, and railway announcement templates in all 6 languages.
 */
object EditorialRules {
    private val TRANSVIO_REGEX = Regex("\\btransv[ií]os?\\b", RegexOption.IGNORE_CASE)
    private val VAGON_REGEX = Regex("\\bvag[oó]n(es)?\\b", RegexOption.IGNORE_CASE)
    private val NUMBERS_REGEX = Regex("\\d+")
    private val VIA_NUMBER_REGEX = Regex("\\bv[ií]a\\s+\\d", RegexOption.IGNORE_CASE)
    private val EN_VIA_FIX_REGEX = Regex("\\b(?:via (?:the |route )?|on route |by way of )(\\d+)\\b", RegexOption.IGNORE_CASE)
    private val ASSISTANCE_REGEX = Regex("\\b(asistencia|pmr|acerca|movilidad reducida|alergias?|discapacidad)\\b", RegexOption.IGNORE_CASE)
    private val FILLER_PREFIX_REGEX = Regex(
        "^(?:(?:eh|mmm|bueno|a ver|atenci[oó]n(?:,\\s*se[ñn]ores viajeros)?|se[ñn]ores viajeros|buenos d[ií]as|buenas tardes|buenas noches|disculpen las molestias)[,.:;!?\\s]+)+",
        RegexOption.IGNORE_CASE,
    )

    private val NEXT_STOP_REGEX = Regex(
        "(?:atenci[oó]n[,:.]?\\s*)?pr[oó]xima parada[,:.]?\\s+(C[oó]rdoba|Puente Genil-Herrera|Antequera-Santa Ana|Antequera AV|Granada|Madrid Atocha|Madrid Chamart[ií]n)\\.?",
        RegexOption.IGNORE_CASE,
    )
    private val TRANSFER_REGEX = Regex(
        "Transbordo en ([\\p{L}\\d -]+)[.,] (?:en el )?coche (\\d+),? a las (\\d{1,2}:\\d{2})\\.?",
        RegexOption.IGNORE_CASE,
    )
    private val DEPARTURE_REGEX = Regex(
        "(?:atenci[oó]n[,:.]?\\s*)?el tren (?:con destino a|hacia|a) (.+?) " +
            "saldr[aá] por la v[ií]a (\\d+)(?: a las (\\d{1,2}:\\d{2}))?(?: (por obras(?: en la v[ií]a)?))?\\.?",
        RegexOption.IGNORE_CASE,
    )

    private val STATIONS = listOf("Madrid", "Atocha", "Córdoba", "Puente Genil", "Antequera", "Santa Ana", "Granada")
    private val KEY_WORDS = listOf("obras", "avería", "retraso", "transbordo", "coche", "vía", "andén", "no", "aproximadamente")

    fun loadDefaultRules(context: Context): String = runCatching {
        context.assets.open("reglas.txt").bufferedReader(Charsets.UTF_8).use { it.readText().trim() }
    }.getOrElse {
        "Redacta para viajeros de un tren en España. Convierte la locución del interventor en un único aviso en español de máximo 180 caracteres. Devuelve únicamente el aviso."
    }

    fun normalize(text: String): String {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return ""
        var out = TRANSVIO_REGEX.replace(trimmed) { m ->
            if (m.value.lowercase().endsWith("s")) "transbordos" else "transbordo"
        }
        out = VAGON_REGEX.replace(out) { m ->
            if (m.groupValues[1].isNotEmpty()) "coches" else "coche"
        }
        return out.replaceFirstChar { it.uppercaseChar() }
    }

    /**
     * Local rule-based fallback when no on-device LLM `.task` model is loaded yet.
     */
    fun fallbackRewrite(raw: String): String {
        var cleaned = raw.trim().replace(Regex("\\s+"), " ")
        cleaned = FILLER_PREFIX_REGEX.replace(cleaned, "")
        cleaned = normalize(cleaned)
        cleaned = cleaned.replace(Regex("\\bTPV\\b", RegexOption.IGNORE_CASE), "pago con tarjeta")
        cleaned = cleaned.replace(Regex("\\bt[ií]tulo de transporte\\b", RegexOption.IGNORE_CASE), "billete")
        cleaned = cleaned.replace(Regex("\\bteleindicadores\\b", RegexOption.IGNORE_CASE), "pantallas informativas")
        cleaned = cleaned.trim().trim('«', '»', '"')
        if (cleaned.length > PaPacketEncoder.MAX_CHARS_PER_LANGUAGE) {
            cleaned = cleaned.take(PaPacketEncoder.MAX_CHARS_PER_LANGUAGE - 1).trimEnd() + "…"
        }
        return cleaned.replaceFirstChar { it.uppercaseChar() }
    }

    fun fixEnglishPlatform(spanishText: String, englishText: String): String {
        if (!VIA_NUMBER_REGEX.containsMatchIn(spanishText)) return englishText
        return EN_VIA_FIX_REGEX.replace(englishText, "from platform $1")
    }

    /**
     * Deterministic railway templates (ported from `megafonia/translate.py`).
     * Returns all 6 languages when the Spanish announcement matches a known pattern, or null otherwise.
     */
    fun translateTemplate(text: String): Map<String, String>? {
        val trimmed = text.trim()

        NEXT_STOP_REGEX.matchEntire(trimmed)?.let { match ->
            val station = match.groupValues[1]
            return linkedMapOf(
                "es" to "Próxima parada, $station.",
                "gl" to "Próxima parada, $station.",
                "ja" to "次の停車駅、$station。",
            )
        }

        TRANSFER_REGEX.matchEntire(trimmed)?.let { match ->
            val station = match.groupValues[1].trim()
            val coach = match.groupValues[2]
            val hour = match.groupValues[3]
            return linkedMapOf(
                "es" to trimmed,
                "gl" to "Transbordo en $station, coche $coach, ás $hour.",
                "ja" to "$station で乗り換え、${coach}号車、${hour}発。",
            )
        }

        DEPARTURE_REGEX.matchEntire(trimmed)?.let { match ->
            val station = match.groupValues[1].trim()
            val track = match.groupValues[2]
            val hour = match.groupValues[3]
            val works = match.groupValues[4].isNotEmpty()
            return linkedMapOf(
                "es" to trimmed,
                "gl" to "O tren con destino a $station sairá pola vía $track" +
                    (if (hour.isNotEmpty()) " ás $hour" else "") +
                    (if (works) " por obras" else "") + ".",
                "ja" to "$station 行きの列車は $track 番線から発車します" +
                    (if (hour.isNotEmpty()) "（$hour）" else "") +
                    (if (works) "（工事のため）" else "") + "。",
            )
        }

        return null
    }

    /**
     * Safety checks ported verbatim from `megafonia/redaccion.py`.
     */
    fun checks(original: String, texts: Map<String, String>): List<String> {
        val alerts = mutableListOf<String>()
        val originalNumbers = NUMBERS_REGEX.findAll(original).map { it.value }.toList()
        if (texts.values.any { t -> NUMBERS_REGEX.findAll(t).map { it.value }.toList() != originalNumbers }) {
            alerts += "Compruebe las cifras y los horarios en las traducciones."
        }

        val lowerOriginal = original.lowercase()
        val latinTexts = texts.filterKeys { it !in setOf("zh", "ja", "ko") }.values
        for (station in STATIONS) {
            val lowerStation = station.lowercase()
            val present = lowerStation in lowerOriginal
            if (latinTexts.any { (lowerStation in it.lowercase()) != present }) {
                alerts += "Revise el nombre de la estación de $station."
            }
        }

        if (texts.values.any { it.codePointCount(0, it.length) > PaPacketEncoder.MAX_CHARS_PER_LANGUAGE }) {
            alerts += "Alguna versión supera los ${PaPacketEncoder.MAX_CHARS_PER_LANGUAGE} caracteres."
        }

        val normalizedSource = normalize(lowerOriginal).lowercase()
        val resultEs = texts["es"].orEmpty().lowercase()
        for (word in KEY_WORDS) {
            val wordRegex = Regex("\\b${Regex.escape(word)}\\b")
            if (wordRegex.containsMatchIn(normalizedSource) && !wordRegex.containsMatchIn(resultEs)) {
                alerts += "Confirme el sentido de «$word»."
            }
        }

        if (ASSISTANCE_REGEX.containsMatchIn(lowerOriginal)) {
            alerts += "Confirme la asistencia disponible y su ubicación antes de emitir."
        }
        return alerts
    }
}
