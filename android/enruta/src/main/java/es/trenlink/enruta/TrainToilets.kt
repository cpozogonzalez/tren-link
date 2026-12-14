package es.trenlink.enruta

import kotlin.math.abs

internal const val ticketCoach = 5
internal const val ticketSeat = "12A"

// Approximate longitudinal positions taken from the coach plans, measured toward
// the higher-numbered coaches. They are used for routing, not to display metres.
private const val ticketPosition = ticketCoach + .735

internal enum class ToiletStatus { AVAILABLE, OCCUPIED, OUT_OF_SERVICE, UNKNOWN }

internal data class Toilet(
    val coach: Int,
    val index: Int,
    val offset: Double,
    val end: String,
    val accessible: Boolean = false,
) {
    val position get() = coach + offset

    fun status(progress: JourneyReading.Progress?): ToiletStatus {
        if (progress?.nextStop == null) return ToiletStatus.UNKNOWN
        return when ((progress.minute / 7 + coach + index * 2) % 8) {
            0 -> ToiletStatus.OUT_OF_SERVICE
            2, 3, 6 -> ToiletStatus.OCCUPIED
            else -> ToiletStatus.AVAILABLE
        }
    }
}

internal val toilets = listOf(
    Toilet(1, 0, .32, "Entre las dos salas de viajeros"),
    Toilet(2, 0, .14, "Extremo hacia el coche 1"),
    Toilet(2, 1, .10, "Extremo hacia el coche 1"),
    Toilet(3, 0, .89, "Extremo hacia la cafetería"),
    Toilet(3, 1, .85, "Extremo hacia la cafetería"),
    Toilet(5, 0, .12, "Extremo hacia la cafetería", accessible = true),
    Toilet(6, 0, .145, "Extremo hacia el coche 5"),
    Toilet(6, 1, .104, "Extremo hacia el coche 5"),
    Toilet(7, 0, .90, "Extremo hacia el coche 8"),
    Toilet(7, 1, .86, "Extremo hacia el coche 8"),
    Toilet(8, 0, .71, "En la zona de viajeros hacia la cabina"),
)

internal fun nearestAvailableToilet(progress: JourneyReading.Progress?): Toilet? =
    toilets.asSequence().filter { it.status(progress) == ToiletStatus.AVAILABLE }
        .minByOrNull { abs(it.position - ticketPosition) }

internal fun Toilet.towardsHigherCoaches() = position > ticketPosition
