package es.trenlink.enruta

import android.os.Bundle
import android.os.Build
import android.os.SystemClock
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import es.trenlink.pa.TrainState
import es.trenlink.pa.TrainStatus

private val Paper = Color(0xFFF6F6F8)
private val Ink = Color(0xFF0F0F0F)
private val Purple = Color(0xFF5B064B)
private val Lilac = Color(0xFFF3E8F0)
private val Muted = Color(0xFF676C73)
private val Line = Color(0xFFD8DDE4)
private val StopGrey = Color(0xFF7E899A)
private val RenfeSans = FontFamily(
    Font(R.font.renfe_sans_regular),
    Font(R.font.renfe_sans_medium, FontWeight.Medium),
    Font(R.font.renfe_sans_bold, FontWeight.Bold),
)
private val renfeTypography = Typography().let {
    it.copy(
        headlineMedium = it.headlineMedium.copy(fontFamily = RenfeSans),
        headlineSmall = it.headlineSmall.copy(fontFamily = RenfeSans),
        titleLarge = it.titleLarge.copy(fontFamily = RenfeSans),
        titleMedium = it.titleMedium.copy(fontFamily = RenfeSans),
        bodyLarge = it.bodyLarge.copy(fontFamily = RenfeSans),
        bodyMedium = it.bodyMedium.copy(fontFamily = RenfeSans),
        labelMedium = it.labelMedium.copy(fontFamily = RenfeSans),
        labelLarge = it.labelLarge.copy(fontFamily = RenfeSans),
        labelSmall = it.labelSmall.copy(fontFamily = RenfeSans),
    )
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            MaterialTheme(colorScheme = lightColorScheme(
                primary = Purple, onPrimary = Color.White, surface = Color.White,
                onSurface = Ink, background = Paper, onBackground = Ink,
                secondaryContainer = Lilac, onSecondaryContainer = Purple,
                outline = StopGrey, outlineVariant = Line,
            ), typography = renfeTypography) {
                RouteDemo(onClose = ::finish)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
private fun RouteDemo(onClose: () -> Unit) {

    var minute by rememberSaveable { mutableIntStateOf(0) }
    var delay by rememberSaveable { mutableIntStateOf(0) }
    var accelerated by rememberSaveable { mutableStateOf(false) }
    var showStops by rememberSaveable { mutableStateOf(true) }
    var page by rememberSaveable { mutableStateOf("ticket") }
    var liveEnabled by rememberSaveable { mutableStateOf(true) }
    var notificationDenied by rememberSaveable { mutableStateOf(false) }
    var picoDetected by remember { mutableStateOf(false) }
    val context = LocalContext.current
    val notifications = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        liveEnabled = granted && JourneyLiveUpdate.allowed(context)
        notificationDenied = !liveEnabled
    }
    var liveSpeedOverride by rememberSaveable { mutableStateOf<Int?>(null) }
    var liveStatusLabel by rememberSaveable { mutableStateOf<String?>(null) }
    val reading = JourneyReading.Progress(minute, delay, liveSpeedOverride, liveStatusLabel)
    val progress = reading
    lateinit var paRef: Announcements
    val pa = rememberAnnouncements { announcement ->
        // BLE callbacks also run when the lock screen pauses composition.
        if (liveEnabled && progress.nextStop != null) {
            JourneyLiveUpdate.publish(context, progress, announcement, paRef.language)
        }
    }
    paRef = pa
    val s = stringsFor(pa.language)
    // Automatically enable Live Update when opening the app
    LaunchedEffect(Unit) {
        if (JourneyLiveUpdate.allowed(context)) {
            liveEnabled = true
            notificationDenied = false
        } else if (Build.VERSION.SDK_INT >= 33) {
            notifications.launch(JourneyLiveUpdate.notificationPermission)
        }
    }
    // Track live Pico 2 W packet presence (green if seen within last 10 s, grey otherwise)
    LaunchedEffect(pa.lastPacketAtMs) {
        while (true) {
            val last = pa.lastPacketAtMs
            val active = last > 0L && (SystemClock.elapsedRealtime() - last) <= 10_000L
            picoDetected = active
            if (!active) break
            kotlinx.coroutines.delay(2000L)
        }
    }
    // Sync simulation with live TrainStatus from the interventor via Pico 2 W BLE
    LaunchedEffect(pa.trainStatus, pa.language) {
        val ts = pa.trainStatus ?: return@LaunchedEffect
        liveSpeedOverride = ts.speedKmh
        liveStatusLabel = localizedTrainState(ts.state, pa.language)
        val newDelay = ts.delayMinutes
        delay = newDelay
        if (ts.nextStopIndex in 0..stops.lastIndex) {
            val idx = ts.nextStopIndex
            minute = if (idx == 0) {
                0
            } else {
                val prevMin = stops[idx - 1].minute + if (idx - 1 == 0) 0 else newDelay
                val targetMin = stops[idx].minute + newDelay
                val legProgress = when {
                    ts.state == TrainState.EN_ESTACION -> 0.98f
                    ts.state == TrainState.LLEGANDO -> 0.80f
                    ts.state == TrainState.RETRASADO && ts.hasSpeedRestriction && idx == 1 -> 0.85f
                    ts.state == TrainState.RETRASADO && ts.hasSpeedRestriction && idx == 5 -> 0.62f
                    ts.state == TrainState.PARADO && idx == 1 -> 0.58f
                    else -> 0.50f
                }
                (prevMin + ((targetMin - prevMin) * legProgress).toInt()).coerceIn(prevMin, targetMin - 1)
            }
        }
        val stopped = ts.state == TrainState.PARADO ||
            ts.state == TrainState.DETENIDO_INCIDENCIA ||
            ts.state == TrainState.EN_ESTACION ||
            ts.speedKmh == 0
        if (stopped) {
            accelerated = false
        } else if (progress.nextStop != null) {
            accelerated = true
        }
    }
    // Sync simulation with PA announcements from the interventor (only when live TrainStatus is absent)
    LaunchedEffect(pa.latestId) {
        val es = pa.latestEs ?: return@LaunchedEffect
        val lower = es.lowercase()
        if (pa.trainStatus != null) return@LaunchedEffect
        val delayMatch = Regex("""(\d{1,3})\s*(?:min|minutos?)""").find(lower)
        if (delayMatch != null && (lower.contains("retraso") || lower.contains("demora"))) {
            delay = delayMatch.groupValues[1].toIntOrNull()?.coerceIn(0, 999) ?: delay
        }
        when {
            Regex("""\b(parado|detenido|aver[ií]a|interrumpid[oa])\b""").containsMatchIn(lower) -> {
                accelerated = false
                liveSpeedOverride = 0
                liveStatusLabel = stringsFor(pa.language).stoppedByNotice
            }
            Regex("""\b(reanuda|reanudamos|en marcha|contin[uú]a|sin retraso)\b""").containsMatchIn(lower) -> {
                liveSpeedOverride = null
                liveStatusLabel = localizedTrainState(TrainState.EN_MARCHA, pa.language)
                if (lower.contains("sin retraso")) delay = 0
                if (progress.nextStop != null) accelerated = true
            }
        }
    }
    LaunchedEffect(accelerated, minute, delay) {
        if (accelerated && progress.nextStop != null) {
            kotlinx.coroutines.delay(750L)
            val advanced = progress.tick()
            minute = advanced.minute
            if (advanced.nextStop == null) {
                accelerated = false
                liveEnabled = false
            }
        }
    }
    LaunchedEffect(liveEnabled, progress, pa.language) {
        if (liveEnabled && progress.nextStop != null) JourneyLiveUpdate.publish(context, progress, pa.latest, pa.language)
        else JourneyLiveUpdate.cancel(context)
    }
    if (page == "ticket") {
        TicketDetail(pa, picoDetected = picoDetected, onClose = onClose, onFollow = {
            page = "route"
            liveEnabled = JourneyLiveUpdate.allowed(context)
            notificationDenied = !liveEnabled
            accelerated = progress.nextStop != null
        })
        return
    }

    val goBack = { page = "ticket" }
    BackHandler(onBack = goBack)

    Scaffold(containerColor = Paper) { insets ->
        Box(Modifier.fillMaxSize().padding(insets), contentAlignment = Alignment.TopCenter) {
            Column(
                Modifier.widthIn(max = 560.dp).fillMaxWidth()
                    .verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    IconButton(onClick = goBack) {
                        Icon(painterResource(R.drawable.ic_arrow_back_black_24), "Volver al billete")
                    }
                    Box(Modifier.size(34.dp, 50.dp).background(Purple, RoundedCornerShape(8.dp)),
                        contentAlignment = Alignment.Center) {
                        Text("MZA", color=Color.White, style=MaterialTheme.typography.labelSmall)
                    }
                    Text(s.enRuta, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                    Spacer(Modifier.weight(1f))
                    Icon(
                        painterResource(R.drawable.ic_live_broadcast),
                        contentDescription = if (picoDetected) "Pico 2 W detectada" else "Sin señal Pico 2 W",
                        modifier = Modifier.size(26.dp),
                        tint = if (picoDetected) Color(0xFF08783F) else Color(0xFF9AA3AE),
                    )
                }
                AnnouncementPanel(pa)
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        TrackingMap(reading, pa.trainStatus, pa.language, s, showStops) { showStops = !showStops }
                        if (showStops) RouteCard(reading, s)
                        if (notificationDenied) Text(s.enableNotifHint, color = Muted)
                    }
            }
        }
    }
}

@Composable
internal fun Panel(content: @Composable ColumnScope.() -> Unit) {
    Surface(Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp), border = BorderStroke(1.dp, Line)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp), content = content)
    }
}

@Composable
private fun TrackingMap(
    progress: JourneyReading.Progress,
    liveStatus: TrainStatus?,
    langIndex: Int,
    s: UiStrings,
    showStops: Boolean,
    onRoute: () -> Unit,
) {
    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp))) {
        Column {
            GeographicMap(progress, s)
            Panel {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Image(painterResource(R.drawable.logo_ave_m), "AVE", Modifier.width(45.dp))
                    Text("DEMO", color = Muted, fontWeight = FontWeight.Medium)
                    Spacer(Modifier.weight(1f))
                    val late = progress.delay > 0
                    Text(
                        if (late) "+${progress.delay} min" else s.onTime,
                        Modifier.background(if (late) Color(0xFFFAEFD8) else Color(0xFFE7F3E9), RoundedCornerShape(8.dp))
                            .padding(horizontal = 9.dp, vertical = 5.dp),
                        color = if (late) Color(0xFF974400) else Color(0xFF206138),
                        fontWeight = FontWeight.Medium,
                    )
                }
                liveStatus?.let { ts ->
                    val flags = buildList {
                        if (ts.inTunnel) add(s.flagTunnel)
                        if (ts.hasSpeedRestriction) add(s.flagTsr)
                        if (ts.doorsOpen) add(s.flagDoorsOpen)
                    }
                    val isAlert = ts.state == TrainState.PARADO || ts.state == TrainState.DETENIDO_INCIDENCIA
                    Surface(
                        color = if (isAlert) Color(0xFFFAEFD8) else MaterialTheme.colorScheme.secondaryContainer,
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(Modifier.padding(horizontal = 12.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "${s.liveStatusPrefix} · ${localizedTrainState(ts.state, langIndex)}",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                color = if (isAlert) Color(0xFF974400) else MaterialTheme.colorScheme.onSecondaryContainer,
                            )
                            if (flags.isNotEmpty()) {
                                Text(
                                    flags.joinToString(" · "),
                                    style = MaterialTheme.typography.labelMedium,
                                    color = if (isAlert) Color(0xFF974400) else MaterialTheme.colorScheme.onSecondaryContainer,
                                )
                            }
                        }
                    }
                }
                val nextStop = progress.nextStop
                Text(if (nextStop == null) s.arrivedDestination else s.nextStop, color = Muted)
                Text(
                    nextStop?.name ?: stops.last().name,
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                )
                StopProgress(progress)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(painterResource(R.drawable.ic_clock_no_filled), null, Modifier.size(20.dp), tint = Purple)
                    Text("${s.arrivalAt} ${progress.timeAt(stops.last())}", color = Muted)
                }
                Text(
                    progress.minutesToNext?.let { "$it ${s.minToNext} · ${progress.minutesRemaining} ${s.minToDest}" }
                        ?: s.simFinished,
                    style = MaterialTheme.typography.bodyMedium, color = Muted,
                )
                Text(
                    "${s.speed} · ${progress.speedKmh} km/h" + (progress.liveStatusLabel?.let { " · $it" } ?: ""),
                    color = Muted,
                )
                TextButton(onClick = onRoute) { Text(if (showStops) s.hideRoute else s.showRoute) }
            }
        }
    }
}

@Composable
private fun StopProgress(progress: JourneyReading.Progress) {
    Canvas(Modifier.fillMaxWidth().height(28.dp)) {
        val y = size.height / 2
        fun x(index: Int) = 9.dp.toPx() + (size.width - 18.dp.toPx()) * index / stops.lastIndex
        val next = progress.nextStop?.let(stops::indexOf)
        drawLine(Line, Offset(x(0), y), Offset(x(stops.lastIndex), y), 3.dp.toPx())
        if (next != null) drawLine(Purple, Offset(x(next), y), Offset(x(stops.lastIndex), y), 3.dp.toPx())
        stops.forEachIndexed { index, stop ->
            val center = Offset(x(index), y)
            val selected = index == next
            if (selected) drawCircle(Purple.copy(alpha = .15f), 9.dp.toPx(), center)
            drawCircle(if (progress.reached(stop)) StopGrey else Purple, 5.5.dp.toPx(), center)
            if (!selected) drawCircle(Color.White, 2.dp.toPx(), center)
        }
    }
}

@Composable
private fun RouteCard(progress: JourneyReading.Progress, s: UiStrings) {
    Panel {
        Text(s.routeStops, style = MaterialTheme.typography.titleLarge)
        stops.forEachIndexed { index, stop ->
            val highlighted = progress.nextStop == stop
            val visited = progress.reached(stop)
            Row(
                Modifier.fillMaxWidth().heightIn(min = 40.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Canvas(Modifier.size(20.dp, 40.dp)) {
                    val middle = size.height / 2
                    val x = size.width / 2
                    val line = if (visited) Purple else Line
                    if (index > 0) drawLine(line, Offset(x, 0f), Offset(x, middle), 2.dp.toPx())
                    if (index < stops.lastIndex) drawLine(Line, Offset(x, middle), Offset(x, size.height), 2.dp.toPx())
                    drawCircle(if (visited || highlighted) Purple else Line, 5.dp.toPx())
                    if (highlighted) drawCircle(Color.White, 2.5.dp.toPx())
                }
                Text(
                    stop.name, Modifier.weight(1f).padding(horizontal = 7.dp),
                    fontWeight = if (highlighted) FontWeight.Bold else FontWeight.Normal,
                )
                Text(progress.timeAt(stop), color = if (highlighted) Purple else Muted)
            }
        }
    }
}
