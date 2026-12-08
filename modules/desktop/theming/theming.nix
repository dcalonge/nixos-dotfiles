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
      templates = ./matugen/templates;

      matugenTargets = {
        # Quickshell watches this file and recolours itself
        quickshell = {
          input = "quickshell-colors.json";
          output = "${cfgHome}/quickshell/colors.json";
        };
        foot = {
          input = "foot-colors.ini";
          output = "${cfgHome}/foot/colors.ini";
          hook = "pkill -USR1 foot || true";
        };
        gtk3 = {
          input = "gtk3.css";
          output = "${cfgHome}/gtk-3.0/matugen-colors.css";
          hook = "pkill -f xdg-desktop-portal-gtk";
        };
        gtk4 = {
          input = "gtk4.css";
          output = "${cfgHome}/gtk-4.0/matugen-colors.css";
        };
        nvim = {
          input = "nvim.yaml";
          output = "${cfgHome}/nvim/lua/config/matugen-theme.yaml";
          hook = "pkill -USR1 nvim || true";
        };
        btop = {
          input = "btop.theme";
          output = "${cfgHome}/btop/themes/matugen.theme";
        };
        yazi = {
          input = "yazi.toml";
          output = "${cfgHome}/yazi/theme.toml";
        };
        zathura = {
          input = "zathurarc";
          output = "${cfgHome}/zathura/matugen-colors";
        };
        pywalfox = {
          input = "pywalfox-colors.json";
          output = "${config.xdg.cacheHome}/wal/colors.json";
          hook = "pywalfox update || true";
        };
        brave = {
          input = "brave-theme.json";
          output = "${cfgHome}/BraveSoftware/matugen-theme/manifest.json";
          hook = "brave-theme ${cfgHome}/BraveSoftware/matugen-theme";
        };
        mango = {
          input = "mango.conf";
          output = "${cfgHome}/mango/colors.conf";
          hook = "mmsg dispatch reload_config";
        };
      };

      matugenToml =
        name: output: hooks:
        (pkgs.formats.toml { }).generate name {
          config = {
            source_color_index = 0;
          };
          templates = lib.mapAttrs (
            _: t:
            {
              mode = "Dark";
              input_path = "${templates}/${t.input}";
              output_path = output t;
            }
            // lib.optionalAttrs (hooks && t ? hook) { post_hook = t.hook; }
          ) matugenTargets;
        };

      matugenConfig = matugenToml "matugen-config.toml" (t: t.output) true;

      seeds =
        pkgs.runCommand "matugen-seeds"
          {
            nativeBuildInputs = [ pkgs.matugen ];
            config = matugenToml "matugen-seeds.toml" (t: "@out@/${t.input}") false;
          }
          ''
            export HOME=$TMPDIR
            substitute $config config.toml --replace-fail @out@ $out
            matugen image ${./walls/wallhaven-j5wozy.jpg} --config config.toml --quiet
          '';
    in
    {
      home.packages = [
        pkgs.matugen
        pkgs.pywalfox-native
      ];

      xdg.configFile."matugen/config.toml".source = matugenConfig;
      xdg.configFile."matugen/themes".source = pkgs.callPackage ./_matugen-themes.nix { };

      # Not managed by Home Manager so matugen can rewrite them; seeded once.
      home.activation.seedMatugenColors = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        lib.concatStrings (
          lib.mapAttrsToList (_: t: ''
            if [ ! -e ${lib.escapeShellArg t.output} ]; then
              run install -Dm644 ${seeds}/${t.input} ${lib.escapeShellArg t.output}
            fi
          '') matugenTargets
        )
      );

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
            @import url("file://${cfgHome}/gtk-3.0/matugen-colors.css");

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
            @import url("file://${cfgHome}/gtk-4.0/matugen-colors.css");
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
