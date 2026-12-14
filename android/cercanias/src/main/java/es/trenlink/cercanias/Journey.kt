package es.trenlink.cercanias

import es.trenlink.pa.*

import android.app.*
import android.content.*
import android.graphics.drawable.Icon
import android.os.*
import androidx.compose.runtime.*
import org.json.JSONArray
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import kotlin.math.*

data class Route(val line:String,val color:String,val stops:List<String>,val destination:String,val minutes:List<Int>,val train:String){
    val via get()=if ("Sol" in stops) "Sol" else "Recoletos"
    val track get()=if(via=="Sol") 2 else 5
    val end get()=20*stops.lastIndex
}
fun readRoutes(c:Context):List<Route>{
    val data=JSONArray(c.assets.open("routes.json").bufferedReader().use{it.readText()})
    return List(data.length()){i->
        val o=data.getJSONObject(i)
        val s=o.getJSONArray("stops")
        Route(o.getString("line"),o.getString("color"),List(s.length()){s.getString(it)},o.getString("destination"),List(s.length()){o.getJSONArray("minutes").getInt(it)},o.getString("train"))
    }
}
enum class Screen { Plan, Detail, Platform, Ride }
class Journey(val routes:List<Route>){
    var screen by mutableStateOf(Screen.Plan)
    var reverse by mutableStateOf(false)
    var route by mutableStateOf(routes.first())
    var customCard by mutableStateOf(false)
    val history=mutableStateListOf<Notice>()
    var signal by mutableStateOf(true)
    var pmr by mutableStateOf(false)
    var coach by mutableIntStateOf(3)
    var wave by mutableIntStateOf(0)
    val liveHistory=mutableStateListOf<Pair<Long,Map<String,String>>>()
    var lang by mutableIntStateOf(0)
    var step by mutableIntStateOf(0)
    var tick by mutableIntStateOf(0)
    var playing by mutableStateOf(false)
    var departure by mutableStateOf(LocalTime.now().plusMinutes(3))
    val options get()=routes.filter{it.stops.first()==if(reverse)"Atocha" else "Chamartín"}
    val other get()=options.first{it.via!=route.via && it.line!="C-1"}
    val arrived get()=tick>=route.end
    val section get()=min(tick/20,route.stops.lastIndex-1)
    val next get()=route.stops[section+1]
    val limit get()=tick in 23..34
    val delay get()=if(tick>=23) 5 else 3
    val speed get()=if(arrived) 0 else if(limit) 25 else min(74, min(tick%20,20-tick%20)*10)
    val elapsed get()=route.minutes[section]+(route.minutes[section+1]-route.minutes[section])*(if(arrived)1f else tick%20/20f)
    val remaining get()=ceil(route.minutes.last()-elapsed).toInt()+if(limit)ceil((35-tick)/6f).toInt() else 0
    val untilNext get()=remaining-route.minutes.last()+route.minutes[section+1]
    fun time(min:Int)=departure.plusMinutes(min.toLong()).format(DateTimeFormatter.ofPattern("HH:mm"))
    val eta get()=time(route.minutes.last()+delay)
    fun choose(r:Route){
        departure=LocalTime.now().plusMinutes(3L+options.indexOf(r)*3)
        route=r
        tick=0
        step=0
        history.clear()
        eventId=""
        signal=true
        coach=3
        wave=0
        playing=false
        screen=Screen.Detail
    }
    fun advance(t:Int){
        tick=t.coerceIn(0,route.end)
        if(arrived) playing=false
        if(screen==Screen.Ride)record()
    }
    fun translated(es:String,en:String,fr:String,ca:String,eu:String,gl:String)=listOf(es,en,fr,ca,eu,gl)
    val announcement get()=history.firstOrNull()?.texts?.get(lang) ?: messageTexts[lang]
    val transport get()="TrenLink"
    fun receiveTranscript(n:Notice){
        if(!signal || n.texts.size!=languageCodes.size || n.texts.any{it.isBlank()} || history.firstOrNull()?.id==n.id)return
        history.add(0,n)
        if(history.size>60)history.removeAt(history.lastIndex)
    }
    fun demoTranscript(){
        val text=translated("Por favor, mantengan libres las puertas y faciliten el acceso a personas con movilidad reducida.","Please keep the doors clear and allow access for passengers with reduced mobility.","Merci de dégager les portes et de faciliter l’accès aux personnes à mobilité réduite.",
            "Deixeu les portes lliures i faciliteu el pas a les persones amb mobilitat reduïda.",
            "Utzi ateak libre eta erraztu mugikortasun urriko pertsonen sarbidea.",
            "Deixen libres as portas e faciliten o acceso ás persoas con mobilidade reducida.")
        receiveTranscript(Notice("manual"+System.nanoTime(),time(if(screen==Screen.Platform)step else elapsed.toInt()+delay),transport,text))
    }
    var eventId=""
    val messageTexts get()=with(route){
        val v=track+1
        when {
            screen==Screen.Platform && step==0->translated("Por retraso del $line, entrará primero el ${other.line} con destino ${other.destination}.","The $line is delayed. The ${other.line} to ${other.destination} will arrive first.","Le $line est retardé. Le ${other.line} pour ${other.destination} entrera en premier.",
            "El $line va amb retard. Entrarà primer el ${other.line} amb destinació a ${other.destination}.",
            "$line trena atzeratuta dator. ${other.destination} helmuga duen ${other.line} trena iritsiko da lehenengo.",
            "O $line leva atraso. Entrará primeiro o ${other.line} con destino a ${other.destination}.")
            screen==Screen.Platform && step==1->translated("Atención, cambio de vía. El tren $train con destino $destination saldrá de la vía $v.","Platform change. Train $train to $destination will leave from platform $v.","Changement de voie. Le train $train pour $destination partira voie $v.",
            "Canvi de via. El tren $train amb destinació a $destination sortirà per la via $v.",
            "Trenbide aldaketa. $destination helmuga duen $train trena $v. bidetik aterako da.",
            "Cambio de vía. O tren $train con destino a $destination sairá pola vía $v.")
            screen==Screen.Platform->translated("Vía $v. Tren $line con destino $destination. Dejen salir antes de entrar.","Platform $v. $line to $destination. Please let passengers off first.","Voie $v. $line pour $destination. Merci de laisser descendre les voyageurs.",
            "Via $v. Tren $line amb destinació a $destination. Deixeu sortir abans d’entrar.",
            "$v. bidea. $destination helmuga duen $line trena. Utzi irteten sartu aurretik.",
            "Vía $v. Tren $line con destino a $destination. Deixen saír antes de entrar.")
            arrived->translated("Llegamos a ${stops.last()}. Recuerden recoger sus pertenencias.","Arriving at ${stops.last()}. Please take all your belongings.","Arrivée à ${stops.last()}. N’oubliez pas vos affaires.",
            "Arribem a ${stops.last()}. Recolliu les vostres pertinences.",
            "Helmugara iristen ari gara. ${stops.last()}. Hartu zuen gauzak.",
            "Chegamos a ${stops.last()}. Recollan as súas pertenzas.")
            limit->translated("Circulamos a 25 km/h por obras en la vía. Acumulamos cinco minutos de retraso.","Track works restrict speed to 25 km/h. We are five minutes late.","Vitesse limitée à 25 km/h pour travaux. Notre retard est de cinq minutes.",
            "Circulem a 25 km/h per obres a la via. Portem cinc minuts de retard.",
            "Lanak direla eta, 25 km/h-ko abiaduran goaz. Bost minutuko atzerapena dugu.",
            "Circulamos a 25 km/h por obras na vía. Levamos cinco minutos de atraso.")
            else->translated("Próxima parada, $next. ${if(next==stops.last()) "Prepárense para bajar." else "Correspondencia con Metro."}","Next stop, $next. ${if(next==stops.last()) "Please prepare to leave." else "Change here for the metro."}","Prochain arrêt, $next. ${if(next==stops.last()) "Préparez-vous à descendre." else "Correspondance avec le métro."}",
            "Pròxima parada, $next. ${if(next==stops.last()) "Prepareu-vos per baixar." else "Enllaç amb el metro."}",
            "Hurrengo geltokia, $next. ${if(next==stops.last()) "Prestatu jaisteko." else "Metroarekiko lotura."}",
            "Próxima parada, $next. ${if(next==stops.last()) "Prepárense para baixar." else "Ligazón co metro."}")
        }
    }
}

class Alerts(val c:Context){
    private val manager=c.getSystemService(NotificationManager::class.java)
    fun cancel()=manager.cancel(34)
    fun update(j:Journey)=with(j){
        if(screen!=Screen.Ride && screen!=Screen.Platform){cancel();return@with}
        if(!manager.areNotificationsEnabled())return@with
        val ride=screen==Screen.Ride
        val title=when{
            !signal->"TrenLink sin señal"
            !ride->listOf("Espera al ${route.line}","Cambio de vía","Este es tu tren")[step]
            arrived->"Has llegado a $next"
            else->next
        }
        val summary=when{
            !signal->"Esperando conexión"
            !ride->listOf("Entra el ${other.line} · Tu tren lleva 3 min de retraso","Antes vía ${route.track} · Salida ${time(3)}",recommendation)[step]
            arrived->announcement
            limit->"Obras en la vía  ·  25 km/h  ·  +5 min"
            else->"${route.stops.last()}  ·  Llegada $eta  ·  +$delay min"
        }
        val active=signal && !arrived
        val native=active && !customCard && Build.VERSION.SDK_INT>=36 && manager.canPostPromotedNotifications()
        val heading=if(!active)title else if(ride)"$next en $untilNext min" else "$title · Vía ${route.track+if(step>0)1 else 0}"
        manager.createNotificationChannel(NotificationChannel("viaje","Seguimiento de viaje",NotificationManager.IMPORTANCE_DEFAULT).apply{setSound(null,null)})
        val open=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b=Notification.Builder(c,"viaje").setSmallIcon(if(signal) R.drawable.link_signal else R.drawable.ic_follow_trip_train)
            .setContentIntent(open).setContentTitle("${route.line} · $heading").setSubText("Demo")
            .setColor(android.graphics.Color.parseColor(route.color)).setContentText(summary)
            .setVisibility(Notification.VISIBILITY_PUBLIC).setCategory(Notification.CATEGORY_NAVIGATION)
            .setShowWhen(false).setOnlyAlertOnce(true).setOngoing(!arrived).setAutoCancel(arrived)
        if(native && Build.VERSION.SDK_INT>=36){
            b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing",true) })
            if(ride){
                val accent=android.graphics.Color.parseColor(route.color)
                val style=Notification.ProgressStyle().setStyledByProgress(true)
                    .addProgressSegment(Notification.ProgressStyle.Segment(route.end).setColor(accent))
                    .setProgressTrackerIcon(Icon.createWithResource(c,R.drawable.ic_follow_trip_train).setTint(accent))
                    .setProgress(tick)
                for(i in 1 until route.stops.lastIndex)
                    style.addProgressPoint(Notification.ProgressStyle.Point(i*20).setColor(accent))
                b.setShortCriticalText("$untilNext min").setStyle(style)
            }else b.setStyle(Notification.BigTextStyle().bigText("$summary\n"+if(step==2)direction(coach,packet?.best(pmr) ?: coach) else announcement))
        }else if(active)decorate(c,b,title,summary)
        else b.setStyle(Notification.BigTextStyle().bigText(summary))
        manager.notify(34,b.build())
    }
}

data class Notice(val id:String,val time:String,val source:String,val texts:List<String>)
fun Journey.record(){
    if(!signal || screen.ordinal<2)return
    val id=if(screen==Screen.Platform)"v$step" else "t$next$limit$arrived"
    if(eventId==id)return
    eventId=id
    val texts=messageTexts
    receiveTranscript(Notice(id,time(if(screen==Screen.Platform)step else elapsed.toInt()+delay),transport,texts))
}
