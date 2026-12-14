package es.trenlink.cercanias

import android.app.Activity
import android.app.Instrumentation
import android.os.Bundle

class CheckDemo:Instrumentation(){
    override fun onCreate(arguments:Bundle?){start()}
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
        val routes=readRoutes(targetContext)
        check(routes.size==21)
        val j=Journey(routes)
        var frames=0
        with(j){
            for(r in routes){
                reverse=r.stops.first()=="Atocha"
                choose(r)
                wifi=false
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
                wifi=true
                demoTranscript()
                check(history.size==4 && history.first().source=="Wi-Fi")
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
        finish(Activity.RESULT_OK,Bundle().apply{putString("result","OK: ${routes.size} routes, $frames frames")})
    }
}
