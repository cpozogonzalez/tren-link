package es.trenlink.cercanias

import android.app.Activity
import android.app.Instrumentation
import android.os.Bundle

class CheckDemo:Instrumentation(){
    override fun onCreate(arguments:Bundle?){start()}
    override fun onStart(){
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
