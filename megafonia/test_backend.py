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
        self.assertEqual(len(data["examples"]), 18)
        self.assertEqual(len(data["train_states"]), 6)
        self.assertEqual(len(data["stations"]), 6)
        self.assertEqual(data["stations"][0], {"index": 0, "label": "Madrid Atocha"})
        self.assertIn("probe", data)
        self.assertIn("history", data)
        self.assertIn("models", data)
        self.assertNotIn("local_ble", data)

    def test_publish_clear_and_history_via_pico(self):
        with mock.patch.object(server, "send_probe", return_value=True) as mock_pa:
            res = self.client.post(
                "/publish",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={"text": "Próxima parada, Córdoba.", "texts": json.dumps({"es": "Próxima parada, Córdoba."})},
            )
            self.assertEqual(res.status_code, 200)
            body = res.get_json()
            self.assertTrue(body["ok"])
            self.assertTrue(body["probe"])
            self.assertGreater(body["frame_count"], 0)
            self.assertEqual(len(body["history"]), 1)
            self.assertEqual(body["history"][0]["transport"], "Baliza")
            mock_pa.assert_called_once()

        hist = self.client.get("/history", base_url=self.BASE_URL).get_json()
        self.assertEqual(len(hist["history"]), 1)

        cleared = self.client.post("/history/clear", base_url=self.BASE_URL, headers=self.POST_HEADERS).get_json()
        self.assertEqual(cleared["history"], [])

        with mock.patch.object(server, "send_probe", return_value=True) as mock_stop:
            res_clear = self.client.post("/clear", base_url=self.BASE_URL, headers=self.POST_HEADERS)
            self.assertEqual(res_clear.status_code, 200)
            mock_stop.assert_called_once_with(None)

    def test_train_status_publish_and_clear_via_pico(self):
        with mock.patch.object(server, "send_probe_status", return_value=True) as mock_ts:
            res = self.client.post(
                "/status",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={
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
            self.assertTrue(body["probe"])
            self.assertEqual(body["seq"], 1)
            self.assertIn("180 km/h", body["summary"])
            self.assertIn("+15m", body["summary"])
            decoded = protocol.decode_train_status(bytes.fromhex(body["frame_hex"]))
            self.assertIsNotNone(decoded)
            assert decoded is not None
            self.assertEqual(decoded.flags, protocol.FLAG_TSR)
            self.assertEqual(decoded.next_stop_index, 4)
            mock_ts.assert_called_once()

        with mock.patch.object(server, "send_probe_status", return_value=True) as mock_ts_stop:
            res_stop = self.client.post("/status/clear", base_url=self.BASE_URL, headers=self.POST_HEADERS)
            self.assertEqual(res_stop.status_code, 200)
            mock_ts_stop.assert_called_once_with(None)

    def test_process_translates_without_rewriting_spanish_and_falls_back(self):
        with (
            mock.patch.object(server, "init_runtime", lambda: None),
            mock.patch.object(
                server,
                "translate_with_llm",
                return_value=(
                    {
                        "es": "Por motivos de tráfico, parados en Brazatortas.",
                        "gl": "Por motivos de tráfico, parados en Brazatortas.",
                        "ja": "運行調整のため、ブラサトルタスで停車中です。",
                    },
                    120,
                ),
            ),
            mock.patch.object(server, "_translate_template_fn", lambda t: None),
        ):
            res = self.client.post(
                "/process",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={"text": "Por motivos de tráfico, parados en Brazatortas."},
            )
            self.assertEqual(res.status_code, 200)
            data = res.get_json()
            self.assertTrue(data["used_llm"])
            self.assertEqual(data["result"], "Por motivos de tráfico, parados en Brazatortas.")
            self.assertEqual(data["texts"]["es"], "Por motivos de tráfico, parados en Brazatortas.")
            self.assertIn("ブラサトルタス", data["texts"]["ja"])

        with (
            mock.patch.object(server, "init_runtime", lambda: None),
            mock.patch.object(server, "translate_with_llm", side_effect=RuntimeError("boom")),
            mock.patch.object(server, "_translate_template_fn", lambda t: None),
            mock.patch.object(server, "_translate_fn", lambda t: {"es": t, "gl": f"GL:{t}", "ja": f"JA:{t}"}),
        ):
            res = self.client.post(
                "/process",
                base_url=self.BASE_URL,
                headers=self.POST_HEADERS,
                data={"text": "Aviso de prueba sin reescritura."},
            )
            self.assertEqual(res.status_code, 200)
            data = res.get_json()
            self.assertFalse(data["used_llm"])
            self.assertEqual(data["result"], "Aviso de prueba sin reescritura.")
            self.assertEqual(data["texts"]["gl"], "GL:Aviso de prueba sin reescritura.")
            self.assertTrue(any("respaldo" in w for w in data["warnings"]))

    def test_demo_scenarios_emit_status_and_pa(self):
        cfg = self.client.get("/config", base_url=self.BASE_URL).get_json()
        self.assertEqual(len(cfg["demo_scenarios"]), 5)
        with (
            mock.patch.object(server, "send_probe_status", return_value=True) as mock_ts,
            mock.patch.object(server, "send_probe", return_value=True) as mock_pa,
        ):
            for sc in cfg["demo_scenarios"]:
                res = self.client.post(
                    "/demo",
                    base_url=self.BASE_URL,
                    headers=self.POST_HEADERS,
                    data={"id": sc["id"]},
                )
                self.assertEqual(res.status_code, 200)
                body = res.get_json()
                self.assertTrue(body["ok"])
                self.assertTrue(body["status_sent"])
                self.assertTrue(body["pa_sent"])
                self.assertGreater(body["frame_count"], 0)
            self.assertEqual(mock_ts.call_count, 5)
            self.assertEqual(mock_pa.call_count, 5)
            self.assertEqual(len(server.sent_history), 5)


if __name__ == "__main__":
    unittest.main()
