#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -x ".venv/bin/python" ]; then
    echo "Falta megafonia/.venv. Ejecuta primero: ./install-macos.sh" >&2
    exit 1
fi

if [ ! -f "models/gemma.gguf" ] || [ ! -d "models/nllb" ]; then
    echo "Faltan modelos en megafonia/models/. Ejecuta: ./install-macos.sh" >&2
    exit 1
fi

ARCH="$(uname -m)"
if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
    exec arch -arm64 .venv/bin/python server.py "$@"
else
    exec .venv/bin/python server.py "$@"
fi
