"""Optional iOS screen mirroring support via AirPlay (UxPlay)."""

from __future__ import annotations

import asyncio
import contextlib
import logging
import os
from pathlib import Path
import shutil
import subprocess
import sys
from typing import Any, AsyncIterator

logger = logging.getLogger("visor.ios")


def _find_binary(name: str) -> str | None:
    found = shutil.which(name)
    if found:
        return found
    for prefix in (Path("/opt/homebrew/bin"), Path("/usr/local/bin")):
        candidate = prefix / name
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    return None


def find_uxplay() -> str | None:
    return _find_binary("uxplay")


def find_idevice_id() -> str | None:
    return _find_binary("idevice_id")


def has_gst_element(element: str) -> bool:
    gst_inspect = _find_binary("gst-inspect-1.0")
    if not gst_inspect:
        return False
    try:
        res = subprocess.run(
            [gst_inspect, element],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=3.0,
            check=False,
        )
        return res.returncode == 0
    except Exception:
        return False


def _uxplay_install_hint() -> str:
    if sys.platform == "darwin":
        return "UxPlay no está instalado. Instálalo en macOS con `brew install uxplay`."
    return "UxPlay no está instalado. Instálalo con `sudo dnf install uxplay` (Fedora) o `sudo apt install uxplay` (Ubuntu/Debian)."


async def list_usb_ios_devices() -> list[str]:
    tool = find_idevice_id()
    if not tool:
        return []
    proc = await asyncio.create_subprocess_exec(
        tool,
        "-l",
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    try:
        stdout, _ = await asyncio.wait_for(proc.communicate(), timeout=3.0)
    except asyncio.TimeoutError:
        proc.kill()
        with contextlib.suppress(Exception):
            await proc.wait()
        return []
    if proc.returncode != 0:
        return []
    return [line.strip() for line in stdout.decode("utf-8", "replace").splitlines() if line.strip()]


class AirPlayBridge:
    """Runs UxPlay with software H.264 decode (-avdec) and a local TCP JPEG sink."""

    def __init__(self, name: str = "TrenLink iOS") -> None:
        self.name = name
        self._proc: asyncio.subprocess.Process | None = None
        self._tcp_server: asyncio.AbstractServer | None = None
        self._tcp_port: int = 0
        self._log_task: asyncio.Task[None] | None = None
        self._subscribers: set[asyncio.Queue[bytes | None]] = set()
        self._last_frame: bytes | None = None
        self._lock = asyncio.Lock()
        self._client_connected = False
        self._logs: list[str] = []
        self.running = False
        self.last_error = ""

    def status(self) -> dict[str, Any]:
        return {
            "airplay_available": find_uxplay() is not None,
            "running": self.running,
            "connected": self._client_connected,
            "name": self.name,
            "has_frame": self._last_frame is not None,
            "last_error": self.last_error,
            "last_log": self._logs[-1] if self._logs else "",
        }

    async def start(self) -> dict[str, Any]:
        async with self._lock:
            if self.running and self._proc and self._proc.returncode is None:
                return self.status()
            uxplay = find_uxplay()
            if not uxplay:
                raise RuntimeError(_uxplay_install_hint())
            self.last_error = ""
            self._logs.clear()
            self._last_frame = None
            self._client_connected = False

            # Listen on an ephemeral local TCP port so GStreamer's tcpclientsink can connect
            # cleanly each time an iPhone starts or restarts mirroring, without stdout log noise.
            self._tcp_server = await asyncio.start_server(
                self._handle_gst_client, host="127.0.0.1", port=0
            )
            sock = self._tcp_server.sockets[0]
            self._tcp_port = int(sock.getsockname()[1])

            pipeline = f"videoconvert ! jpegenc quality=82 ! tcpclientsink host=127.0.0.1 port={self._tcp_port}"
            args = [uxplay, "-n", self.name, "-nh", "-nohold"]
            # Use software avdec_h264 when available so videoconvert ! jpegenc never hits
            # hardware DMA-buf / VAMemory / IOSurface caps mismatches on Linux or macOS.
            if has_gst_element("avdec_h264"):
                args.append("-avdec")
            args.extend(["-vs", pipeline, "-as", "fakesink"])
            self._proc = await asyncio.create_subprocess_exec(
                *args,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE,
            )
            self.running = True
            self._log_task = asyncio.create_task(self._drain_logs())
            logger.info("UxPlay AirPlay receiver started as %r (tcp sink port %d)", self.name, self._tcp_port)
            return self.status()

    async def restart(self) -> dict[str, Any]:
        await self.stop()
        await asyncio.sleep(0.2)
        return await self.start()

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
                    self._logs.append(text)
                    if len(self._logs) > 30:
                        del self._logs[0]
                    logger.info("[uxplay] %s", text)

        await asyncio.gather(*(_read(s) for s in streams), return_exceptions=True)
        if self.running and self._proc and self._proc.returncode not in (None, 0):
            self.last_error = self._logs[-1] if self._logs else f"UxPlay salió con código {self._proc.returncode}"
            self.running = False

    async def _handle_gst_client(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ) -> None:
        self._client_connected = True
        buf = bytearray()
        logger.info("AirPlay video stream connected from UxPlay")
        try:
            while self.running:
                chunk = await reader.read(65536)
                if not chunk:
                    break
                buf.extend(chunk)
                while True:
                    soi = buf.find(b"\xff\xd8")
                    if soi == -1:
                        buf.clear()
                        break
                    if soi > 0:
                        del buf[:soi]
                    eoi = buf.find(b"\xff\xd9", 2)
                    if eoi == -1:
                        if len(buf) > 4 * 1024 * 1024:
                            buf.clear()
                        break
                    frame = bytes(buf[: eoi + 2])
                    del buf[: eoi + 2]
                    self._last_frame = frame
                    for q in list(self._subscribers):
                        if q.full():
                            with contextlib.suppress(asyncio.QueueEmpty):
                                q.get_nowait()
                        with contextlib.suppress(asyncio.QueueFull):
                            q.put_nowait(frame)
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            self.last_error = str(exc)
            logger.warning("UxPlay TCP stream error: %s", exc)
        finally:
            self._client_connected = False
            writer.close()
            with contextlib.suppress(Exception):
                await writer.wait_closed()
            logger.info("AirPlay video stream disconnected")

    async def stop(self) -> dict[str, Any]:
        async with self._lock:
            self.running = False
            self._client_connected = False
            self._last_frame = None
            if self._proc and self._proc.returncode is None:
                self._proc.terminate()
                try:
                    await asyncio.wait_for(self._proc.wait(), timeout=2.0)
                except asyncio.TimeoutError:
                    self._proc.kill()
                    with contextlib.suppress(Exception):
                        await self._proc.wait()
            self._proc = None
            if self._log_task and not self._log_task.done():
                self._log_task.cancel()
                with contextlib.suppress(asyncio.CancelledError, Exception):
                    await self._log_task
            self._log_task = None
            if self._tcp_server:
                self._tcp_server.close()
                with contextlib.suppress(Exception):
                    await self._tcp_server.wait_closed()
                self._tcp_server = None
                self._tcp_port = 0
            for q in list(self._subscribers):
                with contextlib.suppress(asyncio.QueueFull):
                    q.put_nowait(None)
            return self.status()

    async def stream_mjpeg(self) -> AsyncIterator[bytes]:
        q: asyncio.Queue[bytes | None] = asyncio.Queue(maxsize=4)
        self._subscribers.add(q)
        try:
            if self._last_frame:
                yield (
                    b"--frame\r\nContent-Type: image/jpeg\r\nContent-Length: "
                    + str(len(self._last_frame)).encode()
                    + b"\r\n\r\n"
                    + self._last_frame
                    + b"\r\n"
                )
            while self.running:
                frame = await q.get()
                if frame is None:
                    break
                yield (
                    b"--frame\r\nContent-Type: image/jpeg\r\nContent-Length: "
                    + str(len(frame)).encode()
                    + b"\r\n\r\n"
                    + frame
                    + b"\r\n"
                )
        finally:
            self._subscribers.discard(q)
