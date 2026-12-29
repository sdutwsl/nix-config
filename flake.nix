{
  description = "Wsl's NixOS flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    nixpkgs-2511.url = "github:NixOS/nixpkgs/nixos-25.11";

    privateConfig = {
      url = "git+ssh://git@github.com/sdutwsl/private-nix-config.git";
      inputs.nixpkgs.follows = "nixpkgs-2511";
    };

    daeuniverse = {
      url = "github:daeuniverse/flake.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.darwin.follows = "";
    };

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    linuxqq-wayland-fix = {
      url = "github:SHORiN-KiWATA/linuxqq-wayland-fix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    vscode-server.url = "github:nix-community/nixos-vscode-server";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-stable = {
      # 26.11 snapshot; switch to release-26.11 once that branch exists.
      url = "github:nix-community/home-manager/5f5abf5eb8de62d954232f3797b5bf4505656b91";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    nixpkgs-ohos.url = "github:nix-ohos/nixpkgs/ohos-26.11";
    home-manager-ohos = {
      url = "github:nix-ohos/home-manager/ohos-26.11";
      inputs.nixpkgs.follows = "nixpkgs-ohos";
    };

    nix-openclaw.url = "github:openclaw/nix-openclaw";

    quickshell-config = {
      url = "git+ssh://git@github.com/sdutwsl/quickshell.git";
      flake = false;
    };

    local-mcp = {
      url = "git+ssh://git@github.com/sdutwsl/local-mcp.git";
      flake = false;
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    codex-cli-nix.url = "github:sadjow/codex-cli-nix";
    nix-claude-code.url = "github:ryoppippi/nix-claude-code";
    agy-nix = {
      url = "github:mastratisi/agy-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    muralop = {
      url = "github:sdutwsl/Muralop";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    soundred = {
      url = "git+ssh://git@github.com/sdutwsl/SoundRed.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cliport = {
      url = "github:sdutwsl/Cliport";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ nixpkgs, home-manager, ... }:
  let
    mkHost = import ./lib/mk-host.nix {
      inherit inputs;
    };
    stable = {
      nixpkgs = inputs.nixpkgs-stable;
      home-manager = inputs.home-manager-stable;
    };
    mkHome = { nixpkgs, home-manager }: system: home:
      home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
        extraSpecialArgs = { inherit inputs; };
        modules = [ home ];
      };
    forAllSystems = f: builtins.listToAttrs (map (system: {
      name = system;
      value = f system;
    }) [ "x86_64-linux" "aarch64-linux" ]);
    ohosPkgs = import inputs.nixpkgs-ohos {
      system = "aarch64-ohos";
      config = {
        allowUnfree = true;
        permittedInsecurePackages = [
          "nodejs-slim-20.20.2"
          "nodejs-20.20.2"
        ];
      };
      overlays = [
        (import ./pkgs/python310)
        (import ./pkgs/nodejs20)
        (import ./pkgs/wkhtmltopdf)
      ];
    };
    kaolaOhos = import "${inputs.privateConfig}/shells/kaola.nix" { pkgs = ohosPkgs; };
    blog = system: import ./shells/blog.nix {
      pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ inputs.rust-overlay.overlays.default ];
      };
    };
    gkmas = system: import ./shells/gkmas.nix {
      pkgs = import inputs.nixpkgs { inherit system; };
    };
    android = system: import ./shells/android.nix {
      pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    };
  in
  {
    nixosConfigurations = {
      office = mkHost {
        host = ./hosts/office;
        withAgenix = true;
        modules = [
          inputs.privateConfig.nixosModules.officeWork
          inputs.daeuniverse.nixosModules.dae
          inputs.daeuniverse.nixosModules.daed
          inputs.vscode-server.nixosModules.default
          inputs.stylix.nixosModules.stylix
          inputs.muralop.nixosModules.default
          ./modules/nixos/desktop/stylix.nix
          ./modules/nixos/hardware/hotspot.nix
          ./modules/nixos/services/hibernate-to-windows.nix
        ];
      };

      studio = mkHost {
        host = ./hosts/studio;
        withAgenix = true;
        modules = [
          inputs.vscode-server.nixosModules.default
          inputs.stylix.nixosModules.stylix
          ./modules/nixos/desktop/stylix.nix
        ];
      };

      gala = mkHost (stable // {
        host = ./hosts/gala;
        withAgenix = true;
      });

      aio = mkHost (stable // {
        host = ./hosts/aio;
        withAgenix = true;
        modules = [
          inputs.daeuniverse.nixosModules.dae
          inputs.daeuniverse.nixosModules.daed
          {
            nixpkgs.overlays = [ inputs.nix-openclaw.overlays.default ];
          }
        ];
      });

      moki = mkHost (stable // {
        host = ./hosts/moki;
        withAgenix = true;
      });

      "nixac-mini" = mkHost (stable // {
        host = ./hosts/nixac-mini;
      });

      vivopad = stable.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [ ./hosts/vivopad ];
      };
    };

    homeConfigurations = {
      "wsl@openeruler" = mkHome stable "aarch64-linux" ./hosts/openeruler/home.nix;
      "wsl@ali-server" = mkHome stable "x86_64-linux" ./hosts/ali-server/home.nix;
      "wsl@matebook" = inputs.home-manager-ohos.lib.homeManagerConfiguration {
        pkgs = ohosPkgs;
        extraSpecialArgs = { inherit inputs; };
        modules = [ ./hosts/matebook/home.nix ];
      };
    };

    devShells = forAllSystems (system: {
      kaola = inputs.privateConfig.devShells.${system}.kaola;
      blog = blog system;
      gkmas = gkmas system;
      android = android system;
    }) // {
      aarch64-ohos.kaola = kaolaOhos.shell;
    };

    packages = forAllSystems (system: {
      inherit (inputs.privateConfig.packages.${system})
        kaola-dev kaola-dev-us kaola-test-db;
    }) // {
      aarch64-ohos = {
        kaola-dev = kaolaOhos.dev;
        kaola-dev-us = kaolaOhos.devUs;
        kaola-test-db = kaolaOhos.testDb;
      };
    };
  };
}
