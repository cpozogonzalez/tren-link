package es.trenlink.cercanias

import es.trenlink.pa.*

import android.app.Activity
import android.app.Instrumentation
import android.os.Bundle
import android.bluetooth.BluetoothManager
import android.bluetooth.le.*
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class CheckDemo:Instrumentation(){
    private var testRadio = false
    override fun onCreate(arguments:Bundle?){
        testRadio = arguments?.getString("radio")=="true"
        start()
    }

    @android.annotation.SuppressLint("MissingPermission")
    private fun checkRadio(){
        val scanner = targetContext.getSystemService(BluetoothManager::class.java).adapter.bluetoothLeScanner
        val decoder = Fragments()
        val done = CountDownLatch(1)
        val callback = object:ScanCallback(){
            override fun onScanResult(type:Int,result:ScanResult){
                val packet=result.scanRecord?.getManufacturerSpecificData(65535) ?: return
                val notice=decoder.accept(packet) ?: return
                val texts=decodeNotice(notice.second) ?: return
                if(texts.keys==languageCodes.toSet() && texts.values.toSet().size==6) done.countDown()
            }
        }
        val filter=ScanFilter.Builder().setManufacturerData(65535,byteArrayOf(84,76,2,4)).build()
        scanner.startScan(listOf(filter),ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),callback)
        try {
            check(done.await(25,TimeUnit.SECONDS)) { "No six-language broadcast received" }
        } finally {
            scanner.stopScan(callback)
        }
    }
    // Manufacturer data captured from the Pico 2 W. Deliver out of order.
    private fun checkBroadcast(){
        val packets = listOf(
            "544c02048a4baad1000350727565626120c2b7205072c3b3",
            "544c02048a4baad1010378696d61207061726164612c2043",
            "544c02048a4baad1020368616d617274c3ad6e2e"
        ).map { hex -> hex.chunked(2).map { it.toInt(16).toByte() }.toByteArray() }
        val decoder = Fragments()
        for (index in listOf(2, 0, 0)) check(decoder.accept(packets[index]) == null)
        check(decoder.accept(packets[1])?.second == "Prueba · Próxima parada, Chamartín.")
        packets[0][10] = 0
        packets.forEach { check(decoder.accept(it) == null) }
    }

    override fun onStart(){
        checkBroadcast()
        if(testRadio) checkRadio()
        val routes=readRoutes(targetContext)
        check(routes.size==21)
        val j=Journey(routes)
        var frames=0
        with(j){
            for(r in routes){
                reverse=r.stops.first()=="Atocha"
                choose(r)
                check(transport=="TrenLink")
                screen=Screen.Platform
                record()
                check(receive()?.train!=r.train && packet==null)
                step=1
                record()
                check(packet==null)
                step=2
                record()
                check(packet?.best(false)==5)
                demoTranscript()
                check(history.size==4 && history.first().source=="TrenLink")
                signal=false
                demoTranscript()
                check(history.size==4 && packet==null)
                signal=true
                screen=Screen.Ride
                for(t in 0..r.end){
                    advance(t)
                    check(announcement==messageTexts[lang])
                    check(remaining>=0 && untilNext>=0 && arrived==(t==r.end))
                    check(!limit || speed==25)
                    check(next in r.stops && history.first().texts.all{it.isNotBlank()})
                    for(w in 0..2){
                        wave=w
                        val p=checkNotNull(packet)
                        check(p.occupancy[p.best(false)-1]==p.occupancy.min())
                        check(p.best(true) in p.accessible)
                    }
                    frames++
                }
            }
        }
        finish(Activity.RESULT_OK,Bundle().apply{putString("result","OK: radio=$testRadio, ${routes.size} routes, $frames frames")})
    }
}
