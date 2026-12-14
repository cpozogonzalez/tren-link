"""Async scrcpy-server bridge over ADB with H.264 streaming and touch/key control."""

from __future__ import annotations

import asyncio
import contextlib
from dataclasses import dataclass, field
import logging
import os
from pathlib import Path
import random
import re
import shutil
import socket
import struct
from typing import Any

logger = logging.getLogger("visor.scrcpy")

ROOT = Path(__file__).parent
DEFAULT_SERVER_PATH = ROOT / "bin" / "scrcpy-server"
DEFAULT_VERSION_FILE = ROOT / "bin" / "scrcpy-version.txt"

# scrcpy control message types (v2.x / v3.x / v5.x)
CTRL_INJECT_KEYCODE = 0
CTRL_INJECT_TEXT = 1
CTRL_INJECT_TOUCH_EVENT = 2
CTRL_INJECT_SCROLL_EVENT = 3
CTRL_BACK_OR_SCREEN_ON = 4
CTRL_SET_DISPLAY_POWER = 10

POINTER_ID_GENERIC_FINGER = -2
AMOTION_EVENT_ACTION_DOWN = 0
AMOTION_EVENT_ACTION_UP = 1
AMOTION_EVENT_ACTION_MOVE = 2

AKEY_EVENT_ACTION_DOWN = 0
AKEY_EVENT_ACTION_UP = 1

KEYCODES: dict[str, int] = {
    "home": 3,
    "back": 4,
    "volume_up": 24,
    "volume_down": 25,
    "power": 26,
    "enter": 66,
    "backspace": 67,
    "recent": 187,
}

# Bit masks for scrcpy v5 frame metadata (12-byte header: pts_and_flags u64 + size u32)
# When bit 63 is set (high u32 == 0x80000000), the 12 bytes carry a video size update:
#   (0x80000000, width, height) with no trailing payload.
PACKET_FLAG_SIZE_META = 1 << 63
PACKET_FLAG_CONFIG = 1 << 62
PACKET_FLAG_KEY_FRAME = 1 << 61
PACKET_PTS_MASK = (1 << 61) - 1

# Wire flags sent to browser WebSocket clients (1-byte header + 8-byte pts + payload)
WS_FLAG_CONFIG = 1 << 0
WS_FLAG_KEYFRAME = 1 << 1


@dataclass(frozen=True, slots=True)
class AndroidDevice:
    serial: str
    state: str
    model: str = ""
    product: str = ""
    device: str = ""
    transport_id: str = ""
    suggested_role: str = ""

    @property
    def label(self) -> str:
        name = self.model.replace("_", " ").strip() if self.model else self.serial
        return f"{name} ({self.serial})"

    def to_dict(self) -> dict[str, Any]:
        return {
            "serial": self.serial,
            "state": self.state,
            "model": self.model.replace("_", " ").strip(),
            "product": self.product,
            "device": self.device,
            "transport_id": self.transport_id,
            "label": self.label,
            "suggested_role": self.suggested_role,
        }


def _find_binary(name: str, extra_paths: tuple[Path, ...] = ()) -> str | None:
    found = shutil.which(name)
    if found:
        return found
    for path in extra_paths:
        if path.is_file() and os.access(path, os.X_OK):
            return str(path)
    return None


def find_adb() -> str | None:
    home = Path.home()
    return _find_binary(
        "adb",
        (
            Path("/opt/homebrew/bin/adb"),
            Path("/usr/local/bin/adb"),
            home / "Library/Android/sdk/platform-tools/adb",
            home / "Android/Sdk/platform-tools/adb",
        ),
    )


def find_scrcpy_server() -> tuple[Path | None, str]:
    env_path = os.environ.get("SCRCPY_SERVER_PATH", "").strip()
    if env_path:
        p = Path(env_path)
        if p.is_file():
            ver = os.environ.get("SCRCPY_VERSION", "5.1").strip()
            return p, ver

    if DEFAULT_SERVER_PATH.is_file():
        ver = "5.1"
        if DEFAULT_VERSION_FILE.is_file():
            ver = DEFAULT_VERSION_FILE.read_text(encoding="utf-8").strip() or ver
        return DEFAULT_SERVER_PATH, ver

    # Fallback: check standard Linux & macOS Homebrew locations
    for candidate in (
        Path("/opt/homebrew/share/scrcpy/scrcpy-server"),
        Path("/usr/local/share/scrcpy/scrcpy-server"),
        Path("/usr/share/scrcpy/scrcpy-server"),
    ):
        if candidate.is_file():
            return candidate, os.environ.get("SCRCPY_VERSION", "5.1").strip()

    return None, ""


def _pick_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def parse_adb_devices(output: str) -> list[AndroidDevice]:
    devices: list[AndroidDevice] = []
    for raw_line in output.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("List of devices") or line.startswith("*"):
            continue
        parts = line.split()
        if len(parts) < 2:
            continue
        serial, state = parts[0], parts[1]
        kv: dict[str, str] = {}
        for token in parts[2:]:
            if ":" in token:
                k, v = token.split(":", 1)
                kv[k] = v
        devices.append(
            AndroidDevice(
                serial=serial,
                state=state,
                model=kv.get("model", ""),
                product=kv.get("product", ""),
                device=kv.get("device", ""),
                transport_id=kv.get("transport_id", ""),
            )
        )
    return devices


async def _run_adb(*args: str, timeout: float = 8.0) -> tuple[int, str, str]:
    adb = find_adb()
    if not adb:
        return 127, "", "adb no está instalado en el sistema"
    proc = await asyncio.create_subprocess_exec(
        adb,
        *args,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    try:
        stdout, stderr = await asyncio.wait_for(proc.communicate(), timeout=timeout)
    except asyncio.TimeoutError:
        proc.kill()
        with contextlib.suppress(Exception):
            await proc.wait()
        return 124, "", f"Tiempo de espera agotado ejecutando adb {' '.join(args)}"
    return proc.returncode or 0, stdout.decode("utf-8", "replace"), stderr.decode("utf-8", "replace")


async def detect_suggested_role(serial: str) -> str:
    """Inspect installed TrenLink packages to hint whether a phone is Interventor or Usuario."""
    rc, out, _ = await _run_adb("-s", serial, "shell", "pm", "list", "packages", "trenlink", timeout=3.0)
    if rc != 0:
        return ""
    lower = out.lower()
    has_interventor = "interventor" in lower
    has_usuario = "enruta" in lower or "cercanias" in lower
    if has_interventor and not has_usuario:
        return "interventor"
    if has_usuario and not has_interventor:
        return "usuario"
    return ""


async def list_android_devices(detect_roles: bool = False) -> list[AndroidDevice]:
    rc, out, err = await _run_adb("devices", "-l", timeout=5.0)
    if rc != 0:
        logger.warning("adb devices failed: %s", err.strip())
        return []
    devices = parse_adb_devices(out)
    if not detect_roles:
        return devices
    enriched: list[AndroidDevice] = []
    for dev in devices:
        role = ""
        if dev.state == "device":
            role = await detect_suggested_role(dev.serial)
        enriched.append(
            AndroidDevice(
                serial=dev.serial,
                state=dev.state,
                model=dev.model,
                product=dev.product,
                device=dev.device,
                transport_id=dev.transport_id,
                suggested_role=role,
            )
        )
    return enriched


def pack_touch_event(
    action: int,
    x: int,
    y: int,
    width: int,
    height: int,
    pointer_id: int = POINTER_ID_GENERIC_FINGER,
) -> bytes:
    pressure = 0xFFFF if action in (AMOTION_EVENT_ACTION_DOWN, AMOTION_EVENT_ACTION_MOVE) else 0
    return struct.pack(
        ">BBqiiHHHII",
        CTRL_INJECT_TOUCH_EVENT,
        action,
        pointer_id,
        max(0, x),
        max(0, y),
        max(1, width),
        max(1, height),
        pressure,
        0,
        0,
    )


def pack_keycode_event(action: int, keycode: int, repeat: int = 0, metastate: int = 0) -> bytes:
    return struct.pack(">BBIII", CTRL_INJECT_KEYCODE, action, keycode, repeat, metastate)


def pack_scroll_event(
    x: int,
    y: int,
    width: int,
    height: int,
    hscroll: float,
    vscroll: float,
) -> bytes:
    h_i16 = int(max(-1.0, min(1.0, hscroll)) * 0x7FFF)
    v_i16 = int(max(-1.0, min(1.0, vscroll)) * 0x7FFF)
    return struct.pack(
        ">BiiHHhhI",
        CTRL_INJECT_SCROLL_EVENT,
        max(0, x),
        max(0, y),
        max(1, width),
        max(1, height),
        h_i16,
        v_i16,
        0,
    )


def pack_text_event(text: str) -> bytes:
    encoded = text.encode("utf-8")[:300]
    return struct.pack(">BI", CTRL_INJECT_TEXT, len(encoded)) + encoded


def pack_display_power(on: bool) -> bytes:
    return struct.pack(">BB", CTRL_SET_DISPLAY_POWER, 1 if on else 0)


def extract_avc_codec_string(config_annexb: bytes) -> str:
    """Parse H.264 SPS NAL unit (type 7) to produce WebCodecs codec string like avc1.640028."""
    idx = 0
    n = len(config_annexb)
    while idx < n - 4:
        if config_annexb[idx : idx + 4] == b"\x00\x00\x00\x01":
            start = idx + 4
        elif config_annexb[idx : idx + 3] == b"\x00\x00\x01":
            start = idx + 3
        else:
            idx += 1
            continue
        if start + 4 <= n:
            nal_type = config_annexb[start] & 0x1F
            if nal_type == 7:  # SPS
                profile = config_annexb[start + 1]
                constraints = config_annexb[start + 2]
                level = config_annexb[start + 3]
                return f"avc1.{profile:02x}{constraints:02x}{level:02x}"
        idx = start
    return "avc1.640028"


@dataclass(eq=False)
class _ClientSubscriber:
    queue: asyncio.Queue[bytes | dict[str, Any] | None] = field(default_factory=lambda: asyncio.Queue(maxsize=90))
    needs_keyframe: bool = True


class ScrcpySession:
    """Manages one scrcpy-server process and fans out H.264 video to WebSocket subscribers."""

    def __init__(
        self,
        serial: str,
        max_size: int = 1080,
        max_fps: int = 60,
        bit_rate: int = 4_000_000,
    ) -> None:
        self.serial = serial
        self.max_size = max_size
        self.max_fps = max_fps
        self.bit_rate = bit_rate

        self.scid = f"{random.randint(1, 0x7FFFFFFF):08x}"
        self.local_port = _pick_free_port()
        self.device_name = ""
        self.width = 0
        self.height = 0
        self.codec = "avc1.640028"
        self.config_packet: bytes | None = None
        self.running = False
        self.last_error = ""

        self._proc: asyncio.subprocess.Process | None = None
        self._video_reader: asyncio.StreamReader | None = None
        self._video_writer: asyncio.StreamWriter | None = None
        self._ctrl_reader: asyncio.StreamReader | None = None
        self._ctrl_writer: asyncio.StreamWriter | None = None
        self._ctrl_lock = asyncio.Lock()
        self._pump_task: asyncio.Task[None] | None = None
        self._stderr_task: asyncio.Task[None] | None = None
        self._stderr_lines: list[str] = []
        self._subscribers: set[_ClientSubscriber] = set()
        self._stop_lock = asyncio.Lock()

    async def start(self) -> None:
        adb = find_adb()
        if not adb:
            raise RuntimeError("No se encontró `adb` en el PATH.")
        server_path, version = find_scrcpy_server()
        if not server_path:
            raise RuntimeError("No se encontró `scrcpy-server`. Ejecuta `./install.sh` en `visor/`.")

        # 1. Push scrcpy-server to device
        rc, _, err = await _run_adb(
            "-s", self.serial, "push", str(server_path), "/data/local/tmp/scrcpy-server.jar", timeout=15.0
        )
        if rc != 0:
            raise RuntimeError(f"Error copiando scrcpy-server al dispositivo: {err.strip()}")

        # 2. Forward local TCP port to abstract socket
        rc, _, err = await _run_adb(
            "-s",
            self.serial,
            "forward",
            f"tcp:{self.local_port}",
            f"localabstract:scrcpy_{self.scid}",
            timeout=5.0,
        )
        if rc != 0:
            raise RuntimeError(f"Error configurando adb forward: {err.strip()}")

        # 3. Launch scrcpy-server on device
        server_cmd = (
            f"CLASSPATH=/data/local/tmp/scrcpy-server.jar app_process / com.genymobile.scrcpy.Server {version} "
            f"scid={self.scid} "
            f"tunnel_forward=true "
            f"audio=false "
            f"control=true "
            f"video_codec=h264 "
            f"max_size={self.max_size} "
            f"max_fps={self.max_fps} "
            f"video_bit_rate={self.bit_rate} "
            f"send_device_meta=true "
            f"send_frame_meta=true "
            f"send_dummy_byte=true "
            f"stay_awake=true "
            f"log_level=info"
        )
        self._proc = await asyncio.create_subprocess_exec(
            adb,
            "-s",
            self.serial,
            "shell",
            server_cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
        )
        self._stderr_task = asyncio.create_task(self._drain_logs())

        try:
            await self._connect_sockets()
        except Exception:
            await self.stop()
            raise

        self.running = True
        self._pump_task = asyncio.create_task(self._video_pump())
        logger.info(
            "scrcpy started for %s (%s %dx%d on port %d)",
            self.serial,
            self.device_name,
            self.width,
            self.height,
            self.local_port,
        )

    async def _drain_logs(self) -> None:
        if not self._proc:
            return
        streams = [s for s in (self._proc.stdout, self._proc.stderr) if s is not None]

        async def _read(stream: asyncio.StreamReader) -> None:
            while True:
                line = await stream.readline()
                if not line:
                    break
                text = line.decode("utf-8", "replace").strip()
                if text:
                    self._stderr_lines.append(text)
                    if len(self._stderr_lines) > 30:
                        del self._stderr_lines[0]
                    logger.debug("[scrcpy:%s] %s", self.serial, text)

        await asyncio.gather(*(_read(s) for s in streams), return_exceptions=True)

    async def _connect_sockets(self) -> None:
        deadline = asyncio.get_running_loop().time() + 10.0
        v_reader: asyncio.StreamReader | None = None
        v_writer: asyncio.StreamWriter | None = None

        # Retry connecting until scrcpy-server opens its abstract socket and emits the dummy byte
        while True:
            if self._proc and self._proc.returncode is not None:
                detail = " | ".join(self._stderr_lines[-5:]) or f"exit code {self._proc.returncode}"
                raise RuntimeError(f"scrcpy-server terminó antes de conectar: {detail}")
            if asyncio.get_running_loop().time() > deadline:
                detail = " | ".join(self._stderr_lines[-5:]) or "timeout esperando socket de vídeo"
                raise RuntimeError(f"No se pudo conectar a scrcpy-server: {detail}")
            try:
                v_reader, v_writer = await asyncio.wait_for(
                    asyncio.open_connection("127.0.0.1", self.local_port), timeout=1.0
                )
                dummy = await asyncio.wait_for(v_reader.readexactly(1), timeout=1.5)
                if len(dummy) == 1:
                    break
            except (OSError, asyncio.IncompleteReadError, asyncio.TimeoutError):
                if v_writer:
                    v_writer.close()
                    with contextlib.suppress(Exception):
                        await v_writer.wait_closed()
                v_reader = None
                v_writer = None
                await asyncio.sleep(0.15)

        assert v_reader is not None and v_writer is not None
        self._video_reader = v_reader
        self._video_writer = v_writer

        # Second socket is control
        self._ctrl_reader, self._ctrl_writer = await asyncio.wait_for(
            asyncio.open_connection("127.0.0.1", self.local_port), timeout=3.0
        )

        # Read 64-byte device name + 4-byte codec id
        raw_name = await asyncio.wait_for(v_reader.readexactly(64), timeout=5.0)
        self.device_name = raw_name.split(b"\x00", 1)[0].decode("utf-8", "replace").strip()

        codec_id = await asyncio.wait_for(v_reader.readexactly(4), timeout=5.0)
        logger.debug("scrcpy codec_id=%r", codec_id)

        # Read initial 12-byte size metadata header (0x80000000, width, height)
        first_hdr = await asyncio.wait_for(v_reader.readexactly(12), timeout=5.0)
        marker, w, h = struct.unpack(">III", first_hdr)
        if marker == 0x80000000:
            self.width = int(w)
            self.height = int(h)
        else:
            # Fallback for older v2/v3 layout where width/height were 8 bytes directly after codec_id
            self.width = int(marker)
            self.height = int(w)

    async def _video_pump(self) -> None:
        assert self._video_reader is not None
        reader = self._video_reader
        try:
            while self.running:
                header = await reader.readexactly(12)
                pts_flags, packet_size = struct.unpack(">QI", header)

                # scrcpy v5 mid-stream video size / rotation update (no payload follows)
                if pts_flags & PACKET_FLAG_SIZE_META:
                    _, new_w, new_h = struct.unpack(">III", header)
                    if new_w > 0 and new_h > 0:
                        self.width = int(new_w)
                        self.height = int(new_h)
                        self._broadcast_json(
                            {
                                "type": "meta",
                                "serial": self.serial,
                                "deviceName": self.device_name,
                                "width": self.width,
                                "height": self.height,
                                "codec": self.codec,
                            }
                        )
                    continue

                if packet_size > 16 * 1024 * 1024:
                    raise RuntimeError(f"Paquete H.264 demasiado grande: {packet_size}")
                payload = await reader.readexactly(packet_size)

                is_config = bool(pts_flags & PACKET_FLAG_CONFIG)
                is_keyframe = bool(pts_flags & PACKET_FLAG_KEY_FRAME)
                pts = pts_flags & PACKET_PTS_MASK

                if is_config:
                    self.config_packet = payload
                    self.codec = extract_avc_codec_string(payload)
                    self._broadcast_json(
                        {
                            "type": "meta",
                            "serial": self.serial,
                            "deviceName": self.device_name,
                            "width": self.width,
                            "height": self.height,
                            "codec": self.codec,
                        }
                    )

                flags = (WS_FLAG_CONFIG if is_config else 0) | (WS_FLAG_KEYFRAME if is_keyframe else 0)
                wire_frame = struct.pack(">BQ", flags, pts) + payload

                for sub in list(self._subscribers):
                    if is_config:
                        self._enqueue(sub, wire_frame)
                        continue
                    if sub.needs_keyframe:
                        if not is_keyframe:
                            continue
                        sub.needs_keyframe = False
                    self._enqueue(sub, wire_frame)
        except asyncio.IncompleteReadError:
            self.last_error = "Conexión con el dispositivo cerrada"
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            self.last_error = str(exc)
            logger.warning("scrcpy video pump error for %s: %s", self.serial, exc)
        finally:
            self.running = False
            for sub in list(self._subscribers):
                self._enqueue(sub, None)

    def _enqueue(self, sub: _ClientSubscriber, item: bytes | dict[str, Any] | None) -> None:
        if sub.queue.full():
            # Drop oldest video frame to keep low latency
            with contextlib.suppress(asyncio.QueueEmpty):
                sub.queue.get_nowait()
            sub.needs_keyframe = True
        with contextlib.suppress(asyncio.QueueFull):
            sub.queue.put_nowait(item)

    def _broadcast_json(self, msg: dict[str, Any]) -> None:
        for sub in list(self._subscribers):
            self._enqueue(sub, msg)

    def subscribe(self) -> _ClientSubscriber:
        sub = _ClientSubscriber()
        self._subscribers.add(sub)
        # Immediately deliver current metadata + SPS/PPS config if already known
        sub.queue.put_nowait(
            {
                "type": "meta",
                "serial": self.serial,
                "deviceName": self.device_name,
                "width": self.width,
                "height": self.height,
                "codec": self.codec,
            }
        )
        if self.config_packet:
            wire_cfg = struct.pack(">BQ", WS_FLAG_CONFIG, 0) + self.config_packet
            sub.queue.put_nowait(wire_cfg)
        return sub

    def unsubscribe(self, sub: _ClientSubscriber) -> None:
        self._subscribers.discard(sub)

    @property
    def subscriber_count(self) -> int:
        return len(self._subscribers)

    async def send_control(self, data: bytes) -> None:
        if not self._ctrl_writer or self._ctrl_writer.is_closing():
            return
        async with self._ctrl_lock:
            self._ctrl_writer.write(data)
            await self._ctrl_writer.drain()

    async def handle_control_json(self, msg: dict[str, Any]) -> None:
        kind = msg.get("type")
        if kind == "touch":
            action_map = {"down": AMOTION_EVENT_ACTION_DOWN, "up": AMOTION_EVENT_ACTION_UP, "move": AMOTION_EVENT_ACTION_MOVE}
            action = action_map.get(str(msg.get("action", "")))
            if action is None:
                return
            w = int(msg.get("width") or self.width or 1080)
            h = int(msg.get("height") or self.height or 2400)
            x = int(msg.get("x", 0))
            y = int(msg.get("y", 0))
            await self.send_control(pack_touch_event(action, x, y, w, h))
        elif kind == "scroll":
            w = int(msg.get("width") or self.width or 1080)
            h = int(msg.get("height") or self.height or 2400)
            x = int(msg.get("x", w // 2))
            y = int(msg.get("y", h // 2))
            hscroll = float(msg.get("hscroll", 0.0))
            vscroll = float(msg.get("vscroll", 0.0))
            await self.send_control(pack_scroll_event(x, y, w, h, hscroll, vscroll))
        elif kind == "key":
            raw_key = msg.get("key")
            keycode = KEYCODES.get(str(raw_key).lower()) if isinstance(raw_key, str) else int(raw_key or 0)
            if not keycode:
                return
            action = str(msg.get("action", "tap")).lower()
            if action == "down":
                await self.send_control(pack_keycode_event(AKEY_EVENT_ACTION_DOWN, keycode))
            elif action == "up":
                await self.send_control(pack_keycode_event(AKEY_EVENT_ACTION_UP, keycode))
            else:
                await self.send_control(pack_keycode_event(AKEY_EVENT_ACTION_DOWN, keycode))
                await asyncio.sleep(0.03)
                await self.send_control(pack_keycode_event(AKEY_EVENT_ACTION_UP, keycode))
        elif kind == "text":
            text = str(msg.get("text", ""))
            if text:
                await self.send_control(pack_text_event(text))
        elif kind == "power":
            await self.send_control(pack_display_power(bool(msg.get("on", True))))

    async def stop(self) -> None:
        async with self._stop_lock:
            self.running = False
            if self._pump_task and not self._pump_task.done():
                self._pump_task.cancel()
                with contextlib.suppress(asyncio.CancelledError, Exception):
                    await self._pump_task
            for writer in (self._ctrl_writer, self._video_writer):
                if writer:
                    writer.close()
                    with contextlib.suppress(Exception):
                        await writer.wait_closed()
            self._ctrl_writer = None
            self._video_writer = None
            if self._proc and self._proc.returncode is None:
                self._proc.terminate()
                try:
                    await asyncio.wait_for(self._proc.wait(), timeout=2.0)
                except asyncio.TimeoutError:
                    self._proc.kill()
                    with contextlib.suppress(Exception):
                        await self._proc.wait()
            if self._stderr_task and not self._stderr_task.done():
                self._stderr_task.cancel()
                with contextlib.suppress(asyncio.CancelledError, Exception):
                    await self._stderr_task
            await _run_adb("-s", self.serial, "forward", "--remove", f"tcp:{self.local_port}", timeout=3.0)


class ScrcpyManager:
    """Pools active ScrcpySession instances keyed by Android serial."""

    def __init__(self) -> None:
        self._sessions: dict[str, ScrcpySession] = {}
        self._locks: dict[str, asyncio.Lock] = {}

    def _lock_for(self, serial: str) -> asyncio.Lock:
        if serial not in self._locks:
            self._locks[serial] = asyncio.Lock()
        return self._locks[serial]

    async def get_or_start(
        self,
        serial: str,
        max_size: int = 1080,
        max_fps: int = 60,
        bit_rate: int = 4_000_000,
    ) -> ScrcpySession:
        if not re.fullmatch(r"[A-Za-z0-9._:-]+", serial):
            raise ValueError(f"Serial de dispositivo inválido: {serial!r}")
        async with self._lock_for(serial):
            existing = self._sessions.get(serial)
            if existing and existing.running:
                return existing
            if existing:
                await existing.stop()
            session = ScrcpySession(serial, max_size=max_size, max_fps=max_fps, bit_rate=bit_rate)
            await session.start()
            self._sessions[serial] = session
            return session

    async def release_if_idle(self, serial: str) -> None:
        async with self._lock_for(serial):
            session = self._sessions.get(serial)
            if session and session.subscriber_count == 0:
                await session.stop()
                self._sessions.pop(serial, None)

    async def restart(self, serial: str) -> None:
        async with self._lock_for(serial):
            session = self._sessions.pop(serial, None)
            if session:
                await session.stop()

    async def stop_all(self) -> None:
        for serial in list(self._sessions.keys()):
            session = self._sessions.pop(serial, None)
            if session:
                await session.stop()

    def active_serials(self) -> list[str]:
        return [s for s, sess in self._sessions.items() if sess.running]
