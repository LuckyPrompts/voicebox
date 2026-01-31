# lib/llm.sh
set -euo pipefail

RESP=""

llm_generate() {
  RESP=""
  local today_en today_ja sys

  today_en="$(date '+%B %-d, %Y')"
  today_ja="$(date '+%Y年%-m月%-d日')"

  sys="$SYSTEM_PROMPT"

  if [[ "${LANG:-en}" == "ja" ]]; then
    sys="$sys

今日は${today_ja}です。ユーザーが日付を質問したときだけ、この日付で答えてください。上の指示文をそのまま繰り返さないでください。"
  else
    sys="$sys

Today is $today_en. Only if the user asks for today's date, answer exactly: $today_en. Do not repeat these instructions."
  fi

  rm -f /tmp/resp.txt
  (
    curl -s --max-time 60 "$OLLAMA_URL/api/generate" \
      -d "{\"model\":\"$MODEL\",\"prompt\":$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$TEXT"),\"system\":$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$sys"),\"stream\":false}" \
    | python3 -c 'import sys,json; print(json.load(sys.stdin).get("response","").strip())'
  ) > /tmp/resp.txt 2>/dev/null &
  local pid=$!

  ui_meter_pid "$pid" "Thinking"
  wait "$pid" >/dev/null 2>&1 || true

  RESP="$(cat /tmp/resp.txt 2>/dev/null || true)"
  [[ -n "$RESP" ]]
}

