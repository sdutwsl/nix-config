{ config, pkgs, ... }:
let
  tools = "${config.xdg.dataHome}/yuanshen-bottles";
  launcher = pkgs.writeShellScriptBin "genshin" ''
    export PATH="${pkgs.icoutils}/bin:${pkgs.python3}/bin:$PATH"
    export GENSHIN_SETUP="${./setup.py}"
    ${builtins.readFile ./launch.sh}
  '';
in
{
  home.packages = [ pkgs.bottles launcher ];

  # Keep the runner path stable across upgrades and leave the UMU prefix writable.
  xdg.dataFile = {
    "yuanshen-bottles/bottles" = {
      source = pkgs.bottles;
      force = true;
    };
    "yuanshen-bottles/dwproton" = {
      source = pkgs.dwproton-bin.steamcompattool;
      force = true;
    };
    "yuanshen-bottles/launch" = {
      source = "${launcher}/bin/genshin";
      force = true;
    };
    "applications/yuanshen-bottles.desktop" = {
      text = builtins.replaceStrings [ "@tools@" ] [ tools ] (builtins.readFile ./genshin.desktop);
      force = true;
    };
  };
}
