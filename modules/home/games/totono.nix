{ pkgs, ... }:

let
  dialogFonts = pkgs.writeText "totono-dialog-fonts.reg" ''
    Windows Registry Editor Version 5.00

    [HKEY_LOCAL_MACHINE\Software\Microsoft\Windows NT\CurrentVersion\FontSubstitutes]
    "MS Shell Dlg"="Source Han Sans"
    "MS Shell Dlg 2"="Source Han Sans"
    "NSimSun"="Source Han Sans"
    "SimSun"="Source Han Sans"
    "Tahoma"="Source Han Sans"
  '';
in
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "totono";
      runtimeInputs = [
        pkgs.wineWow64Packages.stableFull
        pkgs.coreutils
      ];

      text = ''
        export WINEPREFIX="''${XDG_DATA_HOME:-$HOME/.local/share}/wineprefixes/totono"
        game_dir="/home/wsl/Games/【PC】君と彼女と彼女の恋"

        if [ ! -f "$game_dir/totono.exe" ]; then
          printf '找不到游戏：%s\n' "$game_dir/totono.exe" >&2
          exit 1
        fi

        mkdir -p "$WINEPREFIX"
        export LOCALE_ARCHIVE="${pkgs.glibcLocales}/lib/locale/locale-archive"
        export LANG="zh_CN.UTF-8"
        export LC_ALL="zh_CN.UTF-8"

        wine reg import "Z:${dialogFonts}" >/dev/null
        cd "$game_dir"
        exec wine ./totono.exe
      '';
    })
  ];
}
