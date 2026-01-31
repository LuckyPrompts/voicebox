# lib/util.sh
set -euo pipefail

cleanup_all() {
  rm -f /tmp/in.wav /tmp/in16.wav \
    /tmp/out.txt /tmp/out.json /tmp/out_ja.txt \
    /tmp/resp.txt /tmp/tts.aiff /tmp/tts.wav /tmp/ffmpeg_rec.err
}

cleanup_cycle() {
  rm -f /tmp/in.wav /tmp/in16.wav /tmp/out.txt /tmp/out.json /tmp/out_ja.txt /tmp/resp.txt /tmp/ffmpeg_rec.err
}

need_cmd() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: missing command: $1"; exit 1; }; }

preflight_all() {
  need_cmd curl
  need_cmd ffmpeg
  need_cmd python3
  need_cmd say
  need_cmd afplay
  need_cmd awk
  need_cmd sed
  need_cmd tr

  if ! curl -s --max-time 1 "$OLLAMA_URL/api/tags" >/dev/null 2>&1; then
    echo "ERROR: Ollama not reachable at $OLLAMA_URL (run: ollama serve)"
    exit 1
  fi

  if ! ollama list 2>/dev/null | awk 'NR>1{print $1}' | grep -qx "${MODEL_EN:-}"; then
    echo "ERROR: Model '$MODEL_EN' not found (run: ollama pull $MODEL_EN)"
    exit 1
  fi
  if ! ollama list 2>/dev/null | awk 'NR>1{print $1}' | grep -qx "${MODEL_JA:-}"; then
    echo "ERROR: Model '$MODEL_JA' not found (run: ollama pull $MODEL_JA)"
    exit 1
  fi

  if [[ ! -x "$WHISPER_BIN" ]]; then
    echo "ERROR: Whisper binary not found at: $WHISPER_BIN (brew install whisper-cpp)"
    exit 1
  fi
  if [[ ! -f "$WHISPER_MODEL" ]]; then
    echo "ERROR: Whisper model not found at: $WHISPER_MODEL"
    echo "Tip: download a multilingual model (no .en), e.g.:"
    echo "  cd \"$(brew --prefix)/share/whisper-cpp/models\" && curl -LO https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin"
    exit 1
  fi
}

