{ pkgs, ... }:
let
  dmmgameplayerUri = pkgs.writeShellScriptBin "dmmgameplayer-uri" (
    builtins.readFile ./dmm/dmmgameplayer-uri.sh
  );

  bottlesBootstrap = pkgs.writeShellScriptBin "bottles-bootstrap" (
    builtins.replaceStrings
      [ "@DOUYIN_DIR@" "@DMM_DIR@" ]
      [ "${./douyin}" "${./dmm}" ]
      (builtins.readFile ./bootstrap.sh)
  );
in
{
  home.packages = [
    dmmgameplayerUri
    bottlesBootstrap
  ];

  # Hidden URI protocol handler only (no visible desktop/menu icon) so browser DMM login callback works.
  xdg.desktopEntries.dmmgameplayer-uri = {
    name = "DMM GAME PLAYER URI Handler";
    exec = "${dmmgameplayerUri}/bin/dmmgameplayer-uri %u";
    mimeType = [ "x-scheme-handler/dmmgameplayer" ];
    noDisplay = true;
    terminal = false;
  };
}
