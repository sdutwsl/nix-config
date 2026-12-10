{ lib, stdenv, ccacheStdenv, fetchurl, meson, ninja, pkg-config, bison, flex, python3,
  libdrm, expat, zstd, zlib, elfutils, wayland, wayland-protocols, wayland-scanner,
  libglvnd, vulkan-headers, glslang, libx11, libxext, libxfixes, libxxf86vm,
  libxrandr, libxshmfence, libxcb }:
let source = import ./magicdesk-files/mesa-source.nix;
    protocols = if lib.versionAtLeast wayland-protocols.version source.protocols.version then wayland-protocols
      else stdenv.mkDerivation {
        pname = "magicdesk-wayland-protocols";
        inherit (source.protocols) version;
        src = fetchurl {
          url = "https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/${source.protocols.version}/downloads/wayland-protocols-${source.protocols.version}.tar.xz";
          inherit (source.protocols) sha256;
        };
        nativeBuildInputs = [ meson ninja pkg-config ];
        mesonFlags = [ "-Dtests=false" "--wrap-mode=nodownload" ];
      };
in ccacheStdenv.mkDerivation {
  pname = "magicdesk-mesa";
  inherit (source) version;
  # Keep GCC's reproducible-build seed independent of the publication path.
  NIX_OUTPATH_USED_AS_RANDOM_SEED = builtins.hashString "sha256" "mesa-${stdenv.hostPlatform.config}";
  src = fetchurl { url = "https://archive.mesa3d.org/mesa-${source.version}.tar.xz"; inherit (source) sha256; };
  patches = [ ./magicdesk-files/mesa.patch ];
  patchFlags = [ "-p1" "--fuzz=0" ];
  postPatch = ''
    patchShebangs --build .
  '';
  preConfigure = ''
    source ${./magicdesk-files/mesa-cache.sh}
    if test -d "$mesa_cache" && test -w "$mesa_cache"; then
      mesa_cache_environment "$NIX_BUILD_TOP"
      export CCACHE_UMASK=007
    else
      # Ordinary sandboxed rebuilds need no writable host cache.
      export CCACHE_DISABLE=1 CCACHE_DIR="$TMPDIR/ccache"
    fi
  '';
  nativeBuildInputs = [ meson ninja pkg-config bison flex wayland-scanner
    (python3.withPackages (p: [ p.mako p.pyyaml p.ply p.packaging ])) ];
  buildInputs = [ libdrm expat zstd zlib elfutils wayland protocols libglvnd
    vulkan-headers glslang libx11 libxext libxfixes libxxf86vm libxrandr libxshmfence libxcb ];
  mesonFlags = lib.filter (value: value != "")
    (lib.splitString "\n" (builtins.readFile ./magicdesk-files/mesa-options)) ++ [
      "-Dc_link_args=-Wl,-rpath,$ORIGIN:$ORIGIN/.."
      "-Dcpp_link_args=-Wl,-rpath,$ORIGIN:$ORIGIN/.."
      "-Dgbm-backends-path=$ORIGIN/gbm"
    ];
  postInstall = ''
    python3 - "$out" <<'PY'
import json
from pathlib import Path
import sys
prefix = Path(sys.argv[1])
path = prefix / 'share/glvnd/egl_vendor.d/50_mesa.json'
data = json.loads(path.read_text())
data['ICD']['library_path'] = str(prefix / 'lib/libEGL_mesa.so.0')
path.write_text(json.dumps(data) + '\n')
PY
  '';
}
