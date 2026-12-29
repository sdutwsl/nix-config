{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  harmonybrew = "/storage/Users/currentUser/.harmonybrew";
  agenixMount = builtins.head config.launchd.agents.activate-agenix.config.ProgramArguments;
  appRun = config.home.sessionVariables.XDG_RUNTIME_DIR;
  appStorage = "/data/storage/el2/base/files";
in
{
  imports = [
    inputs.privateConfig.homeManagerModules.matebookWork
    inputs.agenix.homeManagerModules.default
  ];

  home.username = "100";
  home.homeDirectory = "/storage/Users/currentUser";
  home.stateVersion = "26.11";

  home.packages = with pkgs; [
    hello
    jq
    tree
    zsh
    vim
    tmux
    less
    htop
    file
    curl
    wget
    rsync
    unzip
    zip
    _7zz-rar
    gnutar
    gzip
    xz
    zstd
    which
    fzf
    lazygit
    iperf3
    ripgrep
    fd
    bat
    eza
  ];

  # Files Home Manager starts managing are moved to *.before-hm if they
  # exist already.
  home.backupFileExtension = "before-hm";

  age = {
    secretsDir = "${appRun}/agenix";
    secretsMountPoint = "${appRun}/agenix.d";
  };

  home.activation.agenixMount = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${agenixMount}
  '';

  programs.gpg.enable = true;
  services.gpg-agent = {
    enable = true;
    defaultCacheTtl = 86400;
    maxCacheTtl = 86400;
    pinentry.package = pkgs.pinentry-curses;
  };

  home.activation.gnupgHome = lib.hm.dag.entryBetween [ "createGpgHomedir" ] [ "writeBoundary" ] ''
    if [[ ! -e $HOME/.gnupg && ! -L $HOME/.gnupg ]]; then
      run mkdir -p -m 700 ${appStorage}/gnupg
      run ln -s ${appStorage}/gnupg $HOME/.gnupg
    fi
  '';

  # HiShell tabs run zsh.
  programs.zsh = {
    enable = true;
    # hmdfs shows every directory as group-writable; plain compinit would ask
    # about "insecure directories" in each new shell.
    completionInit = "autoload -U compinit && compinit -u";
    initContent = lib.mkMerge [
      # HiShell's own zsh ships without the function library, so compinit and
      # the completions would be missing; borrow Nix's (before compinit).
      (lib.mkOrder 550 ''
        fpath=("${pkgs.zsh}/share/zsh/${pkgs.zsh.version}/functions" $fpath)
      '')
      # Harmonybrew, which still provides sshd. brew shellenv prepends itself,
      # so put Nix back in front.
      ''
        eval "$(${harmonybrew}/bin/brew shellenv)"
        typeset -U path PATH
        path=("${config.home.profileDirectory}/bin" $path)
      ''
      # Start the ssh server when HiShell opens, unless it is running already
      # (after a reboot, nix-ohos device builds need it before anyone logs in).
      # sshd reads Port 8022 from its config and puts itself in the background.
      ''
        /bin/pgrep -u "$UID" -x sshd > /dev/null || ${harmonybrew}/sbin/sshd
      ''
    ];
  };

  # ssh logins run mksh as /bin/sh, which reads ~/.profile.
  home.file.".profile".text = ''
    . "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh"
  '';

  programs.git = {
    enable = true;
    package = pkgs.gitMinimal;
    settings.init.defaultBranch = "main";
    signing.signByDefault = true;
  };

  programs.home-manager.enable = true;
}
