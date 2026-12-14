package es.trenlink.cercanias

import android.graphics.BitmapFactory
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.geometry.*
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.*

private val points=mapOf("Chamartín" to Offset(1780f,758f),"Nuevos Ministerios" to Offset(1593f,1400f),
    "Recoletos" to Offset(1621f,2009f),"Sol" to Offset(1383f,2179f),"Atocha" to Offset(1651f,2447f))
@Composable fun MapView(j:Journey,m:Modifier,ride:Boolean){
    val context=LocalContext.current
    val map=remember{context.assets.open("madrid.webp").use{BitmapFactory.decodeStream(it).asImageBitmap()}}
    val r=j.route
    val progress by animateFloatAsState(if(ride&&j.signal)j.tick/20f else 0f,tween(if(j.playing)960 else 450,easing=LinearEasing),label="Posición")
    val index=progress.toInt().coerceAtMost(r.stops.lastIndex-1)
    val a=points.getValue(r.stops[index])
    val b=points.getValue(r.stops[index+1])
    val train=a+(b-a)*(progress-index)
    val follow=ride && j.signal
    val focus=if(follow)train else Offset(1600f,1600f)
    val label=remember{android.graphics.Paint(1).apply{typeface=android.graphics.Typeface.DEFAULT_BOLD;textAlign=android.graphics.Paint.Align.CENTER}}
    Box(m.clipToBounds(),contentAlignment=Alignment.Center){
        Canvas(Modifier.fillMaxSize()){
            val scale=maxOf(if(follow)size.width/3100f else 0f,size.height/if(follow)1020f else 2230f)
            val origin=center-focus*scale
            fun xy(name:String)=origin+points.getValue(name)*scale
            val side=(3200*scale).toInt()
            drawRect(Color(0xfff2f1ef))
            if(!follow && size.width>side){
                drawImage(map,dstOffset=IntOffset(origin.x.toInt()-side,origin.y.toInt()),dstSize=IntSize(side,side))
                drawImage(map,dstOffset=IntOffset(origin.x.toInt()+side,origin.y.toInt()),dstSize=IntSize(side,side))
            }
            drawImage(map,dstOffset=IntOffset(origin.x.toInt(),origin.y.toInt()),dstSize=IntSize(side,side),filterQuality=FilterQuality.Medium)
            val path=Path()
            r.stops.forEachIndexed{i,name->
                val p=xy(name)
                if(i==0)path.moveTo(p.x,p.y) else path.lineTo(p.x,p.y)
            }
            drawPath(path,White,style=Stroke(8.dp.toPx(),join=StrokeJoin.Round))
            drawPath(path,r.tint,style=Stroke(5.dp.toPx(),join=StrokeJoin.Round))
            r.stops.forEach{name->
                val p=xy(name)
                drawCircle(Ink,5.dp.toPx(),p);drawCircle(White,3.dp.toPx(),p)
                label.textSize=12.dp.toPx()
                val dir=if(name=="Nuevos Ministerios"||name=="Sol")-1 else 1
                val x=p.x+dir*(label.measureText(name)/2+18.dp.toPx())
                drawContext.canvas.nativeCanvas.apply{
                    label.style=android.graphics.Paint.Style.STROKE
                    label.strokeWidth=3.dp.toPx()
                    label.color=White.toArgb()
                    drawText(name,x,p.y+4.dp.toPx(),label)
                    label.style=android.graphics.Paint.Style.FILL
                    label.color=Ink.toArgb()
                    drawText(name,x,p.y+4.dp.toPx(),label)
                }
            }
        }
        if(follow)Box(Modifier.size(34.dp).background(Ink,CircleShape).border(2.dp,White,CircleShape),Alignment.Center){I(R.drawable.ic_follow_trip_train,19,White)}
        T("© OpenStreetMap · OpenFreeMap",10,color=Gray,m=Modifier.align(Alignment.BottomEnd).background(White.copy(.9f)).padding(3.dp))
    }
}
