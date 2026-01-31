#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/config.env" 2>/dev/null || true

# Args:
#   -ja / --ja   force Japanese
#   -en / --en   force English
#   -auto        auto (default)
#   -d / --debug enable debug
FORCE_LANG="${FORCE_LANG:-}"
DEBUG="${DEBUG:-0}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -ja|--ja) FORCE_LANG="ja"; shift ;;
    -en|--en) FORCE_LANG="en"; shift ;;
    -auto|--auto) FORCE_LANG=""; shift ;;
    -d|--debug) DEBUG=1; shift ;;
    -h|--help)
      echo "Usage: ./voicebox.sh [-ja|--ja] [-en|--en] [-auto|--auto] [-d|--debug]"
      exit 0
      ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done

export FORCE_LANG DEBUG

# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/util.sh"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/ui.sh"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/audio.sh"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/stt.sh"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/llm.sh"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/tts.sh"

trap 'cleanup_all; ui_show_cursor' EXIT INT TERM

preflight_all

while true; do
  cleanup_cycle

  audio_record_push_to_talk || { echo "No audio captured."; continue; }
  audio_prepare_16k_mono || { echo "Audio conversion failed."; continue; }

  stt_transcribe || { echo "No transcript produced."; continue; }
  stt_postprocess || { echo "No speech detected."; continue; }

  route_language

  if [[ "${DEBUG:-0}" == "1" ]]; then
    echo "DBG: force='${FORCE_LANG:-}' stt_lang='${STT_LANG:-}' wake='${WAKE_LANG:-}' final='${LANG:-}' model='${MODEL:-}' voice='${VOICE:-}'"
  fi

  echo "You: $TEXT"

  llm_generate || { echo "No LLM response."; continue; }
  echo "AI: $RESP"

  tts_speak_with_pulse "$RESP" || tts_speak_plain "$RESP"
  echo "----"
done

