set -euo pipefail

DOUYIN_DIR="@DOUYIN_DIR@"
DMM_DIR="@DMM_DIR@"
GAKUMAS_DIR="$DMM_DIR/gakumas"
BOTTLES_APP="com.usebottles.bottles"
BOTTLES_ROOT="$HOME/.var/app/$BOTTLES_APP/data/bottles"
BOTTLES_CACHE="$HOME/.var/app/$BOTTLES_APP/cache"
RUNNERS_DIR="$BOTTLES_ROOT/runners"

DWPROTON_TAG="dwproton-11.0-18"
DWPROTON_NAME="dwproton-11.0-18-x86_64"
DWPROTON_URL="https://github.com/dawn-winery/dwproton-mirror/releases/download/${DWPROTON_TAG}/${DWPROTON_NAME}.tar.xz"
DWPROTON_SHA512="0da303b774dcd1193419c548c02e3d6f45c2bb92a123768931465fe845fe89c61a373d775bd03f87b0b217800e747af31d314ad3bac74ced9017079bc9b72e9d"

DMM_SETUP_URL="https://dlapp-dmmgameplayer.games.dmm.com/DMMGamePlayer-Setup-5.5.27.exe"
DMM_SETUP_SHA256="e0bba9d77ac9a28200896625f50dd48b7ed1bb7135b259c3dc8d686af2b58691"
GAKUMAS_DRV_SHA256="64035e86735d0c01e0eb0862def6a48f012ec0a8e701874092ee1506ab65d273"

DOUYIN_URL="${DOUYIN_URL:-https://lf-douyin-pc-web.douyinstatic.com/obj/douyin-pc-web/douyin-pc-client/7044145585217083655/releases/540056698/8.8.0/win32-ia32/douyin-v8.8.0-win32-ia32-douyin.exe}"

bottles_cli() {
  flatpak run --command=bottles-cli "$BOTTLES_APP" "$@"
}

copy_crlf() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "$dst")"
  python3 - "$src" "$dst" << 'PY'
import sys
from pathlib import Path
src, dst = Path(sys.argv[1]), Path(sys.argv[2])
txt = src.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\n", "\r\n")
dst.write_bytes(txt.encode("utf-8"))
PY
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

ensure_dwproton() {
  if [ -x "$RUNNERS_DIR/$DWPROTON_NAME/files/bin/wine" ]; then
    echo "[OK] Runner already installed: $DWPROTON_NAME"
    return 0
  fi
  mkdir -p "$RUNNERS_DIR" "$BOTTLES_CACHE/dwproton"
  local tar_path="$BOTTLES_CACHE/dwproton/${DWPROTON_NAME}.tar.xz"
  echo "[INFO] Downloading $DWPROTON_NAME..."
  curl -fL --retry 3 -C - -o "$tar_path" "$DWPROTON_URL"
  printf '%s  %s\n' "$DWPROTON_SHA512" "$tar_path" | sha512sum -c -
  tar -xf "$tar_path" -C "$RUNNERS_DIR"
  rm -rf "$BOTTLES_CACHE/dwproton"
  echo "[OK] Installed runner: $RUNNERS_DIR/$DWPROTON_NAME"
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

setup_dmm() {
  local bottle="DMM"
  local prefix="$BOTTLES_ROOT/bottles/$bottle"
  local dmm_dir="$prefix/drive_c/Program Files/DMMGamePlayer"
  local tools_dir="$prefix/drive_c/GakumasTools"

  ensure_dwproton

  if [ ! -f "$prefix/bottle.yml" ]; then
    echo "[INFO] Creating bottle: $bottle"
    bottles_cli new --bottle-name "$bottle" --environment gaming --arch win64 --runner "$DWPROTON_NAME"
  fi

  bottles_cli edit -b "$bottle" --runner "$DWPROTON_NAME"
  bottles_cli edit -b "$bottle" --win win11

  # Extract official DMM GAME PLAYER 5.5.27 directly (bypasses NSIS PowerShell Get-CimInstance check).
  if [ ! -f "$dmm_dir/DMMGamePlayer.exe" ]; then
    local stage="$BOTTLES_CACHE/dmm-setup-bootstrap"
    mkdir -p "$stage/extracted" "$dmm_dir"
    echo "[INFO] Downloading DMMGamePlayer-Setup-5.5.27.exe..."
    curl -fL --retry 3 -o "$stage/DMMGamePlayer-Setup-5.5.27.exe" "$DMM_SETUP_URL"
    printf '%s  %s\n' "$DMM_SETUP_SHA256" "$stage/DMMGamePlayer-Setup-5.5.27.exe" | sha256sum -c -
    flatpak run --command=7z "$BOTTLES_APP" x -y -tnsis "$stage/DMMGamePlayer-Setup-5.5.27.exe" "-o$stage/extracted" '$PLUGINSDIR/app-64.7z'
    flatpak run --command=7z "$BOTTLES_APP" x -y "$stage/extracted/\$PLUGINSDIR/app-64.7z" "-o$dmm_dir"
    rm -rf "$stage"
    echo "[OK] Extracted DMMGamePlayer.exe into $dmm_dir"
  else
    echo "[OK] DMMGamePlayer.exe already installed."
  fi

  # Copy real files into bottle (Flatpak cannot follow symlinks into /nix/store).
  mkdir -p "$tools_dir"
  copy_crlf "$DMM_DIR/launch_dmm.bat" "$dmm_dir/launch_dmm.bat"
  copy_crlf "$GAKUMAS_DIR/Gakumas.bat" "$tools_dir/Gakumas.bat"
  copy_crlf "$GAKUMAS_DIR/Gakumas.cmd" "$tools_dir/Gakumas.cmd"
  copy_crlf "$GAKUMAS_DIR/GakumasDirectLauncher.cmd" "$tools_dir/GakumasDirectLauncher.cmd"
  cp -f "$GAKUMAS_DIR/gakumas_resize_helper.py" "$tools_dir/gakumas_resize_helper.py"
  cp -f "$GAKUMAS_DIR/start_resize_helper.sh" "$tools_dir/start_resize_helper.sh"
  chmod +x "$tools_dir/gakumas_resize_helper.py" "$tools_dir/start_resize_helper.sh"

  # Register programs if missing, then configure env, overrides, and pre_script.
  if ! bottles_cli programs -b "$bottle" 2>/dev/null | grep -qx -- "- DMMGamePlayer"; then
    bottles_cli add -b "$bottle" -n "DMMGamePlayer" -p "$dmm_dir/launch_dmm.bat"
  fi
  if ! bottles_cli programs -b "$bottle" 2>/dev/null | grep -qx -- "- Gakumas"; then
    bottles_cli add -b "$bottle" -n "Gakumas" -p "$tools_dir/Gakumas.bat"
  fi

  local win_icu_path="Z:$(printf '%s' "$RUNNERS_DIR/$DWPROTON_NAME/files/lib/wine/icu/x86_64-windows" | tr '/' '\\')"
  flatpak run --command=python3 "$BOTTLES_APP" - "$prefix/bottle.yml" "$DWPROTON_NAME" "$win_icu_path" "$dmm_dir" "$tools_dir" << 'PY'
import sys, yaml
from pathlib import Path

yml_path, runner_name, win_icu_path, dmm_dir, tools_dir = sys.argv[1:6]
p = Path(yml_path)
data = yaml.safe_load(p.read_text(encoding="utf-8"))
data["Runner"] = runner_name
data["Windows"] = "win11"

env = data.setdefault("Environment_Variables", {}) or {}
env["WINE_SERVICES_SESSION0"] = "1"
env["WINEPATH"] = win_icu_path
data["Environment_Variables"] = env

overrides = data.setdefault("DLL_Overrides", {}) or {}
overrides["icu"] = "b"
data["DLL_Overrides"] = overrides

for prog in (data.get("External_Programs") or {}).values():
    if prog.get("name") == "DMMGamePlayer":
        prog["executable"] = "launch_dmm.bat"
        prog["folder"] = dmm_dir
        prog["path"] = f"{dmm_dir}/launch_dmm.bat"
        prog["arguments"] = ""
    elif prog.get("name") == "Gakumas":
        prog["executable"] = "Gakumas.bat"
        prog["folder"] = tools_dir
        prog["path"] = f"{tools_dir}/Gakumas.bat"
        prog["arguments"] = ""
        prog["pre_script"] = f"{tools_dir}/start_resize_helper.sh"

p.write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=True), encoding="utf-8")
PY

  bottles_cli standalone -b "$bottle"
  echo "[OK] DMM bottle ready. Next: open DMMGamePlayer -> login -> install gakumas -> click launch once -> run: bottles-bootstrap extract-gakumas-driver"
}

extract_gakumas_driver() {
  local bottle="DMM"
  local prefix="$BOTTLES_ROOT/bottles/$bottle"
  local sys32="$prefix/drive_c/windows/system32"
  local tools_dir="$prefix/drive_c/GakumasTools"
  local gakumas_exe
  gakumas_exe="$(find "$prefix/drive_c" -maxdepth 5 -iname 'gakumas.exe' 2>/dev/null | head -n 1 || true)"

  if [ -z "$gakumas_exe" ]; then
    echo "[ERROR] gakumas.exe not found under $prefix/drive_c. Install it in DMMGamePlayer first." >&2
    exit 1
  fi

  mkdir -p "$tools_dir"
  python3 - "$sys32" "$tools_dir" "$GAKUMAS_DRV_SHA256" << 'PY' &
import hashlib, sys, time
from pathlib import Path

sys32, tools, expected = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
deadline = time.time() + 20.0
while time.time() < deadline:
    for p in sys32.glob("usrdrv*.sys"):
        try:
            data = p.read_bytes()
            if len(data) >= 16384 and data[:2] == b"MZ":
                dst = tools / p.name
                dst.write_bytes(data)
                h = hashlib.sha256(data).hexdigest()
                print(f"[OK] Captured {p.name} ({len(data)} bytes) sha256={h}", flush=True)
                if h != expected:
                    print(f"[WARN] SHA-256 differs from pinned {expected}", flush=True)
                raise SystemExit(0)
        except Exception:
            pass
    time.sleep(0.005)
print("[ERROR] Timed out waiting for usrdrv*.sys", flush=True)
raise SystemExit(1)
PY
  local watcher_pid=$!

  timeout 18 flatpak run --command=bottles-cli "$BOTTLES_APP" run -b "$bottle" -e "$gakumas_exe" >/dev/null 2>&1 || true
  wait "$watcher_pid"
}

usage() {
  cat << 'EOF'
Usage: bottles-bootstrap [COMMAND]

Commands:
  all                     Initialize both Douyin and DMM bottles (default)
  douyin                  Initialize Douyin bottle (sys-wine-11.0 + CJK fonts + installer)
  dmm                     Initialize DMM bottle (DW-Proton 11.0-18 + DMMGamePlayer + GakumasTools)
  extract-gakumas-driver  Capture usrdrv017764.sys after installing gakumas in DMMGamePlayer
  -h, --help, help        Show this help message

Environment:
  DOUYIN_URL              Override Douyin Windows installer download URL
  DOUYIN_INSTALLER        Use a local Douyin installer .exe instead of downloading
EOF
}

cmd="${1:-all}"
case "$cmd" in
  -h|--help|help)
    usage
    exit 0
    ;;
  all|douyin|dmm|extract-gakumas-driver)
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

ensure_bottles_flatpak

case "$cmd" in
  all)
    setup_douyin
    setup_dmm
    ;;
  douyin)
    setup_douyin
    ;;
  dmm)
    setup_dmm
    ;;
  extract-gakumas-driver)
    extract_gakumas_driver
    ;;
esac
