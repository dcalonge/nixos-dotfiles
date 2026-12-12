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

        extraPackages = with pkgs.dotfiles-scripts; [
          updates
          updater
        ];

        settings = {
          audio.enable_volume_sounds = false;

          bar.default = {
            start = [ "workspaces" ];
            center = [
              "clock"
              "weather"
              "updates"
            ];
            end = [
              "privacy"
              "notifications"
              "tray"
              "network"
              "bluetooth"
              "volume"
              "brightness"
              "battery"
              "session"
            ];
            compositor_blur = false;
            dead_zone.actions = {
              left = "panel-toggle control-center home";
              scroll_up = "workspace-switch prev";
              scroll_down = "workspace-switch next";
            };
            font_family = "JetBrainsMono Nerd Font";
            hover_highlight = true;
            margin_ends = 0;
            radius = 0;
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

          lockscreen = {
            dnd = true;
            blur_intensity = 0.0;
            transition = [ "fade" ];
            transition_duration = 500;
          };

          osd.kinds.media = false;

          plugins = {
            enabled = [
              "dcalonge/updates"
              "prponkshe/umbriel-displays"
            ];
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

          plugin_settings."prponkshe/umbriel-displays" = {
            panel_placement = "floating";
            advanced_position = "auto";
            arrange_position = "auto";
          };

          shell = {
            setup_wizard_enabled = false;
            corner_radius_scale = 0.0;
            font_family = "JetBrainsMono Nerd Font";
            polkit_agent = true;
            settings_expand_all_groups = true;
            show_close_buttons = false;
            launch_apps_as_systemd_services = true;

            launcher = {
              categories = false;
              layout = "simple";
            };

            panel = {
              control_center_placement = "floating";
              launcher_position = "auto";
              clipboard_position = "auto";
              polkit_position = "auto";
              clipboard_placement = "floating";
              polkit_placement = "floating";
              open_near_click_control_center = true;
              open_near_click_session = true;
              session_placement = "floating";
              wallpaper_placement = "floating";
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
            transition = [ "fade" ];
          };

          widget = {
            battery = {
              display_mode = "graphic";
              hide_when_plugged = true;
            };
            brightness.show_label = false;
            clock.format = "{:%B %d %H:%M}";
            network.show_label = false;
            notifications.hide_when_no_unread = true;
            privacy.hide_inactive = true;
            updates.type = "dcalonge/updates:updates";
            tray = {
              drawer = true;
              detached_panel = true;
              peek = true;
              peek_delay_ms = 75;
            };
            volume.show_label = false;
            weather.show_condition = false;
            workspaces = {
              hide_when_empty = true;
              occupied_color = "outline_variant";
              change_color_on_hover = true;
              show_tooltip = false;
              style = "minimal";
            };
          };
        };
      };
    };
}
