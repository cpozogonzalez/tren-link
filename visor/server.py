"""TrenLink Visor — Multi-device screen mirroring server (scrcpy + optional iOS)."""

from __future__ import annotations

import asyncio
import contextlib
import json
import logging
import os
from pathlib import Path
from typing import Any

from fastapi import FastAPI, HTTPException, Query, WebSocket, WebSocketDisconnect
from fastapi.responses import FileResponse, JSONResponse, StreamingResponse
import httpx
import uvicorn

from ios_bridge import AirPlayBridge, list_usb_ios_devices
from scrcpy_bridge import (
    ScrcpyManager,
    find_adb,
    find_scrcpy_server,
    list_android_devices,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("visor.server")

ROOT = Path(__file__).parent
REPO_ROOT = ROOT.parent
INTERVENTOR_URL = os.environ.get("TRENLINK_INTERVENTOR_URL", "http://127.0.0.1:8765/").strip()

FONT_CANDIDATES: dict[str, list[Path]] = {
    "regular": [
        REPO_ROOT / "android/enruta/src/main/res/font/renfe_sans_regular.ttf",
        REPO_ROOT / "ios/TrenLink/Resources/renfe_sans_regular.ttf",
    ],
    "medium": [
        REPO_ROOT / "android/enruta/src/main/res/font/renfe_sans_medium.ttf",
        REPO_ROOT / "ios/TrenLink/Resources/renfe_sans_medium.ttf",
    ],
    "bold": [
        REPO_ROOT / "android/enruta/src/main/res/font/renfe_sans_bold.ttf",
        REPO_ROOT / "ios/TrenLink/Resources/renfe_sans_bold.ttf",
    ],
}

scrcpy_manager = ScrcpyManager()
airplay_bridge = AirPlayBridge()


@contextlib.asynccontextmanager
async def lifespan(_app: FastAPI):
    yield
    await scrcpy_manager.stop_all()
    await airplay_bridge.stop()


app = FastAPI(title="TrenLink Visor", lifespan=lifespan)


@app.get("/")
async def index() -> FileResponse:
    return FileResponse(ROOT / "index.html", media_type="text/html; charset=utf-8")


@app.get("/fonts/{weight}")
async def serve_font(weight: str) -> FileResponse:
    paths = FONT_CANDIDATES.get(weight)
    if not paths:
        raise HTTPException(status_code=404, detail="Font weight not found")
    for path in paths:
        if path.is_file():
            return FileResponse(path, media_type="font/ttf")
    raise HTTPException(status_code=404, detail="Font file not found")


@app.get("/api/health")
async def health() -> dict[str, Any]:
    server_path, version = find_scrcpy_server()
    return {
        "ok": True,
        "adb_available": find_adb() is not None,
        "scrcpy_server_ready": server_path is not None,
        "scrcpy_version": version,
        "active_streams": scrcpy_manager.active_serials(),
        "ios": airplay_bridge.status(),
    }


@app.get("/api/devices")
async def get_devices(detect_roles: bool = Query(default=False)) -> dict[str, Any]:
    android = await list_android_devices(detect_roles=detect_roles)
    ios_usb = await list_usb_ios_devices()
    server_path, version = find_scrcpy_server()
    return {
        "adb_available": find_adb() is not None,
        "scrcpy_server_ready": server_path is not None,
        "scrcpy_version": version,
        "android": [d.to_dict() for d in android],
        "active_streams": scrcpy_manager.active_serials(),
        "ios": {
            **airplay_bridge.status(),
            "usb_udids": ios_usb,
        },
    }


@app.get("/api/interventor/status")
async def interventor_status() -> dict[str, Any]:
    online = False
    try:
        async with httpx.AsyncClient(timeout=1.2) as client:
            resp = await client.get(INTERVENTOR_URL)
            online = resp.status_code < 500
    except Exception:
        online = False
    return {"url": INTERVENTOR_URL, "online": online}


@app.post("/api/android/{serial}/restart")
async def restart_android(serial: str) -> dict[str, Any]:
    await scrcpy_manager.restart(serial)
    return {"ok": True, "serial": serial}


@app.post("/api/ios/airplay/start")
async def start_airplay() -> JSONResponse:
    try:
        status = await airplay_bridge.start()
        return JSONResponse({"ok": True, "ios": status})
    except RuntimeError as exc:
        return JSONResponse({"ok": False, "error": str(exc), "ios": airplay_bridge.status()}, status_code=400)


@app.post("/api/ios/airplay/stop")
async def stop_airplay() -> dict[str, Any]:
    status = await airplay_bridge.stop()
    return {"ok": True, "ios": status}


@app.post("/api/ios/airplay/restart")
async def restart_airplay() -> JSONResponse:
    try:
        status = await airplay_bridge.restart()
        return JSONResponse({"ok": True, "ios": status})
    except RuntimeError as exc:
        return JSONResponse({"ok": False, "error": str(exc), "ios": airplay_bridge.status()}, status_code=400)


@app.get("/api/ios/stream")
async def ios_mjpeg_stream() -> StreamingResponse:
    if not airplay_bridge.running:
        raise HTTPException(status_code=409, detail="El receptor AirPlay no está iniciado")
    return StreamingResponse(
        airplay_bridge.stream_mjpeg(),
        media_type="multipart/x-mixed-replace; boundary=frame",
        headers={"Cache-Control": "no-cache, no-store, must-revalidate"},
    )


@app.websocket("/ws/android/{serial}")
async def ws_android_stream(
    ws: WebSocket,
    serial: str,
    max_size: int = Query(default=1080, ge=360, le=2160),
    max_fps: int = Query(default=60, ge=15, le=120),
    bit_rate: int = Query(default=4_000_000, ge=500_000, le=16_000_000),
) -> None:
    await ws.accept()
    session = None
    subscriber = None
    try:
        session = await scrcpy_manager.get_or_start(
            serial, max_size=max_size, max_fps=max_fps, bit_rate=bit_rate
        )
        subscriber = session.subscribe()

        async def _send_loop() -> None:
            assert subscriber is not None
            while True:
                item = await subscriber.queue.get()
                if item is None:
                    await ws.send_json(
                        {"type": "closed", "reason": session.last_error or "Stream finalizado"}
                    )
                    break
                if isinstance(item, dict):
                    await ws.send_json(item)
                else:
                    await ws.send_bytes(item)

        async def _recv_loop() -> None:
            assert session is not None
            while True:
                raw = await ws.receive_text()
                try:
                    msg = json.loads(raw)
                except json.JSONDecodeError:
                    continue
                if isinstance(msg, dict):
                    await session.handle_control_json(msg)

        send_task = asyncio.create_task(_send_loop())
        recv_task = asyncio.create_task(_recv_loop())
        done, pending = await asyncio.wait(
            {send_task, recv_task}, return_when=asyncio.FIRST_COMPLETED
        )
        for task in pending:
            task.cancel()
            with contextlib.suppress(asyncio.CancelledError, Exception):
                await task
        for task in done:
            with contextlib.suppress(WebSocketDisconnect, asyncio.CancelledError):
                task.result()
    except WebSocketDisconnect:
        pass
    except Exception as exc:
        logger.warning("WS error for %s: %s", serial, exc)
        with contextlib.suppress(Exception):
            await ws.send_json({"type": "error", "message": str(exc)})
            await ws.close(code=1011)
    finally:
        if session and subscriber:
            session.unsubscribe(subscriber)
            await scrcpy_manager.release_if_idle(serial)


def main() -> None:
    host = os.environ.get("TRENLINK_VISOR_HOST", "127.0.0.1")
    port = int(os.environ.get("TRENLINK_VISOR_PORT", "8766"))
    logger.info("TrenLink Visor escuchando en http://%s:%d", host, port)
    uvicorn.run(app, host=host, port=port, log_level="info")


if __name__ == "__main__":
    main()
