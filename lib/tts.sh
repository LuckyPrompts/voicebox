# lib/tts.sh
set -euo pipefail

tts_speak_plain() {
  local text="$1"
  say -v "$VOICE" -r "$RATE" "$text"
}

tts_speak_with_pulse() {
  local text="$1"

  rm -f /tmp/tts.aiff /tmp/tts.wav

  say -v "$VOICE" -r "$RATE" -o /tmp/tts.aiff "$text" >/dev/null 2>&1 || return 1
  ffmpeg -hide_banner -loglevel error -i /tmp/tts.aiff -ac 1 -ar 16000 /tmp/tts.wav -y >/dev/null 2>&1 || return 1

  afplay /tmp/tts.aiff >/dev/null 2>&1 &
  local playpid=$!

  python3 - "$playpid" <<'PY'
import sys, os, time, math, wave, struct
playpid=int(sys.argv[1])
wav_path="/tmp/tts.wav"
label="Speaking"
width=18
dt=0.06
min_db=-45.0
max_db=-6.0

def alive(pid:int)->bool:
    try: os.kill(pid,0); return True
    except OSError: return False

def bar(db:float)->str:
    if db<min_db: db=min_db
    if db>max_db: db=max_db
    t=(db-min_db)/(max_db-min_db)
    fill=int(round(t*width))
    fill=max(0,min(width,fill))
    return "█"*fill+"░"*(width-fill)

w=wave.open(wav_path,"rb")
sr=w.getframerate()
ch=w.getnchannels()
sw=w.getsampwidth()
frames_per=max(1,int(sr*dt))
pos=0

sys.stdout.write("\033[?25l"); sys.stdout.flush()
try:
    while alive(playpid):
        if pos>=w.getnframes(): break
        w.setpos(pos)
        raw=w.readframes(frames_per)
        if not raw: break
        rms=0.0
        if sw==2:
            samples=struct.unpack("<"+"h"*(len(raw)//2),raw)
            if ch>1: samples=samples[::ch]
            acc=0.0
            for s in samples:
                x=s/32768.0
                acc+=x*x
            rms=math.sqrt(acc/max(1,len(samples)))
        db=20.0*math.log10(max(rms,1e-9))
        sys.stdout.write(f"\r\033[2K{label}  [{bar(db)}]")
        sys.stdout.flush()
        pos+=frames_per
        time.sleep(dt)
finally:
    sys.stdout.write("\r\033[2K\033[?25h"); sys.stdout.flush()
    try: w.close()
    except Exception: pass
PY

  wait "$playpid" >/dev/null 2>&1 || true
  rm -f /tmp/tts.aiff /tmp/tts.wav
}

