{ config, lib, pkgs, ... }:
let
  settingsFile = lib.findFirst (entry: entry.prefix == "magicdesk-installer-settings")
    { path = ./magicdesk-settings.json; } builtins.nixPath;
  settings = builtins.fromJSON (builtins.readFile settingsFile.path);
  selected = name: builtins.elem name settings.desktops;
  graphical = settings.desktops != [];
  turnip = settings.gpu == "turnip";
  plasmaOpenGLOnly = lib.versionAtLeast pkgs.kdePackages.kwin.version "6.8";
  init = pkgs.runCommand "shrootkit-init" {} ''
    mkdir -p $out/bin
    cp ${./magicdesk-files/shrootkit-init} $out/bin/shrootkit-init
    chmod +x $out/bin/shrootkit-init
    patchShebangs $out/bin
    ln -s shrootkit-init $out/bin/magicdesk-init
  '';
  tools = pkgs.runCommand "magicdesk-session-tools" {
    nativeBuildInputs = [ pkgs.bash pkgs.python3 ] ++ lib.optional turnip pkgs.stdenv.cc;
  } ''
    mkdir -p $out/bin $out/libexec
    cp ${./magicdesk-files/magicdesk-desktop-session} $out/bin/magicdesk-desktop-session
    cp ${./magicdesk-files/magicdesk-audio-session} $out/bin/magicdesk-audio-session
    cp ${./magicdesk-files/magicdesk-flatpak-gl} $out/bin/magicdesk-flatpak-gl
    ${lib.optionalString turnip ''
      cc -O2 -shared -fPIC -nostdlib ${./magicdesk-files/mesa-probe.c} -o $out/libexec/magicdesk-mesa-probe
    ''}
    chmod +x $out/bin/*
    substituteInPlace $out/bin/magicdesk-audio-session \
      --replace-fail /usr/share/pipewire ${pkgs.pipewire}/share/pipewire \
      --replace-fail /usr/share/wireplumber ${pkgs.wireplumber}/share/wireplumber
    substituteInPlace $out/bin/magicdesk-flatpak-gl \
      --replace-fail /usr/local/libexec/magicdesk-mesa-probe $out/libexec/magicdesk-mesa-probe \
      --replace-fail "['bwrap'," "['${pkgs.bubblewrap}/bin/bwrap',"
    patchShebangs $out/bin
    mkdir -p $out/share
    $out/bin/magicdesk-audio-session --print-loop-config > $out/share/pipewire-loop.conf
    for name in client.conf client-rt.conf pipewire.conf pipewire-pulse.conf; do
      mkdir -p "$out/share/pipewire/$name.d"
      ln -s ../../pipewire-loop.conf "$out/share/pipewire/$name.d/90-magicdesk-loop.conf"
    done
  '';
  flatpakTriggers = pkgs.runCommand "magicdesk-flatpak-triggers" {} ''
    mkdir -p $out
    cp -r ${config.services.flatpak.package}/share/flatpak/triggers/. $out/
    chmod u+w $out
    rm $out/gtk-icon-cache.trigger
    cp ${pkgs.writeShellScript "magicdesk-icon-cache.trigger" ''
      set -eu
      index=$1/exports/share/icons/hicolor/index.theme
      # A copy from the immutable store retains mode 0444. Only the local
      # regular file belongs to this installation; never chmod a symlink target.
      if test -f "$index" && ! test -L "$index"; then
        ${pkgs.coreutils}/bin/chmod u+w -- "$index"
      fi
      exec ${config.services.flatpak.package}/share/flatpak/triggers/gtk-icon-cache.trigger "$@"
    ''} $out/gtk-icon-cache.trigger
    cp ${pkgs.writeShellScript "magicdesk-gl.trigger" ''
      exec ${tools}/bin/magicdesk-flatpak-gl "$@"
    ''} $out/magicdesk-gl.trigger
  '';
  mesa = if turnip then pkgs.callPackage ./magicdesk-mesa.nix {} else pkgs.mesa;
  graphicsProfile = pkgs.writeText "magicdesk-graphics.sh" (builtins.readFile ./magicdesk-files/graphics-profile-reset.sh + ''
    export LIBGL_DRIVERS_PATH=${mesa}/lib/dri
    export __EGL_VENDOR_LIBRARY_FILENAMES=${mesa}/share/glvnd/egl_vendor.d/50_mesa.json
    export MAGICDESK_GRAPHICS_LIBRARY_PATH=${lib.makeLibraryPath [ pkgs.libglvnd pkgs.vulkan-loader mesa ]}
    export LD_LIBRARY_PATH=$MAGICDESK_GRAPHICS_LIBRARY_PATH''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
  '' + (if turnip then ''
    unset LIBGL_ALWAYS_SOFTWARE
    export MAGICDESK_MESA_PREFIX=${mesa} GALLIUM_DRIVER=zink MESA_LOADER_DRIVER_OVERRIDE=zink LIBGL_KOPPER_DRI2=true
    export VK_DRIVER_FILES=${mesa}/share/vulkan/icd.d/freedreno_icd.aarch64.json
  '' else ''
    export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
  ''));
  kwinPatch = ./magicdesk-files + "/kwin-${pkgs.kdePackages.kwin.version}.patch";
  kwin = assert lib.assertMsg (builtins.pathExists kwinPatch)
    "No nested Wayland adapter for KWin ${pkgs.kdePackages.kwin.version}";
    pkgs.kdePackages.kwin.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        patch --batch --forward --fuzz=0 -p1 < ${kwinPatch}
      '';
      preConfigure = (old.preConfigure or "") + ''
        cmakeFlagsArray+=("-DCMAKE_AUTOGEN_PARALLEL=$NIX_BUILD_CORES")
      '';
    });
  app = backend: name: title: command: icon: pkgs.makeDesktopItem {
    name = "magicdesk-${name}-${backend}";
    desktopName = "${title} (${backend})";
    exec = "env GDK_BACKEND=${backend} ${command}";
    inherit icon;
    categories = [ "Utility" ];
    extraConfig."X-MagicDesk-Graphics" = backend;
  };
  desktop = name: title: backend: icon: pkgs.makeDesktopItem {
    name = "magicdesk-${name}";
    desktopName = "NixOS - ${title}";
    exec = "${tools}/bin/magicdesk-desktop-session ${name}";
    inherit icon;
    categories = [ "System" ];
    extraConfig = {
      X-MagicDesk-Graphics = backend;
      X-MagicDesk-GraphicsMode = "desktop";
    };
  };
  backends = if settings.protocol == "both" then [ "x11" "wayland" ] else [ settings.protocol ];
  applications = lib.concatMap (backend: [
    (app backend "mousepad" "Mousepad" "${pkgs.mousepad}/bin/mousepad --disable-server %F" "org.xfce.mousepad")
    (app backend "thunar" "Thunar" "${pkgs.thunar}/bin/thunar %F" "org.xfce.thunar")
    (app backend "terminal" "Xfce Terminal" "${pkgs.xfce4-terminal}/bin/xfce4-terminal --disable-server" "org.xfce.terminal")
  ]) backends;
in {
  # The launcher supplies the network. No DHCP server exists on that uplink.
  boot.isContainer = true;
  networking.useDHCP = lib.mkOverride 900 false;
  networking.resolvconf.enable = lib.mkOverride 900 false;
  services.openssh.enable = lib.mkOverride 900 false;
  system.stateVersion = lib.mkDefault "26.05";
  nix.settings = { max-jobs = 1; cores = settings.jobs; sandbox = true; };
  environment.systemPackages = with pkgs; [ init bashInteractive coreutils util-linux curl cacert git python3 iproute2 ]
    ++ map (name: lib.attrByPath (lib.splitString "." name)
      (throw "Unknown Nix package attribute: ${name}") pkgs) settings.packages
    ++ lib.optionals graphical ([ tools mousepad thunar xfce4-terminal dbus
      pipewire wireplumber pulseaudio pavucontrol alsa-plugins SDL2 systemd libdecor xkeyboard-config
      hicolor-icon-theme adwaita-icon-theme vulkan-tools mesa-demos ] ++ applications)
    ++ lib.optionals (selected "xfce") [ xfce4-session xfce4-panel xfce4-settings xfce4-appfinder xfdesktop xfwm4 xfce4-pulseaudio-plugin
      (desktop "xfce" "Xfce Desktop" "x11" "org.xfce.xfdesktop") ]
    ++ lib.optionals (selected "weston") [ weston xwayland
      (desktop "weston" "Weston Desktop" "wayland" "computer") ]
    ++ lib.optionals (selected "plasma") [ kdePackages.plasma-pa
      (desktop "plasma-wayland" "Plasma Desktop (wayland)" "wayland" "kde") ]
    ++ lib.optional (selected "plasma" && !plasmaOpenGLOnly)
      (desktop "plasma-x11" "Plasma Desktop (x11)" "x11" "kde");
  services.desktopManager.plasma6.enable = selected "plasma";
  system.build = lib.optionalAttrs turnip {
    magicdeskTurnipProbe = pkgs.writeShellScript "probe-turnip" ''
      set -eu
      . ${graphicsProfile}
      exec ${pkgs.vulkan-tools}/bin/vulkaninfo --summary
    '';
  };
  # The minimal LXC profile disables desktop integration by default.
  xdg.autostart.enable = lib.mkOverride 900 graphical;
  xdg.icons.enable = lib.mkOverride 900 graphical;
  xdg.mime.enable = lib.mkOverride 900 graphical;
  xdg.sounds.enable = lib.mkOverride 900 graphical;
  # Android owns firmware and CPU power management, not this container.
  services.fwupd.enable = lib.mkOverride 900 false;
  services.power-profiles-daemon.enable = lib.mkOverride 900 false;
  users.users = lib.genAttrs settings.users (_: {
    isNormalUser = lib.mkDefault true;
    initialHashedPassword = lib.mkDefault "!";
  });
  i18n.defaultLocale = lib.mkIf (settings.locale != "keep") settings.locale;
  time.timeZone = lib.mkIf (settings.timezone != "keep") settings.timezone;
  fonts.packages = lib.optionals (settings.fonts != "keep") [ pkgs.dejavu_fonts ]
    ++ lib.optionals (settings.fonts == "cjk") [ pkgs.noto-fonts-cjk-sans ];
  programs.dconf.enable = lib.mkIf graphical true;
  services.dbus.enable = lib.mkIf graphical true;
  hardware.graphics = lib.mkIf graphical { enable = true; package = mesa; };
  environment.extraInit = lib.optionalString (settings.locale != "keep") ''
    unset LC_ALL
  '' + lib.optionalString graphical ''
    . /etc/profile.d/magicdesk-applications.sh
    . /etc/profile.d/magicdesk-graphics.sh
  '';
  services.pipewire.configPackages = lib.mkIf graphical [ tools ];
  environment.sessionVariables = lib.mkIf (graphical && config.services.flatpak.enable) {
    FLATPAK_TRIGGERSDIR = "${flatpakTriggers}";
  };
  systemd.services.flatpak-system-helper.environment = lib.mkIf (graphical && config.services.flatpak.enable) {
    FLATPAK_TRIGGERSDIR = "${flatpakTriggers}";
  };
  # The service module owns /etc/pipewire when enabled (for example by Plasma).
  # Other profiles still need client configuration, without starting a daemon.
  environment.etc = lib.mkIf graphical ((lib.optionalAttrs (!config.services.pipewire.enable) {
    "pipewire".source = "${tools}/share/pipewire";
  }) // {
    "wireplumber/wireplumber.conf.d/90-magicdesk-loop.conf".source = "${tools}/share/pipewire-loop.conf";
    "profile.d/magicdesk-applications.sh".text = ''
      export DISABLE_RTKIT=1
      export ALSA_PLUGIN_DIR=${pkgs.alsa-plugins}/lib/alsa-lib
    '' + lib.optionalString config.services.flatpak.enable ''
      export FLATPAK_TRIGGERSDIR=${flatpakTriggers}
    '';
    "asound.conf".text = ''
      pcm.!default { type pulse }
      ctl.!default { type pulse }
    '';
    "profile.d/magicdesk-graphics.sh".source = graphicsProfile;
    "magicdesk/root-session/autostart/xfce-polkit.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=XFCE PolKit
      Hidden=true
    '';
    "magicdesk/session/weston/weston.ini".text = ''
      [autolaunch]
      path=${pkgs.writeShellScript "magicdesk-desktop-ready" "exec ${tools}/bin/magicdesk-desktop-session --ready"}
    '';
  } // lib.optionalAttrs (selected "plasma" && (turnip || plasmaOpenGLOnly)) {
    "magicdesk/plasma-kwin.sh".text = ''
      kwin_prefix=${kwin}
      kwin_software_opengl=${if plasmaOpenGLOnly then "yes" else "no"}
    '';
  } // lib.optionalAttrs turnip {
    "shroot/render-node".text = "turnip-completion-v1\n";
    "magicdesk/mesa-prefix".text = "${mesa}\n";
  });
  # Stable XDG entry points for discovery without evaluating a login shell.
  system.activationScripts.magicdesk = lib.mkIf graphical {
    deps = [ "etc" ];
    text = ''
      mkdir -p /usr/share/X11 /usr/local/bin /usr/local/libexec
      for name in applications icons pixmaps; do
        ln -sfn /nix/var/nix/profiles/system/sw/share/$name /usr/share/$name
      done
      ln -sfn ${pkgs.xkeyboard-config}/share/X11/xkb /usr/share/X11/xkb
      ln -sfn ${tools}/bin/magicdesk-desktop-session /usr/local/bin/magicdesk-desktop-session
      ln -sfn ${tools}/bin/magicdesk-audio-session /usr/local/bin/magicdesk-audio-session
      ln -sfn ${tools}/bin/magicdesk-flatpak-gl /usr/local/bin/magicdesk-flatpak-gl
      if test -f ${tools}/libexec/magicdesk-mesa-probe; then
        ln -sfn ${tools}/libexec/magicdesk-mesa-probe /usr/local/libexec/magicdesk-mesa-probe
      else
        rm -f /usr/local/libexec/magicdesk-mesa-probe
      fi
      install -d -o root -g root -m 1777 /tmp/.X11-unix /tmp/.ICE-unix
    '';
  };
}
