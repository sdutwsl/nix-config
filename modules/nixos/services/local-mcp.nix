{ config, lib, pkgs, inputs, ... }:
let
  # local-mcp requires MCP 2.x; stable still ships MCP 1.x.
  pythonPackages = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.python3Packages;
  local-mcp = pythonPackages.buildPythonApplication {
    pname = "local-mcp";
    version = "0.1.0";
    pyproject = true;
    src = inputs.local-mcp;
    build-system = [ pythonPackages.hatchling ];
    dependencies = [ pythonPackages.mcp ];
  };
  kanade = config.networking.hostName == "office";
  claude = inputs.nix-claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # Public URL is the OAuth issuer, so each host advertises the domain that reaches it.
  publicUrl = {
    office = "https://mcp.sdutwsl.moe";
    aio = "https://mcp.sdutwsl.cn";
  }.${config.networking.hostName};
in
{
  age.secrets = {
    local-mcp-token.file = inputs.privateConfig.lib.secretFile "local-mcp-token";
  } // lib.optionalAttrs kanade {
    kanade-claude-mcp-token.file = inputs.privateConfig.lib.secretFile "kanade-claude-mcp-token";
  };

  # Streamable HTTP: http://<host>:18765/mcp, SSE: http://<host>:18765/sse
  # Listens on all interfaces so ali-server can reach aio over Tailscale (mcp.sdutwsl.cn).
  systemd.services.local-mcp = {
    description = "local-mcp MCP server";
    after = [ "network.target" ];
    # run_shell uses `bash -l`, which loads the full NixOS PATH from /etc/profile.
    path = [ pkgs.bash ] ++ lib.optionals kanade [ pkgs.openssh claude ];

    serviceConfig = {
      ExecStart = "${local-mcp}/bin/local-mcp --host 0.0.0.0 --port 18765 --token-file %d/token --public-url ${publicUrl} --enable-shell"
        + lib.optionalString kanade " --kanade-address 100.74.64.48 --kanade-token-file %d/kanade-token";
      LoadCredential = [ "token:${config.age.secrets.local-mcp-token.path}" ]
        ++ lib.optionals kanade [ "kanade-token:${config.age.secrets.kanade-claude-mcp-token.path}" ];
      # run_shell executes commands as wsl, so the service runs as wsl too.
      User = "wsl";
      Group = "users";
      # OAuth clients and tokens survive restarts (STATE_DIRECTORY).
      StateDirectory = "local-mcp";
      # The state dir was created under DynamicUser; systemd keeps the old owner, so fix it as root.
      ExecStartPre = "+${pkgs.coreutils}/bin/chown -R wsl:users /var/lib/local-mcp";
      Restart = "on-failure";
    };

    wantedBy = [ "multi-user.target" ];
  };
}
