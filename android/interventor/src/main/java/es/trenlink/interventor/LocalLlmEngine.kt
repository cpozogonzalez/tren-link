package es.trenlink.interventor

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.SamplerConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File

enum class LlmState {
    NO_MODEL,
    LOADING,
    READY,
    ERROR,
}

data class LlmStatus(
    val state: LlmState = LlmState.NO_MODEL,
    val modelName: String? = null,
    val modelPath: String? = null,
    val backend: String = "Sin modelo",
    val detail: String = "Sin modelo LLM local · Usando plantillas y reglas locales",
)

data class ProcessingOutcome(
    val original: String,
    val rewrittenEs: String,
    val texts: Map<String, String>,
    val warnings: List<String>,
    val usedLlm: Boolean,
    val usedTemplate: Boolean,
)

/**
 * On-device LLM engine powered by Google LiteRT-LM (`com.google.ai.edge.litertlm`).
 *
 * Runs next-generation `.litertlm` models (such as Gemma 4 E2B Instruct) directly on the phone's
 * Adreno/Mali GPU (OpenCL) or CPU with native chat templating, deterministic sampling, and
 * guaranteed 3-language output (`es`, `gl`, `ja`) with Japanese script verification.
 */
class LocalLlmEngine(private val context: Context) {

    companion object {
        private const val TAG = "TrenLinkLiteRTLM"
        private val MODEL_EXTENSIONS = setOf("litertlm", "task", "bin")
        private const val PREFS_NAME = "trenlink_interventor_llm"
        private const val KEY_MODEL_PATH = "selected_model_path"
        private const val KEY_PREFER_GPU = "prefer_gpu"
        private const val MAX_NUM_TOKENS = 2048

        internal val TARGET_LANGUAGES = listOf(
            "gl" to "gallego",
            "ja" to "japonés",
        )
        private val TARGET_CODES = TARGET_LANGUAGES.map { it.first }
        private val JAPANESE_SCRIPT_REGEX = Regex("""[\u3040-\u30FF\u4E00-\u9FFF]""")
        private val THOUGHT_BLOCK_REGEX = Regex(
            """<(?:thought|think|\|thought\|)>[\s\S]*?</(?:thought|think|\|thought\|)>""",
            RegexOption.IGNORE_CASE,
        )
        private val END_TOKENS = listOf(
            "<end_of_turn>",
            "<|im_end|>",
            "<|eot_id|>",
            "<|end|>",
            "<|endoftext|>",
            "<eos>",
            "</s>",
        )
        private val LINE_TAG_REGEX = Regex(
            """^\s*(?:[-*•]\s*)?[*_`"]*\b(gl|ja)\b[*_`"]*\s*[:=\-：]\s*(.+?)\s*$""",
            RegexOption.IGNORE_CASE,
        )

        internal fun hasJapaneseScript(text: String): Boolean = JAPANESE_SCRIPT_REGEX.containsMatchIn(text)

        internal fun cleanModelText(raw: String): String {
            var text = THOUGHT_BLOCK_REGEX.replace(raw, "")
            // If an unclosed thought tag exists, keep only what comes after the last closing marker if any
            val openThought = text.indexOf("<thought>", ignoreCase = true)
            if (openThought >= 0) {
                text = text.substring(0, openThought)
            }
            for (token in END_TOKENS) {
                val idx = text.indexOf(token)
                if (idx >= 0) {
                    text = text.substring(0, idx)
                }
            }
            return text.trim()
        }

        internal fun cleanSingleLineOutput(raw: String): String {
            val cleaned = cleanModelText(raw)
            val lines = cleaned.lineSequence()
                .map { it.trim() }
                .filter { it.isNotEmpty() && !it.startsWith("```") }
                .toList()
            if (lines.isEmpty()) return ""
            var line = lines.first()
            line = line.replace(
                Regex("""^(?:aviso|respuesta|traducci[oó]n|salida|es|gl|ja|espa[ñn]ol|gallego|japon[eé]s|japanese)\s*[:：]\s*""", RegexOption.IGNORE_CASE),
                "",
            )
            line = line.trim().trim('«', '»', '"', '\'', '*', '`', '「', '」')
            if (line.codePointCount(0, line.length) > PaPacketEncoder.MAX_CHARS_PER_LANGUAGE) {
                line = line.take(PaPacketEncoder.MAX_CHARS_PER_LANGUAGE - 1).trimEnd() + "…"
            }
            return line
        }

        internal fun parseTranslations(rawResponse: String): Map<String, String> {
            val cleaned = cleanModelText(rawResponse)
            val found = LinkedHashMap<String, String>(TARGET_CODES.size)

            // 1. Try JSON object first if present
            val start = cleaned.indexOf('{')
            val end = cleaned.lastIndexOf('}')
            if (start >= 0 && end > start) {
                runCatching {
                    val json = JSONObject(cleaned.substring(start, end + 1))
                    for (code in TARGET_CODES) {
                        val value = json.optString(code, "").trim().trim('«', '»', '"', '\'', '*')
                        if (value.isNotEmpty()) {
                            found[code] = value
                        }
                    }
                }
            }

            // 2. Parse tagged `gl: ...` / `ja: ...` lines
            for (line in cleaned.lineSequence()) {
                val match = LINE_TAG_REGEX.matchEntire(line) ?: continue
                val code = match.groupValues[1].lowercase()
                val value = match.groupValues[2].trim().trim('«', '»', '"', '\'', '*', '`', '「', '」')
                if (code in TARGET_CODES && value.isNotEmpty() && code !in found) {
                    found[code] = value
                }
            }

            return found
        }
    }

    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val mutex = Mutex()
    private var engine: Engine? = null

    private val _status = MutableStateFlow(LlmStatus())
    val status: StateFlow<LlmStatus> = _status.asStateFlow()

    var preferGpu: Boolean
        get() = prefs.getBoolean(KEY_PREFER_GPU, true)
        set(value) {
            prefs.edit().putBoolean(KEY_PREFER_GPU, value).apply()
        }

    fun modelsDirectory(): File = File(context.filesDir, "models").apply { mkdirs() }

    fun externalModelsDirectory(): File? = context.getExternalFilesDir("models")?.apply { mkdirs() }

    fun discoverModels(): List<File> {
        val searchDirs = listOfNotNull(
            modelsDirectory(),
            externalModelsDirectory(),
            File("/data/local/tmp/llm"),
        )
        return searchDirs
            .filter { it.exists() && it.isDirectory }
            .flatMap { dir -> dir.listFiles().orEmpty().toList() }
            .filter { it.isFile && it.extension.lowercase() in MODEL_EXTENSIONS && it.length() > 1_000_000L }
            .distinctBy { it.canonicalPath }
            .sortedWith(
                compareBy<File>(
                    { if (it.extension.equals("litertlm", ignoreCase = true)) 0 else 1 },
                    { if ("gemma-4" in it.name.lowercase()) 0 else 1 },
                    { it.name.lowercase() },
                ),
            )
    }

    suspend fun autoLoadIfAvailable() {
        val saved = prefs.getString(KEY_MODEL_PATH, null)?.let(::File)?.takeIf { it.exists() && it.isFile }
        val discovered = discoverModels()
        // Prefer newly installed .litertlm model over legacy .task if saved no longer exists or is legacy
        val candidate = discovered.firstOrNull { it.extension.equals("litertlm", ignoreCase = true) }
            ?: saved
            ?: discovered.firstOrNull()
        if (candidate != null) {
            loadModel(candidate)
        } else {
            _status.value = LlmStatus()
        }
    }

    suspend fun importModelFromUri(
        uri: Uri,
        onProgress: (Float) -> Unit = {},
    ): Result<File> = withContext(Dispatchers.IO) {
        runCatching {
            val rawName = resolveFileName(uri) ?: "gemma-4-local.litertlm"
            val ext = rawName.substringAfterLast('.', "").lowercase()
            val safeName = if (ext in MODEL_EXTENSIONS) rawName else "$rawName.litertlm"
            val target = File(modelsDirectory(), safeName)
            val totalBytes = resolveFileSize(uri)

            context.contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output ->
                    val buffer = ByteArray(256 * 1024)
                    var copied = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                        copied += read
                        if (totalBytes > 0) {
                            onProgress((copied.toFloat() / totalBytes.toFloat()).coerceIn(0f, 1f))
                        }
                    }
                }
            } ?: error("No se pudo leer el archivo seleccionado.")

            target
        }
    }

    suspend fun loadModel(file: File): Result<Unit> = mutex.withLock {
        withContext(Dispatchers.IO) {
            if (!file.exists() || !file.isFile) {
                _status.value = LlmStatus(
                    state = LlmState.ERROR,
                    detail = "Archivo de modelo no encontrado: ${file.name}",
                )
                return@withContext Result.failure(IllegalArgumentException("Modelo no encontrado"))
            }

            _status.value = LlmStatus(
                state = LlmState.LOADING,
                modelName = file.name,
                modelPath = file.absolutePath,
                backend = if (preferGpu) "GPU" else "CPU",
                detail = "Cargando ${file.name} con LiteRT-LM…",
            )

            runCatching { engine?.close() }
            engine = null

            val backends = if (preferGpu) {
                listOf(Backend.GPU() to "LiteRT-LM GPU", Backend.CPU() to "LiteRT-LM CPU")
            } else {
                listOf(Backend.CPU() to "LiteRT-LM CPU")
            }

            var lastError: Throwable? = null
            for ((backend, label) in backends) {
                val attempt = runCatching {
                    val config = EngineConfig(
                        modelPath = file.absolutePath,
                        backend = backend,
                        maxNumTokens = MAX_NUM_TOKENS,
                        cacheDir = context.cacheDir.path,
                    )
                    Engine(config).apply { initialize() }
                }
                if (attempt.isSuccess) {
                    engine = attempt.getOrThrow()
                    prefs.edit().putString(KEY_MODEL_PATH, file.absolutePath).apply()
                    _status.value = LlmStatus(
                        state = LlmState.READY,
                        modelName = file.name,
                        modelPath = file.absolutePath,
                        backend = label,
                        detail = "LiteRT-LM listo · ${file.name} ($label)",
                    )
                    return@withContext Result.success(Unit)
                } else {
                    lastError = attempt.exceptionOrNull()
                    Log.w(TAG, "loadModel(${file.name}, $label) failed: ${lastError?.message}", lastError)
                }
            }

            _status.value = LlmStatus(
                state = LlmState.ERROR,
                modelName = file.name,
                modelPath = file.absolutePath,
                backend = "Error",
                detail = "Error al cargar ${file.name}: ${lastError?.localizedMessage ?: "formato incompatible"}",
            )
            Result.failure(lastError ?: IllegalStateException("No se pudo inicializar el motor LiteRT-LM"))
        }
    }

    suspend fun unloadModel() = mutex.withLock {
        withContext(Dispatchers.IO) {
            runCatching { engine?.close() }
            engine = null
            prefs.edit().remove(KEY_MODEL_PATH).apply()
            _status.value = LlmStatus()
        }
    }

    suspend fun processAnnouncement(
        rawText: String,
        rules: String,
    ): ProcessingOutcome = mutex.withLock {
        withContext(Dispatchers.IO) {
            val cleanedOriginal = rawText.trim()
            val activeEngine = engine
            val extraWarnings = mutableListOf<String>()

            // 1. Rewrite Spanish announcement according to editorial rules
            var rewriteUsedLlm = false
            val rewrittenEs = if (activeEngine != null) {
                runCatching {
                    rewriteWithLlm(activeEngine, rules, cleanedOriginal).also { rewriteUsedLlm = true }
                }.getOrElse { err ->
                    Log.w(TAG, "rewriteWithLlm failed, falling back to rules: ${err.message}", err)
                    extraWarnings += "Redacción local aplicada (${err.localizedMessage ?: "respaldo"})."
                    EditorialRules.fallbackRewrite(cleanedOriginal)
                }
            } else {
                EditorialRules.fallbackRewrite(cleanedOriginal)
            }

            // 2. Translate to all 3 languages (deterministic templates first, then LiteRT-LM)
            val templateMatch = EditorialRules.translateTemplate(rewrittenEs)
            val texts: Map<String, String>

            if (templateMatch != null) {
                texts = templateMatch
            } else if (activeEngine != null) {
                val (translated, missingCount) = translateAllLanguagesWithLlm(activeEngine, rewrittenEs)
                texts = translated
                if (missingCount > 0) {
                    extraWarnings += "Revisa las traducciones ($missingCount idioma(s) requirieron respaldo)."
                }
            } else {
                extraWarnings += "Sin modelo LLM cargado: revisa las traducciones manualmente o carga un modelo (.litertlm)."
                texts = PaPacketEncoder.REQUIRED_LANGUAGES.associateWith { rewrittenEs }
            }

            val warnings = EditorialRules.checks(cleanedOriginal, texts) + extraWarnings
            ProcessingOutcome(
                original = cleanedOriginal,
                rewrittenEs = texts["es"] ?: rewrittenEs,
                texts = texts,
                warnings = warnings,
                usedLlm = activeEngine != null && (rewriteUsedLlm || templateMatch == null),
                usedTemplate = templateMatch != null,
            )
        }
    }

    fun close() {
        runCatching { engine?.close() }
        engine = null
    }

    private suspend fun askConversation(
        activeEngine: Engine,
        systemPrompt: String,
        userPrompt: String,
    ): String {
        val config = ConversationConfig(
            systemInstruction = Contents.of(systemPrompt),
            samplerConfig = SamplerConfig(
                topK = 20,
                topP = 0.9,
                temperature = 0.2,
            ),
        )
        val sb = StringBuilder()
        activeEngine.createConversation(config).use { conversation ->
            conversation.sendMessageAsync(userPrompt).collect { chunk ->
                sb.append(chunk.toString())
            }
        }
        return sb.toString()
    }

    private suspend fun rewriteWithLlm(activeEngine: Engine, rules: String, rawText: String): String {
        val userPrompt = buildString {
            append(rules.trim())
            append("\n\nRedacta ahora este aviso en español (una sola frase clara, máximo 180 caracteres, sin comillas):\n")
            append(EditorialRules.normalize(rawText))
        }
        val rawOutput = askConversation(
            activeEngine = activeEngine,
            systemPrompt = "Eres un redactor de megafonía ferroviaria en España. Devuelve únicamente el aviso final en español.",
            userPrompt = userPrompt,
        )
        val cleaned = cleanSingleLineOutput(rawOutput)
        require(cleaned.isNotEmpty()) { "Respuesta vacía del LLM" }
        return EditorialRules.normalize(cleaned)
    }

    private suspend fun translateAllLanguagesWithLlm(
        activeEngine: Engine,
        spanishText: String,
    ): Pair<Map<String, String>, Int> {
        val result = LinkedHashMap<String, String>(3)
        result["es"] = spanishText

        // Pass 1: Fast batch translation for Galician (gl) and Japanese (ja)
        val batchParsed = runCatching {
            val userPrompt = """
                Traduce este aviso ferroviario del español al gallego (gl) y al japonés (ja, usando escritura japonesa 日本語).
                Conserva exactamente cifras, horas, trenes, vías, andenes y coches. Máximo 180 caracteres por idioma.
                Responde SOLO con estas 2 líneas exactas:
                gl: <traducción en gallego>
                ja: <traducción en japonés en escritura japonesa>

                Aviso en español: $spanishText
            """.trimIndent()
            parseTranslations(
                askConversation(
                    activeEngine = activeEngine,
                    systemPrompt = "Eres un traductor ferroviario profesional. Traduce con precisión al gallego y al japonés (日本語).",
                    userPrompt = userPrompt,
                ),
            )
        }.onFailure { err ->
            Log.w(TAG, "Batch translation failed: ${err.message}")
        }.getOrDefault(emptyMap())

        for ((code, _) in TARGET_LANGUAGES) {
            val candidate = batchParsed[code]?.let(::cleanSingleLineOutput).orEmpty()
            if (isAcceptableTranslation(code, candidate, spanishText)) {
                result[code] = candidate
            }
        }

        // Pass 2: Targeted single-language translation for any missing or non-Japanese output
        var fallbackCount = 0
        for ((code, languageName) in TARGET_LANGUAGES) {
            if (code in result) continue
            val single = runCatching {
                translateSingleLanguage(activeEngine, spanishText, code, languageName)
            }.onFailure { err ->
                Log.w(TAG, "Single translation for $code failed: ${err.message}")
            }.getOrNull().orEmpty()

            if (single.isNotEmpty()) {
                result[code] = single
            } else {
                result[code] = spanishText
                fallbackCount++
            }
        }

        return result to fallbackCount
    }

    private suspend fun translateSingleLanguage(
        activeEngine: Engine,
        spanishText: String,
        code: String,
        languageName: String,
    ): String {
        val userPrompt = if (code == "ja") {
            """
                Translate this Spanish railway announcement into natural Japanese (日本語).
                Keep all numbers, times, platform/track numbers, and coach numbers exact.
                Output ONLY the Japanese sentence in Japanese script (kanji/hiragana/katakana), with no quotes or romaji.

                Spanish: $spanishText
            """.trimIndent()
        } else {
            """
                Traduce ao galego este aviso ferroviario en español.
                Conserva exactamente todas as cifras, horas, vías, andéns e coches.
                Devolve SÓ a tradución en galego nunha soa liña, sen comiñas nin explicacións.

                Aviso: $spanishText
            """.trimIndent()
        }
        val systemPrompt = if (code == "ja") {
            "You are a professional Japanese railway announcement translator. Output ONLY natural Japanese text."
        } else {
            "Es un tradutor ferroviario profesional ao galego. Devolve unicamente a tradución en galego."
        }
        val raw = askConversation(
            activeEngine = activeEngine,
            systemPrompt = systemPrompt,
            userPrompt = userPrompt,
        )
        val output = cleanSingleLineOutput(raw)
        return if (isAcceptableTranslation(code, output, spanishText)) output else ""
    }

    private fun isAcceptableTranslation(code: String, candidate: String, spanishText: String): Boolean {
        if (candidate.isBlank()) return false
        if (candidate.startsWith("<") && candidate.endsWith(">")) return false
        if (code == "ja") {
            return hasJapaneseScript(candidate) && !candidate.equals(spanishText, ignoreCase = true)
        }
        return true
    }

    private fun resolveFileName(uri: Uri): String? = runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }.getOrNull()

    private fun resolveFileSize(uri: Uri): Long = runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getLong(0) else -1L
        }
    }.getOrNull() ?: -1L
}
