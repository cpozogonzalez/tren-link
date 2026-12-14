package es.trenlink.pa

import java.util.zip.CRC32
import java.util.zip.InflaterInputStream
import org.json.JSONObject

val languageCodes = listOf("es","en","fr","ca","eu","gl")
val languageNames = listOf("Español","English","Français","Català","Euskara","Galego")
val titles = listOf("Megafonía","Announcements","Annonces","Megafonia","Megafonia","Megafonía")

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
