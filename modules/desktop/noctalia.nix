{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
      pkgs,
      ...
    }:
    let
      # Plugins kept in this repo, served to Noctalia as a read-only path source
      plugins = pkgs.runCommand "noctalia-plugins" { } ''
        cp -r ${./noctalia-plugins} $out
        chmod -R u+w $out
        substituteInPlace $out/updates/service.luau --replace-fail @flakeDir@ ${flakeDir}
      '';

      walls = "${config.home.homeDirectory}/Pictures/walls";
      wallpaper = "${walls}/a06.Athena_appearing_to_Odysseus_to_reveal_the_Island_of_Ithaca_by_Giuseppe_Bottani.jpg";
    in
    {
      imports = [ inputs.noctalia.homeModules.default ];

      programs.noctalia = {
        enable = true;
        systemd.enable = true;

        # Commands the updates plugin runs
        extraPackages = with pkgs.dotfiles-scripts; [
          updates
          updater
        ];

        # Defaults for ~/.config/noctalia/config.toml, validated at build time.
        # Changes made in Noctalia's settings window go to
        # ~/.local/state/noctalia/settings.toml and take precedence.
        settings = {
          audio.enable_volume_sounds = false;

          bar.default = {
            capsule_radius = 0;
            start = [ "workspaces" ];
            center = [
              "clock"
              "weather"
              "updates"
            ];
            end = [
              "tray"
              "network"
              "bluetooth"
              "volume"
              "brightness"
              "battery"
            ];
            font_family = "JetBrainsMono Nerd Font";
            hover_highlight = false;
            margin_ends = 0;
            radius = 0;
            shadow = false;
            thickness = 24;
            widget_spacing = 10;
          };

          control_center = {
            show_shortcut_labels = false;
            sidebar_section = "none";
            media.show_visualizer = false;
          };

          desktop_widgets.enabled = false;

          hot_corners = {
            top_left.action = "control_center";
            top_right.action = "launcher";
          };

          idle = {
            behavior_order = [
              "lock"
              "screen-off"
              "lock-and-suspend"
            ];
            behavior = {
              lock = {
                action = "lock";
                enabled = false;
                timeout = 600.0;
              };
              lock-and-suspend = {
                action = "lock_and_suspend";
                enabled = true;
                timeout = 300.0;
              };
              screen-off = {
                action = "screen_off";
                enabled = false;
                timeout = 660.0;
              };
            };
          };

          location.address = "Soria";

          lockscreen.dnd = true;

          osd.background_opacity = 1.0;

          plugins = {
            enabled = [ "dcalonge/updates" ];
            # Listing sources replaces the defaults, so official and community
            # are listed again
            source = [
              {
                name = "official";
                kind = "git";
                location = "https://github.com/noctalia-dev/official-plugins";
                enabled = true;
              }
              {
                name = "community";
                kind = "git";
                location = "https://github.com/noctalia-dev/community-plugins";
                enabled = true;
              }
              {
                name = "dotfiles";
                kind = "path";
                location = "${plugins}";
                enabled = true;
              }
            ];
          };

          shell = {
            button_borders = false;
            card_borders = false;
            corner_radius_scale = 0.0;
            font_family = "JetBrainsMono Nerd Font";
            polkit_agent = true;
            popup_borders = false;
            settings_expand_all_groups = true;
            show_close_buttons = false;
            # Apps started from Noctalia survive restarting its service
            launch_apps_as_systemd_services = true;

            launcher = {
              categories = false;
              layout = "simple";
            };

            panel = {
              control_center_placement = "floating";
              open_near_click_control_center = true;
              open_near_click_session = true;
              session_placement = "floating";
            };

            screenshot = {
              directory = "${config.home.homeDirectory}/Pictures/Screenshots";
              skip_annotate_on_copy_save = true;
            };

            session.show_shortcuts = false;

            shadow.alpha = 1.0;
          };

          theme = {
            builtin = "Kanagawa";
            source = "wallpaper";
          };

          wallpaper = {
            directory = walls;
            default.path = wallpaper;
            last.path = wallpaper;
            monitors.HDMI-A-1.path = wallpaper;
          };

          widget = {
            battery = {
              display_mode = "graphic";
              hide_when_plugged = true;
            };
            brightness.show_label = false;
            clock.format = "{:%B %d %H:%M}";
            network.show_label = false;
            updates.type = "dcalonge/updates:updates";
            tray = {
              drawer = true;
              peek = true;
              peek_delay_ms = 75;
            };
            volume.show_label = false;
            weather.show_condition = false;
            workspaces = {
              hide_when_empty = true;
              occupied_color = "primary_container";
              show_tooltip = false;
              style = "minimal";
            };
          };
        };
      };
    };
}
