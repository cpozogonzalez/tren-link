#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Android/Sdk/platform-tools:$PATH"

if [ ! -x ".venv/bin/python" ] || [ ! -f "bin/scrcpy-server" ]; then
    ./install.sh
fi

exec .venv/bin/python server.py
