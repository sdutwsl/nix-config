{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/virtualisation/lxc-container.nix")
    ./magicdesk.nix
  ];

  networking.hostName = "vivopad";
  networking.firewall.allowedTCPPorts = [ 2222 ];

  services.openssh = {
    enable = true;
    ports = [ 2222 ];
    settings.PasswordAuthentication = true;
  };

  services.tailscale = {
    enable = true;
    interfaceName = "userspace-networking";
  };

  users.users.wsl.extraGroups = [ "wheel" "docker" ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  system.stateVersion = "26.11";
}
