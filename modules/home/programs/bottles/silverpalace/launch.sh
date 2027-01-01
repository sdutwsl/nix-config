set -euo pipefail
data="${XDG_DATA_HOME:-$HOME/.local/share}"
tools="$data/silverpalace-bottles"
cli="$tools/bottles/bin/bottles-cli"
# Windows and Linux share this copy.
root="${SILVERPALACE_DIR:-/sdcard/c/Games/silver-palace}"
launcher_dir="$root/launcher"
launcher="$launcher_dir/Launcher.exe"
installer_url="${SILVERPALACE_URL:-https://hestore.happyelements.cn/api/he/download?appId=sdk_launchcn_prod&source=KHNpZ21vYnx8KQ&platform=cn_prod}"
name=SilverPalace

usage() { echo "Usage: silverpalace [--direct | --setup]"; }
if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:-}" in
  ""|--setup|--direct) ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

if [[ ${1:-} != --direct && ! -f "$launcher" ]]; then
  mkdir -p "$launcher_dir"
  installer=$(mktemp "$root/SilverPalaceSetup-XXXXXX.exe")
  trap 'rm -f "$installer"' EXIT
  echo "正在下载《白银之城》官方启动器..."
  curl -fL --retry 3 -o "$installer" "$installer_url"
  7zz x -y -o"$launcher_dir" "$installer" >/dev/null
  rm -f "$installer"
  trap - EXIT
fi

profile=$(grep -Flx "name: $name" "$data"/bottles/umu/games/*/game.yml 2>/dev/null || true)
if [[ -z "$profile" ]]; then
  if [[ ! -f "$launcher" ]]; then
    printf '找不到 %s，请先运行 silverpalace 或 silverpalace --setup 安装启动器。\n' "$launcher" >&2
    exit 1
  fi
  "$cli" umu add --name "$name" --game-id umu-silverpalace \
    --proton "$tools/dwproton" --executable "$launcher"
  profile=$(grep -Flx "name: $name" "$data"/bottles/umu/games/*/game.yml 2>/dev/null || true)
fi

id=$(basename "$(dirname "$profile")")
prefix="$data/bottles/umu/prefixes/$id"

# The launcher saves absolute paths. Wine must resolve the Windows one (C:\Games)
# and the one from the old Linux copy (X:\Games, X: is $HOME) to the shared files.
for link in "$prefix/drive_c/Games/silver-palace" "$HOME/Games/silver-palace"; do
  if [[ ! -e "$link" && ! -L "$link" ]]; then
    mkdir -p "${link%/*}"
    ln -s "$root" "$link"
  fi
done

if [[ ${1:-} == --direct ]]; then
  exe=$(find "$root" "$prefix/drive_c" -maxdepth 6 -name 'SilverPalaceClient-Win64-Shipping.exe' 2>/dev/null | head -n 1 || true)
  if [[ -z "$exe" ]]; then
    echo "找不到 SilverPalaceClient-Win64-Shipping.exe，请先通过启动器下载游戏本体。" >&2
    exit 1
  fi
else
  exe="$launcher"
  if ! grep -Fqx "executable: $launcher" "$profile"; then
    "$cli" umu set-executable --game "$name" --executable "$launcher"
  fi
fi

if [[ ${1:-} == --setup && -n "$profile" ]]; then
  python3 "${SILVERPALACE_SETUP:-$(dirname "$0")/setup.py}" "$prefix"
fi

if [[ -f "$launcher" && ! -s "$tools/silverpalace.png" ]]; then
  icon=$(mktemp)
  trap 'rm -f "$icon"' EXIT
  wrestool -x -t14 "$launcher" > "$icon" &&
    icotool -x -w 256 -o "$tools/silverpalace.png" "$icon" || true
  rm -f "$icon"
  trap - EXIT
fi

if [[ ${1:-} != --setup ]]; then
  # Plasma's QT_QPA_PLATFORMTHEME=kde makes Qt6 qwindows.dll dereference a null QWindowsTheme.
  unset QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE QT_QPA_PLATFORM QT_PLUGIN_PATH QML2_IMPORT_PATH
  if [[ "$exe" == "$launcher" ]]; then
    export QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough
  fi
  cd "${exe%/*}"
  exec "$cli" umu run --game "$name" --executable "$exe"
fi
