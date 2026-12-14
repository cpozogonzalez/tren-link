package es.trenlink.cercanias

data class Packet(val train:String,val occupancy:List<Int>,val accessible:Set<Int> = setOf(2,5)){
    fun best(pmr:Boolean):Int = (1..occupancy.size).filter{!pmr || it in accessible}.minBy{occupancy[it-1]}
}
fun Journey.receive():Packet?{
    if(!signal || screen==Screen.Platform && step==1)return null
    if(screen==Screen.Platform && step==0)return Packet(other.train,listOf(15,35,42,80,54,39))
    val values=when((wave+tick/20)%3){
        0->listOf(82,63,91,48,22,36)
        1->listOf(64,27,83,44,72,41)
        else->listOf(43,52,80,18,35,60)
    }
    return Packet(route.train,values)
}
val Journey.packet get()=receive()?.takeIf{it.train==route.train}
val Journey.recommendation get()=packet?.let{
    val n=it.best(pmr)
    "Coche $n · ${it.occupancy[n-1]} % ocupado"
} ?: "Sin datos de ocupación"
fun direction(from:Int,to:Int):String{
    val count=kotlin.math.abs(to-from)
    if(count==0)return "Estás en el coche recomendado"
    return "$count ${if(count==1)"coche" else "coches"} hacia la ${if(to<from)"cabeza" else "cola"} del tren"
}
