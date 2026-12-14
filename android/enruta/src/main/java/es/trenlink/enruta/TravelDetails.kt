package es.trenlink.enruta

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.ui.layout.ContentScale
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

private val accent = Color(0xFF5B064B)
private val tint = Color(0xFFF3E8F0)
private val paper = Color(0xFFF6F6F8)

@Composable
internal fun TravelDetailPage(title: String, onClose: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    BackHandler(onBack = onClose)
    Scaffold(containerColor = paper) { insets ->
        Box(Modifier.fillMaxSize().padding(insets), contentAlignment = Alignment.TopCenter) {
            Column(Modifier.widthIn(max = 560.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    IconButton(onClick = onClose) {
                        Icon(painterResource(R.drawable.ic_arrow_back_black_24), "Volver")
                    }
                    Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                }
                content()
            }
        }
    }
}

@Composable
internal fun TicketDetail(pa: Announcements, onClose: () -> Unit, onFollow: () -> Unit, onTrain: () -> Unit) {
    TravelDetailPage("Tu billete", onClose) {
        Panel {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Image(painterResource(R.drawable.logo_ave_m), "AVE")
                Spacer(Modifier.weight(1f))
                Text("Billete de demostración", color = accent, style = MaterialTheme.typography.labelLarge)
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(clock(0), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                    Text(stops.first().name, style = MaterialTheme.typography.bodyMedium)
                }
                Text("→", Modifier.padding(horizontal = 10.dp), style = MaterialTheme.typography.headlineSmall)
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                    Text(clock(stops.last().minute), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                    Text(stops.last().name, textAlign = TextAlign.End, style = MaterialTheme.typography.bodyMedium)
                }
            }
            Box(Modifier.fillMaxWidth().padding(vertical = 4.dp), contentAlignment = Alignment.Center) {
                Icon(painterResource(R.drawable.ic_qrcode), null, Modifier.size(92.dp), tint = Color(0xFF222222))
                Text("DEMO", Modifier.background(accent, RoundedCornerShape(4.dp)).padding(horizontal = 16.dp, vertical = 4.dp),
                    color = Color.White, fontWeight = FontWeight.Bold)
            }
            Text("Sin validez para viajar", Modifier.fillMaxWidth(), color = accent,
                textAlign = TextAlign.Center, fontWeight = FontWeight.Bold)
            DashedRule()
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                TicketField("Tren", "AVE 02076")
                TicketField("Coche", ticketCoach.toString())
                TicketField("Plaza", ticketSeat)
            }
            Text("Localizador   DEMO-AVE", style = MaterialTheme.typography.bodyMedium, color = accent)
        }
        AnnouncementPanel(pa)
        Button(onClick = onFollow, modifier = Modifier.fillMaxWidth()) { Text("Seguir viaje") }
        OutlinedButton(onClick = onTrain, modifier = Modifier.fillMaxWidth()) { Text("Ver plano del tren") }
    }
}

@Composable
private fun TicketField(label: String, value: String) {
    Column {
        Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
    }
}

@Composable
private fun DashedRule() {
    Canvas(Modifier.fillMaxWidth().height(16.dp)) {
        val step = 9.dp.toPx()
        var x = 0f
        while (x < size.width) {
            drawLine(Color(0xFFD8DDE4), Offset(x, center.y), Offset((x + step / 2).coerceAtMost(size.width), center.y))
            x += step
        }
    }
}

private val seatColor = Color(0xFF006B70)
private val routeColor = Color(0xFF235E3B)
private val toiletsByCoach = toilets.groupBy(Toilet::coach)

private val coachPlans = listOf(
    R.drawable.s103_coche_1, R.drawable.s103_coche_2, R.drawable.s103_coche_3, R.drawable.s103_coche_4,
    R.drawable.s103_coche_5, R.drawable.s103_coche_6, R.drawable.s103_coche_7, R.drawable.s103_coche_8,
)

private val verticalCoachPlans = listOf(
    R.drawable.s103_vertical_coche_1, R.drawable.s103_vertical_coche_2,
    R.drawable.s103_vertical_coche_3, R.drawable.s103_vertical_coche_4,
    R.drawable.s103_vertical_coche_5, R.drawable.s103_vertical_coche_6,
    R.drawable.s103_vertical_coche_7, R.drawable.s103_vertical_coche_8,
)

// Centres of the WC pictograms in the Renfe images, by coach and bathroom index.
private val toiletMarkers = mapOf(
    1 to listOf(Offset(.785f, .682f)),
    2 to listOf(Offset(.785f, .851f), Offset(.785f, .892f)),
    3 to listOf(Offset(.215f, .110f), Offset(.215f, .151f)),
    5 to listOf(Offset(.785f, .877f)),
    6 to listOf(Offset(.785f, .857f), Offset(.785f, .895f)),
    7 to listOf(Offset(.215f, .101f), Offset(.215f, .139f)),
    8 to listOf(Offset(.215f, .294f)),
)

@Composable
internal fun TrainSection(progress: JourneyReading.Progress?, accelerated: Boolean, onPause: () -> Unit) {
    var selected by rememberSaveable { mutableIntStateOf(ticketCoach) }
    var enlarged by rememberSaveable { mutableStateOf(false) }
    var showArchive by rememberSaveable { mutableStateOf(false) }
    val speed = progress?.speedKmh
    val closest = nearestAvailableToilet(progress)
    val plan = painterResource(verticalCoachPlans[selected - 1])
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("Tu tren", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            Spacer(Modifier.weight(1f))
            Image(painterResource(R.drawable.logo_ave_m), "AVE", Modifier.width(45.dp))
            Text("S-103", color = accent)
        }
        Text(if (progress == null) "Esperando datos de la baliza"
            else "Datos simulados · Actualizado a las ${clock(progress.minute)}", style = MaterialTheme.typography.bodyMedium)
        Row(Modifier.fillMaxWidth().background(tint, RoundedCornerShape(14.dp)).padding(12.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Column(Modifier.weight(1f)) {
                Text("Velocidad", color = accent, style = MaterialTheme.typography.labelLarge)
                Text(speed?.let { "$it km/h" } ?: "—", color = accent,
                    style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            }
            Column(Modifier.weight(1f)) {
                Text("Wi-Fi a bordo", color = accent, style = MaterialTheme.typography.labelLarge)
                Text(if (progress == null) "Sin datos" else "Disponible", style = MaterialTheme.typography.titleMedium)
            }
        }
        if (accelerated) TextButton(onClick = onPause) { Text("Pausar simulación") }
        Text("Plano del AVE Serie 103", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        CoachSelector(selected, progress, closest) { selected = it }
        Surface(color = Color(0xFFE0EEFD), shape = RoundedCornerShape(8.dp)) {
            Text("↑   Sentido de la marcha   ↑", Modifier.fillMaxWidth().padding(6.dp),
                color = Color(0xFF1E5290), textAlign = TextAlign.Center,
                style = MaterialTheme.typography.labelLarge)
        }
        HorizontalDivider()
        Text(if (selected == 4) "Coche 4 · Cafetería" else "Coche $selected",
            style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        if (selected == ticketCoach) Text("Tu plaza · $ticketSeat", color = seatColor, fontWeight = FontWeight.Bold)
        ToiletDirections(progress, closest, selected) { selected = it }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            TextButton(onClick = { enlarged = true }) { Text("Ampliar plano") }
            TextButton(onClick = { showArchive = true }) { Text("Ver anterior") }
        }
        ToiletLegend()
        Box(Modifier.fillMaxWidth().background(paper, RoundedCornerShape(12.dp)).padding(8.dp),
            contentAlignment = Alignment.Center) {
            VerticalCoachPlan(plan, selected, progress, closest, Modifier.widthIn(max = 280.dp).fillMaxWidth())
        }
        if (selected == 4) {
            Occupancy(progress?.cafeOccupancy, "Ocupación de la cafetería")
        }
        val coachToilets = toiletsByCoach[selected].orEmpty()
        if (coachToilets.isEmpty()) Text("Este coche no tiene baño.")
        coachToilets.forEach { toilet ->
            val state = toilet.status(progress)
            val title = when {
                toilet.accessible -> "Baño PMR"
                coachToilets.size > 1 -> "Baño estándar ${toilet.index + 1}"
                else -> "Baño estándar"
            }
            ListItem(
                headlineContent = { Text(title, fontWeight = FontWeight.Medium) },
                supportingContent = { Text(toilet.end) },
                trailingContent = { Text(state.label, color = state.color, style = MaterialTheme.typography.labelLarge) },
            )
        }
        if (selected != 4) TextButton(onClick = { selected = 4 }) { Text("Ir a cafetería · Coche 4") }
        if (selected != ticketCoach) TextButton(onClick = { selected = ticketCoach }) { Text("Ir a baño PMR · Coche 5") }
    }
    if (enlarged || showArchive) {
        AlertDialog(
            onDismissRequest = { enlarged = false; showArchive = false },
            title = { Text(if (showArchive) "Plano anterior · Coche $selected" else "Plano · Coche $selected") },
            text = {
                if (showArchive) {
                    val archive = if (selected == ticketCoach) R.drawable.s103_coche_5_plaza else coachPlans[selected - 1]
                    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
                        Image(painterResource(archive), "Plano anterior del coche $selected", Modifier.width(850.dp))
                    }
                } else {
                    Column(Modifier.fillMaxWidth().heightIn(max = 460.dp).verticalScroll(rememberScrollState()),
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        ToiletLegend()
                        VerticalCoachPlan(plan, selected, progress, closest, Modifier.fillMaxWidth())
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { enlarged = false; showArchive = false }) { Text("Cerrar") }
            },
        )
    }
}

@Composable
private fun CoachSelector(
    selected: Int,
    progress: JourneyReading.Progress?,
    closest: Toilet?,
    onSelect: (Int) -> Unit,
) {
    val list = rememberLazyListState(initialFirstVisibleItemIndex = (8 - selected - 1).coerceAtLeast(0))
    LaunchedEffect(selected) {
        val index = 8 - selected
        if (list.layoutInfo.visibleItemsInfo.none { it.index == index }) {
            list.scrollToItem((index - 1).coerceAtLeast(0))
        }
    }
    LazyRow(Modifier.fillMaxWidth().selectableGroup(), state = list,
        horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        items((8 downTo 1).toList(), key = { it }) { coach ->
            val isSelected = selected == coach
            val bathrooms = toiletsByCoach[coach].orEmpty()
            val description = buildList {
                add("Coche $coach")
                if (coach == 4) add("Cafetería")
                if (coach == ticketCoach) add("Tu plaza $ticketSeat")
                addAll(bathrooms.map { "${if (it.accessible) "Baño PMR" else "Baño"}: ${it.status(progress).label}" })
                if (closest?.coach == coach) add("Baño disponible más cercano")
            }.joinToString(", ")
            Surface(
                modifier = Modifier.selectable(isSelected, role = Role.Tab, onClick = { onSelect(coach) })
                    .semantics { contentDescription = description },
                shape = RoundedCornerShape(10.dp),
                color = if (isSelected) tint else paper,
                border = BorderStroke(if (isSelected) 2.dp else 1.dp,
                    if (isSelected) accent else Color(0xFFABB1BE)),
            ) {
                Column(Modifier.defaultMinSize(minWidth = 72.dp).padding(horizontal = 10.dp, vertical = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("Coche $coach", style = MaterialTheme.typography.labelLarge,
                        color = if (isSelected) accent else Color(0xFF24252B))
                    Row(Modifier.heightIn(min = 16.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        bathrooms.forEach {
                            val state = it.status(progress)
                            Text(state.symbol, color = state.color, style = MaterialTheme.typography.labelSmall,
                                fontWeight = FontWeight.Bold)
                        }
                        if (coach == 4) Icon(painterResource(R.drawable.ic_coffee), null, Modifier.size(15.dp), tint = accent)
                    }
                }
            }
        }
    }
}

private val ToiletStatus.label get() = when (this) {
    ToiletStatus.AVAILABLE -> "Disponible"
    ToiletStatus.OCCUPIED -> "Ocupado"
    ToiletStatus.OUT_OF_SERVICE -> "Fuera de servicio"
    ToiletStatus.UNKNOWN -> "Sin datos"
}
private val ToiletStatus.color get() = when (this) {
    ToiletStatus.AVAILABLE -> routeColor
    ToiletStatus.OCCUPIED -> Color(0xFF894700)
    ToiletStatus.OUT_OF_SERVICE -> Color(0xFF9A2D35)
    ToiletStatus.UNKNOWN -> Color(0xFF676C73)
}

private val ToiletStatus.symbol get() = when (this) {
    ToiletStatus.AVAILABLE -> "✓"
    ToiletStatus.OCCUPIED -> "●"
    ToiletStatus.OUT_OF_SERVICE -> "×"
    ToiletStatus.UNKNOWN -> "?"
}

@Composable
private fun ToiletLegend() {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text("Baños del coche · PMR = adaptado", style = MaterialTheme.typography.labelMedium)
        ToiletStatus.entries.chunked(2).forEach { pair ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                pair.forEach { status ->
                    Text("${status.symbol} ${status.label}", Modifier.weight(1f), color = status.color,
                        style = MaterialTheme.typography.labelMedium)
                }
            }
        }
    }
}

@Composable
private fun VerticalCoachPlan(
    plan: Painter,
    coach: Int,
    progress: JourneyReading.Progress?,
    closest: Toilet?,
    modifier: Modifier,
) {
    BoxWithConstraints(modifier.aspectRatio(plan.intrinsicSize.width / plan.intrinsicSize.height)) {
        Image(plan, "Plano vertical del coche $coach", Modifier.matchParentSize(), contentScale = ContentScale.FillBounds)
        if (coach == ticketCoach && closest != null) {
            Canvas(Modifier.matchParentSize()) {
                val towardBottom = !closest.towardsHigherCoaches()
                val x = size.width / 2
                val endY = size.height * if (closest.coach == coach) .877f else if (towardBottom) .97f else .03f
                val tip = 6.dp.toPx()
                val tail = endY + if (towardBottom) -tip else tip
                val end = Offset(x, endY)
                drawLine(routeColor, Offset(x, size.height * .266f), end, 2.dp.toPx(), StrokeCap.Round)
                drawLine(routeColor, Offset(x-tip, tail), end, 2.dp.toPx(), StrokeCap.Round)
                drawLine(routeColor, Offset(x+tip, tail), end, 2.dp.toPx(), StrokeCap.Round)
            }
        }
        toiletsByCoach[coach].orEmpty().zip(toiletMarkers[coach].orEmpty()).forEach { (toilet, point) ->
            val status = toilet.status(progress)
            val label = if (toilet.accessible) "PMR" else "WC"
            val markerWidth = if (toilet.accessible) 55.dp else 43.dp
            val markerHeight = 24.dp
            Surface(
                Modifier.offset(x = maxWidth * point.x - markerWidth / 2, y = maxHeight * point.y - markerHeight / 2)
                    .size(markerWidth, markerHeight)
                    .semantics { contentDescription = "$label ${toilet.index + 1}, ${status.label}" },
                shape = RoundedCornerShape(6.dp), color = status.color, contentColor = Color.White,
                border = BorderStroke(if (toilet == closest) 2.dp else 1.dp, Color.White),
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Text("$label ${status.symbol}", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
private fun ToiletDirections(
    progress: JourneyReading.Progress?,
    closest: Toilet?,
    selected: Int,
    onSelect: (Int) -> Unit,
) {
    Column(
        Modifier.fillMaxWidth().background(Color(0xFFE9F4EC), RoundedCornerShape(12.dp)).padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text("Desde tu plaza $ticketSeat", color = routeColor, style = MaterialTheme.typography.labelLarge)
        if (closest == null) {
            Text(
                if (progress?.nextStop == null) "Sin datos de disponibilidad de los baños"
                else "No hay baños disponibles ahora",
                style = MaterialTheme.typography.bodyMedium,
            )
        } else {
            val higher = closest.towardsHigherCoaches()
            val arrow = if (higher) "↑" else "↓"
            val type = if (closest.accessible) "Baño PMR" else "Baño estándar"
            val heading = "$type disponible · Coche ${closest.coach}"
            Text(if (selected == ticketCoach) "$arrow  $heading" else heading, color = routeColor,
                fontWeight = FontWeight.Bold, style = MaterialTheme.typography.bodyLarge)
            Text(
                if (closest.coach == ticketCoach) "Ve por el pasillo hacia la cafetería. El baño está antes de entrar al coche 4."
                else "Ve por el pasillo hacia el coche ${if (higher) 6 else 4} y continúa hasta el coche ${closest.coach}. ${closest.end}.",
                style = MaterialTheme.typography.bodyMedium,
            )
            if (selected != closest.coach) {
                TextButton(onClick = { onSelect(closest.coach) }) { Text("Ver coche ${closest.coach}") }
            }
        }
    }
}

@Composable
private fun Occupancy(level: Int?, title: String) {
    val label = when (level) { 1 -> "Baja"; 2 -> "Media"; 3 -> "Alta"; else -> "Sin datos" }
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(title, style = MaterialTheme.typography.labelLarge)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            repeat(3) { index ->
                val filled = index < (level ?: 0)
                Icon(
                    painterResource(if (filled) R.drawable.ic_user_filled else R.drawable.ic_user_no_filled),
                    null, Modifier.size(19.dp), tint = if (filled) accent else Color(0xFF828791),
                )
            }
            Text(label, color = accent, fontWeight = FontWeight.Medium)
        }
    }
}
