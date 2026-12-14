package es.trenlink.enruta

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import org.json.JSONObject
import kotlin.math.min

private data class Place(val name: String, val coordinate: Offset, val right: Boolean = true)
private val places = listOf(
    Place("Madrid", Offset(-3.690886f, 40.406442f)),
    Place("Córdoba", Offset(-4.789453f, 37.888291f)),
    Place("Puente Genil", Offset(-4.821638f, 37.3579f), false),
    Place("Antequera", Offset(-4.56129f, 37.03344f)),
    Place("Granada", Offset(-3.609154f, 37.184038f)),
)
private fun JSONObject.lines(key: String): List<List<Offset>> {
    val lines = getJSONArray(key)
    return List(lines.length()) { i ->
        val points = lines.getJSONArray(i)
        List(points.length()) { j ->
            val p = points.getJSONArray(j)
            Offset(p.getDouble(0).toFloat(), p.getDouble(1).toFloat())
        }
    }
}

@Composable
internal fun GeographicMap(progress: JourneyReading.Progress, strings: UiStrings = stringsFor(0)) {
    val context = LocalContext.current
    val data = remember(context) {
        val json = JSONObject(context.assets.open("madrid-granada.json").bufferedReader().use { it.readText() })
        listOf("admin", "regions", "roads", "waters", "rail").associateWith(json::lines)
    }
    val rail = data.getValue("rail")
    val lengths = remember(rail) {
        rail.map { leg ->
            leg.zipWithNext().runningFold(0f) { length, (start, end) ->
                length + Offset((end.x - start.x) * .78f, end.y - start.y).getDistance()
            }
        }
    }
    val leg = rail[progress.currentLeg]
    val cumulative = lengths[progress.currentLeg]
    val travelled = cumulative.last() * progress.legFraction
    val nextPoint = cumulative.indexOfFirst { it > travelled }
    val marker = if (nextPoint < 0) leg.last() else {
        val segmentStart = cumulative[nextPoint - 1]
        val segmentFraction = (travelled - segmentStart) / (cumulative[nextPoint] - segmentStart)
        leg[nextPoint - 1] + (leg[nextPoint] - leg[nextPoint - 1]) * segmentFraction
    }
    var zoomed by rememberSaveable { mutableStateOf(false) }
    val purple = Color(0xFF5B064B)
    BoxWithConstraints(Modifier.fillMaxWidth().height(270.dp).clipToBounds()) {
        val center = if (zoomed) marker else Offset(-4.3f, 38.72f)
        val factor = min(maxWidth.value / 2.85f, maxHeight.value / 4.15f) * if (zoomed) 2.4f else 1f
        fun dpX(p: Offset) = maxWidth / 2 + (p.x - center.x).times(factor * .78f).dp
        fun dpY(p: Offset) = maxHeight / 2 - (p.y - center.y).times(factor).dp

        Canvas(Modifier.fillMaxSize().background(Color(0xFFF4F0E7))) {
            fun project(p: Offset) = Offset(dpX(p).toPx(), dpY(p).toPx())
            fun layer(lines: List<List<Offset>>, tint: Color, width: Float) {
                val path = Path()
                for (line in lines) {
                    val first = project(line.first())
                    path.moveTo(first.x, first.y)
                    for (i in 1 until line.size) {
                        val point = project(line[i])
                        path.lineTo(point.x, point.y)
                    }
                }
                drawPath(path, tint, style = Stroke(width.dp.toPx()))
            }
            layer(data.getValue("admin"), Color(0xFF9EAAB6), 1f)
            layer(data.getValue("regions"), Color(0xFFD8CCBB), .65f)
            layer(data.getValue("roads"), Color(0xFFE0D4C0), .8f)
            layer(data.getValue("waters"), Color(0xFFA8D4E1), 1f)
            layer(rail, Color.White, 5f)
            layer(rail, purple, 2.5f)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = 11.dp.toPx()
                typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            }
            for (place in places) {
                val point = project(place.coordinate)
                drawCircle(Color.White, 4.dp.toPx(), point)
                drawCircle(purple, 2.4.dp.toPx(), point)
                val labelX = if (place.right) point.x + 7.dp.toPx() else point.x - paint.measureText(place.name) - 7.dp.toPx()
                val labelY = point.y + 3.dp.toPx()
                drawIntoCanvas {
                    paint.style = Paint.Style.STROKE
                    paint.strokeWidth = 3.dp.toPx()
                    paint.color = android.graphics.Color.WHITE
                    it.nativeCanvas.drawText(place.name, labelX, labelY, paint)
                    paint.style = Paint.Style.FILL
                    paint.color = 0xFF222222.toInt()
                    it.nativeCanvas.drawText(place.name, labelX, labelY, paint)
                }
            }
        }
        Image(
            painterResource(R.drawable.ic_train_marker_base_selected_clear),
            "Posición simulada del tren",
            Modifier.offset(x = dpX(marker) - 14.dp, y = dpY(marker) - 14.dp).size(28.dp),
        )
        FilledTonalButton(
            onClick = { zoomed = !zoomed },
            modifier = Modifier.align(Alignment.TopStart).padding(6.dp),
        ) { Text(if (zoomed) strings.viewFullRoute else strings.zoomToTrain) }
        Text(
            "© OpenStreetMap · Natural Earth",
            Modifier.align(Alignment.BottomEnd).background(Color.White.copy(alpha = .94f), CircleShape)
                .padding(horizontal = 8.dp, vertical = 3.dp),
            style = MaterialTheme.typography.labelSmall,
        )
    }
}
