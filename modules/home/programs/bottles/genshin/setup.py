"""Prepare the Studio Genshin prefix while Wine is stopped. Read installation data from Windows."""
import os
import re
import struct
import sys
import tempfile
import zlib
from pathlib import Path


def replace(path, content):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(content)
    os.replace(f.name, path)


def set_dpi(registry, dpi):
    reg = registry.read_bytes()
    desktop = rb"(?m)^\[Control Panel\\\\Desktop\](?: [0-9]+)?\n(?:#time=[^\n]*\n)?"
    value = b'"LogPixels"=dword:%08x\n' % dpi
    section = re.search(desktop, reg)
    if not section:
        raise ValueError("Wine desktop registry section missing")
    start = section.end()
    end = reg.index(b"\n[", start)
    body = re.sub(rb'(?m)^"LogPixels"=[^\n]*\n?', b"", reg[start:end])
    result = reg[:start] + value + body + reg[end:]
    # Qt 5 otherwise rounds the 2.5 desktop scale to an integer.
    policy = b'"QT_SCALE_FACTOR_ROUNDING_POLICY"="PassThrough"\n'
    if b'"QT_SCALE_FACTOR_ROUNDING_POLICY"=' not in result:
        result = re.sub(rb"(?m)^\[Environment\](?: [0-9]+)?\n(?:#time=[^\n]*\n)?",
                        lambda m: m[0] + policy, result, count=1)
    if result != reg:
        replace(registry, result)
        print(f"Set Wine desktop DPI to {dpi}")


def read_store(path):
    data = path.read_bytes()
    meta = bytearray(path.with_suffix(".dat.crc").read_bytes())
    size = int.from_bytes(data[:4], "little")
    payload = data[4:4 + size]
    if (meta[4:8] != b"\x04\0\0\0" or meta[28:32] != data[:4]
            or zlib.crc32(payload) != int.from_bytes(meta[:4], "little")):
        raise ValueError(f"Unexpected HYP store format: {path}")
    return payload, meta, len(data)


def genshin_record(payload):
    # HYP uses MMKV length-prefixed records. The last value for a key wins.
    key = b"\x07hk4e_cn"
    pos = payload.rfind(key)
    if pos < 0:
        return b""
    i = pos + len(key)
    size = 0
    for shift in range(0, 35, 7):
        byte = payload[i]
        i += 1
        size |= (byte & 127) << shift
        if byte < 128 and i + size <= len(payload):
            return payload[pos:i + size]
    raise ValueError("Invalid HYP game record")


def import_game(src, dst):
    payload, meta, capacity = read_store(dst)
    old = genshin_record(payload)
    if b'"persistentInstallPath":""' not in old or b'"downloading":true' in old:
        return
    record = genshin_record(read_store(src)[0])
    path = rb"C:\\Program Files\\miHoYo Launcher\\games\\Genshin Impact Game"
    if b'"persistentInstallPath":"' + path + b'"' not in record:
        return
    # Append only the Windows hk4e_cn record. Keep all other Wine launcher data.
    payload += record.replace(path, b"S:" + path[2:])
    if len(payload) + 4 > capacity:
        raise ValueError("No space in HYP metadata file")
    struct.pack_into("<I", meta, 0, zlib.crc32(payload))
    struct.pack_into("<I", meta, 28, len(payload))
    previous = dst.read_bytes()
    replace(dst, (struct.pack("<I", len(payload)) + payload).ljust(capacity, b"\0"))
    try:
        replace(dst.with_suffix(".dat.crc"), meta)
    except OSError:
        replace(dst, previous)
        raise
    print("Imported Genshin Impact installation on S:")


prefix = Path(sys.argv[1])
if not (prefix / "user.reg").is_file():
    sys.exit(0)
st = prefix.stat()
server = f"server-{st.st_dev:x}-{st.st_ino:x}"
for proc in Path("/proc").glob("[0-9]*/cwd"):
    try:
        if Path(os.readlink(proc)).name == server:
            sys.exit("Exit the Genshin launcher before setup")
    except OSError:
        continue
set_dpi(prefix / "user.reg", 240)
windows = Path("/sdcard/c")
drive = prefix / "dosdevices/s:"
if not drive.is_symlink() and not drive.exists():
    drive.symlink_to(windows)
if drive.resolve() != windows:
    sys.exit("Wine S: is already in use")
data = "AppData/Roaming/miHoYo/HYP/1_1/data/gamedata.dat"
source = windows / "Users/wsl" / data
target = prefix / "drive_c/users/steamuser" / data
game = windows / "Program Files/miHoYo Launcher/games/Genshin Impact Game/YuanShen.exe"
if game.is_file() and source.is_file() and target.is_file():
    import_game(source, target)
