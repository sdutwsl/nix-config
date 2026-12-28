{
  stdenv,
  buildPackages,
  lib,
}:
let
  repository = "surnet/alpine-wkhtmltopdf";
  # arm64 layers of ghcr.io/surnet/alpine-wkhtmltopdf:3.23.2-0.12.6-full
  layers = map (
    digest:
    buildPackages.runCommand "wkhtmltopdf-layer-${builtins.substring 0 12 digest}.tar.gz"
      {
        nativeBuildInputs = with buildPackages; [ curlMinimal jq ];
        SSL_CERT_FILE = "${buildPackages.cacert}/etc/ssl/certs/ca-bundle.crt";
        outputHashAlgo = "sha256";
        outputHashMode = "flat";
        outputHash = digest;
      }
      ''
        token=$(curl -fsS "https://ghcr.io/token?scope=repository:${repository}:pull" | jq -er .token)
        curl -fsSL -H "Authorization: Bearer $token" \
          "https://ghcr.io/v2/${repository}/blobs/sha256:${digest}" -o "$out"
      ''
  ) [
    "f6b4fb9446345fcad2db26eac181fef6c0a919c8a4fcccd3bea5deb7f6dff67e"
    "84e3e46f65b8f3a5deb6e0d0c51bfad0047c7717716378003c5d86887e848c89"
    "5a1f99692145ebc2ff6c30d3d2c410693860d6e3b9ec4f566a7c176b7153c57e"
    "2366814821bf87e72c868281f4a1e6fa258935f1c051a9ceebf717445180bcbc"
    "fbdf0530568c794410978c8aec713485bb425225a4d6505ad3923df6ac34b821"
  ];
in
stdenv.mkDerivation {
  pname = "wkhtmltopdf";
  version = "0.12.6";
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  nativeBuildInputs = [ buildPackages.patchelf ];

  installPhase = ''
    mkdir image
    for layer in ${lib.escapeShellArgs layers}; do
      tar --no-same-owner -xf "$layer" -C image
    done

    root="$out/libexec/wkhtmltopdf"
    mkdir -p "$out/bin" "$root/bin" "$root/etc" "$root/usr/share"
    cp -a image/bin/wkhtmltopdf "$root/bin/"
    cp -a image/lib "$root/"
    cp -a image/usr/lib "$root/usr/"
    cp -a image/etc/fonts "$root/etc/"
    cp -a image/usr/share/fonts image/usr/share/fontconfig "$root/usr/share/"
    # The bundled fonts have no Chinese glyphs; the device's own fonts do.
    substituteInPlace "$root/etc/fonts/fonts.conf" \
      --replace-fail '<dir>/usr/share/fonts</dir>' \
                     "<dir>$root/usr/share/fonts</dir><dir>/system/fonts</dir>"
    rm "$root/lib/libc.musl-aarch64.so.1" "$root/lib/ld-musl-aarch64.so.1"
    # Load the signed Qt dependencies through the HarmonyOS dynamic linker.
    while IFS= read -r -d "" file; do
      needed=$(patchelf --print-needed "$file" 2>/dev/null) || continue
      if grep -qx 'libc.musl-aarch64.so.1' <<< "$needed"; then
        patchelf --replace-needed libc.musl-aarch64.so.1 libc.so "$file"
      fi
      patchelf --set-rpath "$root/lib:$root/usr/lib" "$file"
    done < <(find "$root/bin" "$root/lib" "$root/usr/lib" -type f -print0)

    cat > "$out/bin/wkhtmltopdf" <<EOF
    #!/bin/sh
    export FONTCONFIG_PATH="$root/etc/fonts"
    unset LD_LIBRARY_PATH
    exec "$root/bin/wkhtmltopdf" "\$@"
    EOF
    chmod +x "$out/bin/wkhtmltopdf"
  '';
}
