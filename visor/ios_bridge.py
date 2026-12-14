"""Optional iOS screen mirroring support via AirPlay (UxPlay) and USB detection."""

from __future__ import annotations

import asyncio
import contextlib
import logging
import shutil
from typing import Any, AsyncIterator

logger = logging.getLogger("visor.ios")


def find_uxplay() -> str | None:
    return shutil.which("uxplay")


def find_idevice_id() -> str | None:
    return shutil.which("idevice_id")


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
    """Runs UxPlay with a GStreamer MJPEG sink so the browser can embed the iOS screen directly."""

    def __init__(self, name: str = "TrenLink iOS") -> None:
        self.name = name
        self._proc: asyncio.subprocess.Process | None = None
        self._reader_task: asyncio.Task[None] | None = None
        self._stderr_task: asyncio.Task[None] | None = None
        self._subscribers: set[asyncio.Queue[bytes | None]] = set()
        self._last_frame: bytes | None = None
        self._lock = asyncio.Lock()
        self.running = False
        self.last_error = ""

    def status(self) -> dict[str, Any]:
        return {
            "airplay_available": find_uxplay() is not None,
            "running": self.running,
            "name": self.name,
            "has_frame": self._last_frame is not None,
            "last_error": self.last_error,
        }

    async def start(self) -> dict[str, Any]:
        async with self._lock:
            if self.running:
                return self.status()
            uxplay = find_uxplay()
            if not uxplay:
                raise RuntimeError(
                    "UxPlay no está instalado. Instálalo con `sudo dnf install uxplay` (Fedora) o `brew install uxplay` (macOS)."
                )
            self.last_error = ""
            # Output raw JPEG frames separated by JPEG SOI/EOI markers on stdout via fdsink
            pipeline = "videoconvert ! jpegenc quality=82 ! fdsink fd=1"
            self._proc = await asyncio.create_subprocess_exec(
                uxplay,
                "-n",
                self.name,
                "-nohold",
                "-vs",
                pipeline,
                "-as",
                "fakesink",
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE,
            )
            self.running = True
            self._reader_task = asyncio.create_task(self._read_jpegs())
            self._stderr_task = asyncio.create_task(self._drain_stderr())
            logger.info("UxPlay AirPlay receiver started as %r", self.name)
            return self.status()

    async def _drain_stderr(self) -> None:
        if not self._proc or not self._proc.stderr:
            return
        while True:
            line = await self._proc.stderr.readline()
            if not line:
                break
            text = line.decode("utf-8", "replace").strip()
            if text:
                logger.debug("[uxplay] %s", text)

    async def _read_jpegs(self) -> None:
        assert self._proc and self._proc.stdout
        buf = bytearray()
        try:
            while self.running:
                chunk = await self._proc.stdout.read(65536)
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
            logger.warning("UxPlay stream error: %s", exc)
        finally:
            self.running = False
            for q in list(self._subscribers):
                with contextlib.suppress(asyncio.QueueFull):
                    q.put_nowait(None)

    async def stop(self) -> dict[str, Any]:
        async with self._lock:
            self.running = False
            self._last_frame = None
            if self._reader_task and not self._reader_task.done():
                self._reader_task.cancel()
                with contextlib.suppress(asyncio.CancelledError, Exception):
                    await self._reader_task
            if self._stderr_task and not self._stderr_task.done():
                self._stderr_task.cancel()
                with contextlib.suppress(asyncio.CancelledError, Exception):
                    await self._stderr_task
            if self._proc and self._proc.returncode is None:
                self._proc.terminate()
                try:
                    await asyncio.wait_for(self._proc.wait(), timeout=2.0)
                except asyncio.TimeoutError:
                    self._proc.kill()
                    with contextlib.suppress(Exception):
                        await self._proc.wait()
            self._proc = None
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
