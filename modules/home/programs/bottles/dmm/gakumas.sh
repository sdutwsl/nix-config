set -euo pipefail
data="${XDG_DATA_HOME:-$HOME/.local/share}"
tools="$data/gakumas-bottles"
root="$data/bottles/umu"
dmm="/sdcard/c/Program Files/DMMGamePlayer/DMMGamePlayer.exe"
game="/sdcard/c/Users/wsl/gakumas/gakumas.exe"
runner="$tools/dwproton"
support="$GAKUMAS_SUPPORT"
name=Gakumas
usage() { echo 'Usage: gakumas [--setup]'; }
if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:-}" in
  ""|--setup|dmmgameplayer://*) ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
for path in "$dmm" "$game" "$runner/proton"; do
  if [[ ! -f "$path" ]]; then
    printf '找不到 %s，请检查 Windows 挂载和 dwproton。\n' "$path" >&2
    exit 1
  fi
done

profile=$(grep -Fxl "name: $name" "$root"/games/*/game.yml 2>/dev/null || true)
if [[ -z "$profile" ]]; then
  bottles-cli umu add --name "$name" --game-id umu-gakumas \
    --proton "$runner" --executable "$dmm"
  profile=$(grep -Fxl "name: $name" "$root"/games/*/game.yml)
fi
id=$(basename "$(dirname "$profile")")
prefix="$root/prefixes/$id"
player="$prefix/drive_c/users/steamuser/AppData/Roaming/dmmgameplayer5"

# A single UMU prefix owns DMM, the browser callback and the game.
run_umu() {
  WINEPREFIX="$prefix" GAMEID=umu-gakumas STORE=none PROTONPATH="$runner" \
    STEAM_COMPAT_INSTALL_PATH="${dmm%/*}" umu-run "$@"
}

if [[ ${1:-} == --setup || ! -s "$player/dmmgame.cnf" ]]; then
  status=$(bottles-cli --json umu status --game "$id")
  if grep -Eq '"running": *true' <<< "$status"; then
    echo '请先退出 DMM GAME PLAYER。' >&2
    exit 1
  fi
  regfile=$(mktemp "$tools/settings-XXXXXX.reg")
  trap 'rm -f "$regfile"' EXIT
  sed 's/$/\r/' "$support/settings.reg" > "$regfile"
  UMU_RUNTIME_UPDATE=0 run_umu 'C:\windows\system32\reg.exe' import "Z:${regfile//\//\\}"
  rm -f "$regfile"
  trap - EXIT
  python3 "$support/setup.py" "$profile" "$runner"
  if [[ ! -s "$tools/gakumas.png" ]]; then
    icon=$(mktemp)
    trap 'rm -f "$icon"' EXIT
    wrestool -x -t14 -n103 "$game" > "$icon" &&
      icotool -x -w 256 -o "$tools/gakumas.png" "$icon" || true
    rm -f "$icon"
    trap - EXIT
  fi
  if [[ ${1:-} == --setup ]]; then exit 0; fi
fi

cd "${dmm%/*}"
if [[ -n ${1:-} ]]; then
  # Bottles rejects a second run while DMM is open. UMU routes the URI
  # through the launch service of the existing prefix.
  export UMU_CONTAINER_NSENTER=1 WINE_SERVICES_SESSION0=1 WINEDLLOVERRIDES=icu=b
  export WINEPATH='C:\DmmIcu'
  run_umu "$dmm" "$1"
else
  LD_LIBRARY_PATH="$GAKUMAS_X11${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    python3 "$support/gakumas/gakumas_resize_helper.py" </dev/null >/dev/null 2>&1 &
  exec bottles-cli umu run --game "$id"
fi
