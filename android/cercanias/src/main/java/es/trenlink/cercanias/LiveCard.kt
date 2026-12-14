package es.trenlink.cercanias

import android.app.Notification
import android.content.Context
import android.graphics.*
import android.view.View
import android.widget.RemoteViews

private fun Route.badge():Bitmap {
    val ink=Color.parseColor(color)
    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply{this.color=ink}
    val bmp=Bitmap.createBitmap(172,92,Bitmap.Config.ARGB_8888)
    Canvas(bmp).apply{
        drawRoundRect(0f,0f,172f,92f,22f,22f,paint)
        paint.color=if(Color.luminance(ink)>.35f)Color.BLACK else Color.WHITE
        paint.textAlign=Paint.Align.CENTER
        paint.typeface=Typeface.DEFAULT_BOLD
        paint.textSize=49f
        drawText(line,86f,46f-(paint.ascent()+paint.descent())/2,paint)
    }
    return bmp
}

// Only the route diagram is drawn. All labels remain accessible system text.
private fun Journey.rail(c:Context):Bitmap {
    val bmp=Bitmap.createBitmap(960,84,Bitmap.Config.ARGB_8888)
    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply{strokeCap=Paint.Cap.ROUND;strokeWidth=12f}
    val accent=Color.parseColor(route.color)
    val muted=0xffa4a8b2.toInt()
    val x=44f+872f*tick/route.end
    Canvas(bmp).apply{
        paint.color=muted
        drawLine(44f,42f,916f,42f,paint)
        paint.color=accent
        drawLine(44f,42f,x,42f,paint)
        route.stops.indices.forEach{i->
            val station=44f+872f*i/route.stops.lastIndex
            paint.color=if(station<=x || i==section+1)accent else muted
            drawCircle(station,42f,19f,paint)
            paint.color=Color.WHITE
            drawCircle(station,42f,10f,paint)
        }
        drawCircle(x,42f,42f,paint)
        paint.color=0xff15151a.toInt()
        drawCircle(x,42f,37f,paint)
        c.getDrawable(R.drawable.ic_follow_trip_train)?.mutate()?.let{
            it.setTint(Color.WHITE)
            it.setBounds(x.toInt()-20,17,x.toInt()+20,67)
            it.draw(this)
        }
    }
    return bmp
}

fun Journey.decorate(c:Context,b:Notification.Builder,title:String,summary:String){
    val ride=screen==Screen.Ride
    val badge=route.badge()
    fun card(expanded:Boolean)=RemoteViews(c.packageName,R.layout.live).apply{
        setImageViewBitmap(R.id.line_badge,badge)
        setContentDescription(R.id.line_badge,route.line)
        setTextViewText(R.id.stop_name,title)
        setTextViewText(R.id.countdown,if(ride)"$untilNext min" else "Vía ${route.track+if(step>0)1 else 0}")
        setTextViewText(R.id.summary,summary)
        setViewVisibility(R.id.extra,if(expanded)View.VISIBLE else View.GONE)
        if(expanded){
            if(ride){
                setImageViewBitmap(R.id.rail,rail(c))
                setContentDescription(R.id.rail,"Parada ${section+2} de ${route.stops.size}")
                setTextViewText(R.id.origin,route.stops.first())
                setTextViewText(R.id.arrival,"${route.stops.last()}  ·  $eta")
                setTextViewText(R.id.advice,recommendation)
                setTextViewText(R.id.services,"Aseo 2 ${if(limit)"ocupado" else "libre"}   ·   ${if(limit)24 else 22} °C   ·   $speed km/h")
            }else{
                setViewVisibility(R.id.rail,View.GONE)
                setTextViewText(R.id.origin,route.stops.first())
                setTextViewText(R.id.arrival,"Salida  ${time(3)}")
                setTextViewText(R.id.advice,if(step==2)direction(coach,packet?.best(pmr) ?: coach) else "Tren ${route.train} · Destino ${route.destination}")
                setTextViewText(R.id.services,announcement)
            }
        }
    }
    b.setStyle(Notification.DecoratedCustomViewStyle())
        .setCustomContentView(card(false)).setCustomBigContentView(card(true))
}
