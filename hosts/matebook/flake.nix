{
  description = "MateBook";

  inputs = {
    nixpkgs.url = "github:nix-ohos/nixpkgs/ohos-26.11";
    home-manager = {
      url = "github:nix-ohos/home-manager/ohos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.darwin.follows = "";
    };
    privateConfig = {
      url = "git+ssh://git@github.com/sdutwsl/private-nix-config.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      privateConfig,
      ...
    }@inputs:
    let
      system = "aarch64-ohos";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          permittedInsecurePackages = [
            "nodejs-slim-20.20.2"
            "nodejs-20.20.2"
          ];
        };
        overlays = [
          (import ../../pkgs/python310)
          (import ../../pkgs/nodejs20)
          (import ../../pkgs/wkhtmltopdf)
        ];
      };
      kaola = import "${privateConfig}/shells/kaola.nix" { inherit pkgs; };
    in
    {
      homeConfigurations."wsl@matebook" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
        extraSpecialArgs = { inherit inputs; };
      };

      devShells.${system}.kaola = kaola.shell;
      packages.${system} = {
        kaola-dev = kaola.dev;
        kaola-test-db = kaola.testDb;
      };
    };
}
