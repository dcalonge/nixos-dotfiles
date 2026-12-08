{
  flake.modules.nixos.desktop = {
    security.polkit.enable = true;
  };

  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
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

      # start-umbriel loads the login shell's profile, which brings these and
      # the other Home Manager session variables into the session
      programs.bash.enable = true;

      services.udiskie = {
        enable = true;
        automount = true;
        notify = true;
        tray = "never";
      };
    };
}
