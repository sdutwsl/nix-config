set -euo pipefail
data="${XDG_DATA_HOME:-$HOME/.local/share}"
tools="$data/yuanshen-bottles"
cli="$tools/bottles/bin/bottles-cli"
root="/sdcard/c/Program Files/miHoYo Launcher"
launcher="$root/launcher.exe"
game="$root/games/Genshin Impact Game/YuanShen.exe"
# Keep the existing UMU profile and its Wine prefix.
name=YuanShen-dw

usage() { echo "Usage: genshin [--direct | --setup]"; }
if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:-}" in
  ""|--setup) exe="$launcher" ;;
  --direct) exe="$game" ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
if [[ ! -f "$exe" ]]; then
  printf '找不到 %s，请检查 /sdcard/c 挂载及安装路径。\n' "$exe" >&2
  exit 1
fi

profile=$(grep -Flx "name: $name" "$data"/bottles/umu/games/*/game.yml 2>/dev/null || true)
if [[ -z "$profile" ]]; then
  "$cli" umu add --name "$name" --game-id umu-genshin \
    --proton "$tools/dwproton" --executable "$exe"
elif [[ "$exe" == "$launcher" ]] && ! grep -Fqx "executable: $launcher" "$profile"; then
  "$cli" umu set-executable --game "$name" --executable "$launcher"
fi

if [[ ${1:-} == --setup && -n "$profile" ]]; then
  id=$(basename "$(dirname "$profile")")
  python3 "${GENSHIN_SETUP:-$(dirname "$0")/setup.py}" "$data/bottles/umu/prefixes/$id"
fi

if [[ -f "$game" && ! -s "$tools/yuanshen.png" ]]; then
  icon=$(mktemp)
  trap 'rm -f "$icon"' EXIT
  wrestool -x -t14 -n103 "$game" > "$icon" &&
    icotool -x -w 256 -o "$tools/yuanshen.png" "$icon" || true
  rm -f "$icon"
  trap - EXIT
fi

if [[ ${1:-} != --setup ]]; then
  if [[ "$exe" == "$launcher" ]]; then
    export QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
  fi
  cd "${exe%/*}"
  exec "$cli" umu run --game "$name" --executable "$exe"
fi
