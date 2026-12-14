import io
import os
from pathlib import Path
import platform
import subprocess
import sys

import av
import numpy as np
from serial.tools import list_ports


IS_MACOS = sys.platform == "darwin"
IS_APPLE_SILICON = IS_MACOS and (platform.machine().lower() in {"arm64", "aarch64"})
PICO_VID = 0x2E8A
PICO_PID = 0x0005


def perf_cpu_count() -> int:
    override = os.environ.get("TRENLINK_THREADS", "").strip()
    if override.isdigit() and int(override) > 0:
        return int(override)
    if IS_MACOS:
        try:
            out = subprocess.check_output(
                ["sysctl", "-n", "hw.perflevel0.physicalcpu"],
                stderr=subprocess.DEVNULL,
                text=True,
            ).strip()
            if out.isdigit() and int(out) > 0:
                return int(out)
        except Exception:
            pass
        return min(4, os.cpu_count() or 4)
    return 4


def server_port() -> int:
    raw = os.environ.get("TRENLINK_PORT", "8765").strip()
    return int(raw) if raw.isdigit() and 1 <= int(raw) <= 65535 else 8765


def allowed_hosts() -> tuple[str, ...]:
    port = server_port()
    return (f"127.0.0.1:{port}", f"localhost:{port}")


def decode_audio_16k_mono(raw_bytes: bytes) -> np.ndarray:
    """Decode browser WebM/Opus, MP4/AAC, WAV, or OGG bytes in memory to 16 kHz mono float32."""
    if not raw_bytes:
        return np.zeros(0, dtype=np.float32)

    resampler = av.AudioResampler(format="flt", layout="mono", rate=16000)
    chunks: list[np.ndarray] = []

    with av.open(io.BytesIO(raw_bytes)) as container:
        audio_streams = [s for s in container.streams if s.type == "audio"]
        if not audio_streams:
            return np.zeros(0, dtype=np.float32)
        for frame in container.decode(audio_streams[0]):
            for resampled in resampler.resample(frame):
                arr = resampled.to_ndarray()
                chunks.append(np.asarray(arr, dtype=np.float32).reshape(-1))
        for resampled in resampler.resample(None):
            arr = resampled.to_ndarray()
            chunks.append(np.asarray(arr, dtype=np.float32).reshape(-1))

    if not chunks:
        return np.zeros(0, dtype=np.float32)
    return np.ascontiguousarray(np.concatenate(chunks), dtype=np.float32)


def _llama_supports_metal() -> bool:
    try:
        import llama_cpp

        fn = getattr(llama_cpp, "llama_supports_gpu_offload", None)
        return bool(callable(fn) and fn())
    except Exception:
        return False


def load_llm(model_path: Path, n_ctx: int):
    from llama_cpp import Llama

    threads = perf_cpu_count()
    gpu_override = os.environ.get("TRENLINK_GPU_LAYERS", "").strip()
    supports_gpu = IS_APPLE_SILICON and _llama_supports_metal()

    if gpu_override:
        gpu_layers = int(gpu_override)
    elif supports_gpu:
        gpu_layers = -1
    else:
        gpu_layers = 0

    kwargs = dict(
        model_path=str(model_path),
        n_ctx=n_ctx,
        n_threads=threads,
        verbose=False,
    )
    if gpu_layers != 0 and supports_gpu:
        kwargs["n_gpu_layers"] = gpu_layers
        kwargs["n_batch"] = 512
        kwargs["flash_attn"] = True
    elif IS_MACOS:
        kwargs["n_gpu_layers"] = 0

    try:
        model = Llama(**kwargs)
    except TypeError:
        kwargs.pop("flash_attn", None)
        model = Llama(**kwargs)

    metal_active = bool(supports_gpu and gpu_layers != 0)
    info = {
        "backend": "Apple Metal GPU (llama.cpp)" if metal_active else f"CPU ({threads} threads)",
        "metal_gpu": metal_active,
        "gpu_layers": gpu_layers if metal_active else 0,
        "threads": threads,
    }
    return model, info


class ASREngine:
    """Hardware-accelerated Whisper Small wrapper:
    1) pywhispercpp (Metal GPU on Apple Silicon when ggml-small*.bin is present)
    2) mlx-whisper (Apple MLX Metal GPU if installed)
    3) faster-whisper CPU int8 fallback (Linux/Fedora & macOS default when Metal weights absent)
    """

    def __init__(self, root: Path):
        self.root = Path(root)
        self.threads = perf_cpu_count()
        self.mode = os.environ.get("TRENLINK_ASR", "auto").strip().lower()
        self.backend_name = ""
        self.metal_gpu = False
        self._engine_kind = ""
        self._model = None
        self._mlx_module = None
        self._mlx_repo = ""
        self._init_backend()

    def _whispercpp_model_path(self) -> Path | None:
        for name in ("ggml-small-q8_0.bin", "ggml-small.bin"):
            candidate = self.root / "models" / name
            if candidate.exists():
                return candidate
        return None

    def _init_backend(self) -> None:
        want_metal = self.mode in {"auto", "metal", "whispercpp"}
        want_mlx = self.mode in {"auto", "mlx"}

        if IS_APPLE_SILICON and want_metal:
            ggml_path = self._whispercpp_model_path()
            if ggml_path is not None:
                try:
                    from pywhispercpp.model import Model as WhisperCppModel

                    self._model = WhisperCppModel(
                        str(ggml_path),
                        params_sampling_strategy=1,
                        n_threads=self.threads,
                        print_realtime=False,
                        print_progress=False,
                        redirect_whispercpp_logs_to=None,
                    )
                    self._engine_kind = "whispercpp"
                    self.metal_gpu = True
                    self.backend_name = f"whisper.cpp Metal GPU ({ggml_path.name})"
                    return
                except Exception:
                    self._model = None

        if IS_APPLE_SILICON and want_mlx:
            try:
                import mlx_whisper  # type: ignore

                local_mlx = self.root / "models" / "whisper-small-mlx"
                self._mlx_repo = str(local_mlx) if local_mlx.exists() else "mlx-community/whisper-small-mlx"
                self._mlx_module = mlx_whisper
                self._engine_kind = "mlx"
                self.metal_gpu = True
                self.backend_name = "mlx-whisper Apple Metal GPU"
                return
            except Exception:
                self._mlx_module = None

        from faster_whisper import WhisperModel

        self._model = WhisperModel(
            str(self.root / "models/small"),
            device="cpu",
            compute_type="int8",
            cpu_threads=self.threads,
        )
        self._engine_kind = "faster_whisper"
        self.metal_gpu = False
        self.backend_name = f"faster-whisper CPU int8 ({self.threads} threads)"

    @property
    def info(self) -> dict:
        return {
            "kind": self._engine_kind,
            "backend": self.backend_name,
            "metal_gpu": self.metal_gpu,
            "threads": self.threads,
        }

    def transcribe_bytes(self, raw_bytes: bytes, initial_prompt: str) -> str:
        if self._engine_kind == "whispercpp":
            audio = decode_audio_16k_mono(raw_bytes)
            if audio.size == 0:
                return ""
            segments = self._model.transcribe(
                audio,
                language="es",
                initial_prompt=initial_prompt,
                beam_search={"beam_size": 4, "patience": -1.0},
                no_context=True,
                print_realtime=False,
                print_progress=False,
            )
            return " ".join(seg.text.strip() for seg in segments if getattr(seg, "text", "").strip()).strip()

        if self._engine_kind == "mlx":
            audio = decode_audio_16k_mono(raw_bytes)
            if audio.size == 0:
                return ""
            result = self._mlx_module.transcribe(
                audio,
                path_or_hf_repo=self._mlx_repo,
                language="es",
                initial_prompt=initial_prompt,
                condition_on_previous_text=False,
            )
            try:
                import mlx.core as mx  # type: ignore

                mx.clear_cache()
            except Exception:
                pass
            return str(result.get("text", "")).strip()

        segments, _ = self._model.transcribe(
            io.BytesIO(raw_bytes),
            language="es",
            initial_prompt=initial_prompt,
            beam_size=4,
            vad_filter=True,
            condition_on_previous_text=False,
        )
        return " ".join(segment.text.strip() for segment in segments).strip()


def filter_probe_ports(ports) -> list[str]:
    devices: list[str] = []
    for port in ports:
        if getattr(port, "vid", None) != PICO_VID or getattr(port, "pid", None) != PICO_PID:
            continue
        dev = getattr(port, "device", "") or ""
        if not dev:
            continue
        if IS_MACOS and dev.startswith("/dev/tty."):
            # Skip /dev/tty.* call-in devices on macOS so serial open never stalls on DCD.
            continue
        devices.append(dev)
    if IS_MACOS:
        devices.sort(key=lambda d: (0 if d.startswith("/dev/cu.") else 1, d))
    return devices


def probe_ports() -> list[str]:
    return filter_probe_ports(list_ports.comports())


def acceleration_summary(asr_engine: ASREngine, llm_info: dict, translator_threads: int) -> dict:
    return {
        "os": sys.platform,
        "arch": platform.machine(),
        "apple_silicon": IS_APPLE_SILICON,
        "asr": asr_engine.info,
        "llm": llm_info,
        "translator": {
            "backend": f"ctranslate2 INT8 ({translator_threads} threads)",
            "threads": translator_threads,
        },
    }


def print_startup_banner(summary: dict, port: int) -> None:
    print(f"[TrenLink Megafonía] http://127.0.0.1:{port} ({summary['os']} {summary['arch']})")
    print(f"  ASR        : {summary['asr']['backend']}")
    print(f"  LLM        : {summary['llm']['backend']}")
    print(f"  Translator : {summary['translator']['backend']}")
