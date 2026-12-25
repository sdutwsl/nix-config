# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

{
  imports =
    [
      ../../profiles/nixos/desktop.nix
      # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ../../modules/nixos/services/qbittorrent-nox.nix
      ../../modules/nixos/services/uptime-kuma.nix
      ../../modules/nixos/services/dae
      ../../modules/nixos/services/sing-box
      ../../modules/nixos/services/openclaw-gateway.nix
      ../../modules/nixos/services/local-mcp.nix
    ];
  dae.lanInterface = "enp3s0,docker0,virbr0";

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # ShiJi SSD：关链路省电与 NCQ，避免唤醒卡死和 32 深度命令排队写超时（ata2 CommWake/frozen）
  boot.kernelParams = [ "ahci.mobile_lpm_policy=1" "libata.force=2:noncq" ];
  boot.kernel.sysctl = {
    # if you use ipv4, this is all you need
    "net.ipv4.conf.all.forwarding" = true;
    # 内核崩溃后自动重启（默认 0 = 永远停住）
    "kernel.panic" = 10;
    "kernel.panic_on_oops" = 1;
    "kernel.hardlockup_panic" = 1;
    "kernel.softlockup_panic" = 1;
  };

  # 整机卡死（systemd 停止喂狗）时由硬件看门狗复位
  systemd.settings.Manager.RuntimeWatchdogSec = "60s";

  # ShiJi SSD 卡死时常常时卡时好，systemd 仍会照常喂狗，所以反过来要求定期证明盘可用：
  # 每 10 秒从盘上直读 4K（不写盘），一轮超过 20 秒算卡顿，累计 180 秒就 panic 重启（日志留在 pstore）；
  # 完全卡住时没有心跳，由 systemd 重启，systemd 也卡住则由硬件看门狗复位。
  # 首次读成功后才开始计数，避免探测本身有问题时反复重启。
  systemd.services.disk-guard = {
    description = "Reboot when the system disk hangs";
    wantedBy = [ "multi-user.target" ];
    unitConfig.FailureAction = "reboot-immediate";
    serviceConfig = {
      Type = "notify";
      NotifyAccess = "all";
      WatchdogSec = 180;
      TimeoutAbortSec = 5;
      TimeoutStopSec = 5;
      OOMScoreAdjust = -1000;
    };
    script = ''
      disk=/dev/disk/by-id/ata-ShiJi_1TB_AA000000000000001545
      armed=0 bad=0
      read -r prev _ < /proc/uptime
      while :; do
        ok=0
        if dd if=$disk of=/dev/null bs=4k count=1 skip=$(( RANDOM * 4096 )) iflag=direct status=none; then ok=1 armed=1; fi
        systemd-notify --ready WATCHDOG=1 || true
        sleep 10
        read -r now _ < /proc/uptime
        took=$(( ''${now%.*} - ''${prev%.*} )) prev=$now
        if (( ok && took < 20 )); then
          bad=$(( bad > 2 ? bad - 2 : 0 ))
        elif (( armed )); then
          bad=$(( bad + took ))
        fi
        if (( bad >= 180 )); then
          echo "<0>disk-guard: stalled ''${bad}s, rebooting" > /dev/kmsg
          echo c > /proc/sysrq-trigger
        fi
      done
    '';
  };

  # Compressed in-RAM swap instead of a swapfile on the SSD.
  zramSwap.enable = true;
  boot.loader.systemd-boot.graceful = true;

  networking = {
    hostName = "aio"; # Define your hostname.
    # Pick only one of the below networking options.
    #  networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
    networkmanager.enable = false;  # Easiest to use and most distros use this by default.

    # Define VLANS

    # interfaces = {
    #   enp3s0 = {
    #     useDHCP = false;
    #     ipv4.addresses = [{
    #       address = "192.168.2.1";
    #       prefixLength = 24;
    #     }];
    #   };
    # };
    bridges.br-lan.interfaces = [ "enp3s0" ];
    interfaces.br-lan.ipv4.addresses = [
      {
        address = "192.168.2.1";
        prefixLength = 24;
      }
    ];
    interfaces.enp3s0.useDHCP = false;
    interfaces.enp1s0.useDHCP = true;


    bridges.br-vm.interfaces = [ ];
    interfaces.br-vm = {
      useDHCP = false;
      ipv4.addresses = [
        {
          address = "192.168.3.1";
          prefixLength = 24;
        }
      ];
    };

    # nftables = {
    #   enable = true;
    #   ruleset = ''
    #     table ip nat {
    #       chain postrouting {
    #         type nat hook postrouting priority 100; policy accept;
    #         oifname "enp1s0" masquerade
    #       }
    #     }
    #   '';
    # };

    nat = {
      enable = true;
      externalInterface = "enp1s0";
      internalInterfaces = [ "br-lan" "br-vm" ];
    };
  };

  # Set your time zone.
  time.timeZone = "Asia/Shanghai";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Enable the X11 windowing system.
  # services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;

  services.flatpak.enable = true;
  

  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # hardware.pulseaudio.enable = true;
  # OR
  # services.pipewire = {
  #   enable = true;
  #   pulse.enable = true;
  # };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.wsl = {
     isNormalUser = true;
     extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
  #   packages = with pkgs; [
  #     tree
  #   ];
  };

  # programs.firefox.enable = true;

  # List packages installed in system profile. To search, run:
   
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    exfatprogs
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
    qbittorrent-nox
    jellyfin
    jellyfin-web
    jellyfin-ffmpeg
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  programs.mtr.enable = true;
  
  services.jellyfin = {
    enable = true;
    openFirewall = true;
    user = "wsl";
  };


  # 硬断电会把 PID 文件写坏，kea 读不懂就拒绝启动；单实例由 systemd 保证，启动前直接删掉
  systemd.services.kea-dhcp4-server.preStart = "rm -f /var/lib/kea/dhcp4.leases.pid";

  services.kea = {
    dhcp4 = {
      enable = true;
      settings = {
        interfaces-config = {
          interfaces = [
            "br-lan"
            "br-vm"
          ];
        };
        lease-database = {
          name = "/var/lib/kea/dhcp4.leases";
          persist = true;
          type = "memfile";
        };
        renew-timer  = 1000;
        rebind-timer = 2000;
        valid-lifetime = 4000;
        subnet4 = [
          {
            id = 1;
            subnet = "192.168.2.0/24";
            pools = [
              { pool = "192.168.2.100 - 192.168.2.200"; }
            ];
            option-data = [
              { name = "routers"; data = "192.168.2.1"; }
              { name = "domain-name-servers"; data = "8.8.8.8,114.114.114.114"; }
            ];
          }
          {
            id = 2;
            subnet = "192.168.3.0/24";
            pools = [
              { pool = "192.168.3.100 - 192.168.3.200"; }
            ];
            option-data = [
              { name = "routers"; data = "192.168.3.1"; }
              { name = "domain-name-servers"; data = "8.8.8.8,114.114.114.114"; }
            ];
          }
        ];
      };
    };
  };
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "smbnix";
        "netbios name" = "smbnix";
        "security" = "user";
        "hosts allow" = "0.0.0.0/0";
      };      
      "c" = {
        "path" = "/sdcard/windows";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "wsl";
        "force group" = "wheel";
        "valid users" = "wsl";
      };
      "d" = {
        "path" = "/sdcard/d";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "wsl";
        "force group" = "wheel";
        "valid users" = "wsl";
      };
      "e" = {
        "path" = "/sdcard/e";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "wsl";
        "force group" = "wheel";
        "valid users" = "wsl";
      };
    };
  };

  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };



  # tailscale
  services.tailscale.enable = true;
 
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  networking.firewall.enable = false;
  virtualisation.docker.enable = true;
#  virtualisation.docker.rootless = {
#    enable = true;
#    setSocketVariable = true;
#  };

  virtualisation.libvirtd.enable = true;
  programs.virt-manager.enable = true;
  # virtualisation.waydroid.enable = true;

  users.extraGroups.docker.members = [ "wsl" ];


  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .

  # nix.settings.substituters = [ "https://mirrors.cernet.edu.cn/nix-channels/store" ];
  system.stateVersion = "26.11"; # Did you read the comment?

}
