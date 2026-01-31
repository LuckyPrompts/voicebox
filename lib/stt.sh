# lib/stt.sh
set -euo pipefail

WHISPER_SUPPORTS_JSON=0
if "$WHISPER_BIN" -h 2>&1 | grep -qE '(^|[[:space:]])-oj([[:space:]]|$)'; then
  WHISPER_SUPPORTS_JSON=1
fi

STT_LANG=""
TEXT=""
RAW_TEXT=""
WAKE_LANG=""
LANG=""

stt_transcribe() {
  STT_LANG=""
  RAW_TEXT=""
  rm -f /tmp/out.json /tmp/out.txt /tmp/out_ja.txt

  if [[ "$WHISPER_SUPPORTS_JSON" -eq 1 ]]; then
    "$WHISPER_BIN" -m "$WHISPER_MODEL" -f /tmp/in16.wav -oj -of /tmp/out >/dev/null 2>&1 || true
    if [[ -s /tmp/out.json ]]; then
      STT_LANG="$(python3 - <<'PY'
import json
try:
    j=json.load(open("/tmp/out.json","r",encoding="utf-8"))
    print((j.get("language") or "").strip())
except Exception:
    print("")
PY
)"
      RAW_TEXT="$(python3 - <<'PY'
import json
try:
    j=json.load(open("/tmp/out.json","r",encoding="utf-8"))
    segs=j.get("segments") or j.get("transcription") or []
    if isinstance(segs,list) and segs and isinstance(segs[0],dict):
        out=" ".join(s.get("text","") for s in segs)
    else:
        out=j.get("text","")
    print(out)
except Exception:
    print("")
PY
)"
      return 0
    fi
  fi

  "$WHISPER_BIN" -m "$WHISPER_MODEL" -f /tmp/in16.wav -otxt -of /tmp/out >/dev/null 2>&1 || true
  [[ -s /tmp/out.txt ]] || return 1
  RAW_TEXT="$(cat /tmp/out.txt)"
  STT_LANG=""
  return 0
}

stt_postprocess() {
  TEXT="$(printf "%s" "$RAW_TEXT" | tr '\n' ' ' | sed 's/  */ /g' | sed 's/^ *//; s/ *$//')"

  if [[ "${DEBUG:-0}" == "1" ]]; then
    echo "DBG(STT): stt_lang='${STT_LANG:-}' raw='${RAW_TEXT:-}'"
    echo "DBG(TEXT): text='${TEXT:-}'"
  fi

  [[ -n "${TEXT:-}" && "${TEXT:-}" != "[BLANK_AUDIO]" ]] || return 1
  return 0
}

looks_japanese_text() {
  python3 - "$1" <<'PY'
import sys,re
t=sys.argv[1]
pat=r'[\u3040-\u309F\u30A0-\u30FF\u4E00-\u9FFF\u30FC\u3000-\u303F]'
print("1" if re.search(pat,t) else "0")
PY
}

mostly_ascii_text() {
  # returns 1 if >=85% of non-space chars are ASCII
  python3 - "$1" <<'PY'
import sys
t=sys.argv[1]
t="".join(ch for ch in t if not ch.isspace())
if not t:
    print("0"); raise SystemExit
ascii_count=sum(1 for ch in t if ord(ch) < 128)
ratio=ascii_count/len(t)
print("1" if ratio >= 0.85 else "0")
PY
}

detect_lang_from_wake() {
  local text="$1"
  local lower
  lower="$(echo "$text" | tr 'A-Z' 'a-z')"

  python3 - "$text" "$lower" "${WAKE_JA:-}" "${WAKE_EN:-}" <<'PY'
import sys
text=sys.argv[1]
lower=sys.argv[2]
wake_ja=sys.argv[3]
wake_en=sys.argv[4]

def starts_with_any(s, pat):
    if not pat: return False
    for w in pat.split("|"):
        w=w.strip()
        if not w: continue
        if s.startswith(w): return True
    return False

if starts_with_any(text, wake_ja):
    print("ja"); sys.exit(0)

if starts_with_any(lower, wake_en):
    print("en"); sys.exit(0)

print("")
PY
}

strip_wake_word() {
  local text="$1"
  python3 - "$text" "${WAKE_JA:-}" "${WAKE_EN:-}" <<'PY'
import sys
t=sys.argv[1]
wake_ja=sys.argv[2]
wake_en=sys.argv[3]

def strip_prefix(s, w):
    if s.startswith(w):
        out = s[len(w):]
        return out.lstrip(" ,　")
    return None

if wake_ja:
    for w in wake_ja.split("|"):
        w=w.strip()
        if not w: continue
        out = strip_prefix(t, w)
        if out is not None:
            print(out); sys.exit(0)

low = t.lower()
if wake_en:
    for w in wake_en.split("|"):
        w=w.strip().lower()
        if not w: continue
        if low.startswith(w):
            out = t[len(w):]
            print(out.lstrip(" ,　")); sys.exit(0)

print(t)
PY
}

second_pass_force_ja_if_needed() {
  local lang="${1:-}"
  local text="${2:-}"

  if [[ "$(looks_japanese_text "$text")" == "1" ]]; then
    echo "$lang|$text"
    return 0
  fi

  if [[ -z "$lang" || "$lang" == "en" ]]; then
    "$WHISPER_BIN" -m "$WHISPER_MODEL" -l ja -f /tmp/in16.wav -otxt -of /tmp/out_ja >/dev/null 2>&1 || true
    if [[ -s /tmp/out_ja.txt ]]; then
      local ja_text
      ja_text="$(tr '\n' ' ' < /tmp/out_ja.txt | sed 's/  */ /g' | sed 's/^ *//; s/ *$//')"
      if [[ "$(looks_japanese_text "$ja_text")" == "1" ]]; then
        echo "ja|$ja_text"
        return 0
      fi
    fi
  fi

  echo "$lang|$text"
}

route_language() {
  WAKE_LANG=""
  LANG=""

  # Force at launch: skip auto detection entirely
  if [[ -n "${FORCE_LANG:-}" ]]; then
    LANG="$FORCE_LANG"
  else
    WAKE_LANG="$(detect_lang_from_wake "$TEXT")"
    if [[ -n "$WAKE_LANG" ]]; then
      LANG="$WAKE_LANG"
      TEXT="$(strip_wake_word "$TEXT")"
      TEXT="$(printf "%s" "$TEXT" | sed 's/^ *//; s/ *$//')"
    fi

    if [[ -z "$LANG" && "$(looks_japanese_text "$TEXT")" == "1" ]]; then
      LANG="ja"
    fi

    if [[ -z "$LANG" && -n "${STT_LANG:-}" ]]; then
      LANG="$STT_LANG"
    fi

    [[ -n "$LANG" ]] || LANG="en"
  fi

  if [[ "$LANG" == "ja" ]]; then
    MODEL="$MODEL_JA"
    VOICE="$VOICE_JA"
    SYSTEM_PROMPT="$SYSTEM_PROMPT_JA"
  else
    MODEL="$MODEL_EN"
    VOICE="$VOICE_EN"
    SYSTEM_PROMPT="$SYSTEM_PROMPT_EN"
  fi
}

