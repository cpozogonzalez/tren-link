package es.trenlink.interventor

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CloseFullscreen
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.ExpandLess
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.OpenInFull
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Send
import androidx.compose.material.icons.rounded.Stop
import androidx.compose.material.icons.rounded.Bluetooth
import androidx.compose.material.icons.rounded.Usb
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import es.trenlink.pa.TrainState
import es.trenlink.pa.TrainStatus
import es.trenlink.pa.encodeTrainStatus
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private val Paper = Color(0xFFF6F6F8)
private val Ink = Color(0xFF161519)
private val Purple = Color(0xFF5B064B)
private val PurpleActive = Color(0xFF81005E)
private val PurpleDark = Color(0xFF46083E)
private val PurpleMid = Color(0xFF660650)
private val PurpleBright = Color(0xFF8C1266)
private val Lilac = Color(0xFFEFE6EE)
private val Edge = Color(0xFFDBDCE2)
private val Muted = Color(0xFF60636C)
private val Crimson = Color(0xFFAA213C)
private val MintDot = Color(0xFFA5EAD3)
private val RecordingDot = Color(0xFFFF917E)
private val WarnBg = Color(0xFFFFF2DC)
private val WarnText = Color(0xFF81400A)
private val OkGreen = Color(0xFF137333)
private val OkGreenBg = Color(0xFFE6F4EA)

private val RenfeSans = FontFamily(
    Font(R.font.renfe_sans_regular),
    Font(R.font.renfe_sans_medium, FontWeight.Medium),
    Font(R.font.renfe_sans_bold, FontWeight.Bold),
)

private val InterventorTypography = Typography().let {
    it.copy(
        headlineMedium = it.headlineMedium.copy(fontFamily = RenfeSans),
        headlineSmall = it.headlineSmall.copy(fontFamily = RenfeSans),
        titleLarge = it.titleLarge.copy(fontFamily = RenfeSans),
        titleMedium = it.titleMedium.copy(fontFamily = RenfeSans),
        titleSmall = it.titleSmall.copy(fontFamily = RenfeSans),
        bodyLarge = it.bodyLarge.copy(fontFamily = RenfeSans),
        bodyMedium = it.bodyMedium.copy(fontFamily = RenfeSans),
        bodySmall = it.bodySmall.copy(fontFamily = RenfeSans),
        labelLarge = it.labelLarge.copy(fontFamily = RenfeSans),
        labelMedium = it.labelMedium.copy(fontFamily = RenfeSans),
        labelSmall = it.labelSmall.copy(fontFamily = RenfeSans),
    )
}

private val LANGUAGE_OPTIONS = listOf(
    "es" to "Español",
    "gl" to "Galego",
    "ja" to "日本語",
)

private data class PredefinedExample(
    val es: String,
    val gl: String,
    val ja: String,
)

private data class SentAnnouncement(
    val timestamp: String,
    val transport: String,
    val texts: Map<String, String>,
)

private val QUICK_EXAMPLES = listOf(
    PredefinedExample(
        es = "Próxima parada, Córdoba.",
        gl = "Próxima parada, Córdoba.",
        ja = "次の停車駅はコルドバです。",
    ),
    PredefinedExample(
        es = "Transbordo en Córdoba, coche 5, a las 10:15.",
        gl = "Transbordo en Córdoba, coche 5, ás 10:15.",
        ja = "コルドバで10:15に5号車から乗り換えです。",
    ),
    PredefinedExample(
        es = "El tren con destino a Madrid Atocha saldrá por la vía 4 a las 11:30 por obras.",
        gl = "O tren con destino a Madrid Atocha sairá pola vía 4 ás 11:30 por obras.",
        ja = "工事のため、マドリード・アトーチャ行き列車は11:30に4番線から発車します。",
    ),
    PredefinedExample(
        es = "Por obras en la vía, llegaremos a Granada con unos 15 minutos de retraso.",
        gl = "Por obras na vía, chegaremos a Granada cuns 15 minutos de atraso.",
        ja = "線路工事のため、グラナダへの到着は約15分遅れる見込みです。",
    ),
    PredefinedExample(
        es = "El tren está detenido temporalmente por una incidencia técnica. Reanudaremos la marcha en 10 minutos.",
        gl = "O tren está detido temporalmente por unha incidencia técnica. Reanudaremos a marcha en 10 minutos.",
        ja = "技術的なトラブルにより一時停車中です。約10分後に運転を再開します。",
    ),
    PredefinedExample(
        es = "El pago con tarjeta no está disponible en la cafetería del coche 4. Solo pago en efectivo.",
        gl = "O pago con tarxeta non está dispoñible na cafetería do coche 4. Só pago en efectivo.",
        ja = "4号車のカフェテリアではカード決済がご利用いただけません。現金のみとなります。",
    ),
    PredefinedExample(
        es = "El tren circula con los coches en orden inverso. El coche 1 se encuentra en la parte trasera.",
        gl = "O tren circula cos coches en orde inversa. O coche 1 atópase na parte traseira.",
        ja = "この列車は車両編成が逆順で運行しています。1号車は最後尾です。",
    ),
    PredefinedExample(
        es = "Hemos reanudado la marcha sin retraso hacia Antequera AV.",
        gl = "Reanudamos a marcha sen atraso cara a Antequera AV.",
        ja = "アンテケラAVに向けて、遅れなく運転を再開しました。",
    ),
    PredefinedExample(
        es = "Por motivos previstos de regulación de tráfico, nos encontramos parados en Brazatortas.",
        gl = "Por motivos previstos de regulación de tráfico, atopámonos parados en Brazatortas.",
        ja = "予定された運行調整のため、現在ブラサトルタスで停車しております。",
    ),
    PredefinedExample(
        es = "Por limitaciones temporales de velocidad de Adif, el tren circula con 14 minutos de retraso.",
        gl = "Por limitacións temporais de velocidade de Adif, o tren circula con 14 minutos de atraso.",
        ja = "Adifの臨時速度制限のため、この列車は約14分遅れて運転しています。",
    ),
    PredefinedExample(
        es = "Los viajeros con destino Málaga deberán realizar transbordo en la próxima estación, Antequera-Santa Ana, por la vía 3.",
        gl = "Os viaxeiros con destino Málaga deberán realizar transbordo na próxima estación, Antequera-Santa Ana, pola vía 3.",
        ja = "マラガ行きのお客様は、次のアンテケラ・サンタアナ駅の3番線でお乗り換えください。",
    ),
    PredefinedExample(
        es = "Por limitaciones de la infraestructura, el tren circula con 20 minutos de retraso.",
        gl = "Por limitacións da infraestrutura, o tren circula con 20 minutos de atraso.",
        ja = "インフラ設備の制限により、この列車は約20分遅れて運転しています。",
    ),
    PredefinedExample(
        es = "Hemos llegado a la estación de Granada, final de trayecto. Comprueben no olvidar sus pertenencias al descender.",
        gl = "Chegamos á estación de Granada, final de traxecto. Comproben non esquecer as súas pertenzas ao descender.",
        ja = "終点のグラナダ駅に到着いたしました。お降りの際は、お忘れ物のないようご注意ください。",
    ),
    PredefinedExample(
        es = "En breves instantes realizaremos el control de billetes. Tengan preparada su documentación.",
        gl = "En breves instantes realizaremos o control de billetes. Teñan preparada a súa documentación.",
        ja = "まもなく車内改札を行います。乗車券をご準備ください。",
    ),
    PredefinedExample(
        es = "El servicio de cafetería del coche 4 ya está abierto para todos los viajeros.",
        gl = "O servizo de cafetería do coche 4 xa está aberto para todos os viaxeiros.",
        ja = "4号車のカフェテリアの営業を開始いたしました。",
    ),
    PredefinedExample(
        es = "Les recordamos que el coche 1 es coche en silencio. Rogamos silenciar los teléfonos móviles.",
        gl = "Lembrámoslles que o coche 1 é coche en silencio. Rogamos silenciar os teléfonos móbiles.",
        ja = "1号車は静音車両です。携帯電話はマナーモードに設定してください。",
    ),
    PredefinedExample(
        es = "La asistencia para personas con movilidad reducida estará esperando en el andén de Córdoba junto al coche 5.",
        gl = "A asistencia para persoas con mobilidade reducida estará agardando na plataforma de Córdoba xunto ao coche 5.",
        ja = "お身体の不自由なお客様への介助スタッフは、コルドバ駅ホームの5号車付近でお待ちしております。",
    ),
    PredefinedExample(
        es = "Próxima parada, Puente Genil-Herrera. La salida se efectuará por el lado derecho en sentido de la marcha.",
        gl = "Próxima parada, Puente Genil-Herrera. A saída efectuarase polo lado dereito no sentido da marcha.",
        ja = "次の停車駅はプエンテ・ヘニル・エレーラです。進行方向右側のドアが開きます。",
    ),
)

private data class DemoScenario(
    val id: String,
    val title: String,
    val state: TrainState,
    val speedKmh: Int,
    val delayMinutes: Int,
    val nextStopIndex: Int,
    val flagTsr: Boolean,
    val texts: Map<String, String>,
)

private val DEMO_SCENARIOS = listOf(
    DemoScenario(
        id = "brazatortas",
        title = "1. Brazatortas · Parado por regulación de tráfico (0 km/h)",
        state = TrainState.PARADO,
        speedKmh = 0,
        delayMinutes = 0,
        nextStopIndex = 1,
        flagTsr = false,
        texts = mapOf(
            "es" to "Por motivos previstos de regulación de tráfico, nos encontramos parados en Brazatortas.",
            "gl" to "Por motivos previstos de regulación de tráfico, atopámonos parados en Brazatortas.",
            "ja" to "予定された運行調整のため、現在ブラサトルタスで停車しております。",
        ),
    ),
    DemoScenario(
        id = "cordoba_ltv",
        title = "2. Entrada de Córdoba · LTV Adif (+14 min · 110 km/h)",
        state = TrainState.RETRASADO,
        speedKmh = 110,
        delayMinutes = 14,
        nextStopIndex = 1,
        flagTsr = true,
        texts = mapOf(
            "es" to "Por limitaciones temporales de velocidad de Adif, el tren circula con 14 minutos de retraso.",
            "gl" to "Por limitacións temporais de velocidade de Adif, o tren circula con 14 minutos de atraso.",
            "ja" to "Adifの臨時速度制限のため、この列車は約14分遅れて運転しています。",
        ),
    ),
    DemoScenario(
        id = "antequera_malaga",
        title = "3. Próxima Antequera-Santa Ana · Transbordo Málaga vía 3 (+14 min · 140 km/h)",
        state = TrainState.LLEGANDO,
        speedKmh = 140,
        delayMinutes = 14,
        nextStopIndex = 3,
        flagTsr = false,
        texts = mapOf(
            "es" to "Los viajeros con destino Málaga deberán realizar transbordo en la próxima estación, Antequera-Santa Ana, por la vía 3.",
            "gl" to "Os viaxeiros con destino Málaga deberán realizar transbordo na próxima estación, Antequera-Santa Ana, pola vía 3.",
            "ja" to "マラガ行きのお客様は、次のアンテケラ・サンタアナ駅の3番線でお乗り換えください。",
        ),
    ),
    DemoScenario(
        id = "loja_infraestructura",
        title = "4. Entrando a Loja · Limitaciones infraestructura (+20 min · 90 km/h)",
        state = TrainState.RETRASADO,
        speedKmh = 90,
        delayMinutes = 20,
        nextStopIndex = 5,
        flagTsr = true,
        texts = mapOf(
            "es" to "Por limitaciones de la infraestructura, el tren circula con 20 minutos de retraso.",
            "gl" to "Por limitacións da infraestrutura, o tren circula con 20 minutos de atraso.",
            "ja" to "インフラ設備の制限により、この列車は約20分遅れて運転しています。",
        ),
    ),
    DemoScenario(
        id = "granada_llegada",
        title = "5. Llegada a Granada · Final de trayecto (+20 min · 0 km/h)",
        state = TrainState.EN_ESTACION,
        speedKmh = 0,
        delayMinutes = 20,
        nextStopIndex = 5,
        flagTsr = false,
        texts = mapOf(
            "es" to "Hemos llegado a la estación de Granada, final de trayecto. Comprueben no olvidar sus pertenencias al descender.",
            "gl" to "Chegamos á estación de Granada, final de traxecto. Comproben non esquecer as súas pertenzas ao descender.",
            "ja" to "終点のグラナダ駅に到着いたしました。お降りの際は、お忘れ物のないようご注意ください。",
        ),
    ),
)

class MainActivity : ComponentActivity() {
    private lateinit var picoBridge: PicoUsbBridge
    private lateinit var localBleBroadcaster: LocalBleBroadcaster
    private lateinit var llmEngine: LocalLlmEngine

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        picoBridge = PicoUsbBridge(applicationContext)
        localBleBroadcaster = LocalBleBroadcaster(applicationContext)
        llmEngine = LocalLlmEngine(applicationContext)

        setContent {
            MaterialTheme(
                colorScheme = lightColorScheme(
                    primary = Purple,
                    onPrimary = Color.White,
                    surface = Color.White,
                    onSurface = Ink,
                    background = Paper,
                    onBackground = Ink,
                    secondaryContainer = Lilac,
                    onSecondaryContainer = Purple,
                    outline = Muted,
                    outlineVariant = Edge,
                ),
                typography = InterventorTypography,
            ) {
                InterventorScreen(
                    picoBridge = picoBridge,
                    localBleBroadcaster = localBleBroadcaster,
                    llmEngine = llmEngine,
                )
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        picoBridge.refreshDeviceState()
    }

    override fun onDestroy() {
        picoBridge.stopMonitoring()
        localBleBroadcaster.release()
        llmEngine.close()
        super.onDestroy()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun InterventorScreen(
    picoBridge: PicoUsbBridge,
    localBleBroadcaster: LocalBleBroadcaster,
    llmEngine: LocalLlmEngine,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    val picoStatus by picoBridge.status.collectAsState()
    val localBleStatus by localBleBroadcaster.status.collectAsState()
    val llmStatus by llmEngine.status.collectAsState()
    var usePhoneBle by rememberSaveable { mutableStateOf(true) }

    val defaultRules = remember { EditorialRules.loadDefaultRules(context) }
    var rulesText by rememberSaveable { mutableStateOf(defaultRules) }
    var showRules by rememberSaveable { mutableStateOf(false) }

    var originalText by rememberSaveable { mutableStateOf("") }
    var selectedLanguage by rememberSaveable { mutableStateOf("es") }
    val texts = remember { mutableStateMapOf<String, String>() }
    var warnings by remember { mutableStateOf<List<String>>(emptyList()) }

    var statusMessage by rememberSaveable { mutableStateOf("Preparado para emitir") }
    var isRecording by remember { mutableStateOf(false) }
    var isBusy by remember { mutableStateOf(false) }
    var autoSend by rememberSaveable { mutableStateOf(false) }
    var fullscreenStage by rememberSaveable { mutableStateOf(false) }
    var showLlmSheet by remember { mutableStateOf(false) }
    var showSentHistorySheet by remember { mutableStateOf(false) }
    var sentHistory by remember { mutableStateOf<List<SentAnnouncement>>(emptyList()) }
    var importProgress by remember { mutableFloatStateOf(-1f) }
    var discoveredModels by remember { mutableStateOf<List<File>>(emptyList()) }
    var preferGpu by remember { mutableStateOf(llmEngine.preferGpu) }

    var trainState by remember { mutableStateOf(TrainState.EN_MARCHA) }
    var trainSpeedKmh by remember { mutableIntStateOf(250) }
    var trainDelayMin by remember { mutableIntStateOf(0) }
    var nextStopIndex by remember { mutableIntStateOf(0) }
    var flagTsr by remember { mutableStateOf(false) }
    var statusSeq by remember { mutableIntStateOf(1) }
    var statusSending by remember { mutableStateOf(false) }

    DisposableEffect(Unit) {
        picoBridge.startMonitoring()
        onDispose { picoBridge.stopMonitoring() }
    }

    LaunchedEffect(Unit) {
        discoveredModels = llmEngine.discoverModels()
        llmEngine.autoLoadIfAvailable()
    }

    var processJob by remember { mutableStateOf<Job?>(null) }
    val currentPreview = texts[selectedLanguage].orEmpty().ifBlank { originalText.trim() }
    val currentCharCount = currentPreview.codePointCount(0, currentPreview.length)
    val effectiveEsForSend = texts["es"]?.trim().takeUnless { it.isNullOrEmpty() }
        ?: EditorialRules.fallbackRewrite(originalText)
    val canSend = !isRecording &&
        effectiveEsForSend.isNotBlank() &&
        effectiveEsForSend.codePointCount(0, effectiveEsForSend.length) <= PaPacketEncoder.MAX_CHARS_PER_LANGUAGE

    val bleAdvertisePermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        statusMessage = if (granted) {
            "Permiso Bluetooth concedido · Pulsa emitir para difundir desde el móvil"
        } else {
            "Concede permiso de Bluetooth (dispositivos cercanos) para emitir sin Pico 2 W."
        }
    }

    fun ensurePhoneBlePermission(): Boolean {
        if (localBleBroadcaster.hasAdvertisePermission()) return true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            bleAdvertisePermissionLauncher.launch(Manifest.permission.BLUETOOTH_ADVERTISE)
        }
        return false
    }

    fun sendToPico() {
        processJob?.cancel()
        processJob = null
        val fallbackEs = texts["es"]?.trim().takeUnless { it.isNullOrEmpty() }
            ?: EditorialRules.fallbackRewrite(originalText)
        if (fallbackEs.isBlank()) {
            statusMessage = "Escribe, dicta o elige un ejemplo antes de enviar."
            return
        }
        val snapshot = PaPacketEncoder.REQUIRED_LANGUAGES.associateWith { code ->
            val raw = texts[code]?.trim().takeUnless { it.isNullOrEmpty() } ?: fallbackEs
            if (raw.codePointCount(0, raw.length) > PaPacketEncoder.MAX_CHARS_PER_LANGUAGE) {
                raw.take(PaPacketEncoder.MAX_CHARS_PER_LANGUAGE - 1).trimEnd() + "…"
            } else {
                raw
            }
        }
        val encoded = PaPacketEncoder.encode(snapshot)
        if (encoded is PaPacketEncoder.EncodeResult.Error) {
            statusMessage = encoded.message
            return
        }
        fun recordSent(modeLabel: String) {
            val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
            sentHistory = (listOf(SentAnnouncement(time, modeLabel, snapshot)) + sentHistory).take(50)
        }
        val packet = encoded as PaPacketEncoder.EncodeResult.Success
        if (usePhoneBle) {
            if (!ensurePhoneBlePermission()) return
            val res = localBleBroadcaster.publishPa(packet.payload)
            statusMessage = res.fold(
                onSuccess = { count ->
                    recordSent("BT directo")
                    "Emitiendo desde el Bluetooth del móvil ($count tramas · 120 s)"
                },
                onFailure = { err -> err.message ?: "No se pudo emitir desde el móvil por BLE" },
            )
            return
        }
        scope.launch {
            isBusy = true
            statusMessage = "Enviando ${packet.rawSize} B (${packet.frameCount} tramas BLE) a la baliza…"
            val result = picoBridge.publish(packet.payload)
            isBusy = false
            statusMessage = result.fold(
                onSuccess = {
                    recordSent("Baliza")
                    "Emitiendo en la baliza (${packet.frameCount} tramas · 120 s)"
                },
                onFailure = { err ->
                    err.message ?: "Envío sin confirmar · Revisa la baliza por USB"
                },
            )
        }
    }

    fun triggerDemoScenario(scenario: DemoScenario) {
        processJob?.cancel()
        processJob = null
        trainState = scenario.state
        trainSpeedKmh = scenario.speedKmh
        trainDelayMin = scenario.delayMinutes
        nextStopIndex = scenario.nextStopIndex
        flagTsr = scenario.flagTsr

        originalText = scenario.texts["es"].orEmpty()
        texts.clear()
        texts.putAll(scenario.texts)
        selectedLanguage = "es"
        warnings = emptyList()

        val encodedPa = PaPacketEncoder.encode(scenario.texts)
        if (encodedPa is PaPacketEncoder.EncodeResult.Error) {
            statusMessage = encodedPa.message
            return
        }
        val packet = encodedPa as PaPacketEncoder.EncodeResult.Success
        val nextSeq = ((statusSeq % 65000) + 1)
        statusSeq = nextSeq
        val ts = TrainStatus(
            seq = nextSeq,
            state = scenario.state,
            speedKmh = scenario.speedKmh,
            delayMinutes = scenario.delayMinutes,
            flags = if (scenario.flagTsr) TrainStatus.FLAG_TSR else 0,
            nextStopIndex = scenario.nextStopIndex,
        )
        val summary = "${ts.state.label} · ${ts.speedKmh} km/h" + if (ts.delayMinutes > 0) " · +${ts.delayMinutes}m" else ""
        val encodedStatus = encodeTrainStatus(ts)
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())

        if (usePhoneBle) {
            if (!ensurePhoneBlePermission()) return
            val stRes = localBleBroadcaster.publishStatus(encodedStatus, summary)
            val paRes = localBleBroadcaster.publishPa(packet.payload)
            if (paRes.isSuccess) {
                sentHistory = (listOf(SentAnnouncement(time, "BT directo", scenario.texts)) + sentHistory).take(50)
            }
            statusMessage = if (stRes.isSuccess && paRes.isSuccess) {
                "Demo emitida por BT directo ($summary · ${packet.frameCount} tramas)"
            } else {
                stRes.exceptionOrNull()?.message ?: paRes.exceptionOrNull()?.message ?: "Error emitiendo escenario de demo"
            }
            return
        }

        scope.launch {
            isBusy = true
            statusSending = true
            statusMessage = "Emitiendo escenario en la baliza…"
            val stRes = picoBridge.publishStatus(encodedStatus, summary)
            val paRes = picoBridge.publish(packet.payload)
            if (paRes.isSuccess) {
                sentHistory = (listOf(SentAnnouncement(time, "Baliza", scenario.texts)) + sentHistory).take(50)
            }
            statusSending = false
            isBusy = false
            statusMessage = if (stRes.isSuccess && paRes.isSuccess) {
                "Demo emitida en la baliza ($summary · ${packet.frameCount} tramas)"
            } else {
                stRes.exceptionOrNull()?.message ?: paRes.exceptionOrNull()?.message ?: "Revisa la baliza por USB"
            }
        }
    }

    fun processText(input: String) {
        val trimmed = input.trim()
        if (trimmed.isEmpty() || trimmed.length > 750) {
            statusMessage = "Graba o escribe una frase clara de hasta 750 caracteres."
            return
        }
        processJob?.cancel()
        processJob = scope.launch {
            isBusy = true
            texts.clear()
            texts["es"] = trimmed
            selectedLanguage = "es"
            warnings = emptyList()
            statusMessage = if (llmStatus.state == LlmState.READY) {
                "Traduciendo con ${llmStatus.modelName}… (puedes enviar ya en español)"
            } else {
                "Comprobando plantillas de traducción locales…"
            }

            val outcome = withTimeoutOrNull(18_000L) {
                llmEngine.processAnnouncement(trimmed, rulesText)
            }
            if (outcome != null) {
                originalText = outcome.original
                texts.clear()
                texts.putAll(outcome.texts)
                warnings = outcome.warnings
                statusMessage = when {
                    outcome.usedTemplate -> "Traducción lista (plantilla verificada) · Pendiente de envío"
                    outcome.usedLlm -> "Traducción lista (LLM local) · Pendiente de envío"
                    else -> "Vista previa en español lista · Puedes enviar directamente"
                }
            } else {
                texts.clear()
                PaPacketEncoder.REQUIRED_LANGUAGES.forEach { code -> texts[code] = trimmed }
                warnings = listOf("El modelo local no respondió a tiempo; se enviará la versión en español.")
                statusMessage = "LLM sin respuesta · Listo para enviar en español"
            }
            isBusy = false

            if (autoSend && warnings.isEmpty()) {
                sendToPico()
            }
        }
    }

    val voiceController = remember {
        VoiceDictationController(
            context = context,
            onPartialText = { partial ->
                originalText = partial
                statusMessage = "Escuchando… $partial"
            },
            onFinalText = { final ->
                originalText = final
                processText(final)
            },
            onRecordingChanged = { active ->
                isRecording = active
                if (active) {
                    statusMessage = "Grabando · Hasta 30 segundos"
                }
            },
            onError = { err ->
                statusMessage = err
            },
        )
    }

    DisposableEffect(Unit) {
        onDispose { voiceController.release() }
    }

    val audioPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        if (granted) {
            originalText = ""
            texts.clear()
            warnings = emptyList()
            voiceController.start()
        } else {
            statusMessage = "Concede permiso de micrófono para grabar locuciones."
        }
    }

    val modelPickerLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { uri ->
        if (uri != null) {
            scope.launch {
                importProgress = 0f
                val imported = llmEngine.importModelFromUri(uri) { progress ->
                    importProgress = progress
                }
                importProgress = -1f
                imported.onSuccess { file ->
                    discoveredModels = llmEngine.discoverModels()
                    llmEngine.loadModel(file)
                }.onFailure { err ->
                    statusMessage = err.message ?: "No se pudo importar el modelo."
                }
            }
        }
    }

    fun toggleRecording() {
        if (isRecording) {
            voiceController.stop()
            return
        }
        val hasAudio = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
        if (hasAudio) {
            originalText = ""
            texts.clear()
            warnings = emptyList()
            voiceController.start()
        } else {
            audioPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    if (fullscreenStage) {
        FullscreenStageOverlay(
            message = currentPreview.ifBlank { "Próximo aviso de megafonía" },
            statusMessage = statusMessage,
            isRecording = isRecording,
            isBusy = isBusy,
            onToggleRecord = ::toggleRecording,
            onExit = { fullscreenStage = false },
        )
        return
    }

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = Paper,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .imePadding(),
        ) {
            TopBrandBar(
                usePhoneBle = usePhoneBle,
                localBleStatus = localBleStatus,
                picoStatus = picoStatus,
                llmStatus = llmStatus,
                onToggleBroadcastMode = {
                    if (usePhoneBle) {
                        usePhoneBle = false
                        localBleBroadcaster.stopAll()
                        val st = picoBridge.refreshDeviceState()
                        if (st.state == PicoConnectionState.NEEDS_PERMISSION) {
                            picoBridge.requestPermission()
                        }
                        statusMessage = "Modo cambiado a Sonda Pico 2 W (USB)"
                    } else {
                        usePhoneBle = true
                        ensurePhoneBlePermission()
                        statusMessage = "Modo cambiado a Bluetooth directo (sin Pico)"
                    }
                },
                onLlmClick = {
                    discoveredModels = llmEngine.discoverModels()
                    showLlmSheet = true
                },
            )

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 16.dp, vertical = 14.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                // Header title: Megafonía
                Text(
                    text = "Megafonía",
                    style = MaterialTheme.typography.headlineSmall.copy(
                        fontWeight = FontWeight.Bold,
                        letterSpacing = (-0.5).sp,
                    ),
                    color = Ink,
                )

                // Stage Hero Card (matching megafonia/index.html)
                StageHeroCard(
                    message = currentPreview.ifBlank { "Próximo aviso de megafonía" },
                    statusMessage = statusMessage,
                    isRecording = isRecording,
                    isBusy = isBusy,
                )

                // Card 0: Live Train Status (BLE TL\x02\x05)
                SectionCard {
                    val stationOptions = listOf(
                        0 to "Madrid Atocha",
                        1 to "Córdoba",
                        2 to "Puente Genil-Herrera",
                        3 to "Antequera-Santa Ana",
                        4 to "Antequera AV",
                        5 to "Granada",
                    )
                    val selectedStationLabel = stationOptions.firstOrNull { it.first == nextStopIndex }?.second ?: "Madrid Atocha"
                    var stateMenuOpen by remember { mutableStateOf(false) }
                    var stationMenuOpen by remember { mutableStateOf(false) }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = "Estado del tren (BLE)",
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        )
                        Text(
                            text = "${trainState.label} · $trainSpeedKmh km/h" + if (trainDelayMin > 0) " · +${trainDelayMin}m" else "",
                            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                            color = Purple,
                        )
                    }
                    Spacer(Modifier.height(10.dp))

                    // Estado & Estación dropdowns side by side
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Box(modifier = Modifier.weight(1f)) {
                            OutlinedButton(
                                onClick = { stateMenuOpen = true },
                                modifier = Modifier.fillMaxWidth(),
                                shape = RoundedCornerShape(12.dp),
                                border = BorderStroke(1.dp, Edge),
                                contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp),
                            ) {
                                Text(
                                    text = "Estado: ${trainState.label} ▾",
                                    fontSize = 12.sp,
                                    color = Ink,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            DropdownMenu(
                                expanded = stateMenuOpen,
                                onDismissRequest = { stateMenuOpen = false },
                            ) {
                                TrainState.entries.forEach { st ->
                                    DropdownMenuItem(
                                        text = { Text(st.label) },
                                        onClick = {
                                            trainState = st
                                            trainSpeedKmh = st.defaultSpeedKmh
                                            stateMenuOpen = false
                                        },
                                    )
                                }
                            }
                        }

                        Box(modifier = Modifier.weight(1f)) {
                            OutlinedButton(
                                onClick = { stationMenuOpen = true },
                                modifier = Modifier.fillMaxWidth(),
                                shape = RoundedCornerShape(12.dp),
                                border = BorderStroke(1.dp, Edge),
                                contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp),
                            ) {
                                Text(
                                    text = "Estación: $selectedStationLabel ▾",
                                    fontSize = 12.sp,
                                    color = Ink,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            DropdownMenu(
                                expanded = stationMenuOpen,
                                onDismissRequest = { stationMenuOpen = false },
                            ) {
                                stationOptions.forEach { (idx, label) ->
                                    DropdownMenuItem(
                                        text = { Text(label) },
                                        onClick = {
                                            nextStopIndex = idx
                                            stationMenuOpen = false
                                        },
                                    )
                                }
                            }
                        }
                    }

                    Spacer(Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text("Velocidad: $trainSpeedKmh km/h", style = MaterialTheme.typography.labelMedium, color = Muted)
                        Slider(
                            value = trainSpeedKmh.toFloat(),
                            onValueChange = { trainSpeedKmh = (it / 5f).toInt() * 5 },
                            valueRange = 0f..310f,
                            modifier = Modifier.weight(1f),
                        )
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(
                            text = if (trainDelayMin == 0) "Retraso: En hora" else "Retraso: +$trainDelayMin min",
                            style = MaterialTheme.typography.labelMedium,
                            color = Muted,
                        )
                        Slider(
                            value = trainDelayMin.toFloat(),
                            onValueChange = { trainDelayMin = it.toInt() },
                            valueRange = 0f..60f,
                            modifier = Modifier.weight(1f),
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        FilterChip(selected = flagTsr, onClick = { flagTsr = !flagTsr }, label = { Text("Limitación de velocidad", fontSize = 12.sp) })
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Button(
                            onClick = {
                                scope.launch {
                                    statusSending = true
                                    val flags = if (flagTsr) TrainStatus.FLAG_TSR else 0
                                    val nextSeq = ((statusSeq % 65000) + 1)
                                    statusSeq = nextSeq
                                    val ts = TrainStatus(
                                        seq = nextSeq,
                                        state = trainState,
                                        speedKmh = trainSpeedKmh,
                                        delayMinutes = trainDelayMin,
                                        flags = flags,
                                        nextStopIndex = nextStopIndex,
                                    )
                                    val summary = "${ts.state.label} · ${ts.speedKmh} km/h"
                                    val encodedStatus = encodeTrainStatus(ts)
                                    val res = if (usePhoneBle) {
                                        if (!ensurePhoneBlePermission()) {
                                            statusSending = false
                                            return@launch
                                        }
                                        localBleBroadcaster.publishStatus(encodedStatus, summary)
                                    } else {
                                        picoBridge.publishStatus(encodedStatus, summary)
                                    }
                                    statusMessage = res.fold(
                                        onSuccess = {
                                            if (usePhoneBle) "Estado emitido desde el móvil: $summary"
                                            else "Estado emitido por Pico 2 W: $summary"
                                        },
                                        onFailure = { it.message ?: "Error emitiendo estado BLE" },
                                    )
                                    statusSending = false
                                }
                            },
                            enabled = !statusSending,
                            modifier = Modifier.weight(1f),
                        ) {
                            Text("Emitir estado", fontWeight = FontWeight.Bold)
                        }
                        OutlinedButton(
                            onClick = {
                                scope.launch {
                                    statusSending = true
                                    val res = if (usePhoneBle) localBleBroadcaster.stopStatus() else picoBridge.stopStatus()
                                    statusMessage = res.fold(
                                        onSuccess = { "Emisión de estado detenida" },
                                        onFailure = { it.message ?: "No se pudo detener el estado" },
                                    )
                                    statusSending = false
                                }
                            },
                            enabled = !statusSending,
                        ) {
                            Text("Detener")
                        }
                    }
                }

                // Card 1: Interventor (voice + text + rules)
                SectionCard {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Mic,
                            contentDescription = null,
                            tint = PurpleActive,
                            modifier = Modifier.size(22.dp),
                        )
                        Text(
                            text = "Interventor",
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        )
                    }

                    Spacer(Modifier.height(10.dp))

                    // Dropdown selector with railway PA examples
                    var examplesMenuOpen by remember { mutableStateOf(false) }
                    Box(modifier = Modifier.fillMaxWidth()) {
                        OutlinedButton(
                            onClick = { examplesMenuOpen = true },
                            enabled = !isBusy && !isRecording,
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(14.dp),
                            border = BorderStroke(1.dp, Purple),
                        ) {
                            Text(
                                text = "Seleccionar ejemplo de megafonía ▾",
                                fontWeight = FontWeight.Medium,
                                color = Purple,
                                modifier = Modifier.weight(1f),
                            )
                        }
                        DropdownMenu(
                            expanded = examplesMenuOpen,
                            onDismissRequest = { examplesMenuOpen = false },
                            modifier = Modifier.fillMaxWidth(0.88f),
                        ) {
                            QUICK_EXAMPLES.forEach { sample ->
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            text = sample.es,
                                            style = MaterialTheme.typography.bodyMedium,
                                            maxLines = 2,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    },
                                    onClick = {
                                        examplesMenuOpen = false
                                        if (!isBusy && !isRecording) {
                                            originalText = sample.es
                                            texts.clear()
                                            texts["es"] = sample.es
                                            texts["gl"] = sample.gl
                                            texts["ja"] = sample.ja
                                            warnings = emptyList()
                                            statusMessage = "Aviso predefinido listo (3 idiomas) · Pendiente de envío"
                                            if (autoSend) {
                                                sendToPico()
                                            }
                                        }
                                    },
                                )
                            }
                        }
                    }

                    Spacer(Modifier.height(8.dp))

                    OutlinedTextField(
                        value = originalText,
                        onValueChange = { originalText = it },
                        enabled = !isBusy && !isRecording,
                        modifier = Modifier.fillMaxWidth(),
                        minLines = 3,
                        maxLines = 5,
                        placeholder = { Text("Graba una locución o escribe el aviso aquí.", color = Muted) },
                        shape = RoundedCornerShape(12.dp),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = Purple,
                            unfocusedBorderColor = Color(0xFFB9BBC4),
                        ),
                    )

                    Spacer(Modifier.height(12.dp))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Button(
                            onClick = ::toggleRecording,
                            enabled = !isBusy,
                            shape = RoundedCornerShape(32.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = if (isRecording) Crimson else Purple,
                                contentColor = Color.White,
                            ),
                            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                        ) {
                            Icon(
                                imageVector = if (isRecording) Icons.Rounded.Stop else Icons.Rounded.Mic,
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(Modifier.width(8.dp))
                            Text(
                                text = if (isRecording) "Terminar" else "Grabar",
                                fontWeight = FontWeight.Bold,
                            )
                        }

                        OutlinedButton(
                            onClick = { processText(originalText) },
                            enabled = !isBusy && !isRecording && originalText.isNotBlank(),
                            border = BorderStroke(1.5.dp, if (!isBusy && originalText.isNotBlank()) Purple else Edge),
                            shape = RoundedCornerShape(32.dp),
                            contentPadding = PaddingValues(horizontal = 18.dp, vertical = 12.dp),
                        ) {
                            Text("Traducir aviso", fontWeight = FontWeight.Bold)
                        }
                    }

                    Spacer(Modifier.height(12.dp))
                    HorizontalDivider(color = Color(0xFFE8E7EB))

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { showRules = !showRules }
                            .padding(top = 12.dp, bottom = 4.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = "Reglas de traducción",
                            color = Purple,
                            fontWeight = FontWeight.Medium,
                            fontSize = 15.sp,
                        )
                        Icon(
                            imageVector = if (showRules) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore,
                            contentDescription = null,
                            tint = Purple,
                        )
                    }

                    AnimatedVisibility(visible = showRules) {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(
                                value = rulesText,
                                onValueChange = { rulesText = it },
                                enabled = !isBusy,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 8.dp),
                                minLines = 6,
                                maxLines = 12,
                                textStyle = MaterialTheme.typography.bodySmall,
                                shape = RoundedCornerShape(12.dp),
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = llmStatus.detail,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = Muted,
                                    modifier = Modifier.weight(1f),
                                )
                                TextButton(onClick = { rulesText = defaultRules }) {
                                    Text("Restaurar")
                                }
                            }
                        }
                    }
                }

                // Card 2: Aviso al viajero (6 languages + send to Pico 2 W)
                SectionCard {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.GraphicEq,
                                contentDescription = null,
                                tint = PurpleActive,
                                modifier = Modifier.size(22.dp),
                            )
                            Text(
                                text = "Aviso al viajero",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                            )
                        }
                        Text(
                            text = "$currentCharCount / 180 · ${texts.size}/3 idiomas",
                            style = MaterialTheme.typography.labelMedium,
                            color = if (currentCharCount > 180) Crimson else Muted,
                            fontWeight = FontWeight.Medium,
                        )
                    }

                    Spacer(Modifier.height(10.dp))

                    // 6-language selector chips
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        LANGUAGE_OPTIONS.forEach { (code, name) ->
                            val selected = selectedLanguage == code
                            val langText = texts[code].orEmpty()
                            val overLimit = langText.codePointCount(0, langText.length) > 180
                            FilterChip(
                                selected = selected,
                                onClick = { selectedLanguage = code },
                                enabled = !isBusy,
                                label = {
                                    Text(
                                        text = if (overLimit) "$name (!)" else name,
                                        fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                        fontSize = 13.sp,
                                    )
                                },
                                colors = FilterChipDefaults.filterChipColors(
                                    selectedContainerColor = Purple,
                                    selectedLabelColor = Color.White,
                                    containerColor = Color.White,
                                    labelColor = if (overLimit) Crimson else Purple,
                                ),
                                border = FilterChipDefaults.filterChipBorder(
                                    enabled = !isBusy,
                                    selected = selected,
                                    borderColor = if (overLimit) Crimson else Edge,
                                ),
                            )
                        }
                    }

                    Spacer(Modifier.height(10.dp))

                    OutlinedTextField(
                        value = currentPreview,
                        onValueChange = { edited ->
                            texts[selectedLanguage] = edited
                            val over = texts.filterValues { it.codePointCount(0, it.length) > 180 }.keys
                            warnings = buildList {
                                add("Edición individual. Comprueba los demás idiomas antes de enviar.")
                                if (over.isNotEmpty()) {
                                    add("Superan 180 caracteres: ${over.joinToString(", ")}.")
                                }
                            }
                            statusMessage = "Vista previa · Pendiente de envío"
                        },
                        enabled = !isBusy,
                        modifier = Modifier.fillMaxWidth(),
                        minLines = 3,
                        maxLines = 5,
                        placeholder = { Text("El aviso aparecerá aquí para revisarlo", color = Muted) },
                        shape = RoundedCornerShape(12.dp),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = Purple,
                            unfocusedBorderColor = Color(0xFFB9BBC4),
                        ),
                    )

                    if (warnings.isNotEmpty()) {
                        Spacer(Modifier.height(10.dp))
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(WarnBg)
                                .padding(12.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalAlignment = Alignment.Top,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.WarningAmber,
                                contentDescription = null,
                                tint = WarnText,
                                modifier = Modifier.size(18.dp),
                            )
                            Text(
                                text = warnings.joinToString(" "),
                                color = WarnText,
                                style = MaterialTheme.typography.bodySmall,
                            )
                        }
                    }

                    Spacer(Modifier.height(14.dp))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Button(
                            onClick = ::sendToPico,
                            enabled = canSend,
                            shape = RoundedCornerShape(32.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = Purple,
                                contentColor = Color.White,
                            ),
                            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                            modifier = Modifier.weight(1f),
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Send,
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(Modifier.width(8.dp))
                            Text(if (usePhoneBle) "Enviar por Bluetooth" else "Enviar a la baliza", fontWeight = FontWeight.Bold)
                        }

                        TextButton(
                            onClick = {
                                scope.launch {
                                    isBusy = true
                                    val stopped = if (usePhoneBle) localBleBroadcaster.stopPa() else picoBridge.stopBroadcast()
                                    texts.clear()
                                    originalText = ""
                                    warnings = emptyList()
                                    isBusy = false
                                    statusMessage = stopped.fold(
                                        onSuccess = {
                                            if (usePhoneBle) "Aviso retirado del Bluetooth del móvil"
                                            else "Aviso retirado de la baliza"
                                        },
                                        onFailure = { "Retirada sin confirmar · ${it.message ?: "Revisa la emisión"}" },
                                    )
                                }
                            },
                            enabled = !isBusy && !isRecording,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.DeleteOutline,
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                            )
                            Spacer(Modifier.width(4.dp))
                            Text("Retirar", fontWeight = FontWeight.Bold)
                        }
                    }

                    Spacer(Modifier.height(12.dp))
                    HorizontalDivider(color = Color(0xFFE8E7EB))
                    Spacer(Modifier.height(8.dp))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = "Enviar automáticamente tras procesar",
                            style = MaterialTheme.typography.bodyMedium,
                            color = Ink,
                            modifier = Modifier.weight(1f),
                        )
                        Switch(
                            checked = autoSend,
                            onCheckedChange = { autoSend = it },
                            enabled = !isBusy,
                            colors = SwitchDefaults.colors(
                                checkedThumbColor = Color.White,
                                checkedTrackColor = Purple,
                            ),
                        )
                    }
                }

                OutlinedButton(
                    onClick = { showSentHistorySheet = true },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, Purple),
                ) {
                    Text(
                        text = "Ver avisos enviados (${sentHistory.size})",
                        fontWeight = FontWeight.Bold,
                        color = Purple,
                    )
                }

                // Bottom card: Demo script dropdown (emits TrainStatus + 3-language PA)
                SectionCard {
                    var demoMenuOpen by remember { mutableStateOf(false) }
                    Text(
                        text = "Guion de demo",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = "Cambia el estado del tren y emite el aviso correspondiente",
                        style = MaterialTheme.typography.bodySmall,
                        color = Muted,
                    )
                    Spacer(Modifier.height(10.dp))
                    Box(modifier = Modifier.fillMaxWidth()) {
                        OutlinedButton(
                            onClick = { demoMenuOpen = true },
                            enabled = !isBusy && !isRecording && !statusSending,
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(14.dp),
                            border = BorderStroke(1.dp, Purple),
                        ) {
                            Text(
                                text = "Seleccionar escenario de demo ▾",
                                fontWeight = FontWeight.Medium,
                                color = Purple,
                                modifier = Modifier.weight(1f),
                            )
                        }
                        DropdownMenu(
                            expanded = demoMenuOpen,
                            onDismissRequest = { demoMenuOpen = false },
                            modifier = Modifier.fillMaxWidth(0.9f),
                        ) {
                            DEMO_SCENARIOS.forEach { scenario ->
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            text = scenario.title,
                                            style = MaterialTheme.typography.bodyMedium,
                                            maxLines = 2,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    },
                                    onClick = {
                                        demoMenuOpen = false
                                        triggerDemoScenario(scenario)
                                    },
                                )
                            }
                        }
                    }
                }

                Spacer(Modifier.height(12.dp))
            }
        }
    }

    if (showSentHistorySheet) {
        val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ModalBottomSheet(
            onDismissRequest = { showSentHistorySheet = false },
            sheetState = sheetState,
            containerColor = Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = "Avisos enviados (${sentHistory.size})",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                    color = Ink,
                )
                if (sentHistory.isEmpty()) {
                    Text(
                        text = "Todavía no se ha enviado ningún aviso en esta sesión.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = Muted,
                    )
                } else {
                    sentHistory.forEach { item ->
                        Surface(
                            color = Paper,
                            shape = RoundedCornerShape(14.dp),
                            border = BorderStroke(1.dp, Edge),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                modifier = Modifier.padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp),
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = "${item.timestamp} · ${item.transport}",
                                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                        color = Purple,
                                    )
                                    TextButton(
                                        onClick = {
                                            showSentHistorySheet = false
                                            originalText = item.texts["es"].orEmpty()
                                            texts.clear()
                                            texts.putAll(item.texts)
                                            warnings = emptyList()
                                            sendToPico()
                                        },
                                    ) {
                                        Text("Reenviar", fontWeight = FontWeight.Bold)
                                    }
                                }
                                Text(
                                    text = item.texts["es"].orEmpty(),
                                    style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.Medium),
                                    color = Ink,
                                )
                                item.texts["gl"]?.takeIf { it.isNotBlank() && it != item.texts["es"] }?.let { gl ->
                                    Text("GL: $gl", style = MaterialTheme.typography.bodySmall, color = Muted)
                                }
                                item.texts["ja"]?.takeIf { it.isNotBlank() && it != item.texts["es"] }?.let { ja ->
                                    Text("JA: $ja", style = MaterialTheme.typography.bodySmall, color = Muted)
                                }
                            }
                        }
                    }
                }
                Spacer(Modifier.height(16.dp))
            }
        }
    }

    if (showLlmSheet) {
        val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ModalBottomSheet(
            onDismissRequest = { showLlmSheet = false },
            sheetState = sheetState,
            containerColor = Color.White,
        ) {
            LocalLlmSheetContent(
                llmStatus = llmStatus,
                discoveredModels = discoveredModels,
                preferGpu = preferGpu,
                importProgress = importProgress,
                externalDir = llmEngine.externalModelsDirectory()?.absolutePath
                    ?: "/sdcard/Android/data/es.trenlink.interventor/files/models",
                onToggleGpu = { gpu ->
                    preferGpu = gpu
                    llmEngine.preferGpu = gpu
                },
                onImportModel = {
                    modelPickerLauncher.launch(arrayOf("*/*"))
                },
                onSelectModel = { file ->
                    scope.launch { llmEngine.loadModel(file) }
                },
                onUnloadModel = {
                    scope.launch { llmEngine.unloadModel() }
                },
                onRefresh = {
                    discoveredModels = llmEngine.discoverModels()
                },
            )
        }
    }
}

@Composable
private fun TopBrandBar(
    usePhoneBle: Boolean,
    localBleStatus: LocalBleStatus,
    picoStatus: PicoStatus,
    llmStatus: LlmStatus,
    onToggleBroadcastMode: () -> Unit,
    onLlmClick: () -> Unit,
) {
    Surface(
        color = Color.White,
        shadowElevation = 1.dp,
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text(
                        text = "MZA",
                        color = Purple,
                        fontWeight = FontWeight.Bold,
                        fontStyle = FontStyle.Italic,
                        fontSize = 24.sp,
                        letterSpacing = (-1.5).sp,
                    )
                    Box(
                        modifier = Modifier
                            .width(1.dp)
                            .height(22.dp)
                            .background(Edge),
                    )
                    Text(
                        text = "TrenLink",
                        color = Purple,
                        fontWeight = FontWeight.Medium,
                        fontSize = 18.sp,
                    )
                }
                Text(
                    text = "Interventor · Local",
                    color = Muted,
                    fontWeight = FontWeight.Medium,
                    fontSize = 13.sp,
                )
            }

            // Status pills row: Pico 2 W USB + Local LLM
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, bottom = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (usePhoneBle) {
                    val (btBg, btFg) = if (localBleStatus.active) OkGreenBg to OkGreen else Lilac to Purple
                    StatusPill(
                        icon = Icons.Rounded.Bluetooth,
                        text = if (localBleStatus.active) "BT directo · Emitiendo" else "BT directo · Toca para baliza",
                        bg = btBg,
                        fg = btFg,
                        onClick = onToggleBroadcastMode,
                    )
                } else {
                    val (picoBg, picoFg) = when (picoStatus.state) {
                        PicoConnectionState.READY -> OkGreenBg to OkGreen
                        PicoConnectionState.NEEDS_PERMISSION -> WarnBg to WarnText
                        PicoConnectionState.ERROR -> Color(0xFFFCE8E6) to Crimson
                        PicoConnectionState.DISCONNECTED -> Paper to Muted
                    }
                    StatusPill(
                        icon = Icons.Rounded.Usb,
                        text = when (picoStatus.state) {
                            PicoConnectionState.READY -> "Baliza detectada"
                            PicoConnectionState.NEEDS_PERMISSION -> "Autorizar baliza USB"
                            PicoConnectionState.ERROR -> "Error en baliza"
                            PicoConnectionState.DISCONNECTED -> "Sin baliza · Toca para BT"
                        },
                        bg = picoBg,
                        fg = picoFg,
                        onClick = onToggleBroadcastMode,
                    )
                }

                val (llmBg, llmFg) = when (llmStatus.state) {
                    LlmState.READY -> OkGreenBg to OkGreen
                    LlmState.LOADING -> Lilac to Purple
                    LlmState.ERROR -> Color(0xFFFCE8E6) to Crimson
                    LlmState.NO_MODEL -> Lilac to Purple
                }
                StatusPill(
                    icon = Icons.Rounded.AutoAwesome,
                    text = when (llmStatus.state) {
                        LlmState.READY -> "LLM: ${llmStatus.modelName} (${llmStatus.backend})"
                        LlmState.LOADING -> "Cargando LLM…"
                        LlmState.ERROR -> "LLM: error al cargar"
                        LlmState.NO_MODEL -> "Cargar LLM local (Gemma)"
                    },
                    bg = llmBg,
                    fg = llmFg,
                    onClick = onLlmClick,
                )
            }
            HorizontalDivider(color = Edge)
        }
    }
}

@Composable
private fun StatusPill(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    text: String,
    bg: Color,
    fg: Color,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(20.dp))
            .background(bg)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = fg, modifier = Modifier.size(16.dp))
        Text(
            text = text,
            color = fg,
            fontSize = 12.sp,
            fontWeight = FontWeight.Medium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun StageHeroCard(
    message: String,
    statusMessage: String,
    isRecording: Boolean,
    isBusy: Boolean,
) {
    val pulse = rememberInfiniteTransition(label = "rec_pulse").animateFloat(
        initialValue = 1f,
        targetValue = 1.45f,
        animationSpec = infiniteRepeatable(tween(650), RepeatMode.Reverse),
        label = "rec_scale",
    )

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(
                Brush.linearGradient(
                    colors = listOf(PurpleDark, PurpleMid, PurpleBright),
                ),
            )
            .padding(22.dp),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Image(
                    painter = painterResource(R.drawable.logo_ave_m),
                    contentDescription = "AVE",
                    modifier = Modifier.height(22.dp),
                )
                Text(
                    text = "02076",
                    color = Color.White.copy(alpha = 0.85f),
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Medium,
                )
                Box(
                    modifier = Modifier
                        .width(1.dp)
                        .height(14.dp)
                        .background(Color.White.copy(alpha = 0.4f)),
                )
                Text(
                    text = "Madrid → Granada",
                    color = Color.White,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                )
            }

            Text(
                text = message,
                color = Color.White,
                fontSize = 24.sp,
                lineHeight = 30.sp,
                fontWeight = FontWeight.Bold,
                letterSpacing = (-0.4).sp,
            )

            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (isBusy) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(14.dp),
                        color = MintDot,
                        strokeWidth = 2.dp,
                    )
                } else {
                    Box(
                        modifier = Modifier
                            .size(10.dp)
                            .scale(if (isRecording) pulse.value else 1f)
                            .clip(CircleShape)
                            .background(if (isRecording) RecordingDot else MintDot),
                    )
                }
                Text(
                    text = statusMessage,
                    color = Color.White.copy(alpha = 0.92f),
                    fontSize = 14.sp,
                )
            }
        }
    }
}

@Composable
private fun FullscreenStageOverlay(
    message: String,
    statusMessage: String,
    isRecording: Boolean,
    isBusy: Boolean,
    onToggleRecord: () -> Unit,
    onExit: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.linearGradient(listOf(PurpleDark, PurpleMid, PurpleBright)))
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(24.dp),
    ) {
        Column(
            modifier = Modifier.fillMaxSize(),
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Image(
                        painter = painterResource(R.drawable.logo_ave_m),
                        contentDescription = "AVE",
                        modifier = Modifier.height(26.dp),
                    )
                    Text("02076 · Madrid → Granada", color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.Medium)
                }
                IconButton(onClick = onExit) {
                    Icon(Icons.Rounded.CloseFullscreen, contentDescription = "Salir", tint = Color.White)
                }
            }

            Text(
                text = message,
                color = Color.White,
                fontSize = 34.sp,
                lineHeight = 42.sp,
                fontWeight = FontWeight.Bold,
            )

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(statusMessage, color = Color.White.copy(alpha = 0.9f), modifier = Modifier.weight(1f))
                Spacer(Modifier.width(12.dp))
                Button(
                    onClick = onToggleRecord,
                    enabled = !isBusy,
                    shape = RoundedCornerShape(32.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = if (isRecording) Crimson else Color.White,
                        contentColor = if (isRecording) Color.White else Purple,
                    ),
                ) {
                    Icon(if (isRecording) Icons.Rounded.Stop else Icons.Rounded.Mic, contentDescription = null)
                    Spacer(Modifier.width(6.dp))
                    Text(if (isRecording) "Terminar" else "Grabar", fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
private fun SectionCard(content: @Composable () -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = Color.White),
        border = BorderStroke(1.dp, Color(0xFFE4E3E8)),
        elevation = CardDefaults.cardElevation(defaultElevation = 1.dp),
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            content()
        }
    }
}

@Composable
private fun LocalLlmSheetContent(
    llmStatus: LlmStatus,
    discoveredModels: List<File>,
    preferGpu: Boolean,
    importProgress: Float,
    externalDir: String,
    onToggleGpu: (Boolean) -> Unit,
    onImportModel: () -> Unit,
    onSelectModel: (File) -> Unit,
    onUnloadModel: () -> Unit,
    onRefresh: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 20.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = "Modelo LLM local (MediaPipe)",
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
            )
            IconButton(onClick = onRefresh) {
                Icon(Icons.Rounded.Refresh, contentDescription = "Actualizar lista")
            }
        }

        Text(
            text = llmStatus.detail,
            style = MaterialTheme.typography.bodyMedium,
            color = Muted,
        )

        if (importProgress in 0f..1f) {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("Importando modelo al almacenamiento interno… ${(importProgress * 100).toInt()}%", fontSize = 13.sp)
                LinearProgressIndicator(
                    progress = { importProgress },
                    modifier = Modifier.fillMaxWidth(),
                    color = Purple,
                )
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text("Aceleración por GPU (Vulkan)", fontWeight = FontWeight.Medium)
                Text(
                    "Si falla en este dispositivo, se usará CPU automáticamente.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Muted,
                )
            }
            Switch(
                checked = preferGpu,
                onCheckedChange = onToggleGpu,
                colors = SwitchDefaults.colors(checkedThumbColor = Color.White, checkedTrackColor = Purple),
            )
        }

        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Button(
                onClick = onImportModel,
                shape = RoundedCornerShape(32.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Purple),
            ) {
                Icon(Icons.Rounded.FolderOpen, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("Importar .task / .bin", fontWeight = FontWeight.Bold)
            }
            if (llmStatus.state == LlmState.READY) {
                OutlinedButton(
                    onClick = onUnloadModel,
                    shape = RoundedCornerShape(32.dp),
                ) {
                    Text("Descargar de RAM")
                }
            }
        }

        if (discoveredModels.isNotEmpty()) {
            HorizontalDivider(color = Edge)
            Text("Modelos detectados en el móvil", fontWeight = FontWeight.Bold, fontSize = 14.sp)
            discoveredModels.forEach { file ->
                val active = file.absolutePath == llmStatus.modelPath
                val sizeMb = file.length() / (1024 * 1024)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (active) Lilac else Paper)
                        .clickable { onSelectModel(file) }
                        .padding(12.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(file.name, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text("$sizeMb MB · ${file.parentFile?.name}", style = MaterialTheme.typography.bodySmall, color = Muted)
                    }
                    Text(
                        text = if (active) "Activo" else "Cargar",
                        color = Purple,
                        fontWeight = FontWeight.Bold,
                        fontSize = 13.sp,
                    )
                }
            }
        }

        HorizontalDivider(color = Edge)
        Text(
            text = "Cómo cargar Gemma en el móvil:\n" +
                "1. Descarga un modelo cuantizado en formato MediaPipe (.task), p. ej. Gemma 3 1B IT int4 o Gemma 3n E2B.\n" +
                "2. Impórtalo con el botón superior o envíalo por ADB:\n" +
                "   adb push gemma3-1b-it-int4.task $externalDir/",
            style = MaterialTheme.typography.bodySmall,
            color = Muted,
        )
    }
}
