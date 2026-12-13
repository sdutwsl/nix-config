set -euo pipefail

DOUYIN_DIR="@DOUYIN_DIR@"
BOTTLES_APP="com.usebottles.bottles"
BOTTLES_ROOT="$HOME/.var/app/$BOTTLES_APP/data/bottles"
BOTTLES_CACHE="$HOME/.var/app/$BOTTLES_APP/cache"

DOUYIN_URL="${DOUYIN_URL:-https://lf-douyin-pc-web.douyinstatic.com/obj/douyin-pc-web/douyin-pc-client/7044145585217083655/releases/540056698/8.8.0/win32-ia32/douyin-v8.8.0-win32-ia32-douyin.exe}"

bottles_cli() {
  flatpak run --command=bottles-cli "$BOTTLES_APP" "$@"
}

ensure_bottles_flatpak() {
  if ! command -v flatpak >/dev/null 2>&1; then
    echo "[ERROR] flatpak not found. Enable services.flatpak.enable in NixOS first." >&2
    exit 1
  fi
  if ! flatpak info "$BOTTLES_APP" >/dev/null 2>&1; then
    echo "[INFO] Installing Flatpak $BOTTLES_APP..."
    flatpak install --user -y flathub "$BOTTLES_APP"
  fi
}

setup_douyin() {
  local bottle="Douyin"
  local prefix="$BOTTLES_ROOT/bottles/$bottle"

  if [ ! -f "$prefix/bottle.yml" ]; then
    echo "[INFO] Creating bottle: $bottle"
    bottles_cli new --bottle-name "$bottle" --environment application --arch win64 --runner sys-wine-11.0
  fi

  bottles_cli edit -b "$bottle" --runner sys-wine-11.0

  flatpak run --command=python3 "$BOTTLES_APP" - "$prefix/bottle.yml" << 'PY'
import sys, yaml
from pathlib import Path

p = Path(sys.argv[1])
data = yaml.safe_load(p.read_text(encoding="utf-8"))
data["Language"] = "zh_CN"
env = data.setdefault("Environment_Variables", {}) or {}
env["LANG"] = "zh_CN.UTF-8"
env["LC_ALL"] = "zh_CN.UTF-8"
env["LC_CTYPE"] = "zh_CN.UTF-8"
data["Environment_Variables"] = env
p.write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=True), encoding="utf-8")
PY

  # Install HarmonyOS Sans SC into the bottle and apply font substitutions for Chinese UI/tray.
  local font_file=""
  if command -v fc-match >/dev/null 2>&1; then
    font_file="$(fc-match -f '%{file}' 'HarmonyOS Sans SC' 2>/dev/null || true)"
  fi
  if [ -n "$font_file" ] && [ -f "$font_file" ]; then
    mkdir -p "$prefix/drive_c/windows/Fonts"
    cp -f "$font_file" "$prefix/drive_c/windows/Fonts/HarmonyOS_Sans_SC_Regular.ttf"
  fi
  local reg_dst="$BOTTLES_CACHE/douyin-cjk-fonts.reg"
  cp -f "$DOUYIN_DIR/cjk-fonts.reg" "$reg_dst"
  flatpak run --command=sh "$BOTTLES_APP" -c \
    'WINEPREFIX="$1" /app/bin/wine regedit /S "$2" >/dev/null 2>&1 || true' \
    -- "$prefix" "$reg_dst"
  rm -f "$reg_dst"

  local douyin_exe
  douyin_exe="$(find "$prefix/drive_c/Program Files (x86)/ByteDance/douyin" -maxdepth 3 -iname 'douyin.exe' 2>/dev/null | head -n 1 || true)"
  if [ -z "$douyin_exe" ]; then
    local installer="${DOUYIN_INSTALLER:-$BOTTLES_CACHE/douyin-setup.exe}"
    if [ ! -f "$installer" ]; then
      echo "[INFO] Downloading Douyin Windows installer..."
      mkdir -p "$BOTTLES_CACHE"
      curl -fL --retry 3 -o "$installer" "$DOUYIN_URL"
    fi
    echo "[INFO] Launching Douyin installer inside $bottle bottle..."
    bottles_cli run -b "$bottle" -e "$installer"
    rm -f "$BOTTLES_CACHE/douyin-setup.exe"
  else
    echo "[OK] Douyin already installed: $douyin_exe"
  fi
}

usage() {
  echo 'Usage: bottles-bootstrap [dmm | douyin | all]'
}

case "${1:-dmm}" in
  dmm|gakumas)
    exec "@GAKUMAS@" --setup
    ;;
  douyin|all)
    ensure_bottles_flatpak
    setup_douyin
    if [[ $1 == all ]]; then exec "@GAKUMAS@" --setup; fi
    ;;
  -h|--help|help) usage ;;
  *) usage >&2; exit 2 ;;
esac
