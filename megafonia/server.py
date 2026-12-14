from pathlib import Path
import json
from accel import (
    ASREngine,
    acceleration_summary,
    allowed_hosts,
    load_llm,
    perf_cpu_count,
    print_startup_banner,
    probe_ports,
    server_port,
)
from translate import translate, languages
from redaccion import CONTEXT, OUTPUT, RULES, checks, rewrite
import threading
import time
import zlib

import serial
from flask import Flask, request, send_file, abort
from waitress import serve

ROOT = Path(__file__).parent
INITIAL_PROMPT = (
    "El tren con destino a Madrid Atocha saldrá por la vía indicada. Por obras en la vía. "
    "AVE Madrid Atocha, Córdoba, Puente Genil-Herrera, Antequera-Santa Ana, Antequera AV, Granada. "
    "El transbordo se realizará en la estación. Coche, vía y andén."
)
console = Flask("operador", static_folder=None)
console.config["MAX_CONTENT_LENGTH"] = 4_000_000
inference = threading.Lock()
publish_lock = threading.Lock()
asr = ASREngine(ROOT)
editor, llm_info = load_llm(ROOT / "models/gemma.gguf", n_ctx=CONTEXT)
accel_info = acceleration_summary(asr, llm_info, perf_cpu_count())

def send_probe(payload):
    for device in probe_ports():
        try:
            with serial.Serial(device, 115200, timeout=1, write_timeout=1, exclusive=True) as usb:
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
    if request.host not in allowed_hosts():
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
    return dict(rules=RULES, context=editor.n_ctx(), reserved=OUTPUT, acceleration=accel_info)

@console.post("/process")
def process():
    with inference:
        text=request.form.get("text","").strip()
        if "audio" in request.files:
            text = asr.transcribe_bytes(request.files["audio"].read(), initial_prompt=INITIAL_PROMPT)
        if not text or len(text)>750:
            return {"error":"Graba una frase clara de hasta 30 segundos."},400
        instructions = request.form.get("rules", "").strip() or RULES
        try:
            result, used = rewrite(editor, instructions, text)
        except ValueError as exc:
            return {"error":str(exc)}, 400
        texts = translate(result)
        warnings = checks(text, texts)
        return dict(original=text, result=result, texts=texts, changed=bool(warnings),
                    warnings=warnings, tokens=used, context=editor.n_ctx(), reserved=OUTPUT)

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
    if any(len(value)>180 for value in texts.values()):
        return {"error":"Ajusta cada idioma a 180 caracteres antes de emitir."},400
    raw=b"TL6"+zlib.compress(json.dumps({**texts, "_id":time.time_ns()},ensure_ascii=False,separators=(",",":")).encode(),9)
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
    port = server_port()
    print_startup_banner(accel_info, port)
    serve(console, host="127.0.0.1", port=port)
