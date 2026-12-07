set -euo pipefail

BOTTLE_NAME="${DMM_BOTTLE:-DMM}"
RUNNER_NAME="${DMM_RUNNER:-dwproton-11.0-18-x86_64}"
BOTTLE_PREFIX="$HOME/.var/app/com.usebottles.bottles/data/bottles/bottles/$BOTTLE_NAME"
RUNNER_DIR="$HOME/.var/app/com.usebottles.bottles/data/bottles/runners/$RUNNER_NAME"
WINE_BIN="$RUNNER_DIR/files/bin/wine"
APP_DIR="$BOTTLE_PREFIX/drive_c/Program Files/DMMGamePlayer"
WIN_USER="${USER:-$(id -un)}"
LOG_DIR="$BOTTLE_PREFIX/drive_c/users/$WIN_USER/AppData/Roaming/dmmgameplayer5"
LOG_FILE="$LOG_DIR/uri_bridge.log"
URI="${1:-}"

mkdir -p "$LOG_DIR"

find_dmm_pid() {
  python3 - "$BOTTLE_PREFIX" << 'PY'
import sys
from pathlib import Path

prefix = sys.argv[1]
target_env = f"WINEPREFIX={prefix}".encode()

dmm_pids = []
server_pids = []
for p in Path("/proc").iterdir():
    if not p.name.isdigit():
        continue
    try:
        cmd = p.joinpath("cmdline").read_bytes().replace(b"\0", b" ").decode(errors="ignore")
        env = p.joinpath("environ").read_bytes()
        if target_env not in env:
            continue
        if "dmmgameplayer.exe" in cmd.lower() and "--type=" not in cmd and "dmmgameplayer://" not in cmd:
            dmm_pids.append(int(p.name))
        elif "wineserver" in cmd:
            server_pids.append(int(p.name))
    except Exception:
        pass

for pid in dmm_pids + server_pids:
    print(pid)
    sys.exit(0)
PY
}

TARGET_PID="$(find_dmm_pid || true)"

if [ -n "$TARGET_PID" ] && [ -x "$WINE_BIN" ] && [ -f "$BOTTLE_PREFIX/standalone" ]; then
  exec flatpak enter "$TARGET_PID" /usr/bin/env \
    -u WINESERVERSOCKET -u WINELOADERNOEXEC -u WINEPRELOADRESERVE \
    HOME="$HOME" \
    DISPLAY="${DISPLAY:-:0}" \
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}" \
    XAUTHORITY="/run/flatpak/Xauthority" \
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
    XMODIFIERS="${XMODIFIERS:-@im=fcitx}" \
    /usr/bin/bash -c '
      prefix="$1"
      wine_bin="$2"
      app_dir="$3"
      log_file="$4"
      uri="$5"
      set --
      source "$prefix/standalone" || exit 10
      export WINEPREFIX="$prefix"
      export WINEDEBUG=-all
      cd "$app_dir"
      if [ -n "$uri" ]; then
        exec "$wine_bin" "C:\\Program Files\\DMMGamePlayer\\DMMGamePlayer.exe" "$uri" </dev/null >> "$log_file" 2>&1
      else
        exec "$wine_bin" "C:\\Program Files\\DMMGamePlayer\\DMMGamePlayer.exe" </dev/null >> "$log_file" 2>&1
      fi
    ' dmm-uri-bridge "$BOTTLE_PREFIX" "$WINE_BIN" "$APP_DIR" "$LOG_FILE" "$URI"
fi

if [ -n "$URI" ] && [ -x "$WINE_BIN" ] && [ -f "$BOTTLE_PREFIX/standalone" ]; then
  exec flatpak run --command=bash com.usebottles.bottles -c '
    prefix="$1"
    wine_bin="$2"
    app_dir="$3"
    log_file="$4"
    uri="$5"
    set --
    source "$prefix/standalone" || exit 10
    export WINEPREFIX="$prefix"
    export WINEDEBUG=fixme-all
    cd "$app_dir"
    exec "$wine_bin" "C:\\Program Files\\DMMGamePlayer\\DMMGamePlayer.exe" "$uri" </dev/null >> "$log_file" 2>&1
  ' dmm-uri-bridge "$BOTTLE_PREFIX" "$WINE_BIN" "$APP_DIR" "$LOG_FILE" "$URI"
else
  exec flatpak run --command=bottles-cli com.usebottles.bottles run -b "$BOTTLE_NAME" -p "DMMGamePlayer"
fi
