#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

SCRCPY_VERSION="${SCRCPY_VERSION:-5.1}"
SCRCPY_SERVER="bin/scrcpy-server-v${SCRCPY_VERSION}"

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

echo "Listo. Arranca con: .venv/bin/python server.py"
