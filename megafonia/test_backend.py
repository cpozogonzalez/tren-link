import json
import sys
import unittest
from pathlib import Path
from unittest import mock
import zlib

sys.path.insert(0, str(Path(__file__).parent))

import protocol
import redaccion
import server


class _FakeBle:
    def __init__(self, available: bool = True) -> None:
        self._available = available
        self.pa_payloads: list[bytes] = []
        self.status_frames: list[tuple[bytes, str]] = []
        self.pa_stopped = 0
        self.status_stopped = 0
        self.all_stopped = 0

    def is_available(self) -> bool:
        return self._available

    def status(self) -> dict:
        return {
            "available": self._available,
            "active": bool(self.pa_payloads or self.status_frames),
            "label": "Bluetooth del portátil listo (sin Pico 2 W)" if self._available else "No disponible",
            "pa_active": bool(self.pa_payloads),
            "status_active": bool(self.status_frames),
        }

    def publish_pa(self, payload: bytes):
        if not self._available:
            return False, 0, "No disponible"
        frames = protocol.build_pa_frames(payload)
        self.pa_payloads.append(payload)
        return True, len(frames), f"BLE ok ({len(frames)} tramas)"

    def stop_pa(self):
        self.pa_payloads.clear()
        self.pa_stopped += 1
        return True, "PA detenido"

    def publish_status(self, frame: bytes, summary: str):
        if not self._available:
            return False, "No disponible"
        self.status_frames.append((frame, summary))
        return True, f"Estado BLE: {summary}"

    def stop_status(self):
        self.status_frames.clear()
        self.status_stopped += 1
        return True, "Estado detenido"

    def stop_all(self):
        self.pa_payloads.clear()
        self.status_frames.clear()
        self.all_stopped += 1


class ProtocolTests(unittest.TestCase):
    def test_train_status_roundtrip_and_crc(self):
        ts = protocol.TrainStatus(
            seq=42,
            state_code=2,
            speed_kmh=0,
            delay_minutes=15,
            flags=protocol.FLAG_TSR,
            next_stop_index=4,
        )
        frame = protocol.encode_train_status(ts)
        self.assertEqual(len(frame), 15)
        self.assertEqual(frame[:4], b"TL\x02\x05")
        decoded = protocol.decode_train_status(frame)
        self.assertEqual(decoded, ts)

        # Corrupting a byte must fail CRC validation.
        bad = bytearray(frame)
        bad[6] ^= 0x01
        self.assertIsNone(protocol.decode_train_status(bytes(bad)))

    def test_pa_packet_encode_and_frames(self):
        texts = {
            "es": "Próxima parada, Córdoba.",
            "gl": "Próxima parada, Córdoba.",
            "ja": "次の停車駅はコルドバです。",
        }
        packet, raw_size, frame_count = protocol.encode_pa_packet(texts, timestamp_ns=123456)
        self.assertEqual(len(packet), 4 + raw_size)
        raw = packet[4:]
        self.assertEqual(raw[:3], b"TL6")
        self.assertEqual(zlib.crc32(raw) & 0xFFFFFFFF, int.from_bytes(packet[:4], "big"))
        decoded = json.loads(zlib.decompress(raw[3:]).decode("utf-8"))
        self.assertEqual(decoded["es"], texts["es"])
        self.assertEqual(decoded["gl"], texts["gl"])
        self.assertEqual(decoded["ja"], texts["ja"])
        self.assertEqual(decoded["_id"], 123456)

        frames = protocol.build_pa_frames(packet)
        self.assertEqual(len(frames), frame_count)
        self.assertTrue(all(f[:4] == b"TL\x02\x04" for f in frames))
        reassembled = b"".join(f[10:] for f in frames)
        self.assertEqual(reassembled, raw)

    def test_fallback_rewrite(self):
        raw = "Eh, buenos días, transvío en Córdoba, vagón 5, fallo del TPV en cafetería"
        rewritten = redaccion.fallback_rewrite(raw)
        self.assertTrue(rewritten.startswith("Transbordo en Córdoba"))
        self.assertIn("coche 5", rewritten)
        self.assertIn("pago con tarjeta", rewritten)


class ServerApiTests(unittest.TestCase):
    BASE_URL = "http://127.0.0.1:8765"
    POST_HEADERS = {"X-TrenLink": "1"}

    def setUp(self):
        self.fake_ble = _FakeBle(available=True)
        server.local_ble = self.fake_ble
        server.current_mode = "ble"
        server.active_payload = None
        server.active_until = 0.0
        server.active_status_frame = None
        server.active_status_until = 0.0
        server.status_seq = 0
        server.sent_history.clear()
        self.client = server.console.test_client()

    def test_config_exposes_all_interventor_features(self):
        res = self.client.get("/config", base_url=self.BASE_URL)
        self.assertEqual(res.status_code, 200)
        data = res.get_json()
        self.assertEqual(len(data["languages"]), 3)
        self.assertEqual([l["code"] for l in data["languages"]], ["es", "gl", "ja"])
        self.assertEqual(len(data["examples"]), 8)
        self.assertEqual(len(data["train_states"]), 6)
        self.assertEqual(len(data["stations"]), 6)
        self.assertEqual(data["stations"][0], {"index": 0, "label": "Madrid Atocha"})
        self.assertEqual(data["mode"], "ble")
        self.assertTrue(data["local_ble"]["available"])
        self.assertIn("history", data)
        self.assertIn("models", data)

    def test_publish_and_clear_via_local_ble_and_partial_spanish_fallback(self):
        res = self.client.post(
            "/publish",
            base_url=self.BASE_URL,
            headers=self.POST_HEADERS,
            data={"mode": "ble", "text": "Próxima parada, Córdoba.", "texts": json.dumps({"es": "Próxima parada, Córdoba."})},
        )
        self.assertEqual(res.status_code, 200)
        body = res.get_json()
        self.assertTrue(body["ok"])
        self.assertEqual(body["mode"], "ble")
        self.assertGreater(body["frame_count"], 0)
        self.assertEqual(len(self.fake_ble.pa_payloads), 1)
        self.assertEqual(len(body["history"]), 1)
        self.assertEqual(body["history"][0]["transport"], "BLE portátil")

        hist = self.client.get("/history", base_url=self.BASE_URL).get_json()
        self.assertEqual(len(hist["history"]), 1)

        cleared = self.client.post("/history/clear", base_url=self.BASE_URL, headers=self.POST_HEADERS).get_json()
        self.assertEqual(cleared["history"], [])

        res_clear = self.client.post(
            "/clear",
            base_url=self.BASE_URL,
            headers=self.POST_HEADERS,
            data={"mode": "ble"},
        )
        self.assertEqual(res_clear.status_code, 200)
        self.assertEqual(self.fake_ble.pa_stopped, 1)

    def test_train_status_publish_and_clear_via_ble_and_pico(self):
        res = self.client.post(
            "/status",
            base_url=self.BASE_URL,
            headers=self.POST_HEADERS,
            data={
                "mode": "ble",
                "state": "5",
                "speed_kmh": "180",
                "delay_minutes": "15",
                "next_stop_index": "4",
                "flag_tsr": "1",
            },
        )
        self.assertEqual(res.status_code, 200)
        body = res.get_json()
        self.assertTrue(body["ok"])
        self.assertEqual(body["seq"], 1)
        self.assertIn("180 km/h", body["summary"])
        self.assertIn("+15m", body["summary"])
        decoded = protocol.decode_train_status(bytes.fromhex(body["frame_hex"]))
        self.assertIsNotNone(decoded)
        assert decoded is not None
        self.assertEqual(decoded.flags, protocol.FLAG_TSR)
        self.assertEqual(decoded.next_stop_index, 4)

        res_stop = self.client.post(
            "/status/clear",
            base_url=self.BASE_URL,
            headers=self.POST_HEADERS,
            data={"mode": "ble"},
        )
        self.assertEqual(res_stop.status_code, 200)
        self.assertEqual(self.fake_ble.status_stopped, 1)

        # Switch to Pico mode and test TS / TSSTOP delegation.
        res_mode = self.client.post(
            "/mode",
            base_url=self.BASE_URL,
            headers=self.POST_HEADERS,
            data={"mode": "pico"},
        )
        self.assertEqual(res_mode.status_code, 200)
        self.assertEqual(server.current_mode, "pico")
        self.assertEqual(self.fake_ble.all_stopped, 1)

        with mock.patch.object(server, "send_probe_status", return_value=True) as mock_ts:
            res_pico = self.client.post(
                "/status",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={"state": "3", "speed_kmh": "60", "delay_minutes": "0", "next_stop_index": "5"},
            )
            self.assertEqual(res_pico.status_code, 200)
            self.assertTrue(res_pico.get_json()["probe"])
            mock_ts.assert_called_once()
            sent_frame = mock_ts.call_args[0][0]
            self.assertEqual(len(sent_frame), 15)

    def test_process_falls_back_when_llm_fails(self):
        with (
            mock.patch.object(server, "init_runtime", lambda: None),
            mock.patch.object(server, "rewrite", side_effect=RuntimeError("boom")),
            mock.patch.object(server, "_translate_template_fn", lambda t: None),
            mock.patch.object(
                server,
                "_translate_fn",
                lambda t: {"es": t, "gl": t, "ja": t},
            ),
        ):
            res = self.client.post(
                "/process",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={"text": "Eh, fallo del TPV en cafetería"},
            )
            self.assertEqual(res.status_code, 200)
            data = res.get_json()
            self.assertFalse(data["used_llm"])
            self.assertIn("pago con tarjeta", data["result"])
            self.assertTrue(any("reglas locales" in w for w in data["warnings"]))


if __name__ == "__main__":
    unittest.main()
