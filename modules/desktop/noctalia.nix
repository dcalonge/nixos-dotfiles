{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    { config, ... }:
    let
      walls = "${config.home.homeDirectory}/Pictures/walls";
      wallpaper = "${walls}/a06.Athena_appearing_to_Odysseus_to_reveal_the_Island_of_Ithaca_by_Giuseppe_Bottani.jpg";
    in
    {
      imports = [ inputs.noctalia.homeModules.default ];

      programs.noctalia = {
        enable = true;
        systemd.enable = true;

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

          lockscreen_widgets = {
            schema_version = 2;
            widget_order = [ "lockscreen-login-box@HDMI-A-1" ];
            grid = {
              cell_size = 16;
              major_interval = 4;
              visible = true;
            };
            widget."lockscreen-login-box@HDMI-A-1" = {
              type = "login_box";
              output = "HDMI-A-1";
              box_height = 196.0;
              box_width = 810.0;
              cx = 960.0;
              cy = 908.0;
              placement_height = 1080.0;
              placement_width = 1920.0;
              rotation = 0.0;
              settings = {
                background_color = "surface_container";
                background_opacity = 0.88;
                background_radius = 12.0;
                center_password_text = false;
                input_opacity = 1.0;
                input_radius = 6.0;
                layout = "regular";
                show_caps_lock = true;
                show_keyboard_layout = true;
                show_login_button = true;
                show_media = true;
                show_media_controls = true;
                show_password_reveal = true;
                show_session_buttons = true;
                show_unlock_hint = true;
                show_weather = true;
              };
            };
          };

          osd.background_opacity = 1.0;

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
