"""Binary BLE protocol codecs and shared domain definitions for TrenLink Megafonía.

Byte-for-byte compatible with:
- `android/shared/es/trenlink/pa/Protocol.kt` (PA v2 `TL\\x02\\x04` and Train Status v2 `TL\\x02\\x05`)
- `android/interventor/src/main/java/es/trenlink/interventor/PaPacketEncoder.kt`
- `megafonia/pico/main.py`
"""

from __future__ import annotations

from dataclasses import dataclass
import json
import time
import zlib

REQUIRED_LANGUAGES: tuple[str, ...] = ("es", "gl", "ja")
LANGUAGE_OPTIONS: list[dict[str, str]] = [
    {"code": "es", "name": "Español"},
    {"code": "gl", "name": "Galego"},
    {"code": "ja", "name": "日本語"},
]

MAX_CHARS_PER_LANGUAGE = 180
MAX_ES_BYTES = 448
MAX_LANG_BYTES = 900
MAX_RAW_BYTES = 1750
MAGIC_TL6 = b"TL6"

FLAG_TSR = 1 << 0
FLAG_TUNNEL = 1 << 1
FLAG_DOORS_OPEN = 1 << 2


@dataclass(frozen=True, slots=True)
class TrainStateSpec:
    code: int
    key: str
    label: str
    default_speed_kmh: int


TRAIN_STATES: tuple[TrainStateSpec, ...] = (
    TrainStateSpec(0, "EN_MARCHA", "En marcha", 250),
    TrainStateSpec(1, "PARADO", "Parado", 0),
    TrainStateSpec(2, "DETENIDO_INCIDENCIA", "Detenido por incidencia", 0),
    TrainStateSpec(3, "LLEGANDO", "Llegando a estación", 60),
    TrainStateSpec(4, "EN_ESTACION", "En estación", 0),
    TrainStateSpec(5, "RETRASADO", "Circulando con retraso", 180),
)

TRAIN_STATES_BY_CODE: dict[int, TrainStateSpec] = {s.code: s for s in TRAIN_STATES}

STATION_OPTIONS: list[dict[str, int | str]] = [
    {"index": 0, "label": "Madrid Atocha"},
    {"index": 1, "label": "Córdoba"},
    {"index": 2, "label": "Puente Genil-Herrera"},
    {"index": 3, "label": "Antequera-Santa Ana"},
    {"index": 4, "label": "Antequera AV"},
    {"index": 5, "label": "Granada"},
]

PREDEFINED_EXAMPLES: list[dict[str, str]] = [
    {
        "es": "Próxima parada, Córdoba.",
        "gl": "Próxima parada, Córdoba.",
        "ja": "次の停車駅はコルドバです。",
    },
    {
        "es": "Transbordo en Córdoba, coche 5, a las 10:15.",
        "gl": "Transbordo en Córdoba, coche 5, ás 10:15.",
        "ja": "コルドバで10:15に5号車から乗り換えです。",
    },
    {
        "es": "El tren con destino a Madrid Atocha saldrá por la vía 4 a las 11:30 por obras.",
        "gl": "O tren con destino a Madrid Atocha sairá pola vía 4 ás 11:30 por obras.",
        "ja": "工事のため、マドリード・アトーチャ行き列車は11:30に4番線から発車します。",
    },
    {
        "es": "Por obras en la vía, llegaremos a Granada con unos 15 minutos de retraso.",
        "gl": "Por obras na vía, chegaremos a Granada cuns 15 minutos de atraso.",
        "ja": "線路工事のため、グラナダへの到着は約15分遅れる見込みです。",
    },
    {
        "es": "El tren está detenido temporalmente por una incidencia técnica. Reanudaremos la marcha en 10 minutos.",
        "gl": "O tren está detido temporalmente por unha incidencia técnica. Reanudaremos a marcha en 10 minutos.",
        "ja": "技術的なトラブルにより一時停車中です。約10分後に運転を再開します。",
    },
    {
        "es": "El pago con tarjeta no está disponible en la cafetería del coche 4. Solo pago en efectivo.",
        "gl": "O pago con tarxeta non está dispoñible na cafetería do coche 4. Só pago en efectivo.",
        "ja": "4号車のカフェテリアではカード決済がご利用いただけません。現金のみとなります。",
    },
    {
        "es": "El tren circula con los coches en orden inverso. El coche 1 se encuentra en la parte trasera.",
        "gl": "O tren circula cos coches en orde inversa. O coche 1 atópase na parte traseira.",
        "ja": "この列車は車両編成が逆順で運行しています。1号車は最後尾です。",
    },
    {
        "es": "Hemos reanudado la marcha sin retraso hacia Antequera AV.",
        "gl": "Reanudamos a marcha sen atraso cara a Antequera AV.",
        "ja": "アンテケラAVに向けて、遅れなく運転を再開しました。",
    },
]


@dataclass(frozen=True, slots=True, kw_only=True)
class TrainStatus:
    seq: int
    state_code: int
    speed_kmh: int
    delay_minutes: int = 0
    flags: int = 0
    next_stop_index: int = 255

    @property
    def state(self) -> TrainStateSpec:
        return TRAIN_STATES_BY_CODE.get(self.state_code, TRAIN_STATES[0])

    @property
    def summary(self) -> str:
        base = f"{self.state.label} · {self.speed_kmh} km/h"
        if self.delay_minutes > 0:
            return f"{base} · +{self.delay_minutes}m"
        return base


def crc16_ccitt(data: bytes) -> int:
    """CRC-16/CCITT-FALSE (init 0xFFFF, poly 0x1021), matching Protocol.kt."""
    crc = 0xFFFF
    for byte in data:
        crc ^= (byte & 0xFF) << 8
        for _ in range(8):
            if crc & 0x8000:
                crc = ((crc << 1) ^ 0x1021) & 0xFFFF
            else:
                crc = (crc << 1) & 0xFFFF
    return crc


def encode_train_status(status: TrainStatus) -> bytes:
    """Encode a 15-byte Train Status v2 BLE frame (`TL\\x02\\x05` + body + CRC16)."""
    seq = status.seq & 0xFFFF
    state_code = status.state.code & 0xFF
    speed = max(0, min(500, int(status.speed_kmh)))
    delay = max(0, min(999, int(status.delay_minutes)))
    flags = int(status.flags) & 0xFF
    next_stop = int(status.next_stop_index) & 0xFF

    header_and_body = bytes(
        (
            84,  # 'T'
            76,  # 'L'
            2,  # v2
            5,  # type 0x05 = Train Status
            (seq >> 8) & 0xFF,
            seq & 0xFF,
            state_code,
            (speed >> 8) & 0xFF,
            speed & 0xFF,
            (delay >> 8) & 0xFF,
            delay & 0xFF,
            flags,
            next_stop,
        )
    )
    crc = crc16_ccitt(header_and_body)
    return header_and_body + bytes(((crc >> 8) & 0xFF, crc & 0xFF))


def decode_train_status(frame: bytes) -> TrainStatus | None:
    """Decode and validate a 15-byte Train Status v2 BLE frame."""
    if len(frame) != 15 or frame[:4] != b"TL\x02\x05":
        return None
    expected_crc = (frame[13] << 8) | frame[14]
    if crc16_ccitt(frame[:13]) != expected_crc:
        return None
    seq = (frame[4] << 8) | frame[5]
    state_code = frame[6]
    speed = (frame[7] << 8) | frame[8]
    delay = (frame[9] << 8) | frame[10]
    flags = frame[11]
    next_stop = frame[12]
    return TrainStatus(
        seq=seq,
        state_code=state_code,
        speed_kmh=speed,
        delay_minutes=delay,
        flags=flags,
        next_stop_index=next_stop,
    )


def _truncate_chars(value: str, limit: int = MAX_CHARS_PER_LANGUAGE) -> str:
    if len(value) <= limit:
        return value
    return value[: limit - 1].rstrip() + "…"


def normalize_pa_texts(texts: dict[str, str], fallback_es: str | None = None) -> dict[str, str]:
    """Ensure all 3 required languages (`es`, `gl`, `ja`) are present, falling back to `es` if needed."""
    es = (texts.get("es") or fallback_es or "").strip()
    if not es:
        raise ValueError("El aviso en español debe ocupar entre 1 y 448 bytes.")
    cleaned: dict[str, str] = {}
    for code in REQUIRED_LANGUAGES:
        raw = (texts.get(code) or "").strip()
        if not raw:
            raw = _truncate_chars(es)
        cleaned[code] = raw
    return cleaned


def encode_pa_packet(
    texts: dict[str, str],
    timestamp_ns: int | None = None,
) -> tuple[bytes, int, int]:
    """Encode 3-language PA texts into `CRC32(4) + TL6 + zlib(json)`.

    Returns `(packet_bytes, raw_size, frame_count)`.
    """
    if set(texts) != set(REQUIRED_LANGUAGES):
        raise ValueError("Revisa las tres versiones antes de enviar.")

    es_text = texts["es"].strip()
    es_bytes = len(es_text.encode("utf-8"))
    if not 1 <= es_bytes <= MAX_ES_BYTES:
        raise ValueError(f"El aviso debe ocupar entre 1 y {MAX_ES_BYTES} bytes.")

    cleaned: dict[str, str] = {}
    for code in REQUIRED_LANGUAGES:
        value = texts[code]
        if not isinstance(value, str) or not value.strip() or len(value.strip().encode("utf-8")) > MAX_LANG_BYTES:
            raise ValueError("Comprueba que todos los idiomas tengan un aviso breve.")
        stripped = value.strip()
        if len(stripped) > MAX_CHARS_PER_LANGUAGE:
            raise ValueError(f"Ajusta cada idioma a {MAX_CHARS_PER_LANGUAGE} caracteres antes de emitir.")
        cleaned[code] = stripped

    payload_obj = {**cleaned, "_id": time.time_ns() if timestamp_ns is None else timestamp_ns}
    encoded_json = json.dumps(payload_obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    raw = MAGIC_TL6 + zlib.compress(encoded_json, 9)
    if len(raw) > MAX_RAW_BYTES:
        raise ValueError(f"Acorta el aviso para que quepa en la sonda ({len(raw)}/{MAX_RAW_BYTES} B).")

    identifier = zlib.crc32(raw) & 0xFFFFFFFF
    packet = identifier.to_bytes(4, "big") + raw
    frame_count = (len(raw) + 13) // 14
    return packet, len(raw), frame_count


def build_pa_frames(payload: bytes) -> list[bytes]:
    """Split a PA packet (`CRC32(4) + raw`) into `TL\\x02\\x04` ManufacturerData payloads."""
    if not 4 < len(payload) <= MAX_RAW_BYTES + 4:
        return []
    crc = payload[:4]
    body_size = len(payload) - 4
    count = (body_size + 13) // 14
    if not 1 <= count <= 125:
        return []
    frames: list[bytes] = []
    for i in range(count):
        part = payload[4 + i * 14 : 4 + (i + 1) * 14]
        frames.append(b"TL\x02\x04" + crc + bytes((i, count)) + part)
    return frames
