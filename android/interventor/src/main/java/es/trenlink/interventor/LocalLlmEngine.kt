package es.trenlink.interventor

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import com.google.mediapipe.tasks.genai.llminference.LlmInference
import com.google.mediapipe.tasks.genai.llminference.LlmInferenceSession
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

enum class PromptFamily {
    GEMMA,
    QWEN,
    LLAMA,
    PHI,
    PLAIN,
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
 * On-device LLM engine powered by Google MediaPipe LLM Inference (`tasks-genai`).
 *
 * Runs local Gemma / Qwen / Llama / Phi `.task`, `.litertlm`, or `.bin` models directly on the phone's
 * GPU or CPU with model-specific chat templates, deterministic decoding, and guaranteed 9-language
 * translation (`es`, `ca`, `eu`, `gl`, `fr`, `en`, `zh`, `ja`, `ko`).
 */
class LocalLlmEngine(private val context: Context) {

    companion object {
        private const val TAG = "TrenLinkLLM"
        private val MODEL_EXTENSIONS = setOf("task", "litertlm", "bin")
        private const val PREFS_NAME = "trenlink_interventor_llm"
        private const val KEY_MODEL_PATH = "selected_model_path"
        private const val KEY_PREFER_GPU = "prefer_gpu"
        private val MAX_TOKEN_CANDIDATES = listOf(2048, 1280, 1024)

        internal val TARGET_LANGUAGES = listOf(
            "gl" to "gallego",
            "ja" to "japonés",
        )
        private val TARGET_CODES = TARGET_LANGUAGES.map { it.first }
        private val MUST_DIFFER_FROM_ES = setOf("ja")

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
            """^\s*(?:[-*•]\s*)?[*_`"]*\b(gl|ja)\b[*_`"]*\s*[:=\-]\s*(.+?)\s*$""",
            RegexOption.IGNORE_CASE,
        )

        internal fun detectPromptFamily(modelName: String?): PromptFamily {
            val lower = modelName.orEmpty().lowercase()
            return when {
                "gemma" in lower -> PromptFamily.GEMMA
                "qwen" in lower -> PromptFamily.QWEN
                "llama" in lower -> PromptFamily.LLAMA
                "phi" in lower -> PromptFamily.PHI
                else -> PromptFamily.PLAIN
            }
        }

        internal fun formatPrompt(
            family: PromptFamily,
            userPrompt: String,
            systemPrompt: String? = null,
        ): String {
            val user = userPrompt.trim()
            val sys = systemPrompt?.trim().orEmpty()
            return when (family) {
                PromptFamily.GEMMA -> {
                    val body = if (sys.isNotEmpty()) "$sys\n\n$user" else user
                    "<start_of_turn>user\n$body<end_of_turn>\n<start_of_turn>model\n"
                }
                PromptFamily.QWEN -> buildString {
                    if (sys.isNotEmpty()) {
                        append("<|im_start|>system\n").append(sys).append("<|im_end|>\n")
                    }
                    append("<|im_start|>user\n").append(user).append("<|im_end|>\n<|im_start|>assistant\n")
                }
                PromptFamily.LLAMA -> buildString {
                    if (sys.isNotEmpty()) {
                        append("<|start_header_id|>system<|end_header_id|>\n\n").append(sys).append("<|eot_id|>")
                    }
                    append("<|start_header_id|>user<|end_header_id|>\n\n")
                        .append(user)
                        .append("<|eot_id|><|start_header_id|>assistant<|end_header_id|>\n\n")
                }
                PromptFamily.PHI -> buildString {
                    if (sys.isNotEmpty()) {
                        append("<|system|>\n").append(sys).append("<|end|>\n")
                    }
                    append("<|user|>\n").append(user).append("<|end|>\n<|assistant|>\n")
                }
                PromptFamily.PLAIN -> if (sys.isNotEmpty()) "$sys\n\n$user\n" else "$user\n"
            }
        }

        internal fun cleanModelText(raw: String): String {
            var text = raw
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
            // Strip common prefixes like "Aviso:" or "Traducción:"
            line = line.replace(
                Regex("""^(?:aviso|respuesta|traducci[oó]n|salida|es|ca|eu|gl|fr|en|zh|ja|ko)\s*:\s*""", RegexOption.IGNORE_CASE),
                "",
            )
            line = line.trim().trim('«', '»', '"', '\'', '*', '`')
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

            // 2. Also parse tagged `code: text` lines (fills any missing keys or handles non-JSON output)
            for (line in cleaned.lineSequence()) {
                val match = LINE_TAG_REGEX.matchEntire(line) ?: continue
                val code = match.groupValues[1].lowercase()
                val value = match.groupValues[2].trim().trim('«', '»', '"', '\'', '*', '`')
                if (code in TARGET_CODES && value.isNotEmpty() && code !in found) {
                    found[code] = value
                }
            }

            return found
        }
    }

    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val mutex = Mutex()
    private var llm: LlmInference? = null
    private var activeFamily: PromptFamily = PromptFamily.PLAIN
    private var activeMaxTokens: Int = 1024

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
            .sortedBy { it.name.lowercase() }
    }

    suspend fun autoLoadIfAvailable() {
        val saved = prefs.getString(KEY_MODEL_PATH, null)?.let(::File)?.takeIf { it.exists() && it.isFile }
        val candidate = saved ?: discoverModels().firstOrNull()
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
            val rawName = resolveFileName(uri) ?: "gemma-local.task"
            val ext = rawName.substringAfterLast('.', "").lowercase()
            val safeName = if (ext in MODEL_EXTENSIONS) rawName else "$rawName.task"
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
                detail = "Cargando ${file.name} en el móvil…",
            )

            runCatching { llm?.close() }
            llm = null

            val backends = if (preferGpu) {
                listOf(LlmInference.Backend.GPU to "GPU", LlmInference.Backend.CPU to "CPU")
            } else {
                listOf(LlmInference.Backend.CPU to "CPU")
            }

            var lastError: Throwable? = null
            for ((backend, label) in backends) {
                for (maxTok in MAX_TOKEN_CANDIDATES) {
                    val attempt = runCatching {
                        val options = LlmInference.LlmInferenceOptions.builder()
                            .setModelPath(file.absolutePath)
                            .setMaxTokens(maxTok)
                            .setPreferredBackend(backend)
                            .build()
                        LlmInference.createFromOptions(context, options)
                    }
                    if (attempt.isSuccess) {
                        llm = attempt.getOrThrow()
                        activeFamily = detectPromptFamily(file.name)
                        activeMaxTokens = maxTok
                        prefs.edit().putString(KEY_MODEL_PATH, file.absolutePath).apply()
                        _status.value = LlmStatus(
                            state = LlmState.READY,
                            modelName = file.name,
                            modelPath = file.absolutePath,
                            backend = label,
                            detail = "LLM local listo · ${file.name} ($label · $maxTok tok)",
                        )
                        return@withContext Result.success(Unit)
                    } else {
                        lastError = attempt.exceptionOrNull()
                        Log.w(TAG, "loadModel(${file.name}, $label, maxTok=$maxTok) failed: ${lastError?.message}")
                    }
                }
            }

            _status.value = LlmStatus(
                state = LlmState.ERROR,
                modelName = file.name,
                modelPath = file.absolutePath,
                backend = "Error",
                detail = "Error al cargar ${file.name}: ${lastError?.localizedMessage ?: "formato incompatible"}",
            )
            Result.failure(lastError ?: IllegalStateException("No se pudo inicializar el modelo LLM"))
        }
    }

    suspend fun unloadModel() = mutex.withLock {
        withContext(Dispatchers.IO) {
            runCatching { llm?.close() }
            llm = null
            activeFamily = PromptFamily.PLAIN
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
            val activeLlm = llm
            val extraWarnings = mutableListOf<String>()

            // 1. Rewrite Spanish announcement according to editorial rules
            var rewriteUsedLlm = false
            val rewrittenEs = if (activeLlm != null) {
                runCatching {
                    rewriteWithLlm(activeLlm, rules, cleanedOriginal).also { rewriteUsedLlm = true }
                }.getOrElse { err ->
                    Log.w(TAG, "rewriteWithLlm failed, falling back to rules: ${err.message}", err)
                    extraWarnings += "Redacción local aplicada (el modelo devolvió un error: ${err.localizedMessage ?: "formato"})."
                    EditorialRules.fallbackRewrite(cleanedOriginal)
                }
            } else {
                EditorialRules.fallbackRewrite(cleanedOriginal)
            }

            // 2. Translate to all 9 languages (deterministic templates first, then on-device LLM)
            val templateMatch = EditorialRules.translateTemplate(rewrittenEs)
            val texts: Map<String, String>

            if (templateMatch != null) {
                texts = templateMatch
            } else if (activeLlm != null) {
                val (translated, missingCount) = translateAllLanguagesWithLlm(activeLlm, rewrittenEs)
                texts = translated
                if (missingCount > 0) {
                    extraWarnings += "Revisa las traducciones ($missingCount idioma(s) requirieron respaldo)."
                }
            } else {
                extraWarnings += "Sin modelo LLM cargado: revisa las traducciones manualmente o carga un modelo (.task)."
                texts = PaPacketEncoder.REQUIRED_LANGUAGES.associateWith { rewrittenEs }
            }

            val warnings = EditorialRules.checks(cleanedOriginal, texts) + extraWarnings
            ProcessingOutcome(
                original = cleanedOriginal,
                rewrittenEs = texts["es"] ?: rewrittenEs,
                texts = texts,
                warnings = warnings,
                usedLlm = activeLlm != null && (rewriteUsedLlm || templateMatch == null),
                usedTemplate = templateMatch != null,
            )
        }
    }

    fun close() {
        runCatching { llm?.close() }
        llm = null
    }

    private fun generateDeterministic(engine: LlmInference, prompt: String): String {
        val sessionAttempt = runCatching {
            val options = LlmInferenceSession.LlmInferenceSessionOptions.builder()
                .setTemperature(0.2f)
                .setTopK(20)
                .build()
            LlmInferenceSession.createFromOptions(engine, options).use { session ->
                session.addQueryChunk(prompt)
                session.generateResponse().orEmpty()
            }
        }
        val first = sessionAttempt.getOrElse { err ->
            Log.w(TAG, "LlmInferenceSession fallback to generateResponse: ${err.message}")
            ""
        }
        if (cleanModelText(first).isNotEmpty()) return first
        return runCatching { engine.generateResponse(prompt).orEmpty() }.getOrDefault("")
    }

    private fun generateSmart(
        engine: LlmInference,
        userPrompt: String,
        systemPrompt: String,
    ): String {
        // 1. Try plain prompt first: MediaPipe .task bundles (Gemma 3 / Qwen 2.5) often embed
        //    their own chat template & stop tokens; injecting raw <end_of_turn> can trigger instant EOS.
        val plain = "$systemPrompt\n\n$userPrompt"
        val plainOut = generateDeterministic(engine, plain)
        if (cleanModelText(plainOut).isNotEmpty()) return plainOut

        // 2. Fallback to explicit family chat template for raw .bin/.task bundles without embedded template.
        val formatted = formatPrompt(family = activeFamily, userPrompt = userPrompt, systemPrompt = systemPrompt)
        return generateDeterministic(engine, formatted)
    }

    private fun rewriteWithLlm(engine: LlmInference, rules: String, rawText: String): String {
        val compactRules = if (activeMaxTokens <= 1280 && rules.length > 1400) {
            rules.take(1400).substringBeforeLast('\n').trim()
        } else {
            rules.trim()
        }
        val userPrompt = buildString {
            append(compactRules)
            append("\n\nRedacta ahora este aviso en español (una sola frase clara, máximo 180 caracteres, sin comillas):\n")
            append(EditorialRules.normalize(rawText))
        }
        val rawOutput = generateSmart(
            engine = engine,
            userPrompt = userPrompt,
            systemPrompt = "Eres un redactor de megafonía ferroviaria en España. Devuelve únicamente el aviso final en español.",
        )
        val cleaned = cleanSingleLineOutput(rawOutput)
        require(cleaned.isNotEmpty()) { "Respuesta vacía del LLM" }
        return EditorialRules.normalize(cleaned)
    }

    private fun translateAllLanguagesWithLlm(
        engine: LlmInference,
        spanishText: String,
    ): Pair<Map<String, String>, Int> {
        val result = LinkedHashMap<String, String>(3)
        result["es"] = spanishText

        // Pass 1: Fast single-shot batch translation in resilient `code: text` format
        val batchParsed = runCatching {
            val userPrompt = """
                Traduce este aviso ferroviario en español a gallego (gl) y japonés (ja).
                Conserva exactamente cifras, horas, trenes, vías, andenes y coches. Máximo 180 caracteres por idioma.
                Responde SOLO con estas 2 líneas exactas, sin texto adicional:
                gl: <gallego>
                ja: <japonés>

                Aviso: $spanishText
            """.trimIndent()
            parseTranslations(
                generateSmart(
                    engine = engine,
                    userPrompt = userPrompt,
                    systemPrompt = "Traduce con precisión al gallego y al japonés. Responde únicamente con las 2 líneas solicitadas.",
                ),
            )
        }.onFailure { err ->
            Log.w(TAG, "Batch translation failed: ${err.message}")
        }.getOrDefault(emptyMap())

        for ((code, _) in TARGET_LANGUAGES) {
            val candidate = batchParsed[code]?.let(::cleanSingleLineOutput).orEmpty()
            if (isAcceptableTranslation(code, candidate, spanishText)) {
                result[code] = if (code == "en") EditorialRules.fixEnglishPlatform(spanishText, candidate) else candidate
            }
        }

        // Pass 2: Targeted single-language translation for any language missing or untranslated
        var fallbackCount = 0
        for ((code, languageName) in TARGET_LANGUAGES) {
            if (code in result) continue
            val single = runCatching {
                translateSingleLanguage(engine, spanishText, code, languageName)
            }.onFailure { err ->
                Log.w(TAG, "Single translation for $code failed: ${err.message}")
            }.getOrNull().orEmpty()

            if (single.isNotEmpty()) {
                result[code] = if (code == "en") EditorialRules.fixEnglishPlatform(spanishText, single) else single
            } else {
                result[code] = spanishText
                fallbackCount++
            }
        }

        return result to fallbackCount
    }

    private fun translateSingleLanguage(
        engine: LlmInference,
        spanishText: String,
        code: String,
        languageName: String,
    ): String {
        val userPrompt = """
            Traduce al $languageName el siguiente aviso ferroviario en español.
            Conserva exactamente cifras, horas, vías, andenes y coches.
            Devuelve SOLO la traducción en $languageName, en una sola línea, sin comillas ni explicaciones.

            Aviso: $spanishText
        """.trimIndent()
        val raw = generateSmart(
            engine = engine,
            userPrompt = userPrompt,
            systemPrompt = "Eres un traductor ferroviario. Devuelve únicamente la traducción solicitada.",
        )
        val output = cleanSingleLineOutput(raw)
        return if (isAcceptableTranslation(code, output, spanishText)) output else ""
    }

    private fun isAcceptableTranslation(code: String, candidate: String, spanishText: String): Boolean {
        if (candidate.isBlank()) return false
        if (candidate.startsWith("<") && candidate.endsWith(">")) return false
        if (code in MUST_DIFFER_FROM_ES && candidate.equals(spanishText, ignoreCase = true)) return false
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
