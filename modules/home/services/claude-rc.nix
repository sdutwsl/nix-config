{ config, inputs, pkgs, ... }:

let
  claude = inputs.nix-claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
  home = config.home.homeDirectory;
in
{
  # Claude Code Remote Control: drive sessions on this machine from claude.ai/code or the app.
  systemd.user.services.claude-rc = {
    Unit = {
      Description = "Claude Code Remote Control";
      After = [ "network-online.target" ];
    };

    Service = {
      # Trust is never saved for the home directory itself, so Remote Control refuses to start there.
      WorkingDirectory = "${home}/projects";
      # Sessions run shell commands, so give them the login PATH instead of systemd's bare one.
      Environment = [
        "PATH=/run/wrappers/bin:${home}/.nix-profile/bin:/etc/profiles/per-user/${config.home.username}/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin"
      ];
      ExecStart = "${claude}/bin/claude remote-control";
      Restart = "always";
      RestartSec = 10;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
