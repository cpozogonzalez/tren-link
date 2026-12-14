package es.trenlink.interventor

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer

/**
 * Native Android on-device voice dictation controller (prefers offline Spanish speech recognition).
 * Automatically stops after 30 seconds, matching the web console behavior.
 */
class VoiceDictationController(
    private val context: Context,
    private val onPartialText: (String) -> Unit,
    private val onFinalText: (String) -> Unit,
    private val onRecordingChanged: (Boolean) -> Unit,
    private val onError: (String) -> Unit,
) {
    companion object {
        private const val MAX_DURATION_MS = 30_000L
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var isListening = false
    private var latestPartial = ""

    private val stopTimer = Runnable {
        if (isListening) stop()
    }

    fun isAvailable(): Boolean = SpeechRecognizer.isRecognitionAvailable(context)

    fun start() {
        if (isListening) return
        if (!isAvailable()) {
            onError("Reconocimiento de voz no disponible en este dispositivo. Puedes escribir el aviso.")
            return
        }

        mainHandler.post {
            destroyRecognizer()
            latestPartial = ""
            val sr = SpeechRecognizer.createSpeechRecognizer(context)
            recognizer = sr
            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    isListening = true
                    onRecordingChanged(true)
                    mainHandler.removeCallbacks(stopTimer)
                    mainHandler.postDelayed(stopTimer, MAX_DURATION_MS)
                }

                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit

                override fun onEndOfSpeech() {
                    mainHandler.removeCallbacks(stopTimer)
                    isListening = false
                    onRecordingChanged(false)
                }

                override fun onError(error: Int) {
                    mainHandler.removeCallbacks(stopTimer)
                    isListening = false
                    onRecordingChanged(false)
                    if (latestPartial.isNotBlank() && (error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT || error == SpeechRecognizer.ERROR_NO_MATCH)) {
                        onFinalText(latestPartial)
                        return
                    }
                    val message = when (error) {
                        SpeechRecognizer.ERROR_AUDIO -> "Error de audio del micrófono."
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Concede permiso de micrófono para grabar."
                        SpeechRecognizer.ERROR_NO_MATCH -> "No se reconoció voz clara. Inténtalo de nuevo."
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "Sin voz detectada. Vuelve a pulsar Grabar."
                        SpeechRecognizer.ERROR_NETWORK,
                        SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
                        -> "Descarga el paquete de voz offline de español en Ajustes de Android o escribe el aviso."
                        else -> "Error en el reconocimiento de voz (código $error)."
                    }
                    onError(message)
                }

                override fun onResults(results: Bundle?) {
                    mainHandler.removeCallbacks(stopTimer)
                    isListening = false
                    onRecordingChanged(false)
                    val best = results
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim()
                        .orEmpty()
                    val final = best.ifBlank { latestPartial }
                    if (final.isNotBlank()) {
                        onFinalText(final)
                    } else {
                        onError("Graba una frase clara de hasta 30 segundos.")
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    val partial = partialResults
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim()
                        .orEmpty()
                    if (partial.isNotBlank()) {
                        latestPartial = partial
                        onPartialText(partial)
                    }
                }

                override fun onEvent(eventType: Int, params: Bundle?) = Unit
            })

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-ES")
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "es-ES")
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 2200L)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 1800L)
            }
            sr.startListening(intent)
        }
    }

    fun stop() {
        mainHandler.post {
            mainHandler.removeCallbacks(stopTimer)
            if (isListening) {
                isListening = false
                onRecordingChanged(false)
                runCatching { recognizer?.stopListening() }
            }
        }
    }

    fun release() {
        mainHandler.post {
            mainHandler.removeCallbacks(stopTimer)
            isListening = false
            destroyRecognizer()
        }
    }

    private fun destroyRecognizer() {
        runCatching {
            recognizer?.cancel()
            recognizer?.destroy()
        }
        recognizer = null
    }
}
