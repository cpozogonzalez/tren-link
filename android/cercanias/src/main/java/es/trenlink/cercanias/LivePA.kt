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

class Fragments {
    private val buffers = LinkedHashMap<Long, Array<ByteArray?>>()
    fun accept(frame: ByteArray): Pair<Long,String>? {
        if (frame.size !in 11..24 || !frame.copyOfRange(0,4).contentEquals(byteArrayOf(84,76,2,4))) return null
        val id = (4..7).fold(0L){n,i -> n*256 + (frame[i].toInt() and 255)}
        val index = frame[8].toInt()
        val count = frame[9].toInt()
        if (count !in 1..32 || index !in 0 until count) return null
        val parts = buffers.getOrPut(id){arrayOfNulls(count)}
        if (buffers.size>8) buffers.remove(buffers.keys.first())
        if (parts.size!=count) return null
        parts[index]=frame.copyOfRange(10,frame.size)
        if (parts.any{it==null}) return null
        buffers.remove(id)
        val data=parts.filterNotNull().reduce{a,b->a+b}
        if (CRC32().apply{update(data)}.value!=id) return null
        return id to data.toString(Charsets.UTF_8)
    }
}

@SuppressLint("MissingPermission")
@Composable fun LivePA(close:()->Unit){
    BackHandler(onBack=close)
    val c=LocalContext.current
    var connection by remember{mutableStateOf("")}
    var status by remember{mutableStateOf("Preparando TrenLink")}
    val history=remember{mutableStateListOf<Pair<Long,String>>()}
    fun receive(item:Pair<Long,String>,source:String){
        if(history.firstOrNull()?.first==item.first) return
        history.add(0,item)
        if(history.size>30) history.removeAt(history.lastIndex)
        val manager=c.getSystemService(NotificationManager::class.java)
        if(manager.areNotificationsEnabled()){
            manager.createNotificationChannel(NotificationChannel("pa","Megafonía",NotificationManager.IMPORTANCE_HIGH))
            val msg=Notification.Builder(c,"pa").setSmallIcon(R.drawable.link_signal)
                .setContentTitle("Megafonía · $source").setContentText(item.second)
                .setStyle(Notification.BigTextStyle().bigText(item.second))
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
                decoder.accept(packet)?.let{status="Señal recibida · TrenLink"; receive(it,"TrenLink")}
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
            if(connection=="radio") Chip("Parar"){connection="";status="Desconectado"}
            else Chip("Escuchar TrenLink",true){startListening()}
        }
        T(status,14,true,Gray)
        history.forEachIndexed{i,p->T(p.second,if(i==0)24 else 17,i==0,Ink,Modifier.fillMaxWidth().background(Fog,Round).padding(18.dp))}
    }
}
