"""Direct laptop BLE broadcaster via Linux BlueZ (`org.bluez.LEAdvertisingManager1`).

Emulates the Raspberry Pi Pico 2 W (`megafonia/pico/main.py`) and Android's
`LocalBleBroadcaster.kt` using byte-for-byte identical Manufacturer Specific Data (`0xFFFF`):
- `TL\\x02\\x04` + CRC32(4) + index(1) + count(1) + chunk(<=14)  (PA v2 fragments)
- `TL\\x02\\x05` + TrainStatus(11)                                (Train Status v2 single-frame)

On platforms without BlueZ / `dbus_fast` (e.g. macOS or disabled Bluetooth), reports
`available=False` gracefully so the console falls back to Pico 2 W over USB.
"""

import asyncio
import atexit
import sys
import threading
import time
from typing import Any

from protocol import build_pa_frames

MANUFACTURER_ID = 0xFFFF
FRAME_DWELL_S = 0.140
STATUS_DWELL_S = 0.180
PASS_JITTER_S = 0.035
PA_BROADCAST_S = 120.0
STATUS_BROADCAST_S = 600.0
STATUS_EVERY_N_PA_FRAMES = 4


class LocalBleBroadcaster:
    def __init__(self, adapter_path: str = "/org/bluez/hci0") -> None:
        self._adapter_path = adapter_path
        self._lock = threading.Lock()
        self._pa_frames: list[bytes] = []
        self._pa_deadline: float = 0.0
        self._status_frame: bytes | None = None
        self._status_deadline: float = 0.0
        self._status_summary: str = ""

        self._available: bool = False
        self._active: bool = False
        self._label: str = "Bluetooth local no disponible"

        self._loop: asyncio.AbstractEventLoop | None = None
        self._thread: threading.Thread | None = None
        self._wakeup: asyncio.Event | None = None
        self._bus: Any = None
        self._adv_mgr: Any = None
        self._current_path: str | None = None
        self._adv_counter: int = 0
        self._ready_event = threading.Event()
        self._closed = False

        if sys.platform.startswith("linux"):
            self._start_worker()
            atexit.register(self.close)
        else:
            self._label = "Bluetooth directo solo disponible en Linux (usa Pico 2 W)"
            self._ready_event.set()

    def _start_worker(self) -> None:
        self._thread = threading.Thread(target=self._run_loop, name="trenlink-ble", daemon=True)
        self._thread.start()
        self._ready_event.wait(timeout=3.0)

    def _run_loop(self) -> None:
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        self._loop = loop
        self._wakeup = asyncio.Event()
        try:
            loop.run_until_complete(self._main())
        except Exception as exc:
            with self._lock:
                self._available = False
                self._active = False
                self._label = f"Bluetooth local no disponible ({exc})"
            self._ready_event.set()
        finally:
            try:
                loop.close()
            except Exception:
                pass

    async def _connect_bluez(self) -> bool:
        try:
            from dbus_fast import BusType
            from dbus_fast.aio import MessageBus
        except Exception:
            with self._lock:
                self._available = False
                self._label = "Bluetooth directo requiere dbus-fast (usa Pico 2 W)"
            return False

        try:
            bus = await MessageBus(bus_type=BusType.SYSTEM).connect()
            intro = await bus.introspect("org.bluez", self._adapter_path)
            proxy = bus.get_proxy_object("org.bluez", self._adapter_path, intro)
            adv_mgr = proxy.get_interface("org.bluez.LEAdvertisingManager1")
            self._bus = bus
            self._adv_mgr = adv_mgr
            with self._lock:
                self._available = True
                self._label = "Bluetooth del portátil listo (sin Pico 2 W)"
            return True
        except Exception as exc:
            with self._lock:
                self._available = False
                self._label = f"Adaptador Bluetooth no disponible ({exc})"
            return False

    async def _unregister_current(self) -> None:
        if self._current_path and self._adv_mgr and self._bus:
            path = self._current_path
            self._current_path = None
            try:
                await self._adv_mgr.call_unregister_advertisement(path)
            except Exception:
                pass
            try:
                self._bus.unexport(path)
            except Exception:
                pass

    async def _advertise_frame(self, payload: bytes) -> None:
        from dbus_fast import PropertyAccess, Variant
        from dbus_fast.service import ServiceInterface, dbus_property, method

        class _Advertisement(ServiceInterface):
            def __init__(self, data: bytes) -> None:
                super().__init__("org.bluez.LEAdvertisement1")
                self._data = data

            @dbus_property(access=PropertyAccess.READ)
            def Type(self) -> "s":  # noqa: N802, F821
                return "broadcast"

            @dbus_property(access=PropertyAccess.READ)
            def ManufacturerData(self) -> "a{qv}":  # noqa: N802, F821
                return {MANUFACTURER_ID: Variant("ay", self._data)}

            @method()
            def Release(self):  # noqa: N802
                pass

        await self._unregister_current()
        self._adv_counter = (self._adv_counter + 1) % 10000
        path = f"/org/trenlink/adv{self._adv_counter}"
        adv = _Advertisement(payload)
        self._bus.export(path, adv)
        try:
            await self._adv_mgr.call_register_advertisement(path, {})
            self._current_path = path
        except Exception:
            try:
                self._bus.unexport(path)
            except Exception:
                pass
            raise

    async def _main(self) -> None:
        ok = await self._connect_bluez()
        self._ready_event.set()
        if not ok:
            return

        position = 0
        pass_num = 0
        tx_counter = 0

        while not self._closed:
            now = time.monotonic()
            with self._lock:
                if self._pa_frames and now >= self._pa_deadline:
                    self._pa_frames = []
                    self._pa_deadline = 0.0
                if self._status_frame is not None and now >= self._status_deadline:
                    self._status_frame = None
                    self._status_deadline = 0.0
                    self._status_summary = ""
                frames = list(self._pa_frames)
                status_frame = self._status_frame
                self._refresh_label_locked()

            if not frames and status_frame is None:
                await self._unregister_current()
                with self._lock:
                    self._active = False
                    self._refresh_label_locked()
                self._wakeup.clear()
                await self._wakeup.wait()
                position = 0
                pass_num = 0
                tx_counter = 0
                continue

            send_status = (status_frame is not None) and (
                (not frames) or (tx_counter % (STATUS_EVERY_N_PA_FRAMES + 1) == 0)
            )
            tx_counter += 1

            if send_status and status_frame is not None:
                frame_to_send = status_frame
                dwell = STATUS_DWELL_S
            else:
                count = len(frames)
                if position >= count:
                    position = 0
                idx = position if (pass_num & 1) == 0 else (count - 1 - position)
                frame_to_send = frames[idx]
                position += 1
                dwell = FRAME_DWELL_S
                if position >= count:
                    position = 0
                    pass_num += 1
                    dwell += PASS_JITTER_S

            try:
                await self._advertise_frame(frame_to_send)
                with self._lock:
                    self._active = True
            except Exception as exc:
                with self._lock:
                    self._active = False
                    self._label = f"Error BLE local: {exc}"
                dwell = 1.0

            self._wakeup.clear()
            try:
                await asyncio.wait_for(self._wakeup.wait(), timeout=dwell)
            except asyncio.TimeoutError:
                pass

        await self._unregister_current()
        if self._bus:
            self._bus.disconnect()

    def _refresh_label_locked(self) -> None:
        if not self._available:
            return
        has_pa = bool(self._pa_frames)
        has_status = self._status_frame is not None
        if has_pa and has_status:
            self._label = f"BLE portátil: megafonía ({len(self._pa_frames)} tramas) + {self._status_summary}"
        elif has_pa:
            self._label = f"BLE portátil emitiendo megafonía ({len(self._pa_frames)} tramas · 120 s)"
        elif has_status:
            self._label = f"BLE portátil emitiendo estado · {self._status_summary}"
        else:
            self._label = "Bluetooth del portátil listo (sin Pico 2 W)"

    def _notify_worker(self) -> None:
        if self._loop and self._wakeup and not self._closed:
            try:
                self._loop.call_soon_threadsafe(self._wakeup.set)
            except RuntimeError:
                pass

    def is_available(self) -> bool:
        with self._lock:
            return self._available

    def status(self) -> dict[str, Any]:
        with self._lock:
            return {
                "available": self._available,
                "active": self._active,
                "label": self._label,
                "pa_active": bool(self._pa_frames) and time.monotonic() < self._pa_deadline,
                "status_active": self._status_frame is not None and time.monotonic() < self._status_deadline,
            }

    def publish_pa(self, payload: bytes) -> tuple[bool, int, str]:
        if not self.is_available():
            return False, 0, self.status()["label"]
        frames = build_pa_frames(payload)
        if not frames:
            return False, 0, "Paquete de megafonía inválido."
        with self._lock:
            self._pa_frames = frames
            self._pa_deadline = time.monotonic() + PA_BROADCAST_S
            self._active = True
            self._refresh_label_locked()
            label = self._label
        self._notify_worker()
        return True, len(frames), label

    def stop_pa(self) -> tuple[bool, str]:
        with self._lock:
            self._pa_frames = []
            self._pa_deadline = 0.0
            self._refresh_label_locked()
            label = self._label
        self._notify_worker()
        return True, label

    def publish_status(self, frame: bytes, summary: str) -> tuple[bool, str]:
        if not self.is_available():
            return False, self.status()["label"]
        if len(frame) != 15 or frame[:4] != b"TL\x02\x05":
            return False, "Trama de estado inválida."
        with self._lock:
            self._status_frame = frame
            self._status_deadline = time.monotonic() + STATUS_BROADCAST_S
            self._status_summary = summary
            self._active = True
            self._refresh_label_locked()
            label = self._label
        self._notify_worker()
        return True, label

    def stop_status(self) -> tuple[bool, str]:
        with self._lock:
            self._status_frame = None
            self._status_deadline = 0.0
            self._status_summary = ""
            self._refresh_label_locked()
            label = self._label
        self._notify_worker()
        return True, label

    def stop_all(self) -> None:
        with self._lock:
            self._pa_frames = []
            self._pa_deadline = 0.0
            self._status_frame = None
            self._status_deadline = 0.0
            self._status_summary = ""
            self._active = False
            self._refresh_label_locked()
        self._notify_worker()

    def close(self) -> None:
        if self._closed:
            return
        self._closed = True
        self.stop_all()
        if self._thread and self._thread.is_alive():
            self._thread.join(timeout=1.5)
