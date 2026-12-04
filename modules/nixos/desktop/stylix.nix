{ lib, pkgs, ... }:
let
  harmonyosSans = pkgs.runCommand "harmonyos-sans-1.0" {
    nativeBuildInputs = [ pkgs.unzip ];
    src = pkgs.fetchurl {
      url = "https://developer.huawei.com/images/download/general/HarmonyOS-Sans.zip";
      hash = "sha256-+wLIbjWM2arY1N+pV+5QI4Hn7i6USZqRM63UMkts5po=";
    };
    meta.license = lib.licenses.unfree;
  } ''
    mkdir -p "$out/share/fonts/truetype"
    unzip -q "$src" 'HarmonyOS Sans/*/*.ttf' 'HarmonyOS Sans/*/LICENSE.txt' \
      -d "$out/share/fonts/truetype"
  '';
in
{
  fonts.packages = [ harmonyosSans ];
  fonts.fontconfig.aliases.sans-serif = {
    binding = "weak";
    prefer = [ "HarmonyOS Sans SC" ];
  };

  stylix = {
    enable = true;
    image = ../../../assets/wallpapers/black.png;
    # Preserve the current palette instead of extracting colours from the placeholder.
    base16Scheme = {
      scheme = "Stylix";
      author = "Stylix";
      base00 = "192020";
      base01 = "244872";
      base02 = "526d8a";
      base03 = "d48d63";
      base04 = "c9b69b";
      base05 = "f9e1ba";
      base06 = "fcefd3";
      base07 = "f7eed6";
      base08 = "8093a0";
      base09 = "948e9b";
      base0A = "ca7b75";
      base0B = "8493a2";
      base0C = "918f9f";
      base0D = "7e93a6";
      base0E = "8991a0";
      base0F = "8d90a0";
    };
    polarity = "dark";
    fonts = {
      monospace = { name = "JetBrainsMono Nerd Font"; package = pkgs.nerd-fonts.jetbrains-mono; };
      emoji = { name = "Noto Color Emoji"; package = pkgs.noto-fonts-color-emoji; };
      sizes = { applications = 10; terminal = 10; desktop = 10; popups = 10; };
    };
  };
}
