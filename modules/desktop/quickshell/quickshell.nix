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
        configs.default = config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/desktop/quickshell/shell";
        systemd.enable = true;
      };

      home.packages = [
        pkgs.wlopm
        pkgs.qrencode
        pkgs.wlsunset
        pkgs.swaybg
      ];

      systemd.user.services.quickshell = {
        Unit = {
          PartOf = [ config.wayland.systemd.target ];
        };
        Service = {
          Environment = [
            "QS_FLAKE_DIR=${flakeDir}"
            "QS_ICON_THEME=${config.gtk.iconTheme.name}"
            "QSG_RENDER_LOOP=basic"
            "MALLOC_ARENA_MAX=2"
          ];
          UnsetEnvironment = [ "QT_QPA_PLATFORMTHEME" ];
        };
      };
    };
}
