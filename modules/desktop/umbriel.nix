{ inputs, ... }:
{
  flake.modules.nixos.desktop = {
    imports = [ inputs.umbriel.nixosModules.default ];

    programs.umbriel.enable = true;
  };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      workspaces = builtins.genList (i: toString (i + 1)) 9;

      script = name: lib.getExe' pkgs.dotfiles-scripts.${name} name;
      spawn = cmd: "spawn ${cmd}";
      foot = lib.getExe' config.programs.foot.package "foot";
      qs = "${lib.getExe' config.programs.quickshell.package "qs"} ipc call";
      ui = "${qs} ui toggle";
      systemctl = lib.getExe' pkgs.systemd "systemctl";
      qalculate = lib.getExe' pkgs.qalculate-gtk "qalculate-gtk";

      locked = action: {
        inherit action;
        allow_when_locked = true;
      };
    in
    {
      imports = [ inputs.umbriel.homeModules.default ];

      programs.umbriel = {
        enable = true;

        settings = {
          general = {
            show_cheatsheet = false;
            xwayland = false;
          };

          # Written at runtime by matugen and Quickshell's displays panel
          include.optional.files = [
            "colors.toml"
            "monitors.toml"
          ];

          animation.enabled = false;

          appearance = {
            border_width = 2;
            corner_radius = 0;
            drag_opacity = 1.0;
            blur.enabled = false;
            shadow.enabled = false;
            tab_bar = {
              font = "JetBrainsMono Nerd Font 11";
              height = 20;
              corner_radius = 0;
            };
          };

          layout = {
            mode = "master";
            gap = 8;
            master = {
              position = "left";
              default_width_fraction = 0.55;
              new_becomes_master = true;
            };
          };

          input = {
            keyboard = {
              layout = "es,us";
              repeat_rate = 25;
              repeat_delay = 600;
            };
            focus.follows_mouse = "sloppy";
            touchpad = {
              tap = true;
              tap_and_drag = true;
              drag_lock = "timeout";
              natural_scroll = true;
              disable_while_typing = true;
              left_handed = false;
              accel_profile = "adaptive";
              sensitivity = 0.0;
              scroll_method = "two_finger";
              click_method = "button_areas";
            };
          };

          window_rule = [
            {
              match.title = "^Open (File|Folder)";
              default_floating = true;
            }
            {
              match.app_id = "^(qalculate-gtk|zathura|imv|foot-floating)$";
              default_floating = true;
            }
            {
              match.app_id = "^dev[.]noctalia[.]UmbrielSharePicker$";
              default_floating = true;
              default_floating_size_px = {
                width = 800;
                height = 600;
              };
            }
          ];

          keybinds = {
            "Mod+Left" = "window-focus-left";
            "Mod+Right" = "window-focus-right";
            "Mod+Up" = "window-focus-previous";
            "Mod+Down" = "window-focus-next";

            "Mod+Shift+Left" = "window-swap-left";
            "Mod+Shift+Right" = "window-swap-right";
            "Mod+Shift+Up" = "window-swap-up";
            "Mod+Shift+Down" = "window-swap-down";

            "Mod+Plus" = "layout-master-count-increase";
            "Mod+Minus" = "layout-master-count-decrease";
            "Mod+Ctrl+Right" = "window-modify-primary-extent +0.05";
            "Mod+Ctrl+Left" = "window-modify-primary-extent -0.05";
            "Mod+Ctrl+Up" = "window-modify-secondary-extent +0.05";
            "Mod+Ctrl+Down" = "window-modify-secondary-extent -0.05";

            "Mod+Shift+Return" = "window-swap-left";
            "Mod+Tab" = "workspace-focus-last";
            "Mod+Shift+R" = "config-reload";
            "Mod+Ctrl+Space" = spawn "${qs} keys layout";

            "Mod+T" = "workspace-set-layout master";
            "Mod+M" = "window-toggle-maximize-to-edges";
            "Mod+Shift+Space" = "window-toggle-floating";
            "Mod+F" = "window-toggle-fullscreen";
            "Mod+0" = "overview-toggle";

            "Mod+Comma" = "output-focus-left";
            "Mod+Shift+Comma" = "window-move-to-output-left";
            "Mod+Period" = "output-focus-right";
            "Mod+Shift+Period" = "window-move-to-output-right";

            "Mod+Q" = "window-close";
            "Mod+Ctrl+Q" = spawn "${qs} lock suspend";
            "Mod+Ctrl+L" = spawn "${qs} lock lock";

            "Mod+Return" = spawn foot;
            "Mod+B" = spawn (lib.getExe' config.programs.firefox.finalPackage "firefox");
            "Mod+Space" = spawn "${ui} apps";
            "Mod+R" = spawn "${ui} displays";
            "Mod+E" = spawn "${foot} -e ${lib.getExe' config.programs.yazi.package "yazi"}";
            "Mod+N" = spawn "${foot} -T neovim -e nvim";
            "Mod+P" = spawn "${ui} audio";
            "Mod+C" = spawn qalculate;
            "Mod+H" = spawn "${foot} -T btop -e ${lib.getExe' config.programs.btop.package "btop"}";
            "Mod+A" = spawn "${ui} bluetooth";
            "Mod+W" = spawn "${ui} wifi";
            "Mod+V" = spawn "${ui} clipboard";
            "Mod+L" = spawn "${ui} power";
            "Mod+O" = spawn "${ui} system";
            "Mod+U" = spawn "${ui} updates";
            "Mod+Shift+W" = spawn "${ui} wallpaper";
            "Mod+Shift+E" = spawn "${ui} emoji";
            "Mod+Shift+S" = spawn (script "screenshot");
            "Mod+S" = spawn "${qs} nightlight toggle";
            "Mod+Shift+B" = spawn "${systemctl} --user restart quickshell.service";

            "XF86Calculator" = spawn qalculate;

            "XF86AudioRaiseVolume" = locked (spawn "${qs} keys volume up");
            "XF86AudioLowerVolume" = locked (spawn "${qs} keys volume down");
            "XF86AudioMute" = locked (spawn "${qs} keys volume mute");
            "XF86AudioMicMute" = locked (spawn "${qs} keys mic");
            "XF86MonBrightnessUp" = locked (spawn "${qs} keys brightness up");
            "XF86MonBrightnessDown" = locked (spawn "${qs} keys brightness down");
            "XF86KbdBrightnessUp" = locked (spawn "${qs} keys keyboardBacklight up");
            "XF86KbdBrightnessDown" = locked (spawn "${qs} keys keyboardBacklight down");
            "XF86AudioPlay" = locked (spawn "${qs} keys media play-pause");
            "XF86AudioNext" = locked (spawn "${qs} keys media next");
            "XF86AudioPrev" = locked (spawn "${qs} keys media previous");
            "Caps_Lock" = spawn "${qs} keys capsLock";
            "Num_Lock" = spawn "${qs} keys numLock";

            "Mod+MouseMiddle" = "window-toggle-floating";
          }
          // lib.listToAttrs (
            lib.concatMap (n: [
              (lib.nameValuePair "Mod+${n}" "workspace-switch --index ${n}")
              (lib.nameValuePair "Mod+Shift+${n}" "window-move-to-workspace --index ${n}")
            ]) workspaces
          );
        };
      };
    };
}
