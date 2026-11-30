#!/usr/bin/env bash
# Build ali-server's Home Manager generation here, copy it as root (ali-server
# fetches cached paths itself) and activate it as wsl.
# Usage: deploy-ali-server [flake-dir]
set -euo pipefail

if [[ $# -gt 0 ]]; then
  flake=$1
elif [[ -d $HOME/nix-config ]]; then
  flake=$HOME/nix-config
else
  flake=$HOME/nixos
fi

host=root@ali-server
nix_bin=/nix/var/nix/profiles/default/bin
# Reuse one SSH connection so the root password is asked as few times as possible.
export NIX_SSHOPTS='-o ControlMaster=auto -o ControlPath=~/.ssh/cm-%r@%h:%p -o ControlPersist=10m'

gen=$(nix build --no-link --print-out-paths "$flake#homeConfigurations.\"wsl@ali-server\".activationPackage")
nix copy -s --to "ssh://$host?remote-program=$nix_bin/nix-store" "$gen"
ssh $NIX_SSHOPTS "$host" "runuser -u wsl -- env PATH=$nix_bin:/usr/bin:/bin XDG_RUNTIME_DIR=/run/user/\$(id -u wsl) $gen/activate"
ssh $NIX_SSHOPTS -O exit "$host" 2>/dev/null || true
