{ config, pkgs, ... }:
let
  tools = "${config.xdg.dataHome}/silverpalace-bottles";
  launcher = pkgs.writeShellScriptBin "silverpalace" ''
    export PATH="${pkgs.curl}/bin:${pkgs._7zz}/bin:${pkgs.icoutils}/bin:${pkgs.python3}/bin:$PATH"
    export SILVERPALACE_SETUP="${./setup.py}"
    ${builtins.readFile ./launch.sh}
  '';
in
{
  home.packages = [ pkgs.bottles launcher ];

  # Keep the runner path stable across upgrades and leave the UMU prefix writable.
  xdg.dataFile = {
    "silverpalace-bottles/bottles" = {
      source = pkgs.bottles;
      force = true;
    };
    "silverpalace-bottles/dwproton" = {
      source = pkgs.dwproton-bin.steamcompattool;
      force = true;
    };
    "silverpalace-bottles/launch" = {
      source = "${launcher}/bin/silverpalace";
      force = true;
    };
    "applications/silverpalace-bottles.desktop" = {
      text = builtins.replaceStrings [ "@tools@" ] [ tools ] (builtins.readFile ./silverpalace.desktop);
      force = true;
    };
  };
}
