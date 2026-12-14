package es.trenlink.cercanias

import android.Manifest.permission.*
import android.annotation.SuppressLint
import android.app.*
import android.bluetooth.BluetoothManager
import android.bluetooth.le.*
import android.os.Build
import androidx.activity.compose.*
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import java.util.zip.CRC32
import java.util.zip.InflaterInputStream
import androidx.compose.material3.*
import org.json.JSONObject

val languageCodes = listOf("es","en","fr","ca","eu","gl")
private val languageNames = listOf("Español","English","Français","Català","Euskara","Galego")
private val titles = listOf("Megafonía","Announcements","Annonces","Megafonia","Megafonia","Megafonía")

@Composable fun Languages(j:Journey){
    var open by remember{mutableStateOf(false)}
    Box {
        Chip(languageNames[j.lang]+"  ▾",true){open=true}
        DropdownMenu(expanded=open,onDismissRequest={open=false}){
            languageNames.forEachIndexed { index,name ->
                DropdownMenuItem(text={T(name,16,index==j.lang)},onClick={
                    j.lang=index
                    open=false
                })
            }
        }
    }
}

fun decodeNotice(payload:String):Map<String,String>? {
    if(!payload.startsWith("{")) return mapOf("es" to payload)
    return runCatching {
        val json=JSONObject(payload)
        languageCodes.associateWith { code -> json.getString(code).also { require(it.isNotBlank()) } }
    }.getOrNull()
}

class Fragments {
    private val buffers = LinkedHashMap<Long, Array<ByteArray?>>()
    fun accept(frame: ByteArray): Pair<Long,String>? {
        if (frame.size !in 11..24 || !frame.copyOfRange(0,4).contentEquals(byteArrayOf(84,76,2,4))) return null
        val id = (4..7).fold(0L){n,i -> n*256 + (frame[i].toInt() and 255)}
        val index = frame[8].toInt()
        val count = frame[9].toInt()
        if (count !in 1..125 || index !in 0 until count) return null
        val parts = buffers.getOrPut(id){arrayOfNulls(count)}
        if (buffers.size>8) buffers.remove(buffers.keys.first())
        if (parts.size!=count) return null
        parts[index]=frame.copyOfRange(10,frame.size)
        if (parts.any{it==null}) return null
        buffers.remove(id)
        val data=parts.filterNotNull().reduce{a,b->a+b}
        if (CRC32().apply{update(data)}.value!=id) return null
        val content = if(data.take(3)==listOf<Byte>(84,76,54)){
            runCatching {
                InflaterInputStream(data.inputStream(3,data.size-3)).use { stream ->
                    val bytes=ByteArray(8192)
                    var size=0
                    while(size<bytes.size){
                        val read=stream.read(bytes,size,bytes.size-size)
                        if(read<0)break
                        size+=read
                    }
                    require(size<bytes.size)
                    String(bytes,0,size,Charsets.UTF_8)
                }
            }.getOrNull() ?: return null
        }else data.toString(Charsets.UTF_8)
        return id to content
    }
}

@SuppressLint("MissingPermission")
@Composable fun LivePA(j:Journey,close:()->Unit){
    BackHandler(onBack=close)
    val c=LocalContext.current
    var connection by remember{mutableStateOf("")}
    var status by remember{mutableStateOf("Preparando TrenLink")}
    val history=j.liveHistory
    val code=languageCodes[j.lang]
    val visible=history.mapNotNull { it.second[code] }
    fun receive(item:Pair<Long,String>){
        if(history.firstOrNull()?.first==item.first) return
        val texts=decodeNotice(item.second) ?: return
        history.add(0,item.first to texts)
        if(history.size>30) history.removeAt(history.lastIndex)
    }
    LaunchedEffect(j.lang,history.firstOrNull()?.first){
        val manager=c.getSystemService(NotificationManager::class.java)
        val text=history.firstOrNull()?.second?.get(code)
        if(text==null) manager.cancel(35)
        else if(manager.areNotificationsEnabled()){
            manager.createNotificationChannel(NotificationChannel("pa","Megafonía",NotificationManager.IMPORTANCE_HIGH))
            val msg=Notification.Builder(c,"pa").setSmallIcon(R.drawable.link_signal)
                .setContentTitle("${titles[j.lang]} · TrenLink").setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setVisibility(Notification.VISIBILITY_PUBLIC).setAutoCancel(true).build()
            manager.notify(35,msg)
        }
    }
    val grant=rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()){
        if(it.filterKeys{k->k!=POST_NOTIFICATIONS}.values.all{ok->ok}) connection="radio"
        else status="Autoriza los dispositivos cercanos para recibir avisos"
    }
    fun startListening(){
        grant.launch(when{
                    Build.VERSION.SDK_INT>=33->arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT,POST_NOTIFICATIONS)
                    Build.VERSION.SDK_INT>=31->arrayOf(BLUETOOTH_SCAN,BLUETOOTH_CONNECT)
                    else->arrayOf(ACCESS_FINE_LOCATION)
                })
    }
    LaunchedEffect(Unit){startListening()}
    DisposableEffect(connection){
        if(connection!="radio") return@DisposableEffect onDispose{}
        val decoder=Fragments()
        val callback=object:ScanCallback(){
            override fun onScanResult(type:Int,result:ScanResult){
                if(connection!="radio")return
                val packet=result.scanRecord?.getManufacturerSpecificData(65535) ?: return
                decoder.accept(packet)?.let{status="Señal recibida · TrenLink"; receive(it)}
            }
            override fun onScanFailed(code:Int){status="Error de recepción $code. Vuelve a conectar"}
        }
        val scanner=runCatching{c.getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeScanner}.getOrNull()
        val filter=ScanFilter.Builder().setManufacturerData(65535,byteArrayOf(84,76,2,4)).build()
        status=if(scanner==null)"Activa la radio del móvil" else "Escuchando · TrenLink"
        runCatching{scanner?.startScan(listOf(filter),ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),callback)}
            .onFailure{status="Revisa los permisos de dispositivos cercanos"}
        onDispose{runCatching{scanner?.stopScan(callback)}}
    }
    V(Modifier.fillMaxSize().background(White).systemBarsPadding().verticalScroll(rememberScrollState()).padding(16.dp),16){
        Header("Megafonía en vivo",close)
        H{
            Languages(j)
            if(connection=="radio") Chip("Parar"){connection="";status="Desconectado"}
            else Chip("Escuchar TrenLink",true){startListening()}
        }
        T(status,14,true,Gray)
        visible.forEachIndexed{i,p->T(p,if(i==0)24 else 17,i==0,Ink,Modifier.fillMaxWidth().background(Fog,Round).padding(18.dp))}
    }
}
