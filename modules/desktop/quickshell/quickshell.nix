{
  flake.modules.nixos.desktop.security.pam.services.quickshell = { };

  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
      lib,
      pkgs,
      ...
    }:
    {
      programs.quickshell = {
        enable = true;
        configs.default = ./shell;
        systemd.enable = true;
      };

      home.packages = [
        pkgs.wlopm
        pkgs.qrencode
        pkgs.wlsunset
      ];

      xdg.desktopEntries.quickshell-settings = {
        name = "Settings";
        genericName = "System settings";
        exec = "${lib.getExe' config.programs.quickshell.package "qs"} ipc call settings open";
        icon = "preferences-system";
        categories = [ "Settings" ];
      };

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
