{
  flake.modules.nixos.desktop = {
    programs.dconf.enable = true;
  };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfgHome = config.xdg.configHome;
      pkill = lib.getExe' pkgs.procps "pkill";
      noctaliaTemplates = "${config.programs.noctalia.package}/share/noctalia/assets/templates";
    in
    {
      # Noctalia renders its palette into these files whenever it changes. The
      # app configs here are read-only and only include them, so every built-in
      # or community hook finds its include already in place and leaves the
      # config alone.
      programs.noctalia.settings.theme.templates = {
        enable_builtin_templates = true;
        builtin_ids = [
          "foot"
          "gtk3"
          "gtk4"
          "btop"
        ];

        enable_community_templates = true;
        community_ids = [
          "pywalfox"
          "yazi"
          "zathura"
        ];

        user = {
          # Noctalia's own Mango template; its hook expects `source=`, which
          # fails Mango's config check while the file doesn't exist yet
          mango = {
            input_path = "${noctaliaTemplates}/mango/mango.conf";
            output_path = "$XDG_CONFIG_HOME/mango/noctalia.conf";
            post_hook = "${lib.getExe' config.wayland.windowManager.mango.package "mmsg"} dispatch reload_config";
          };
          neovim = {
            input_path = "${./templates/nvim.yaml}";
            output_path = "$XDG_CONFIG_HOME/nvim/lua/config/noctalia-theme.yaml";
            post_hook = "${pkill} -USR1 nvim || true";
          };
        };
      };

      gtk = {
        enable = true;
        theme = {
          name = "adw-gtk3-dark";
          package = pkgs.adw-gtk3;
        };
        iconTheme = {
          name = "Adwaita";
          package = pkgs.adwaita-icon-theme;
        };
        cursorTheme = {
          name = "Adwaita";
          package = pkgs.adwaita-icon-theme;
          size = 24;
        };
        font = {
          name = "JetBrainsMono Nerd Font";
          size = 11;
        };
        colorScheme = "dark";

        gtk3 = {
          extraConfig = {
            gtk-sound-theme-name = "freedesktop";
            gtk-enable-event-sounds = 1;
            gtk-enable-input-feedback-sounds = 0;
            gtk-error-bell = 1;
            gtk-xft-antialias = 1;
            gtk-xft-hinting = 1;
            gtk-xft-hintstyle = "hintslight";
            gtk-xft-rgba = "rgb";
          };
          extraCss = ''
            @import url("file://${cfgHome}/gtk-3.0/noctalia.css");

            /* No (default) title bar on wayland */
            headerbar.default-decoration {
              /* You may need to tweak these values depending on your GTK theme */
              margin-bottom: 50px;
              margin-top: -100px;
            }

            /* rm -rf window shadows */
            window.csd,             /* gtk4? */
            window.csd decoration { /* gtk3 */
              box-shadow: none;
            }
          '';
          bookmarks = [
            "file://${config.home.homeDirectory}/Pictures Pictures"
            "file://${config.home.homeDirectory}/mis_repos mis_repos"
            "file://${config.home.homeDirectory}/Downloads Downloads"
            "file:///media media"
          ];
        };

        gtk4 = {
          theme = null;
          extraConfig = {
            gtk-sound-theme-name = "freedesktop";
            gtk-error-bell = 1;
          };
          extraCss = ''
            @import url("file://${cfgHome}/gtk-4.0/noctalia.css");
          '';
        };
      };

      dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";

      home.pointerCursor = {
        enable = true;
        name = "Adwaita";
        package = pkgs.adwaita-icon-theme;
        size = 24;
        gtk.enable = true;
      };

      qt = {
        enable = true;
        platformTheme.name = "gtk3";
      };
    };
}
