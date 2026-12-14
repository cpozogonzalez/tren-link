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
from ble_local import LocalBleBroadcaster
from protocol import (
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
from redaccion import CONTEXT, OUTPUT, RULES, checks, fallback_rewrite, rewrite

ROOT = Path(__file__).parent
INITIAL_PROMPT = (
    "El tren con destino a Madrid Atocha saldrá por la vía indicada. Por obras en la vía. "
    "AVE Madrid Atocha, Córdoba, Puente Genil-Herrera, Antequera-Santa Ana, Antequera AV, Granada. "
    "El transbordo se realizará en la estación. Coche, vía y andén."
)
BROADCAST_SECONDS = 120.0
STATUS_BROADCAST_SECONDS = 600.0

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

local_ble: LocalBleBroadcaster | None = None
current_mode: str = "pico"

active_payload: bytes | None = None
active_until: float = 0.0
active_status_frame: bytes | None = None
active_status_until: float = 0.0
status_seq: int = 0
sent_history: list[dict[str, Any]] = []
MAX_HISTORY_ITEMS = 50
active_llm_name: str = ""
_watchdog_started: bool = False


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


def _record_history(texts: dict[str, str], transport: str, frame_count: int) -> dict[str, Any]:
    item = {
        "id": time.time_ns(),
        "timestamp": time.strftime("%H:%M:%S"),
        "transport": transport,
        "texts": dict(texts),
        "frame_count": frame_count,
    }
    sent_history.insert(0, item)
    if len(sent_history) > MAX_HISTORY_ITEMS:
        del sent_history[MAX_HISTORY_ITEMS:]
    return item


def resolve_llm_path() -> Path:
    override = os.environ.get("TRENLINK_LLM", "").strip()
    if override:
        path = Path(override)
        return path if path.is_absolute() else ROOT / path
    best = ROOT / "models/gemma.gguf"
    return best if best.exists() else ROOT / "models/gemma-3-1b-it.gguf"


def _ensure_ble() -> LocalBleBroadcaster:
    global local_ble, current_mode
    if local_ble is None:
        local_ble = LocalBleBroadcaster()
        current_mode = "ble" if local_ble.is_available() else "pico"
    return local_ble


def init_runtime() -> None:
    """Load ASR, LLM, translator, local BLE broadcaster, and start Pico watchdog."""
    global asr, editor, accel_info, active_llm_name, _translate_fn, _translate_template_fn, _watchdog_started
    with runtime_lock:
        _ensure_ble()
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
            "label": "Conecta la Pico 2 W por USB",
        }
    device = ports[0]
    if not verify_handshake:
        return {
            "connected": True,
            "verified": False,
            "device": device,
            "label": f"Pico 2 W detectada ({device})",
        }
    for dev in ports:
        try:
            with serial.Serial(dev, 115200, timeout=1.5, write_timeout=1.5, exclusive=True) as usb:
                if _handshake(usb):
                    return {
                        "connected": True,
                        "verified": True,
                        "device": dev,
                        "label": f"Sonda TrenLink verificada · TL2 ({dev})",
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


def _resolve_mode(requested: str | None) -> str:
    mode = (requested or current_mode or "pico").strip().lower()
    if mode not in {"ble", "pico"}:
        return current_mode
    return mode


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
    ble = _ensure_ble()
    ctx = editor.n_ctx() if editor is not None else CONTEXT
    return dict(
        rules=RULES,
        default_rules=RULES,
        context=ctx,
        reserved=OUTPUT,
        acceleration=accel_info,
        languages=LANGUAGE_OPTIONS,
        examples=PREDEFINED_EXAMPLES,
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
        mode=current_mode,
        local_ble=ble.status(),
        probe=check_probe(verify_handshake=False),
        history=list(sent_history),
        models=discover_llm_models(),
        active_model=active_llm_name or resolve_llm_path().name,
    )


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


@console.get("/probe")
@console.post("/probe/check")
def probe_status():
    ble = _ensure_ble()
    verify = request.method == "POST" or _parse_bool(request.args.get("verify"))
    probe = check_probe(verify_handshake=verify)
    return dict(
        probe=probe,
        local_ble=ble.status(),
        mode=current_mode,
    )


@console.post("/mode")
def set_mode():
    global current_mode
    ble = _ensure_ble()
    requested = str(_read_param("mode", "")).strip().lower()
    if requested not in {"ble", "pico"}:
        return {"error": "Modo inválido. Usa 'ble' o 'pico'."}, 400
    if requested == "ble" and not ble.is_available():
        return {"error": ble.status()["label"]}, 400
    with publish_lock:
        if requested == "pico":
            ble.stop_all()
        current_mode = requested
    return dict(
        ok=True,
        mode=current_mode,
        local_ble=ble.status(),
        probe=check_probe(verify_handshake=False),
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
        used_llm = False
        used_template = False
        extra_warnings: list[str] = []
        used_tokens = 0

        try:
            result, used_tokens = rewrite(editor, instructions, text)
            used_llm = True
        except ValueError as exc:
            return {"error": str(exc)}, 400
        except Exception:
            result = fallback_rewrite(text)
            extra_warnings.append("El modelo local no respondió; se aplicaron las reglas locales.")

        template_hit = _translate_template_fn(result) if _translate_template_fn else None
        if template_hit:
            texts = template_hit
            used_template = True
        else:
            try:
                texts = _translate_fn(result)
            except Exception:
                texts = {code: result for code in REQUIRED_LANGUAGES}
                extra_warnings.append("La traducción automática falló; se enviará la versión en español.")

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
    ble = _ensure_ble()
    mode = _resolve_mode(_read_param("mode"))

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
        if mode == "ble":
            ok, count, detail = ble.publish_pa(packet)
            if not ok:
                return {"error": detail, "ok": False, "mode": mode, "local_ble": ble.status()}, 400
            _record_history(texts, "BLE portátil", count)
            return dict(
                ok=True,
                mode="ble",
                ble=True,
                probe=False,
                raw_size=raw_size,
                frame_count=count,
                detail=f"Emitiendo desde el Bluetooth del portátil ({count} tramas · 120 s)",
                local_ble=ble.status(),
                history=list(sent_history),
            )

        active_payload = packet
        active_until = time.monotonic() + BROADCAST_SECONDS
        sent = send_probe(packet)
        if sent:
            _record_history(texts, "Pico 2 W", frame_count)
    return dict(
        ok=sent,
        mode="pico",
        probe=sent,
        ble=False,
        raw_size=raw_size,
        frame_count=frame_count,
        detail=(
            f"Emitiendo en la sonda TrenLink ({frame_count} tramas · 120 s)"
            if sent
            else "Envío sin confirmar · Revisa la Pico por USB"
        ),
        local_ble=ble.status(),
        history=list(sent_history),
    )


@console.post("/clear")
def clear():
    global active_payload, active_until
    ble = _ensure_ble()
    mode = _resolve_mode(_read_param("mode"))
    with publish_lock:
        active_payload = None
        active_until = 0.0
        if mode == "ble":
            ok, _ = ble.stop_pa()
            return dict(
                ok=ok,
                mode="ble",
                ble=ok,
                probe=False,
                detail="Aviso retirado del Bluetooth del portátil",
                local_ble=ble.status(),
            )
        sent = send_probe(None)
    return dict(
        ok=sent,
        mode="pico",
        probe=sent,
        ble=False,
        detail="Aviso retirado de la sonda Pico 2 W" if sent else "Retirada sin confirmar · Revisa la Pico",
        local_ble=ble.status(),
    )


@console.post("/status")
def publish_status():
    global active_status_frame, active_status_until, status_seq
    ble = _ensure_ble()
    mode = _resolve_mode(_read_param("mode"))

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

        if mode == "ble":
            ok, detail = ble.publish_status(frame, summary)
            if not ok:
                return {"error": detail, "ok": False, "mode": mode, "local_ble": ble.status()}, 400
            return dict(
                ok=True,
                mode="ble",
                ble=True,
                probe=False,
                seq=ts.seq,
                summary=summary,
                frame_hex=frame.hex(),
                detail=f"Estado emitido desde el portátil: {summary}",
                local_ble=ble.status(),
            )

        active_status_frame = frame
        active_status_until = time.monotonic() + STATUS_BROADCAST_SECONDS
        sent = send_probe_status(frame)

    return dict(
        ok=sent,
        mode="pico",
        probe=sent,
        ble=False,
        seq=ts.seq,
        summary=summary,
        frame_hex=frame.hex(),
        detail=(
            f"Estado emitido por Pico 2 W: {summary}"
            if sent
            else "Error emitiendo estado BLE · Revisa la Pico por USB"
        ),
        local_ble=ble.status(),
    )


@console.post("/status/clear")
def clear_status():
    global active_status_frame, active_status_until
    ble = _ensure_ble()
    mode = _resolve_mode(_read_param("mode"))
    with publish_lock:
        active_status_frame = None
        active_status_until = 0.0
        if mode == "ble":
            ok, _ = ble.stop_status()
            return dict(
                ok=ok,
                mode="ble",
                ble=ok,
                probe=False,
                detail="Emisión de estado detenida",
                local_ble=ble.status(),
            )
        sent = send_probe_status(None)
    return dict(
        ok=sent,
        mode="pico",
        probe=sent,
        ble=False,
        detail="Emisión de estado detenida" if sent else "No se pudo detener el estado en la Pico",
        local_ble=ble.status(),
    )


if __name__ == "__main__":
    init_runtime()
    port = server_port()
    print_startup_banner(accel_info, port)
    ble_status = _ensure_ble().status()
    print(f"  Local BLE  : {ble_status['label']}")
    serve(console, host="127.0.0.1", port=port)
