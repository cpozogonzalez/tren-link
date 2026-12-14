package es.trenlink.cercanias

import es.trenlink.pa.*

import android.os.*
import androidx.activity.*
import androidx.activity.compose.*
import androidx.compose.animation.*
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import androidx.compose.ui.semantics.*


// Opacity curve from the packaged tracking tutorial, 10 frames at 30 fps.
private val trackingFade = tween<Float>(333, easing=CubicBezierEasing(.167f,.167f,.68f,.19f))
val Red=Color(0xffdc1b1f)
val Ink=Color(0xff0d0d0d)
val Fog=Color(0xfff0f1f6)
val Gray=Color(0xff595e67)
val Green=Color(0xff007852)
val Blue=Color(0xff1259ad)
val White=Color.White
val Font=FontFamily(Font(R.font.cercanias_sans_400_regular),Font(R.font.cercanias_sans_500_medium,FontWeight.Medium),Font(R.font.cercanias_sans_700_bold,FontWeight.Bold))
val Round=RoundedCornerShape(18.dp)
val Pill=RoundedCornerShape(50)
val Route.tint get()=Color(android.graphics.Color.parseColor(color))

class MainActivity:ComponentActivity(){
    lateinit var j:Journey
    private val alerts by lazy{Alerts(this)}
    private val handler=Handler(Looper.getMainLooper())
    private val timer=object:Runnable{
        override fun run(){
            if(j.playing && j.screen==Screen.Ride){
                j.advance(j.tick+1)
                alerts.update(j)
            }
            handler.postDelayed(this,1000)
        }
    }
    override fun onCreate(state:Bundle?){
        super.onCreate(state)
        enableEdgeToEdge()
        j=lastCustomNonConfigurationInstance as? Journey ?: Journey(readRoutes(this))
        val prefs=getSharedPreferences("announcements",MODE_PRIVATE)
        val initial=prefs.getString("language",resources.configuration.locales[0].language)
        j.lang=languageCodes.indexOf(initial).coerceAtLeast(0)
        handler.postDelayed(timer,1000)
        setContent{
            LaunchedEffect(j.lang){
                prefs.edit().putString("language",languageCodes[j.lang]).apply()
                if(j.screen!=Screen.Plan) getSystemService(android.app.NotificationManager::class.java).cancel(35)
            }
            MaterialTheme(colorScheme=lightColorScheme(primary=Red)){
                App(j){
                    if(Build.VERSION.SDK_INT>=33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=0)
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),5)
                }
                LaunchedEffect(j.screen,j.step,j.customCard,j.signal,j.wave,j.pmr,j.coach,j.lang,j.history.firstOrNull()?.id){
                    j.record()
                    alerts.update(j)
                }
            }
        }
    }
    override fun onRetainCustomNonConfigurationInstance():Any=j
    override fun onDestroy(){
        handler.removeCallbacks(timer)
        if(isFinishing)alerts.cancel()
        super.onDestroy()
    }
    override fun onResume(){super.onResume();alerts.update(j)}
}

@Composable fun T(s:String,size:Int=15,bold:Boolean=false,color:Color=Ink,m:Modifier=Modifier){
    Text(s,m,color=color,fontSize=size.sp,lineHeight=(size*1.28f).sp,fontFamily=Font,fontWeight=if(bold)FontWeight.Bold else FontWeight.Normal)
}
@Composable fun I(id:Int,n:Int=20,c:Color=Ink,desc:String?=null)=Icon(painterResource(id),desc,Modifier.size(n.dp),tint=c)
@Composable fun H(m:Modifier=Modifier,gap:Int=8,content:@Composable RowScope.()->Unit)=Row(m,Arrangement.spacedBy(gap.dp),Alignment.CenterVertically,content)
@Composable fun V(m:Modifier=Modifier,gap:Int=10,content:@Composable ColumnScope.()->Unit)=Column(m,Arrangement.spacedBy(gap.dp),content=content)
@Composable fun Badge(r:Route)=T(r.line,14,true,if(r.tint.luminance()>.39)Ink else White,Modifier.background(r.tint,RoundedCornerShape(6.dp)).padding(7.dp,4.dp))
@Composable fun Track(v:Int)=T("Vía $v",13,true,Blue,Modifier.background(Color(0xffe6f1ff),RoundedCornerShape(5.dp)).padding(6.dp,3.dp))
@Composable fun Action(label:String,click:()->Unit){
    Box(Modifier.fillMaxWidth().padding(16.dp,10.dp).clip(Pill).background(Red).clickable(onClick=click).heightIn(min=52.dp).padding(10.dp),Alignment.Center){T(label,16,true,White)}
}
@Composable fun Chip(label:String,active:Boolean=false,click:()->Unit){
    Box(Modifier.clip(Pill).background(if(active)Ink else Fog).clickable(onClick=click).padding(13.dp,10.dp)){T(label,13,true,if(active)White else Ink)}
}
@Composable fun LinkMark(j:Journey,click:()->Unit){
    H(Modifier.clip(Pill).background(if(j.signal) Color(0xffe3f7ef) else Fog).clickable(onClick=click).padding(10.dp,7.dp),5){
        I(R.drawable.link_signal,19,if(j.signal)Green else Gray)
        T(if(j.signal)"TrenLink" else "Sin señal",13,true,if(j.signal)Green else Gray)
    }
}
@Composable fun Header(title:String,back:()->Unit,ride:Boolean=false,end:(()->Unit)?=null){
    Box(Modifier.fillMaxWidth().background(if(ride)Red else White).height(57.dp).padding(horizontal=12.dp),Alignment.Center){
        Box(Modifier.align(Alignment.CenterStart).size(40.dp).clip(CircleShape).background(if(ride)White else Fog).clickable(onClick=back),Alignment.Center){I(R.drawable.ic_arrow_back,21,Ink,"Volver")}
        T(title,16,true,if(ride)White else Ink)
        if(end!=null)T("Terminar",13,true,White,Modifier.align(Alignment.CenterEnd).clickable(onClick=end).padding(6.dp))
    }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable fun App(j:Journey,permission:()->Unit)=with(j){
    var live by rememberSaveable {mutableStateOf(false)}
    if(live){LivePA(j){live=false};return@with}
    var sheet by remember{mutableStateOf("")}
    val back:()->Unit={
        playing=false
        if(screen==Screen.Ride){screen=Screen.Detail;tick=0;step=0;history.clear();eventId=""}
        else screen=Screen.entries[(screen.ordinal-1).coerceAtLeast(0)]
    }
    BackHandler(screen!=Screen.Plan){back()}
    val ride=screen==Screen.Ride
    val view=androidx.compose.ui.platform.LocalView.current
    val activity=androidx.compose.ui.platform.LocalContext.current as MainActivity
    SideEffect{androidx.core.view.WindowCompat.getInsetsController(activity.window,view).isAppearanceLightStatusBars=!ride}
    Box(Modifier.fillMaxSize().background(if(ride)Red else White).statusBarsPadding().background(White).navigationBarsPadding()){
        AnimatedContent(screen,transitionSpec={
            val d=if(targetState>initialState)1 else -1
            (slideInHorizontally(tween(320)){it*d}+fadeIn(tween(200))) togetherWith (slideOutHorizontally(tween(320)){-it*d/3}+fadeOut(tween(220)))
        },label="Navegación"){page->
            Column(Modifier.fillMaxSize().background(White)){
                when(page){
                    Screen.Plan->Planner(j){live=true}
                    Screen.Detail->{
                        Header("Detalle de trayecto",back)
                        Detail(j)
                        Action("Seguir trayecto"){step=0;screen=Screen.Platform;permission()}
                    }
                    Screen.Platform->{
                        Header("En el andén",back)
                        Platform(j){sheet=it}
                        Action(if(!signal)"Recuperar señal" else listOf("Simular cambio de vía","Detectar mi tren","Ya estoy a bordo")[step]){
                            if(!signal)signal=true
                            else if(step<2)step++ else {screen=Screen.Ride;playing=!arrived}
                        }
                    }
                    Screen.Ride->{
                        Header(if(arrived)"Fin del viaje" else "En camino",back,true){playing=false;screen=Screen.Plan}
                        Ride(j){sheet=it}
                    }
                }
            }
        }
    }
    if(sheet!="")ModalBottomSheet(onDismissRequest={sheet=""},containerColor=White,sheetState=rememberModalBottomSheetState(skipPartiallyExpanded=true)){
        V(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(20.dp,4.dp,20.dp,28.dp),16){
            T(sheet,23,true)
            when(sheet){
                "TrenLink"->{
                    val manager=activity.getSystemService(android.app.NotificationManager::class.java)
                    val enabled=manager.areNotificationsEnabled()
                    val promoted=Build.VERSION.SDK_INT>=36 && manager.canPostPromotedNotifications()
                    T(if(!enabled)"Notificaciones desactivadas" else if(promoted && !customCard)"Live Update de Android" else "Tarjeta de viaje TrenLink",14,true,Blue)
                    if(promoted)H{Chip("Live Update",!customCard){customCard=false};Chip("Tarjeta TrenLink",customCard){customCard=true}}
                    Chip("Ajustes de notificaciones"){
                        activity.startActivity(android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(android.provider.Settings.EXTRA_APP_PACKAGE,activity.packageName))
                    }
                    T("Baliza simulada · ${if(!signal)"Sin señal" else receive()?.let{"Tren ${it.train}"} ?: "Estación de ${route.stops.first()}"}")
                    T("El icono de ondas señala la información local de TrenLink. La demo funciona sin datos móviles.",15,false,Gray)
                    Action(if(signal)"Simular pérdida de señal" else "Recuperar señal"){signal=!signal;sheet=""}
                }
                "Megafonía"->{
                    Languages(j)
                    if(signal)Action("Recibir locución por $transport"){demoTranscript()}
                    history.forEach{n->V(Modifier.fillMaxWidth().background(Fog,Round).padding(16.dp)){
                        T("${n.time}   ·   ${n.source}",13,true,Green)
                        T(n.texts[lang],18)
                    }}
                }
                "A bordo"->{Services(j);if(signal) Coaches(j);Timeline(j)}
                else->Timeline(j)
            }
        }
    }
}

@Composable fun ColumnScope.Planner(j:Journey,openPA:()->Unit)=with(j){
    var via by rememberSaveable {mutableStateOf("Todas")}
    H(Modifier.fillMaxWidth().padding(16.dp,12.dp)){
        I(R.drawable.logo_cercanias,34,Color.Unspecified)
        T("MZA Cercanías",17,true,m=Modifier.weight(1f))
        Chip("Megafonía en vivo",true,openPA)
    }
    V(Modifier.fillMaxWidth().background(Fog).padding(16.dp),12){
        T("¿A dónde quieres ir?",21,true)
        H(Modifier.fillMaxWidth().clip(Round).background(White).border(1.dp,Gray,Round).padding(14.dp,8.dp)){
            AnimatedContent(reverse,modifier=Modifier.weight(1f),label="Sentido"){rev->
                V(gap=8){
                    H{T("De",13,color=Gray,m=Modifier.width(26.dp));T(if(rev)"Atocha" else "Chamartín",16,true)}
                    HorizontalDivider(color=Fog)
                    H{T("A",13,color=Gray,m=Modifier.width(26.dp));T(if(rev)"Chamartín" else "Atocha",16,true)}
                }
            }
            Box(Modifier.size(44.dp).clip(CircleShape).background(Fog).clickable{reverse=!reverse},Alignment.Center){I(R.drawable.ic_switch_directions,22,Ink,"Invertir sentido")}
        }
        H{listOf("Todas","Sol","Recoletos").forEach{Chip(if(it=="Todas")it else "Por $it",via==it){via=it}}}
    }
    val scroll=rememberScrollState()
    LaunchedEffect(reverse,via){scroll.scrollTo(0)}
    V(Modifier.fillMaxWidth().verticalScroll(scroll).padding(16.dp),12){
        T("Trayectos recomendados",19,true)
        options.forEachIndexed{i,r->
            if(via=="Todas"||via==r.via){
                V(Modifier.fillMaxWidth().clip(Round).border(1.dp,Color(0xff93959b),Round).clickable{choose(r)}.padding(15.dp),8){
                    H{Badge(r);T("Por ${r.via}",14,true,m=Modifier.weight(1f));I(R.drawable.ic_clock,17);T("${r.minutes.last()} min",15,true)}
                    H{T("${time(i*3)}  →  ${time(i*3+r.minutes.last())}",17,true,m=Modifier.weight(1f));Track(r.track)}
                    H{T("Destino ${r.destination}",14,color=Gray,m=Modifier.weight(1f));I(R.drawable.link_signal,19,Green,"TrenLink");I(R.drawable.ic_chevron_right,16)}
                    if(r.line.startsWith("C-8"))T("Tramo C-2 · Enlace en Chamartín",13,true,Blue)
                    if(r.stops.size==3)T("Sin parada en Nuevos Ministerios",13,true,Blue)
                    if(r.line=="C-1")T("Servicio especial de madrugada",13,true,Blue)
                }
            }
        }
        T("Horarios simulados · Datos abiertos de Cercanías, CC BY 4.0",12,color=Gray)
    }
}
@Composable fun ColumnScope.Detail(j:Journey)=with(j){
    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),horizontalAlignment=Alignment.CenterHorizontally){
        MapView(j,Modifier.fillMaxWidth().height(220.dp),false)
        Box(Modifier.padding(12.dp).size(60.dp,4.dp).background(Color.LightGray,Pill))
        T("Tiempo estimado",15)
        T("${route.minutes.last()} min",30)
        T("Salida ${time(0)}  →  Llegada ${time(route.minutes.last())}",16,true)
        H(Modifier.padding(10.dp)){I(R.drawable.link_signal,18,Green);T("TrenLink · Simulación sin cobertura",13,true,Green)}
        HorizontalDivider(color=Fog)
        V(Modifier.padding(18.dp)){Timeline(j)}
    }
}
@Composable fun Timeline(j:Journey)=with(j){
    H{Badge(route);T("Destino ${route.destination}",15,true,m=Modifier.weight(1f));Track(route.track+if(step>0)1 else 0)}
    T("Tren ${route.train}${if(route.line.startsWith("C-8"))" · Tramo C-2" else ""}",14,color=Gray)
    Column{
        route.stops.forEachIndexed{i,s->
            H(Modifier.heightIn(min=52.dp)){
                T(time(route.minutes[i]+if(screen==Screen.Ride && i>=2)delay else if(screen.ordinal>=2)3 else 0),14,true,m=Modifier.width(48.dp))
                Canvas(Modifier.size(22.dp,52.dp)){
                    val x=center.x
                    drawLine(route.tint,androidx.compose.ui.geometry.Offset(x,if(i==0)center.y else 0f),androidx.compose.ui.geometry.Offset(x,if(i==route.stops.lastIndex)center.y else size.height),4.dp.toPx())
                    drawCircle(route.tint,7.dp.toPx());drawCircle(White,4.dp.toPx())
                }
                T(s,16,i==0||i==route.stops.lastIndex,if(screen==Screen.Ride && tick>i*20)Gray else Ink)
            }
        }
    }
}

@Composable fun ColumnScope.Platform(j:Journey,open:(String)->Unit)=with(j){
    V(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),14){
        H{T(route.stops.first(),23,true,m=Modifier.weight(1f));LinkMark(j){open("TrenLink")}}
        H{Badge(route);V(Modifier.weight(1f),2){T("Destino ${route.destination}",15,true);T("Tren ${route.train} · ${time(3)}  (+3 min)",13,color=Gray)};Track(route.track+if(step>0)1 else 0)}
        HorizontalDivider(color=Fog)
        AnimatedContent(if(signal)step else -1,label="Baliza"){s->
            val good=s==2
            val color=if(good)Green else if(s==1)Blue else Red
            V(Modifier.fillMaxWidth().background(color.copy(alpha=.075f),Round).padding(15.dp),7){
                H{I(if(good)R.drawable.ic_circle_check else R.drawable.ic_alert_triangle,23,color);T(when(s){0->"Este no es tu tren";1->"Cambio de vía";2->"Este es tu tren";else->"Señal interrumpida"},18,true,color)}
                T(when(s){
                    0->"Entra el ${other.line} a ${other.destination} (${other.train}). Espera al ${route.line}."
                    1->"Tu tren sale ahora de la vía ${route.track+1}. Antes, vía ${route.track}."
                    2->"Tren ${route.train} detectado en la vía ${route.track+1}."
                    else->"Toca «Sin señal» para volver a conectar."
                },15)
            }
        }
        if(packet!=null)Coaches(j)
        Caption(j,open)
        if(step<2) V{
            T("Tu recorrido",17,true)
            Timeline(j)
        }
    }
}
@Composable fun Coaches(j:Journey)=with(j){
    val p=packet ?:return@with
    val best=p.best(pmr)
    V(Modifier.fillMaxWidth(),9){
        H{I(R.drawable.link_signal,20,Green);T(if(pmr)"Menor ocupación · PMR" else "Menor ocupación",17,true)}
        AnimatedContent(recommendation,label="Recomendación"){T(it,21,true,Green)}
        T(direction(coach,best),15,true)
        H{T("← Cabeza",12,color=Gray,m=Modifier.weight(1f));T("Cola →",12,color=Gray)}
        H(Modifier.fillMaxWidth(),4){
            p.occupancy.forEachIndexed{i,load->
                val n=i+1
                val fill=when{load>=75->Red;load>=45->Color(0xffbf6a00);else->Green}
                val level by animateFloatAsState(load/100f,tween(550),label="Ocupación")
                val shape=RoundedCornerShape(9.dp)
                Column(Modifier.weight(1f).clip(shape).background(if(n==best)Green else Fog).border(if(coach==n)2.dp else 0.dp,if(coach==n)Ink else Color.Transparent,shape).clickable{coach=n}.padding(3.dp,7.dp),horizontalAlignment=Alignment.CenterHorizontally){
                    val fg=if(n==best)White else Ink
                    T("$n",15,true,fg)
                    Box(Modifier.padding(vertical=5.dp).fillMaxWidth(.87f).height(5.dp).background(fg.copy(alpha=.15f),Pill)){
                        Box(Modifier.fillMaxHeight().fillMaxWidth(level).background(if(n==best)White else fill,Pill))
                    }
                    T("$load%",12,true,fg)
                }
            }
        }
        T("Estás junto al coche $coach. Toca otro para cambiar tu posición.",13,color=Gray)
        H{Chip("Solo PMR",pmr){pmr=!pmr};Chip("Simular subida"){wave++}}
        if(pmr)T("Acceso adaptado en los coches 2 y 5.",13,color=Blue)
    }
}
@Composable fun Caption(j:Journey,open:(String)->Unit)=with(j){
    V(Modifier.fillMaxWidth().clip(Round).background(Fog).clickable{open("Megafonía")}.padding(14.dp)){
        H{I(R.drawable.link_signal,19,if(signal)Green else Gray);T("Megafonía",16,true,m=Modifier.weight(1f));T(if(signal)history.firstOrNull()?.source ?: transport else "Historial",12,true,Gray);I(R.drawable.ic_chevron_right,16)}
        if(signal)AnimatedContent(announcement,transitionSpec={fadeIn(trackingFade) togetherWith fadeOut(tween(110))},label="Locución"){T(it,16,m=Modifier.semantics{liveRegion=LiveRegionMode.Polite})}
        Languages(j)
    }
}
@Composable fun Services(j:Journey)=with(j){
    if(signal){
        H{I(R.drawable.link_signal,20,Green);T("Servicios del tren",18,true)}
        T("Aseo adaptado · Coche 2 · ${if(limit)"Ocupado" else "Libre"}")
        T("Aseo · Coche 5 · ${if(limit)"Libre" else "Ocupado"}")
        T("Climatización · ${if(limit)"24 °C · Ajustando" else "22 °C · En servicio"}")
        T("Wi-Fi local · Activa · Sin internet")
        T("Cafetería · No disponible en este tren",14,color=Gray)
    }else T("Servicios sin actualizar · Sin señal")
}
@Composable fun ColumnScope.Ride(j:Journey,open:(String)->Unit)=with(j){
    V(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),0){
        H(Modifier.fillMaxWidth().background(Fog).padding(15.dp,10.dp)){
            V(Modifier.weight(1f),2){T("Tiempo restante",13,color=Gray);T(if(signal)"$remaining min" else "—",18,true)}
            V(gap=2){T("Llegada",13,color=Gray);T(if(signal)eta else "—",18,true)}
            LinkMark(j){open("TrenLink")}
        }
        Box{
            MapView(j,Modifier.fillMaxWidth().height(225.dp),true)
            H(Modifier.padding(12.dp).shadow(3.dp,Pill).background(White,Pill).padding(10.dp,6.dp)){
                Badge(route);T(if(signal)"$speed km/h" else "Sin señal",14,true)
            }
        }
        V(Modifier.padding(15.dp,10.dp),11){
            H(Modifier.fillMaxWidth().clip(Round).background(Ink).clickable{open("Paradas")}.padding(14.dp)){
                V(Modifier.weight(1f),3){
                    AnimatedContent(if(!signal)"Esperando a TrenLink" else if(arrived)"Has llegado a $next" else "Próxima parada: $next",transitionSpec={fadeIn(trackingFade) togetherWith fadeOut(tween(110))},label="Parada"){T(it,16,true,White)}
                    T(if(!signal)"Ver recorrido" else if(arrived)"Fin del trayecto" else if(limit)"Obras · Límite 25 km/h · +5 min" else "En $untilNext min · +$delay min",14,color=White)
                };I(R.drawable.ic_chevron_right,19,White)
            }
            H(Modifier.fillMaxWidth().clip(Round).border(1.dp,Color.LightGray,Round).clickable{open("A bordo")}.padding(13.dp)){
                I(R.drawable.link_signal,20,if(signal)Green else Gray)
                V(Modifier.weight(1f),3){T(recommendation,16,true);T(if(signal)"Aseo 2 ${if(limit)"ocupado" else "libre"} · ${if(limit)24 else 22} °C · Servicios" else "Ver servicios",13,color=Gray)}
                I(R.drawable.ic_chevron_right,18)
            }
            Caption(j,open)
        }
    }
    if(arrived)Action("Finalizar trayecto"){screen=Screen.Plan}
    else H(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(14.dp,8.dp)){
        Chip(if(playing)"Pausar" else "Continuar",true){playing=!playing}
        if(tick<23)Chip("Obras"){advance(25)}
        Chip("Siguiente parada"){advance((section+1)*20)}
    }
}
