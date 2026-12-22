{ inputs, pkgs, ... }:
{
  home.packages = [
    inputs.agy-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
  home.file.".gemini/GEMINI.md".source = ./agent-instructions.md;
}
