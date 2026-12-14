import io
import platform
import sys
from types import SimpleNamespace
import unittest
import wave

import numpy as np

import accel
import redaccion


def _make_stereo_48k_wav_bytes(duration_sec: float = 1.0, freq_hz: float = 440.0) -> bytes:
    sample_rate = 48000
    n_samples = int(sample_rate * duration_sec)
    t = np.arange(n_samples, dtype=np.float32) / sample_rate
    mono = (np.sin(2.0 * np.pi * freq_hz * t) * 16000.0).astype(np.int16)
    stereo = np.column_stack([mono, mono]).reshape(-1)

    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(stereo.tobytes())
    return buf.getvalue()


class MacOSAccelTests(unittest.TestCase):
    def test_decode_audio_16k_mono_in_memory(self):
        wav_bytes = _make_stereo_48k_wav_bytes(duration_sec=1.0)
        samples = accel.decode_audio_16k_mono(wav_bytes)
        self.assertEqual(samples.dtype, np.float32)
        self.assertEqual(samples.ndim, 1)
        self.assertAlmostEqual(len(samples), 16000, delta=400)
        self.assertTrue(np.isfinite(samples).all())
        self.assertGreater(float(np.max(np.abs(samples))), 0.2)

    def test_decode_empty_audio_returns_empty(self):
        samples = accel.decode_audio_16k_mono(b"")
        self.assertEqual(samples.dtype, np.float32)
        self.assertEqual(samples.size, 0)

    def test_filter_probe_ports_prefers_cu_on_macos(self):
        ports = [
            SimpleNamespace(vid=0x1234, pid=0x5678, device="/dev/cu.usbserial-other"),
            SimpleNamespace(vid=accel.PICO_VID, pid=accel.PICO_PID, device="/dev/tty.usbmodem2101"),
            SimpleNamespace(vid=accel.PICO_VID, pid=accel.PICO_PID, device="/dev/cu.usbmodem2101"),
        ]
        filtered = accel.filter_probe_ports(ports)
        if accel.IS_MACOS:
            self.assertEqual(filtered, ["/dev/cu.usbmodem2101"])
        else:
            self.assertEqual(len(filtered), 2)

    def test_apple_silicon_metal_gpu_offload_enabled(self):
        self.assertGreaterEqual(accel.perf_cpu_count(), 1)
        if sys.platform == "darwin" and platform.machine().lower() == "arm64":
            import llama_cpp

            self.assertTrue(accel.IS_APPLE_SILICON)
            self.assertTrue(
                llama_cpp.llama_supports_gpu_offload(),
                "Expected llama_cpp to be built with Apple Metal GPU offload enabled",
            )

    def test_redaccion_normalize_and_checks(self):
        normalized = redaccion.normalize("atención al vagón 5 por transvío hacia Córdoba")
        self.assertEqual(normalized, "Atención al coche 5 por transbordo hacia Córdoba")

        alerts = redaccion.checks(
            "El tren con destino Córdoba saldrá por la vía 4",
            {
                "es": "El tren hacia Córdoba saldrá por la vía 4",
                "en": "The train to Córdoba will depart from platform 9",
            },
        )
        self.assertTrue(any("cifras" in a for a in alerts))


if __name__ == "__main__":
    unittest.main()
