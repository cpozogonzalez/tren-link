"""Unit and API tests for TrenLink Visor."""

from __future__ import annotations

import struct

from fastapi.testclient import TestClient

from scrcpy_bridge import (
    AMOTION_EVENT_ACTION_DOWN,
    CTRL_INJECT_KEYCODE,
    CTRL_INJECT_SCROLL_EVENT,
    CTRL_INJECT_TEXT,
    CTRL_INJECT_TOUCH_EVENT,
    CTRL_SET_DISPLAY_POWER,
    extract_avc_codec_string,
    pack_display_power,
    pack_keycode_event,
    pack_scroll_event,
    pack_text_event,
    pack_touch_event,
    parse_adb_devices,
)
from server import app


def test_parse_adb_devices() -> None:
    sample = (
        "List of devices attached\n"
        "ZY22LQ8J5H             device usb:3-1 product:cybert_g_syse model:motorola_edge_60_pro device:cybert transport_id:22\n"
        "R5CT123456             unauthorized usb:3-2 transport_id:23\n"
        "\n"
    )
    devices = parse_adb_devices(sample)
    assert len(devices) == 2
    assert devices[0].serial == "ZY22LQ8J5H"
    assert devices[0].state == "device"
    assert devices[0].model == "motorola_edge_60_pro"
    assert devices[0].label == "motorola edge 60 pro (ZY22LQ8J5H)"
    assert devices[1].serial == "R5CT123456"
    assert devices[1].state == "unauthorized"


def test_control_packets_binary_layout() -> None:
    touch = pack_touch_event(AMOTION_EVENT_ACTION_DOWN, 540, 1200, 1080, 2400)
    assert len(touch) == 32
    msg_type, action, pointer_id, x, y, w, h, pressure, _, _ = struct.unpack(">BBqiiHHHII", touch)
    assert msg_type == CTRL_INJECT_TOUCH_EVENT
    assert action == AMOTION_EVENT_ACTION_DOWN
    assert (x, y, w, h) == (540, 1200, 1080, 2400)
    assert pressure == 0xFFFF

    key = pack_keycode_event(0, 4)
    assert len(key) == 14
    assert struct.unpack(">BBIII", key) == (CTRL_INJECT_KEYCODE, 0, 4, 0, 0)

    scroll = pack_scroll_event(100, 200, 1080, 2400, 0.0, 0.5)
    assert len(scroll) == 21
    assert scroll[0] == CTRL_INJECT_SCROLL_EVENT

    txt = pack_text_event("Hola")
    assert txt == struct.pack(">BI", CTRL_INJECT_TEXT, 4) + b"Hola"

    pwr = pack_display_power(True)
    assert pwr == struct.pack(">BB", CTRL_SET_DISPLAY_POWER, 1)


def test_extract_avc_codec_string() -> None:
    # Annex-B SPS (NAL type 7): High profile 0x64, constraints 0x00, level 0x28 (4.0)
    sps = b"\x00\x00\x00\x01\x67\x64\x00\x28\xac\xd9"
    assert extract_avc_codec_string(sps) == "avc1.640028"
    # Fallback when no SPS is present
    assert extract_avc_codec_string(b"\x00\x00\x00\x01\x68\xee\x3c\x80") == "avc1.640028"


def test_http_endpoints() -> None:
    client = TestClient(app)

    r_index = client.get("/")
    assert r_index.status_code == 200
    assert "Visor en vivo de dispositivos" in r_index.text
    assert "MZA" in r_index.text

    r_font = client.get("/fonts/regular")
    assert r_font.status_code == 200
    assert len(r_font.content) > 10_000

    r_health = client.get("/api/health")
    assert r_health.status_code == 200
    body = r_health.json()
    assert body["ok"] is True
    assert "adb_available" in body
    assert "scrcpy_server_ready" in body

    r_devices = client.get("/api/devices")
    assert r_devices.status_code == 200
    assert "android" in r_devices.json()
    assert "ios" in r_devices.json()

    r_int = client.get("/api/interventor/status")
    assert r_int.status_code == 200
    assert "url" in r_int.json()
    assert "online" in r_int.json()
