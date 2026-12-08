{ inputs, ... }:
{
  flake.modules.nixos.desktop = {
    # Session (umbriel.service, umbriel-session.target), xdg-desktop-portal-umbriel
    # and its portal routing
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
      script = name: lib.getExe' pkgs.dotfiles-scripts.${name} name;
      spawn = cmd: "spawn ${cmd}";
      foot = lib.getExe' config.programs.foot.package "foot";
      noctalia = "${lib.getExe config.programs.noctalia.package} msg";
      panel = "${noctalia} panel-toggle";
      systemctl = lib.getExe' pkgs.systemd "systemctl";
      qalculate = lib.getExe' pkgs.qalculate-gtk "qalculate-gtk";

      workspaces = builtins.genList (i: toString (i + 1)) 9;

      # Usable while the session is locked
      locked = action: {
        inherit action;
        allow_when_locked = true;
      };
    in
    {
      imports = [ inputs.umbriel.homeModules.default ];

      # Services that belong to the session (Noctalia, udiskie, …) start with
      # Umbriel's session target, before XDG autostart apps.
      wayland.systemd.target = "umbriel-session.target";

      programs.umbriel = {
        enable = true;

        settings = {
          general.show_cheatsheet = false;

          # Colours from Noctalia's umbriel template. Its hook leaves this
          # read-only config alone because the include is already here, in the
          # form it writes.
          include.optional.files = [ "noctalia.toml" ];

          appearance = {
            corner_radius = 0;
            shadow.enabled = false;
            blur.enabled = false;
            tab_bar = {
              font = "JetBrainsMono Nerd Font 11";
              height = 20;
            };
          };

          animation.enabled = false;

          layout = {
            mode = "master";
            master.new_becomes_master = true;
          };

          input = {
            keyboard.layout = "es,us";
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
              match.app_id = "^dev[.]noctalia[.]Noctalia$";
              default_floating = true;
              default_floating_size_px = {
                width = 1020;
                height = 900;
              };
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

            # The master sits on the left, so this swaps a stack window into it
            "Mod+Shift+Return" = "window-swap-left";
            "Mod+Tab" = "workspace-focus-last";
            "Mod+Shift+R" = "config-reload";
            "Mod+Ctrl+Space" = spawn "${noctalia} keyboard-layout-cycle";

            "Mod+M" = "window-toggle-maximize";
            "Mod+Shift+Space" = "window-toggle-floating";
            "Mod+F" = "window-toggle-fullscreen";
            "Mod+0" = "overview-toggle";

            "Mod+Comma" = "output-focus-left";
            "Mod+Shift+Comma" = "window-move-to-output-left";
            "Mod+Period" = "output-focus-right";
            "Mod+Shift+Period" = "window-move-to-output-right";

            "Mod+Q" = "window-close";
            "Mod+Ctrl+Q" = spawn "${noctalia} session lock-and-suspend";
            "Mod+Ctrl+L" = spawn "${noctalia} session lock";

            "Mod+Return" = spawn foot;
            "Mod+B" = spawn (lib.getExe' config.programs.firefox.finalPackage "firefox");
            "Mod+Space" = spawn "${panel} launcher";
            "Mod+R" = spawn "${panel} control-center monitor";
            "Mod+I" = spawn "${noctalia} settings-toggle";
            "Mod+E" = spawn "${foot} -e ${lib.getExe' config.programs.yazi.package "yazi"}";
            "Mod+N" = spawn "${foot} -T neovim -e nvim";
            "Mod+P" = spawn "${panel} control-center audio";
            "Mod+C" = spawn qalculate;
            "Mod+H" = spawn "${foot} -T btop -e ${lib.getExe' config.programs.btop.package "btop"}";
            "Mod+A" = spawn "${panel} control-center bluetooth";
            "Mod+W" = spawn "${panel} control-center network";
            "Mod+V" = spawn "${panel} clipboard";
            "Mod+L" = spawn "${panel} session";
            "Mod+U" = spawn (script "updater");
            "Mod+Shift+W" = spawn "${panel} wallpaper";
            "Mod+Shift+E" = spawn "${panel} launcher /emo";
            "Mod+Shift+S" = spawn "${noctalia} screenshot-region";
            "Mod+S" = spawn "${noctalia} nightlight-toggle";
            "Mod+Shift+B" = spawn "${systemctl} --user restart noctalia.service";

            "XF86Calculator" = spawn qalculate;

            "XF86AudioRaiseVolume" = locked (spawn "${noctalia} volume-up");
            "XF86AudioLowerVolume" = locked (spawn "${noctalia} volume-down");
            "XF86AudioMute" = locked (spawn "${noctalia} volume-mute");
            "XF86AudioMicMute" = locked (spawn "${noctalia} mic-mute");
            "XF86MonBrightnessUp" = locked (spawn "${noctalia} brightness-up");
            "XF86MonBrightnessDown" = locked (spawn "${noctalia} brightness-down");
            "XF86KbdBrightnessUp" = locked (spawn "${noctalia} keyboard-backlight-up");
            "XF86KbdBrightnessDown" = locked (spawn "${noctalia} keyboard-backlight-down");
            "XF86AudioPlay" = locked (spawn "${noctalia} media toggle");
            "XF86AudioNext" = locked (spawn "${noctalia} media next");
            "XF86AudioPrev" = locked (spawn "${noctalia} media previous");

            # Mod+drag moves and Mod+right-drag resizes windows without a bind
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
