#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
uv venv --allow-existing --python 3.12
uv pip install -r requirements.txt
mkdir -p models/whisper
download() {
    if [ ! -f "$2" ]; then
        curl -fL --retry 3 "$1" -o "$2.part"
        mv "$2.part" "$2"
    fi
}
for file in config.json model.bin tokenizer.json vocabulary.txt; do
    download "https://huggingface.co/Systran/faster-whisper-base/resolve/main/$file" "models/whisper/$file"
done
download https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf models/qwen.gguf
sha256sum -c models.sha256
