package es.trenlink.enruta

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

private val accent = Color(0xFF5B064B)
private val tint = Color(0xFFF3E8F0)
private val paper = Color(0xFFF6F6F8)

@Composable
internal fun TravelDetailPage(
    title: String,
    onClose: () -> Unit,
    picoDetected: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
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
                    Spacer(Modifier.weight(1f))
                    Icon(
                        painterResource(R.drawable.ic_live_broadcast),
                        contentDescription = if (picoDetected) "Pico 2 W detectada" else "Sin señal Pico 2 W",
                        modifier = Modifier.size(26.dp),
                        tint = if (picoDetected) Color(0xFF08783F) else Color(0xFF9AA3AE),
                    )
                }
                content()
            }
        }
    }
}

@Composable
internal fun TicketDetail(pa: Announcements, picoDetected: Boolean, onClose: () -> Unit, onFollow: () -> Unit) {
    val s = stringsFor(pa.language)
    TravelDetailPage(s.yourTicket, onClose, picoDetected = picoDetected) {
        Panel {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Image(painterResource(R.drawable.logo_ave_m), "AVE")
                Spacer(Modifier.weight(1f))
                Text(s.demoTicket, color = accent, style = MaterialTheme.typography.labelLarge)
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
            Text(s.notValidForTravel, Modifier.fillMaxWidth(), color = accent,
                textAlign = TextAlign.Center, fontWeight = FontWeight.Bold)
            DashedRule()
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                TicketField(s.train, "AVE 02076")
                TicketField(s.coach, ticketCoach.toString())
                TicketField(s.seat, ticketSeat)
            }
            Text("${s.locator}   DEMO-AVE", style = MaterialTheme.typography.bodyMedium, color = accent)
        }
        AnnouncementPanel(pa)
        Button(onClick = onFollow, modifier = Modifier.fillMaxWidth()) { Text(s.enRuta) }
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
