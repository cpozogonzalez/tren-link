package es.trenlink.enruta

import java.util.Locale
import kotlin.math.min
import kotlin.math.roundToInt

internal data class Stop(val name: String, val minute: Int)

internal val stops = listOf(
    Stop("Madrid-Puerta de Atocha", 0),
    Stop("Córdoba", 105),
    Stop("Puente Genil-Herrera", 133),
    Stop("Antequera-Santa Ana", 149),
    Stop("Antequera AV", 161),
    Stop("Granada", 214),
)

internal fun clock(minute: Int): String {
    val total = 7 * 60 + 20 + minute
    return String.format(Locale.ROOT, "%02d:%02d", total / 60, total % 60)
}

internal sealed interface JourneyReading {
    data class Progress(
        val minute: Int,
        val delay: Int,
        val liveSpeedOverrideKmh: Int? = null,
        val liveStatusLabel: String? = null,
    ) : JourneyReading {
        private fun effectiveMinute(stop: Stop) = stop.minute + if (stop.minute == 0) 0 else delay
        fun timeAt(stop: Stop) = clock(effectiveMinute(stop))
        fun reached(stop: Stop) = minute >= effectiveMinute(stop)
        val nextStop get() = stops.firstOrNull { !reached(it) }
        val minutesToNext get() = nextStop?.let { effectiveMinute(it) - minute }
        val minutesRemaining get() = (stops.last().minute + delay - minute).coerceAtLeast(0)
        val fraction get() = (minute.toFloat() / (stops.last().minute + delay)).coerceIn(0f, 1f)
        fun toggleDelay(): Progress {
            val newDelay = if (delay == 0) 8 else 0
            return copy(
                minute = if (minute == 0) 0 else minute + newDelay - delay,
                delay = newDelay,
            )
        }

        val currentLeg get() = stops.indexOfLast(::reached).coerceIn(0, stops.lastIndex - 1)
        val legFraction: Float
            get() {
                val start = effectiveMinute(stops[currentLeg])
                val end = effectiveMinute(stops[currentLeg + 1])
                return ((minute - start).toFloat() / (end - start)).coerceIn(0f, 1f)
            }
        val speedKmh: Int
            get() {
                liveSpeedOverrideKmh?.let { return it }
                if (nextStop == null) return 0
                val speedFactor = min(legFraction / .20f, (1f - legFraction) / .16f).coerceIn(0f, 1f)
                val cruise = listOf(294, 254, 221, 110, 233)[currentLeg]
                return (speedFactor * (cruise - (minute % 7) * 2)).roundToInt()
            }
        val cafeOccupancy: Int?
            get() = if (nextStop == null) null else listOf(1, 2, 3, 2)[(minute / 9) % 4]

        fun tick() = copy(minute = nextStop?.let { min(minute + 2, effectiveMinute(it)) } ?: minute)

        fun advance() = copy(minute = nextStop?.let(::effectiveMinute) ?: minute)
    }


}
