from pathlib import Path
import json
import os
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
def resolve_llm_path() -> Path:
    override = os.environ.get("TRENLINK_LLM", "").strip()
    if override:
        path = Path(override)
        return path if path.is_absolute() else ROOT / path
    fast = ROOT / "models/gemma-3-1b-it.gguf"
    return fast if fast.exists() else ROOT / "models/gemma.gguf"

asr = ASREngine(ROOT)
LLM_PATH = resolve_llm_path()
editor, llm_info = load_llm(LLM_PATH, n_ctx=CONTEXT)
llm_info["model"] = LLM_PATH.name
accel_info = acceleration_summary(asr, llm_info, perf_cpu_count())

BROADCAST_SECONDS = 120.0
active_payload = None
active_until = 0.0


def _handshake(usb) -> bool:
    usb.reset_input_buffer()
    usb.write(b"\nTL?\n")
    usb.flush()
    for _ in range(3):
        line = usb.readline().strip()
        if line == b"TL2":
            return True
        if not line:
            break
    return False


def _write_command(usb, command: bytes) -> bytes:
    for i in range(0, len(command), 48):
        usb.write(command[i : i + 48])
        usb.flush()
        time.sleep(0.010)
    usb.write(b"\n")
    usb.flush()
    return usb.readline().strip()


def send_probe(payload, attempts: int = 3) -> bool:
    command = b"PA " + payload.hex().encode() if payload else b"STOP"
    for attempt in range(attempts):
        for device in probe_ports():
            try:
                with serial.Serial(device, 115200, timeout=2, write_timeout=2, exclusive=True) as usb:
                    if not _handshake(usb):
                        continue
                    if _write_command(usb, command) == b"OK":
                        return True
            except serial.SerialException:
                continue
        if attempt + 1 < attempts:
            time.sleep(0.15)
    return False


def _probe_is_idle() -> bool:
    for device in probe_ports():
        try:
            with serial.Serial(device, 115200, timeout=1, write_timeout=1, exclusive=True) as usb:
                if not _handshake(usb):
                    continue
                usb.write(b"ST?\n")
                usb.flush()
                return usb.readline().strip() == b"IDLE"
        except serial.SerialException:
            continue
    return False


def _probe_watchdog() -> None:
    while True:
        time.sleep(15)
        with publish_lock:
            payload = active_payload if time.monotonic() < active_until else None
            if payload is None:
                continue
            if _probe_is_idle():
                send_probe(payload, attempts=2)


threading.Thread(target=_probe_watchdog, daemon=True).start()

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
    global active_payload, active_until
    with publish_lock:
        identifier=zlib.crc32(raw)
        packet=identifier.to_bytes(4,"big")+raw
        active_payload=packet
        active_until=time.monotonic()+BROADCAST_SECONDS
        sent=send_probe(packet)
    return dict(probe=sent)

@console.post("/clear")
def clear():
    global active_payload, active_until
    with publish_lock:
        active_payload=None
        active_until=0.0
        return dict(probe=send_probe(None))

if __name__=="__main__":
    port = server_port()
    print_startup_banner(accel_info, port)
    serve(console, host="127.0.0.1", port=port)
