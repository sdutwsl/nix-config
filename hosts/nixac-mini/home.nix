{ lib, pkgs, ... }:

{
  home.stateVersion = lib.mkForce "26.05";

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs; [
    # Basic utilities
    fastfetch
    unzip
    curl
    zip
    xz
    p7zip
    jq
    yq-go
    eza
    fzf

    # Networking tools
    frp
    mtr
    iperf3
    dnsutils
    aria2
    socat
    nmap
    ipcalc

    # System tools
    file
    which
    tree
    gnused
    gnutar
    gawk
    zstd
    btop
    iotop
    lsof
    sysstat
    ethtool
    pciutils
    usbutils
    vim
  ];

  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    # # Building this configuration will create common files in ~/.config/my-app.
    # "my-app/settings".text = ''
    #   XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
    # '';
  };

  imports = [
    ../../profiles/home/core.nix
  ];

}
