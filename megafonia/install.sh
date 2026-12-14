#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" = "Darwin" ]; then
    exec ./install-macos.sh "$@"
fi
uv venv --allow-existing --python 3.12
uv pip install -r requirements.txt
mkdir -p models/small
download() {
    if [ ! -f "$2" ]; then
        curl -fL --retry 3 "$1" -o "$2.part"
        mv "$2.part" "$2"
    fi
}
for file in config.json model.bin tokenizer.json vocabulary.txt; do
    download "https://huggingface.co/Systran/faster-whisper-small/resolve/main/$file" "models/small/$file"
done
download https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/main/gemma-3-4b-it-Q4_K_M.gguf models/gemma.gguf
mkdir -p models/nllb
for file in model.bin config.json shared_vocabulary.txt tokenizer.json; do
    download "https://huggingface.co/JustFrederik/nllb-200-distilled-600M-ct2-int8/resolve/main/$file" "models/nllb/$file"
done
sha256sum -c models.sha256
