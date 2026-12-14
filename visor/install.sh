#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Include common Homebrew and Android SDK paths (macOS & Linux)
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Android/Sdk/platform-tools:$PATH"

OS="$(uname -s)"
SCRCPY_VERSION="${SCRCPY_VERSION:-5.1}"
SCRCPY_SERVER="bin/scrcpy-server-v${SCRCPY_VERSION}"

if ! command -v uv >/dev/null 2>&1; then
    echo "Error: falta 'uv'." >&2
    if [ "$OS" = "Darwin" ]; then
        echo "Instálalo en macOS con: brew install uv" >&2
    else
        echo "Instálalo con: curl -LsSf https://astral.sh/uv/install.sh | sh" >&2
    fi
    exit 1
fi

uv venv --allow-existing --python 3.12
uv pip install -r requirements.txt

mkdir -p bin
if [ ! -f "$SCRCPY_SERVER" ]; then
    echo "Descargando scrcpy-server v${SCRCPY_VERSION}..."
    curl -fL --retry 3 \
        "https://github.com/Genymobile/scrcpy/releases/download/v${SCRCPY_VERSION}/scrcpy-server-v${SCRCPY_VERSION}" \
        -o "${SCRCPY_SERVER}.part"
    mv "${SCRCPY_SERVER}.part" "$SCRCPY_SERVER"
fi
ln -sf "scrcpy-server-v${SCRCPY_VERSION}" bin/scrcpy-server
echo "$SCRCPY_VERSION" > bin/scrcpy-version.txt

if ! command -v adb >/dev/null 2>&1; then
    echo "Aviso: no se encontró 'adb'."
    if [ "$OS" = "Darwin" ]; then
        echo "  Instálalo en macOS con: brew install android-platform-tools"
    else
        echo "  Instálalo con: sudo dnf install android-tools  (o sudo apt install adb)"
    fi
fi

if ! command -v uxplay >/dev/null 2>&1; then
    echo "Aviso (opcional iOS AirPlay): no se encontró 'uxplay'."
    if [ "$OS" = "Darwin" ]; then
        echo "  Instálalo en macOS con: brew install uxplay"
    else
        echo "  Instálalo con: sudo dnf install uxplay  (o sudo apt install uxplay)"
    fi
fi

echo "Listo. Arranca con: ./start.sh  (o .venv/bin/python server.py)"
