"""Register the existing Windows install in Gakumas's native Bottles prefix."""
import json
import sys
from pathlib import Path

import yaml

profile, runner = map(Path, sys.argv[1:])
game = yaml.safe_load(profile.read_text())
root = profile.parents[2]
prefix = root / "prefixes" / profile.parent.name
if game["name"] != "Gakumas" or game["prefix"]["path"] != str(prefix.relative_to(root)):
    sys.exit("Unexpected Gakumas profile")

windows = Path("/sdcard/c")
drive = prefix / "drive_c"
for link, target in [
    (prefix / "dosdevices/s:", windows),
    (drive / "DmmIcu", runner / "files/lib/wine/icu/x86_64-windows"),
]:
    if not link.is_symlink() and not link.exists():
        link.symlink_to(target)
    if link.resolve() != target.resolve():
        sys.exit(f"Existing path in use: {link}")

# Import only the game's installation metadata, never DMM account/session data.
rel = Path("AppData/Roaming/dmmgameplayer5/dmmgame.cnf")
source = windows / "Users/wsl" / rel
dest = drive / "users/steamuser" / rel
config = json.loads(dest.read_text()) if dest.is_file() else {}
contents = config.setdefault("contents", [])
if not any(item["productId"] == "gakumas" for item in contents):
    installed = json.loads(source.read_text(encoding="utf-8-sig"))["contents"]
    item = next(i for i in installed if i["productId"] == "gakumas")
    item["detail"]["path"] = r"S:\Users\wsl\gakumas"
    contents.append(item)
    config.setdefault("defaultInstallDir", r"S:\Users\wsl")
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(config, ensure_ascii=False, separators=(",", ":")))
    print("Registered gakumas", item["detail"]["version"], item["detail"]["path"])

game["proton"] = str(runner)
game["executable"] = str(windows / "Program Files/DMMGamePlayer/DMMGamePlayer.exe")
game["environment"].update({
    "WINE_SERVICES_SESSION0": "1",
    "WINEDLLOVERRIDES": "icu=b",
    "WINEPATH": r"C:\DmmIcu",
    "UMU_CONTAINER_NSENTER": "1",
})
profile.write_text(yaml.safe_dump(game, sort_keys=False, allow_unicode=True))
print("Configured native Gakumas profile", profile.parent.name)
