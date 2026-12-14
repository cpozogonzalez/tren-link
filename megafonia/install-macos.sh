#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

SKIP_MODELS=0
for arg in "$@"; do
    case "$arg" in
        --skip-models) SKIP_MODELS=1 ;;
    esac
done

ARCH="$(uname -m)"
if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
    RUN_PREFIX=(arch -arm64)
else
    RUN_PREFIX=()
fi

find_python312() {
    for candidate in \
        "${PYTHON_BIN:-}" \
        "/Library/Frameworks/Python.framework/Versions/3.12/bin/python3" \
        "/opt/homebrew/opt/python@3.12/bin/python3.12" \
        "/opt/homebrew/bin/python3.12" \
        "/usr/local/bin/python3.12" \
        "$(command -v python3.12 2>/dev/null || true)" \
        "$(command -v python3 2>/dev/null || true)"
    do
        [ -n "$candidate" ] && [ -x "$candidate" ] || continue
        if "${RUN_PREFIX[@]}" "$candidate" -c 'import sys; assert (3, 10) <= sys.version_info[:2] <= (3, 13)' 2>/dev/null; then
            echo "$candidate"
            return 0
        fi
    done
    return 1
}

PY_BIN="$(find_python312 || true)"
if [ -z "$PY_BIN" ]; then
    echo "Error: se necesita Python 3.10–3.13 arm64 en macOS." >&2
    exit 1
fi

echo "[macOS] Python seleccionado: $PY_BIN (${RUN_PREFIX[*]:-native})"

if command -v uv >/dev/null 2>&1; then
    "${RUN_PREFIX[@]}" uv venv --allow-existing --python "$PY_BIN" .venv
else
    "${RUN_PREFIX[@]}" "$PY_BIN" -m venv .venv
fi

VENV_PY=".venv/bin/python"
"${RUN_PREFIX[@]}" "$VENV_PY" -m pip install --upgrade pip setuptools wheel

# Install Python dependencies without llama-cpp-python first, then build llama-cpp-python with Metal GPU.
TMP_REQ="$(mktemp)"
grep -v '^llama-cpp-python' requirements.txt > "$TMP_REQ"
"${RUN_PREFIX[@]}" "$VENV_PY" -m pip install -r "$TMP_REQ"
rm -f "$TMP_REQ"

METAL_CMAKE_ARGS="-DGGML_METAL=on -DGGML_METAL_EMBED_LIBRARY=on -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_SYSTEM_PROCESSOR=arm64 -DCMAKE_POLICY_VERSION_MINIMUM=3.5"
echo "[macOS] Compilando llama-cpp-python con aceleración Apple Metal GPU..."
if ! CMAKE_ARGS="$METAL_CMAKE_ARGS" FORCE_CMAKE=1 \
    "${RUN_PREFIX[@]}" "$VENV_PY" -m pip install --no-binary llama-cpp-python --force-reinstall --no-cache-dir "llama-cpp-python==0.3.16"; then
    echo "[macOS] Reintentando con la última versión compatible de llama-cpp-python + Metal..."
    CMAKE_ARGS="$METAL_CMAKE_ARGS" FORCE_CMAKE=1 \
        "${RUN_PREFIX[@]}" "$VENV_PY" -m pip install --no-binary llama-cpp-python --force-reinstall --no-cache-dir llama-cpp-python
fi

if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
    echo "[macOS] Instalando pywhispercpp (Whisper.cpp Metal GPU arm64)..."
    "${RUN_PREFIX[@]}" "$VENV_PY" -m pip install pywhispercpp
fi

"${RUN_PREFIX[@]}" "$VENV_PY" -c '
import platform
import llama_cpp
print("[macOS] Arch:", platform.machine(), "| llama_supports_gpu_offload:", llama_cpp.llama_supports_gpu_offload())
assert llama_cpp.llama_supports_gpu_offload(), "Metal GPU offload is not enabled"
'

if [ "$SKIP_MODELS" -eq 1 ]; then
    echo "[macOS] Entorno listo (--skip-models activado). Ejecuta ./install-macos.sh sin --skip-models para descargar los modelos."
    exit 0
fi

mkdir -p models/small models/nllb
download() {
    if [ ! -f "$2" ]; then
        echo "[macOS] Descargando $2..."
        curl -fL --retry 3 "$1" -o "$2.part"
        mv "$2.part" "$2"
    fi
}

for file in config.json model.bin tokenizer.json vocabulary.txt; do
    download "https://huggingface.co/Systran/faster-whisper-small/resolve/main/$file" "models/small/$file"
done

download "https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/main/gemma-3-4b-it-Q4_K_M.gguf" "models/gemma.gguf"

# GGML quantized Whisper Small weights for pywhispercpp Metal GPU on Apple Silicon
if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
    download "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q8_0.bin" "models/ggml-small-q8_0.bin"
fi

for file in model.bin config.json shared_vocabulary.txt tokenizer.json; do
    download "https://huggingface.co/JustFrederik/nllb-200-distilled-600M-ct2-int8/resolve/main/$file" "models/nllb/$file"
done

if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c models.sha256
elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c models.sha256
fi

echo "[macOS] Instalación completada. Arranca el servidor con: ./start-macos.sh"
