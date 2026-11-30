# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  ...
}:

{
  imports = [
    ../../profiles/nixos/server.nix
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernel.sysctl = {
    "kernel.panic" = 10;
    "kernel.panic_on_oops" = 1;
    "kernel.hardlockup_panic" = 1;
    "kernel.softlockup_panic" = 1;
    "net.ipv4.conf.all.forwarding" = true;
  };

  # 老机器跑 VM 时保持 CPU 性能。
  powerManagement.cpuFreqGovernor = "performance";

  networking.hostName = "nixac-mini"; # Define your hostname.

  networking.proxy = {
    default = "http://100.74.64.48:7897";
    noProxy = lib.concatStringsSep "," [
      "localhost"
      "127.0.0.1"
      "::1"
      "172.16.21.0/24"
      "192.168.12.0/24"
      "100.64.0.0/10"
      ".tail97b25.ts.net"
    ];
  };

  # Enable networking
  networking.networkmanager.enable = true;
  networking.networkmanager.unmanaged = [ "enp2s0f0" ];

  # ==========================================
  # 网桥配置 [新增]
  # ==========================================
  networking.bridges."br-vm".interfaces = [ "enp2s0f0" ]; # <-- [新增] 创建网桥并绑定物理网卡
  networking.interfaces.enp2s0f0.useDHCP = false;         # <-- [新增] 禁用物理网卡 DHCP
  networking.interfaces."br-vm".useDHCP = true;           # <-- [新增] 启用网桥 DHCP

  # Set your time zone.
  time.timeZone = "Asia/Shanghai";

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.wsl = {
    isNormalUser = true;
    description = "wsl";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
      "libvirtd"
    ];
    packages = with pkgs; [ ];
  };

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # List services that you want to enable:
  # 启用虚拟化支持
  virtualisation.docker.enable = true;
  virtualisation.docker.daemon.settings = {
    registry-mirrors = [
      "https://docker.1ms.run"
      "https://dockerproxy.net"
      "https://proxy.vvvv.ee"
      "https://dockerproxy.link"
    ];
  };

  virtualisation.libvirtd.enable = true;

  # tailscale
  services.tailscale.enable = true;
  services.tailscale.extraUpFlags = [
    "--advertise-exit-node"
    "--accept-routes"
  ];

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  networking.firewall.enable = false;

  # load `lib` into namespace at the file head with `{ config, pkgs, lib, ... }:`
  nix.settings.substituters = lib.mkForce [
    "https://mirrors.ustc.edu.cn/nix-channels/store"
  ];
  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.05"; # Did you read the comment?

}
