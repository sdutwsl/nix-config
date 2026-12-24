{ config, inputs, lib, pkgs, ... }:
{
  imports = [ inputs.linuxqq-wayland-fix.homeModules.default ];

  programs.linuxqq-wayland-fix.enable = true;

  # Both qq.desktop and Sway launch "qq" from PATH.
  home.packages = [
    (lib.hiPrio (pkgs.writeShellScriptBin "qq" ''
      exec ${lib.getExe config.programs.linuxqq-wayland-fix.package} "$@"
    ''))
  ];
}
