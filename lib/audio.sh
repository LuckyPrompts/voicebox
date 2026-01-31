# lib/audio.sh
set -euo pipefail

audio_record_push_to_talk() {
  printf "Press SPACE to START recording... "
  ui_wait_space_with_meter "Idle"
  echo

  # Flush any queued SPACE (prevents immediate stop)
  ui_flush_tty_buffer

  echo "Recording... speak now. Press SPACE to STOP."

  # Capture stderr so we can show real device errors if it fails
  ffmpeg -hide_banner \
    -f avfoundation -i ":${AUDIO_INDEX}" \
    -ac 1 -ar 16000 /tmp/in.wav -y 2>/tmp/ffmpeg_rec.err >/dev/null &
  local ffp="$!"

  # Debounce to prevent instant stop / too-short clips (helps Whisper a lot)
  sleep 1.5

  # If ffmpeg died, show why
  if ! kill -0 "$ffp" 2>/dev/null; then
    echo "Recording failed. ffmpeg said:"
    sed -n '1,160p' /tmp/ffmpeg_rec.err
    return 1
  fi

  ui_wait_space_with_meter "Listening"
  echo

  kill -INT "$ffp" >/dev/null 2>&1 || true
  wait "$ffp" >/dev/null 2>&1 || true

  [[ -s /tmp/in.wav ]]
}

audio_prepare_16k_mono() {
  ffmpeg -hide_banner -loglevel error \
    -i /tmp/in.wav -ac 1 -ar 16000 /tmp/in16.wav -y >/dev/null 2>&1 || true
  [[ -s /tmp/in16.wav ]]
}

