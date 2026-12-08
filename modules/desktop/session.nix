{ config, ... }:
let
  inherit (config) username;
in
{
  flake.modules.nixos.desktop = {
    security.polkit.enable = true;

    # tty1 asks only for the password; the login shell then starts Umbriel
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
    {
      home.file."Pictures/walls".source =
        config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/desktop/walls";

      home.sessionVariables = {
        ELECTRON_OZONE_PLATFORM_HINT = "auto";
        QT_QPA_PLATFORM = "wayland";
        QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
      };

      home.packages = with pkgs; [
        wl-clipboard
        wlr-randr
        xdg-utils
        qalculate-gtk
      ];

      programs.bash = {
        enable = true;
        profileExtra = ''
          # start-umbriel re-runs this login shell once (UMBRIEL_LOGIN_REENTRY)
          # to load the profile; that pass must not start it again
          if [ -z "$WAYLAND_DISPLAY" ] && [ -z "$UMBRIEL_LOGIN_REENTRY" ] && [ -n "$XDG_VTNR" ] && [ "$XDG_VTNR" -eq 1 ]; then
            exec ${lib.getExe' config.programs.umbriel.package "start-umbriel"}
          fi
        '';
      };

      services.udiskie = {
        enable = true;
        automount = true;
        notify = true;
        tray = "never";
      };
    };
}
