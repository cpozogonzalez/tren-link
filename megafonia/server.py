from pathlib import Path
import json
import os
import threading
import time
from typing import Any

import serial
from flask import Flask, abort, request, send_file
from waitress import serve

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
from protocol import (
    DEMO_SCENARIOS,
    FLAG_TSR,
    LANGUAGE_OPTIONS,
    PREDEFINED_EXAMPLES,
    REQUIRED_LANGUAGES,
    STATION_OPTIONS,
    TRAIN_STATES,
    TRAIN_STATES_BY_CODE,
    TrainStatus,
    encode_pa_packet,
    encode_train_status,
    normalize_pa_texts,
)
from redaccion import CONTEXT, OUTPUT, RULES, checks, fallback_rewrite, translate_with_llm

ROOT = Path(__file__).parent
INITIAL_PROMPT = (
    "El tren con destino a Madrid Atocha saldrá por la vía indicada. Por obras en la vía. "
    "AVE Madrid Atocha, Córdoba, Puente Genil-Herrera, Antequera-Santa Ana, Antequera AV, Granada. "
    "El transbordo se realizará en la estación. Coche, vía y andén."
)
BROADCAST_SECONDS = 120.0
STATUS_BROADCAST_SECONDS = 600.0
MAX_HISTORY_ITEMS = 50

console = Flask("operador", static_folder=None)
console.config["MAX_CONTENT_LENGTH"] = 4_000_000

inference = threading.Lock()
publish_lock = threading.Lock()
runtime_lock = threading.Lock()

asr: ASREngine | None = None
editor: Any = None
accel_info: dict[str, Any] = {}
_translate_fn: Any = None
_translate_template_fn: Any = None

active_payload: bytes | None = None
active_until: float = 0.0
active_status_frame: bytes | None = None
active_status_until: float = 0.0
status_seq: int = 0
sent_history: list[dict[str, Any]] = []
active_llm_name: str = ""
_watchdog_started: bool = False


def resolve_llm_path() -> Path:
    override = os.environ.get("TRENLINK_LLM", "").strip()
    if override:
        path = Path(override)
        return path if path.is_absolute() else ROOT / path
    best = ROOT / "models/gemma.gguf"
    return best if best.exists() else ROOT / "models/gemma-3-1b-it.gguf"


def discover_llm_models() -> list[dict[str, Any]]:
    models_dir = ROOT / "models"
    if not models_dir.is_dir():
        return []
    found: list[dict[str, Any]] = []
    for path in sorted(models_dir.glob("*.gguf"), key=lambda p: p.name.lower()):
        if path.is_file():
            found.append(
                {
                    "name": path.name,
                    "size_mb": round(path.stat().st_size / (1024 * 1024), 1),
                    "active": path.name == active_llm_name,
                }
            )
    return found


def _record_history(texts: dict[str, str], frame_count: int) -> dict[str, Any]:
    item = {
        "id": time.time_ns(),
        "timestamp": time.strftime("%H:%M:%S"),
        "transport": "Baliza",
        "texts": dict(texts),
        "frame_count": frame_count,
    }
    sent_history.insert(0, item)
    if len(sent_history) > MAX_HISTORY_ITEMS:
        del sent_history[MAX_HISTORY_ITEMS:]
    return item


def init_runtime() -> None:
    """Load ASR, LLM, translator, and start the Pico 2 W watchdog."""
    global asr, editor, accel_info, active_llm_name, _translate_fn, _translate_template_fn, _watchdog_started
    with runtime_lock:
        if asr is None:
            asr = ASREngine(ROOT)
        if editor is None:
            llm_path = resolve_llm_path()
            editor, llm_info = load_llm(llm_path, n_ctx=CONTEXT)
            llm_info["model"] = llm_path.name
            active_llm_name = llm_path.name
            accel_info = acceleration_summary(asr, llm_info, perf_cpu_count())
        if _translate_fn is None:
            from translate import translate as _tr, translate_template as _tr_tpl

            _translate_fn = _tr
            _translate_template_fn = _tr_tpl
        if not _watchdog_started:
            threading.Thread(target=_probe_watchdog, daemon=True).start()
            _watchdog_started = True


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


def _send_probe_command(command: bytes, attempts: int = 3) -> bool:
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


def send_probe(payload: bytes | None, attempts: int = 3) -> bool:
    command = b"PA " + payload.hex().encode() if payload else b"STOP"
    return _send_probe_command(command, attempts=attempts)


def send_probe_status(frame: bytes | None, attempts: int = 3) -> bool:
    command = b"TS " + frame.hex().encode() if frame else b"TSSTOP"
    return _send_probe_command(command, attempts=attempts)


def check_probe(verify_handshake: bool = False) -> dict[str, Any]:
    ports = probe_ports()
    if not ports:
        return {
            "connected": False,
            "verified": False,
            "device": None,
            "label": "Conecta la baliza por USB",
        }
    device = ports[0]
    if not verify_handshake:
        return {
            "connected": True,
            "verified": False,
            "device": device,
            "label": f"Baliza detectada ({device})",
        }
    for dev in ports:
        try:
            with serial.Serial(dev, 115200, timeout=1.5, write_timeout=1.5, exclusive=True) as usb:
                if _handshake(usb):
                    return {
                        "connected": True,
                        "verified": True,
                        "device": dev,
                        "label": f"Baliza verificada · TL2 ({dev})",
                    }
        except serial.SerialException:
            continue
    return {
        "connected": True,
        "verified": False,
        "device": device,
        "label": f"Dispositivo USB en {device}, sin respuesta TL2",
    }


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
            now = time.monotonic()
            pa = active_payload if now < active_until else None
            st = active_status_frame if now < active_status_until else None
            if pa is None and st is None:
                continue
            if _probe_is_idle():
                if st is not None:
                    send_probe_status(st, attempts=2)
                if pa is not None:
                    send_probe(pa, attempts=2)


def _parse_bool(raw: Any) -> bool:
    if isinstance(raw, bool):
        return raw
    return str(raw or "").strip().lower() in {"1", "true", "yes", "on", "si", "sí"}


def _read_param(name: str, default: Any = None) -> Any:
    if request.is_json:
        body = request.get_json(silent=True) or {}
        if name in body:
            return body[name]
    if name in request.form:
        return request.form[name]
    return default


@console.before_request
def local_only():
    if request.host not in allowed_hosts():
        abort(403)
    if request.method == "POST" and request.headers.get("X-TrenLink") != "1":
        abort(403)


@console.get("/")
def index():
    return send_file(ROOT / "index.html")


@console.get("/fonts/<weight>")
def font(weight):
    if weight not in {"regular", "medium", "bold"}:
        abort(404)
    fonts = ROOT.parent / "android/enruta/src/main/res/font"
    return send_file(fonts / f"renfe_sans_{weight}.ttf", max_age=86400)


@console.get("/config")
def config():
    ctx = editor.n_ctx() if editor is not None else CONTEXT
    return dict(
        rules=RULES,
        default_rules=RULES,
        context=ctx,
        reserved=OUTPUT,
        acceleration=accel_info,
        languages=LANGUAGE_OPTIONS,
        examples=PREDEFINED_EXAMPLES,
        demo_scenarios=DEMO_SCENARIOS,
        train_states=[
            {
                "code": s.code,
                "key": s.key,
                "label": s.label,
                "default_speed_kmh": s.default_speed_kmh,
            }
            for s in TRAIN_STATES
        ],
        stations=STATION_OPTIONS,
        probe=check_probe(verify_handshake=False),
        history=list(sent_history),
        models=discover_llm_models(),
        active_model=active_llm_name or resolve_llm_path().name,
    )


@console.get("/probe")
@console.post("/probe/check")
def probe_status():
    verify = request.method == "POST" or _parse_bool(request.args.get("verify"))
    return dict(probe=check_probe(verify_handshake=verify))


@console.get("/history")
def get_history():
    return dict(history=list(sent_history))


@console.post("/history/clear")
def clear_history():
    with publish_lock:
        sent_history.clear()
    return dict(ok=True, history=[])


@console.get("/models")
def list_models():
    return dict(models=discover_llm_models(), active_model=active_llm_name or resolve_llm_path().name)


@console.post("/models/select")
def select_model():
    global editor, accel_info, active_llm_name
    name = str(_read_param("name", "")).strip()
    if not name or "/" in name or "\\" in name or not name.endswith(".gguf"):
        return {"error": "Nombre de modelo inválido."}, 400
    candidate = ROOT / "models" / name
    if not candidate.is_file():
        return {"error": f"Modelo no encontrado: {name}"}, 404
    with inference:
        new_editor, llm_info = load_llm(candidate, n_ctx=CONTEXT)
        llm_info["model"] = candidate.name
        editor = new_editor
        active_llm_name = candidate.name
        if asr is not None:
            accel_info = acceleration_summary(asr, llm_info, perf_cpu_count())
        else:
            accel_info["llm"] = llm_info
    return dict(
        ok=True,
        active_model=active_llm_name,
        models=discover_llm_models(),
        acceleration=accel_info,
        context=editor.n_ctx(),
        reserved=OUTPUT,
    )


@console.post("/process")
def process():
    init_runtime()
    with inference:
        text = request.form.get("text", "").strip()
        if "audio" in request.files:
            assert asr is not None
            text = asr.transcribe_bytes(request.files["audio"].read(), initial_prompt=INITIAL_PROMPT)
        if not text or len(text) > 750:
            return {"error": "Graba una frase clara de hasta 30 segundos."}, 400

        instructions = request.form.get("rules", "").strip() or RULES
        result = text
        used_llm = False
        used_template = False
        extra_warnings: list[str] = []
        used_tokens = 0

        template_hit = _translate_template_fn(result) if _translate_template_fn else None
        if template_hit:
            texts = {**template_hit, "es": result}
            used_template = True
        else:
            llm_texts: dict[str, str] = {"es": result}
            try:
                llm_texts, used_tokens = translate_with_llm(editor, instructions, result)
                used_llm = True
            except ValueError as exc:
                return {"error": str(exc)}, 400
            except Exception:
                extra_warnings.append("El modelo LLM no respondió; se usó traducción de respaldo.")

            missing = [code for code in REQUIRED_LANGUAGES if not llm_texts.get(code)]
            if missing:
                try:
                    fallback_map = _translate_fn(result) if _translate_fn else {}
                except Exception:
                    fallback_map = {}
                for code in missing:
                    llm_texts[code] = fallback_map.get(code) or result
                if used_llm:
                    extra_warnings.append(f"Se completó con respaldo: {', '.join(missing)}.")
            texts = llm_texts

        warnings = extra_warnings + checks(text, texts)
        ctx = editor.n_ctx() if editor is not None else CONTEXT
        return dict(
            original=text,
            result=result,
            texts=texts,
            changed=bool(warnings),
            warnings=warnings,
            tokens=used_tokens,
            context=ctx,
            reserved=OUTPUT,
            used_llm=used_llm,
            used_template=used_template,
        )


@console.post("/publish")
def publish():
    global active_payload, active_until

    text = str(_read_param("text", "")).strip()
    raw_texts = _read_param("texts")

    if raw_texts is not None:
        if isinstance(raw_texts, str):
            try:
                parsed = json.loads(raw_texts)
            except ValueError:
                return {"error": "Formato de traducciones inválido."}, 400
        elif isinstance(raw_texts, dict):
            parsed = raw_texts
        else:
            return {"error": "Formato de traducciones inválido."}, 400
        if not isinstance(parsed, dict):
            return {"error": "Revisa las tres versiones antes de enviar."}, 400
        if not text:
            text = str(parsed.get("es", "")).strip()
        try:
            texts = normalize_pa_texts(parsed, fallback_es=text)
        except ValueError as exc:
            return {"error": str(exc)}, 400
    else:
        if not text:
            return {"error": "Escribe, dicta o elige un ejemplo antes de enviar."}, 400
        fallback_es = fallback_rewrite(text)
        if _translate_fn is not None:
            with inference:
                try:
                    texts = _translate_fn(fallback_es)
                except Exception:
                    texts = {code: fallback_es for code in REQUIRED_LANGUAGES}
        else:
            texts = {code: fallback_es for code in REQUIRED_LANGUAGES}

    try:
        packet, raw_size, frame_count = encode_pa_packet(texts)
    except ValueError as exc:
        return {"error": str(exc)}, 400

    with publish_lock:
        active_payload = packet
        active_until = time.monotonic() + BROADCAST_SECONDS
        sent = send_probe(packet)
        if sent:
            _record_history(texts, frame_count)
    return dict(
        ok=sent,
        probe=sent,
        raw_size=raw_size,
        frame_count=frame_count,
        detail=(
            f"Emitiendo en la baliza ({frame_count} tramas · 120 s)"
            if sent
            else "Envío sin confirmar · Revisa la baliza por USB"
        ),
        history=list(sent_history),
    )


@console.post("/clear")
def clear():
    global active_payload, active_until
    with publish_lock:
        active_payload = None
        active_until = 0.0
        sent = send_probe(None)
    return dict(
        ok=sent,
        probe=sent,
        detail="Aviso retirado de la baliza" if sent else "Retirada sin confirmar · Revisa la baliza",
    )


@console.post("/status")
def publish_status():
    global active_status_frame, active_status_until, status_seq

    try:
        state_code = int(_read_param("state", 0))
        speed_kmh = int(_read_param("speed_kmh", TRAIN_STATES_BY_CODE.get(state_code, TRAIN_STATES[0]).default_speed_kmh))
        delay_minutes = int(_read_param("delay_minutes", 0))
        next_stop_index = int(_read_param("next_stop_index", 0))
    except (TypeError, ValueError):
        return {"error": "Parámetros de estado del tren inválidos."}, 400

    if state_code not in TRAIN_STATES_BY_CODE:
        return {"error": "Estado del tren desconocido."}, 400

    flag_tsr = _parse_bool(_read_param("flag_tsr", False))
    flags = FLAG_TSR if flag_tsr else 0

    with publish_lock:
        status_seq = (status_seq % 65000) + 1
        ts = TrainStatus(
            seq=status_seq,
            state_code=state_code,
            speed_kmh=max(0, min(500, speed_kmh)),
            delay_minutes=max(0, min(999, delay_minutes)),
            flags=flags,
            next_stop_index=max(0, min(255, next_stop_index)),
        )
        frame = encode_train_status(ts)
        summary = ts.summary
        active_status_frame = frame
        active_status_until = time.monotonic() + STATUS_BROADCAST_SECONDS
        sent = send_probe_status(frame)

    return dict(
        ok=sent,
        probe=sent,
        seq=ts.seq,
        summary=summary,
        frame_hex=frame.hex(),
        detail=(
            f"Estado emitido por la baliza: {summary}"
            if sent
            else "Error emitiendo estado BLE · Revisa la baliza por USB"
        ),
    )


@console.post("/status/clear")
def clear_status():
    global active_status_frame, active_status_until
    with publish_lock:
        active_status_frame = None
        active_status_until = 0.0
        sent = send_probe_status(None)
    return dict(
        ok=sent,
        probe=sent,
        detail="Emisión de estado detenida" if sent else "No se pudo detener el estado en la baliza",
    )


@console.post("/demo")
def trigger_demo_scenario():
    global active_payload, active_until, active_status_frame, active_status_until, status_seq
    scenario_id = str(_read_param("id", "")).strip()
    scenario = next((s for s in DEMO_SCENARIOS if s["id"] == scenario_id), None)
    if scenario is None:
        return {"error": "Escenario de demo no encontrado."}, 404

    texts = dict(scenario["texts"])  # type: ignore[arg-type]
    try:
        packet, raw_size, frame_count = encode_pa_packet(texts)
    except ValueError as exc:
        return {"error": str(exc)}, 400

    flags = FLAG_TSR if scenario["flag_tsr"] else 0
    with publish_lock:
        status_seq = (status_seq % 65000) + 1
        ts = TrainStatus(
            seq=status_seq,
            state_code=int(scenario["state"]),  # type: ignore[arg-type]
            speed_kmh=int(scenario["speed_kmh"]),  # type: ignore[arg-type]
            delay_minutes=int(scenario["delay_minutes"]),  # type: ignore[arg-type]
            flags=flags,
            next_stop_index=int(scenario["next_stop_index"]),  # type: ignore[arg-type]
        )
        frame = encode_train_status(ts)
        summary = ts.summary
        active_status_frame = frame
        active_status_until = time.monotonic() + STATUS_BROADCAST_SECONDS
        status_sent = send_probe_status(frame)

        active_payload = packet
        active_until = time.monotonic() + BROADCAST_SECONDS
        pa_sent = send_probe(packet)
        if pa_sent:
            _record_history(texts, frame_count)

    ok = status_sent and pa_sent
    return dict(
        ok=ok,
        status_sent=status_sent,
        pa_sent=pa_sent,
        seq=ts.seq,
        summary=summary,
        frame_count=frame_count,
        raw_size=raw_size,
        scenario=scenario,
        detail=(
            f"Demo emitida ({summary} · {frame_count} tramas)"
            if ok
            else "Envío parcial o sin confirmar · Revisa la baliza por USB"
        ),
        history=list(sent_history),
    )


if __name__ == "__main__":
    init_runtime()
    port = server_port()
    print_startup_banner(accel_info, port)
    serve(console, host="127.0.0.1", port=port)
