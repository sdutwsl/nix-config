{ config, pkgs, ... }:
let
  python = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);
  tools = "${config.xdg.dataHome}/gakumas-bottles";
  gakumas = pkgs.writeShellScriptBin "gakumas" ''
    export PATH="${pkgs.bottles}/bin:${pkgs.umu-launcher}/bin:${python}/bin:${pkgs.icoutils}/bin:$PATH"
    export GAKUMAS_SUPPORT="${./dmm}"
    export GAKUMAS_X11="${pkgs.libx11}/lib"
    ${builtins.readFile ./dmm/gakumas.sh}
  '';
  dmmgameplayerUri = pkgs.writeShellScriptBin "dmmgameplayer-uri" ''
    exec "${gakumas}/bin/gakumas" "$@"
  '';
  bottlesBootstrap = pkgs.writeShellScriptBin "bottles-bootstrap" (
    builtins.replaceStrings
      [ "@DOUYIN_DIR@" "@GAKUMAS@" ]
      [ "${./douyin}" "${gakumas}/bin/gakumas" ]
      (builtins.readFile ./bootstrap.sh)
  );
in
{
  home.packages = [ pkgs.bottles gakumas dmmgameplayerUri bottlesBootstrap ];
  xdg.dataFile."gakumas-bottles/dwproton" = {
    source = pkgs.dwproton-bin.steamcompattool;
    force = true;
  };
  xdg.desktopEntries.gakumas = {
    name = "Gakuen Idolmaster（学园偶像大师）";
    genericName = "DMM GAME PLAYER";
    exec = "${gakumas}/bin/gakumas";
    icon = "${tools}/gakumas.png";
    categories = [ "Game" ];
    keywords = [ "Gakumas" "学園アイドルマスター" "学マス" "DMM" ];
    terminal = false;
  };
  xdg.desktopEntries.dmmgameplayer-uri = {
    name = "DMM GAME PLAYER URI Handler";
    exec = "${dmmgameplayerUri}/bin/dmmgameplayer-uri %u";
    mimeType = [ "x-scheme-handler/dmmgameplayer" ];
    noDisplay = true;
    terminal = false;
  };
}
