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
    in
    {
      # Noctalia renders its palette into these files whenever it changes:
      # built-in templates from Noctalia itself and community ones fetched from
      # github.com/noctalia-dev/community-templates. The app configs here are
      # read-only and already include those files, so each template's hook
      # finds its include in place and only reloads the app.
      programs.noctalia = {
        settings.theme.templates = {
          enable_builtin_templates = true;
          builtin_ids = [
            "foot"
            "gtk3"
            "gtk4"
            "qt"
            "btop"
            "umbriel"
          ];

          enable_community_templates = true;
          community_ids = [
            "pywalfox"
            "brave-origin"
            "neovim"
            "yazi"
            "zathura"
          ];
        };

        # The brave-origin hook draws the theme's images with Pillow
        extraPackages = [ (pkgs.python3.withPackages (ps: [ ps.pillow ])) ];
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

      # qt5ct/qt6ct load the palette Noctalia's qt template writes
      qt = {
        enable = true;
        platformTheme.name = "qtct";
      }
      // lib.genAttrs [ "qt5ctSettings" "qt6ctSettings" ] (
        name:
        let
          qtct = lib.removeSuffix "Settings" name;
        in
        {
          Appearance = {
            style = "Fusion";
            icon_theme = config.gtk.iconTheme.name;
            custom_palette = true;
            color_scheme_path = "${cfgHome}/${qtct}/colors/noctalia.conf";
          };
        }
      );
    };
}
