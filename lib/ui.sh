# lib/ui.sh
set -euo pipefail

ui_hide_cursor(){ printf "\033[?25l"; }
ui_show_cursor(){ printf "\033[?25h"; }
ui_line_clear(){ printf "\r\033[2K"; }

ui_meter_pid() {
  local pid="$1"
  local label="${2:-Working}"
  local width=18
  local i=0
  local levels=(0 2 4 6 8 10 12 14 16 18 16 14 12 10 8 6 4 2)

  ui_hide_cursor
  while kill -0 "$pid" 2>/dev/null; do
    local fill="${levels[$i]}"
    local empty=$((width - fill))
    local bar="" k
    for ((k=0; k<fill; k++));  do bar="${bar}█"; done
    for ((k=0; k<empty; k++)); do bar="${bar}░"; done
    printf "\r%s  [%s]" "$label" "$bar"
    i=$(( (i + 1) % ${#levels[@]} ))
    sleep 0.08
  done
  ui_line_clear
  ui_show_cursor
}

ui_wait_space_with_meter() {
  local label="${1:-Idle}"
  python3 - "$label" <<'PY'
import sys, select, termios, tty, os
label = sys.argv[1]
width = 18
levels = [0,2,4,6,8,10,12,14,16,18,16,14,12,10,8,6,4,2]
i = 0
tty_path = "/dev/tty"
try:
    t = open(tty_path, "rb", buffering=0)
except Exception:
    sys.stdout.write(f"{label}  [{'█'*width}]\n")
    sys.stdout.flush()
    sys.exit(0)
fd = t.fileno()
old = termios.tcgetattr(fd)
try:
    tty.setcbreak(fd)
    sys.stdout.write("\033[?25l")
    sys.stdout.flush()
    while True:
        fill = levels[i]
        empty = width - fill
        bar = ("█"*fill) + ("░"*empty)
        sys.stdout.write(f"\r\033[2K{label}  [{bar}]")
        sys.stdout.flush()
        i = (i + 1) % len(levels)
        r, _, _ = select.select([fd], [], [], 0.08)
        if r:
            ch = os.read(fd, 1)
            if ch == b" ":
                sys.stdout.write("\r\033[2K\033[?25h")
                sys.stdout.flush()
                break
finally:
    termios.tcsetattr(fd, termios.TCSADRAIN, old)
    try: t.close()
    except Exception: pass
    sys.stdout.write("\033[?25h")
    sys.stdout.flush()
PY
}

ui_flush_tty_buffer() {
  python3 - <<'PY'
import os, select, termios, tty
fd = os.open("/dev/tty", os.O_RDONLY)
old = termios.tcgetattr(fd)
try:
    tty.setcbreak(fd)
    while True:
        r, _, _ = select.select([fd], [], [], 0)
        if not r: break
        os.read(fd, 4096)
finally:
    termios.tcsetattr(fd, termios.TCSADRAIN, old)
    os.close(fd)
PY
}

