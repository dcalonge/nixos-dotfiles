{
  flake.modules.nixos.desktop.security.pam.services.quickshell = { };

  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
      pkgs,
      ...
    }:
    {
      programs.quickshell = {
        enable = true;
        configs.default = ./shell;
        systemd.enable = true;
      };

      home.packages = [ pkgs.glib ];

      systemd.user.services.quickshell = {
        Unit = {
          PartOf = [ config.wayland.systemd.target ];
          X-Restart-Triggers = [ "${./shell}" ];
        };
        Service = {
          Environment = [
            "QS_FLAKE_DIR=${flakeDir}"
            "QS_ICON_THEME=${config.gtk.iconTheme.name}"
          ];
          UnsetEnvironment = [ "QT_QPA_PLATFORMTHEME" ];
        };
      };
    };
}
