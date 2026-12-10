{
  description = "NixOS on vivopad";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }: {
    nixosConfigurations.vivopad = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [ ./. ];
    };
  };
}
