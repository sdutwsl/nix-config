final: prev: {
  wkhtmltopdf =
    if final.stdenv.hostPlatform.isOHOS then final.callPackage ./alpine.nix { } else prev.wkhtmltopdf;
}
