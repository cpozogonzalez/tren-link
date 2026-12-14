from pathlib import Path
import io
import json
from translate import translate, languages
import re
import threading
import time
import zlib

import serial
from serial.tools import list_ports
from flask import Flask, request, send_file, abort
from waitress import serve
from faster_whisper import WhisperModel
from llama_cpp import Llama

ROOT = Path(__file__).parent
console = Flask("operador", static_folder=None)
console.config["MAX_CONTENT_LENGTH"] = 4_000_000
inference = threading.Lock()
publish_lock = threading.Lock()
language_rule = "Escribe un aviso breve en español, catalán, euskera, gallego, francés e inglés."
rules = "Elimina muletillas y repeticiones. Corrige puntuación. Mantén estaciones, horas, vías y motivos. " + language_rule
asr = WhisperModel(str(ROOT/"models/whisper"), device="cpu", compute_type="int8", cpu_threads=4)
editor = Llama(model_path=str(ROOT/"models/qwen.gguf"), n_ctx=1536, n_threads=4, verbose=False, chat_format="chatml")

def rewrite(text, instructions):
    response = editor.create_chat_completion(messages=[
        {"role":"system","content":"Editas megafonía ferroviaria. Devuelve solo el aviso. Nunca inventes información. Escribe un aviso breve solo en español. "+instructions.replace(language_rule,"")},
        {"role":"user","content":text}
    ], temperature=0, max_tokens=170)
    return response["choices"][0]["message"]["content"].strip()

def send_probe(payload):
    for port in list_ports.comports():
        if port.vid != 0x2e8a or port.pid != 0x0005:
            continue
        try:
            with serial.Serial(port.device,115200,timeout=1,write_timeout=1,exclusive=True) as usb:
                usb.reset_input_buffer()
                usb.write(b"TL?\n")
                if usb.readline().strip()!=b"TL2":
                    continue
                command = b"PA "+payload.hex().encode() if payload else b"STOP"
                for i in range(0,len(command),48):
                    usb.write(command[i:i+48])
                    time.sleep(.015)
                usb.write(b"\n")
                if usb.readline().strip()==b"OK":
                    return True
        except serial.SerialException:
            continue
    return False

@console.before_request
def local_only():
    if request.host not in ("127.0.0.1:8765","localhost:8765"):
        abort(403)
    if request.method=="POST" and request.headers.get("X-TrenLink")!="1":
        abort(403)

@console.get("/")
def index():
    return send_file(ROOT/"index.html")

@console.get("/fonts/<weight>")
def font(weight):
    if weight not in {"regular", "medium", "bold"}:
        abort(404)
    fonts = ROOT.parent / "android/enruta/src/main/res/font"
    return send_file(fonts / f"renfe_sans_{weight}.ttf", max_age=86400)

@console.get("/config")
def config():
    return dict(rules=rules)

@console.post("/process")
def process():
    with inference:
        text=request.form.get("text","").strip()
        if "audio" in request.files:
            segments,_=asr.transcribe(io.BytesIO(request.files["audio"].read()), language="es",
                                      initial_prompt="Atención, viajeros. Madrid Atocha, Córdoba, Puente Genil-Herrera, Antequera-Santa Ana, Antequera AV, Granada, Madrid Chamartín, Nuevos Ministerios, Sol, Recoletos, Parla, Aranjuez, Guadalajara. Cambio de vía. El tren saldrá por la vía tres.", beam_size=4, vad_filter=True, condition_on_previous_text=False)
            text=" ".join(segment.text.strip() for segment in segments)
        if not text or len(text)>750:
            return {"error":"Graba una frase clara de hasta 30 segundos."},400
        result=rewrite(text,request.form.get("rules",rules)[:400])
        numbers=lambda s:re.findall(r'\d+',s)
        texts=translate(result)
        changed=any(numbers(text)!=numbers(value) for value in texts.values())
        return dict(original=text, result=result, texts=texts, changed=changed)

@console.post("/publish")
def publish():
    text=request.form.get("text","").strip()
    if not 0<len(text.encode())<=448:
        return {"error":"El aviso debe ocupar entre 1 y 448 bytes."},400
    if "texts" in request.form:
        try:
            texts=json.loads(request.form["texts"])
        except ValueError:
            abort(400)
        if not isinstance(texts,dict) or texts.get("es")!=text or set(texts)!={"es",*languages}:
            return {"error":"Revisa las seis versiones antes de enviar."},400
    else:
        with inference:
            texts=translate(text)
    if any(not isinstance(v,str) or not v.strip() or len(v.encode())>900 for v in texts.values()):
        return {"error":"Comprueba que todos los idiomas tengan un aviso breve."},400
    raw=b"TL6"+zlib.compress(json.dumps(texts,ensure_ascii=False,separators=(",",":")).encode(),9)
    if len(raw)>1750:
        return {"error":"Acorta el aviso para que quepa en la sonda."},400
    with publish_lock:
        identifier=zlib.crc32(raw)
        sent=send_probe(identifier.to_bytes(4,"big")+raw)
    return dict(probe=sent)

@console.post("/clear")
def clear():
    with publish_lock:
        return dict(probe=send_probe(None))

if __name__=="__main__":
    serve(console,host="127.0.0.1",port=8765)
