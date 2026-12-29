"""Prepare the Studio Silver Palace prefix while Wine is stopped."""
import os
import re
import sys
import tempfile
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
    policy = b'"QT_SCALE_FACTOR_ROUNDING_POLICY"="PassThrough"\n'
    if b'"QT_SCALE_FACTOR_ROUNDING_POLICY"=' not in result:
        result = re.sub(
            rb"(?m)^\[Environment\](?: [0-9]+)?\n(?:#time=[^\n]*\n)?",
            lambda m: m[0] + policy,
            result,
            count=1,
        )
    if result != reg:
        replace(registry, result)
        print(f"Set Wine desktop DPI to {dpi}")


prefix = Path(sys.argv[1])
if not (prefix / "user.reg").is_file():
    sys.exit(0)
st = prefix.stat()
server = f"server-{st.st_dev:x}-{st.st_ino:x}"
for proc in Path("/proc").glob("[0-9]*/cwd"):
    try:
        if Path(os.readlink(proc)).name == server:
            sys.exit("Exit the Silver Palace launcher before setup")
    except OSError:
        continue
set_dpi(prefix / "user.reg", 240)
