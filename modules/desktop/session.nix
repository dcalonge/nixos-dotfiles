{ config, ... }:
let
  inherit (config) username;
in
{
  flake.modules.nixos.desktop = {
    security.polkit.enable = true;

    # tty1 asks only for the password; the login shell then starts Mango
    services.getty = {
      loginOptions = "-- ${username}";
      extraArgs = [
        "--skip-login"
        "--noreset"
      ];
    };
  };

  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
      lib,
      pkgs,
      ...
    }:
    let
      wallpaper = "${config.home.homeDirectory}/Pictures/wallpaper";
    in
    {
      home.file."Pictures/walls".source =
        config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/desktop/theming/walls";

      home.activation.seedWallpaper = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [ ! -e ${wallpaper} ]; then
          run ln -sfn ${./theming/walls/wallhaven-j5wozy.jpg} ${wallpaper}
        fi
      '';

      home.sessionVariables = {
        GRIM_DEFAULT_DIR = "${config.home.homeDirectory}/Pictures/Screenshots/";
        ELECTRON_OZONE_PLATFORM_HINT = "auto";
        XDG_CURRENT_DESKTOP = "mango";
        XDG_SESSION_TYPE = "wayland";
        XDG_SESSION_DESKTOP = "mango";
        QT_QPA_PLATFORM = "wayland";
        QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
      };

      home.packages = with pkgs; [
        wl-clipboard
        wlr-randr
        grim
        slurp
        brightnessctl
        xdg-utils
        qalculate-gtk
      ];

      programs.bash = {
        enable = true;
        profileExtra = ''
          if [ -z "$WAYLAND_DISPLAY" ] && [ -n "$XDG_VTNR" ] && [ "$XDG_VTNR" -eq 1 ]; then
            exec ${lib.getExe' config.wayland.windowManager.mango.package "mango"} >"$HOME/.mango.log" 2>&1
          fi
        '';
      };

      services.cliphist.enable = true;

      services.udiskie = {
        enable = true;
        automount = true;
        notify = true;
        tray = "never";
      };
    };
}
