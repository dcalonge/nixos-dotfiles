{ inputs, ... }:
{
  flake.modules.nixos.desktop =
    { lib, ... }:
    {
      # programs.xwayland stays off: its package has to be compiled locally
      programs.mango.enable = true;
      services.graphical-desktop.enable = true;

      # Same routing as the Arch mango-portals.conf; the portals come from programs.mango
      xdg.portal.config.mango = lib.mkForce {
        default = [
          "gtk"
          "wlr"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
        "org.freedesktop.impl.portal.Access" = [ "gtk" ];
        "org.freedesktop.impl.portal.Notification" = [ "gtk" ];
        "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
      };
    };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      tags = builtins.genList (i: toString (i + 1)) 9;
      vts = builtins.genList (i: toString (i + 1)) 12;

      script = name: lib.getExe' pkgs.dotfiles-scripts.${name} name;
      foot = lib.getExe' config.programs.foot.package "foot";
      noctalia = "${lib.getExe config.programs.noctalia.package} msg";
      panel = "${noctalia} panel-toggle";
      systemctl = lib.getExe' pkgs.systemd "systemctl";
      qalculate = lib.getExe' pkgs.qalculate-gtk "qalculate-gtk";
    in
    {
      imports = [ inputs.mango.hmModules.mango ];

      wayland.windowManager.mango = {
        enable = true;
        package = pkgs.mango;

        systemd = {
          enable = true;
          variables = [ "--all" ];
        };

        # Must be non-empty, or the module skips the systemd session startup
        autostart_sh = "true";

        settings = {
          xwayland_persistence = 0;

          animations = 0;
          layer_animations = 0;
          border_px = 2;
          monocle_no_border = 1;
          gap_inner_horizontal = 8;
          gap_inner_vertical = 8;
          gap_outer_horizontal = 8;
          gap_outer_vertical = 8;
          smart_gaps = 0;
          monocle_no_gap = 1;
          sloppy_focus = 1;

          tab_bar_decorate_font_desc = "JetBrainsMono Nerd Font 11";
          tab_bar_height = 20;
          tab_bar_decorate_border_width = 0;
          tab_bar_decorate_corner_radius = 0;

          tag_num = 9;
          default_master_factor = 0.55;
          default_master_count = 1;
          new_is_master = 1;

          window_rule = [
            "title:Open File,is_floating:1"
            "title:Open Folder,is_floating:1"
            "app_id:qalculate-gtk,is_floating:1"
            "app_id:zathura,is_floating:1"
            "app_id:imv,is_floating:1"
            "app_id:foot-floating,is_floating:1"
          ];

          repeat_rate = 25;
          repeat_delay = 600;
          xkb_rules_layout = "es,us";

          disable_trackpad = 0;
          tap_to_click = 1;
          tap_and_drag = 1;
          drag_lock = 1;
          trackpad_natural_scrolling = 1;
          trackpad_disable_while_typing = 1;
          trackpad_left_handed = 0;
          trackpad_middle_button_emulation = 0;
          trackpad_scroll_method = 1;
          trackpad_click_method = 0;
          trackpad_send_events_mode = 0;
          trackpad_accel_profile = 2;
          trackpad_accel_speed = 0.0;
          button_map = 0;

          bind = [
            "SUPER,Left,focusdir,left"
            "SUPER,Right,focusdir,right"
            "SUPER,Up,focusstack,prev"
            "SUPER,Down,focusstack,next"

            "SUPER+SHIFT,Left,exchange_client,left"
            "SUPER+SHIFT,Right,exchange_client,right"
            "SUPER+SHIFT,Up,exchange_client,up"
            "SUPER+SHIFT,Down,exchange_client,down"

            "SUPER,plus,incnmaster,+1"
            "SUPER,minus,incnmaster,-1"
            "SUPER+CTRL,Right,setmfact,+0.05"
            "SUPER+CTRL,Left,setmfact,-0.05"

            "SUPER+SHIFT,Return,zoom"
            "SUPER,Tab,view,-1"
            "SUPER+SHIFT,r,reload_config"
            "SUPER+CTRL,space,spawn,${noctalia} keyboard-layout-cycle"

            "SUPER,t,setlayout,tile"
            "SUPER,m,setlayout,monocle"
            "SUPER+SHIFT,space,togglefloating"
            "SUPER,f,togglefullscreen"

            "SUPER,0,view,0"
            "SUPER+SHIFT,equal,tag,0"
          ]
          ++ builtins.concatMap (n: [
            "SUPER,${n},view,${n}"
            "SUPER+CTRL,${n},toggleview,${n}"
            "SUPER+SHIFT,${n},tag,${n}"
            "SUPER+CTRL+SHIFT,${n},toggletag,${n}"
          ]) tags
          ++ [
            "SUPER,comma,focusmon,left"
            "SUPER+SHIFT,comma,tagmon,left"
            "SUPER,period,focusmon,right"
            "SUPER+SHIFT,period,tagmon,right"

            "SUPER,q,killclient"
            "SUPER+CTRL,q,spawn,${noctalia} session lock-and-suspend"
            "SUPER+CTRL,l,spawn,${noctalia} session lock"

            "SUPER,Return,spawn,${foot}"
            "SUPER,b,spawn,${lib.getExe' config.programs.firefox.finalPackage "firefox"}"
            "SUPER,Space,spawn,${panel} launcher"
            "SUPER,r,spawn,${panel} control-center monitor"
            "SUPER,i,spawn,${noctalia} settings-toggle"
            "SUPER,e,spawn,${foot} -e ${lib.getExe' config.programs.yazi.package "yazi"}"
            "SUPER,n,spawn,${foot} -T neovim -e nvim"
            "SUPER,p,spawn,${panel} control-center audio"
            "SUPER,c,spawn,${qalculate}"
            "SUPER,h,spawn,${foot} -T btop -e ${lib.getExe' config.programs.btop.package "btop"}"
            "SUPER,a,spawn,${panel} control-center bluetooth"
            "SUPER,w,spawn,${panel} control-center network"
            "SUPER,v,spawn,${panel} clipboard"
            "SUPER,l,spawn,${panel} session"
            "SUPER,u,spawn,${script "updater"}"
            "SUPER+SHIFT,w,spawn,${panel} wallpaper"
            "SUPER+SHIFT,e,spawn,${panel} launcher /emo"
            "SUPER+SHIFT,s,spawn,${noctalia} screenshot-region"
            "SUPER,s,spawn,${noctalia} nightlight-toggle"
            "SUPER+SHIFT,b,spawn,${systemctl} --user restart noctalia.service"

            "NONE,XF86Calculator,spawn,${qalculate}"
          ]
          ++ map (n: "CTRL+ALT,F${n},chvt,${n}") vts;

          bindl = [
            "NONE,XF86AudioRaiseVolume,spawn,${noctalia} volume-up"
            "NONE,XF86AudioLowerVolume,spawn,${noctalia} volume-down"
            "NONE,XF86AudioMute,spawn,${noctalia} volume-mute"
            "NONE,XF86AudioMicMute,spawn,${noctalia} mic-mute"
            "NONE,XF86MonBrightnessUp,spawn,${noctalia} brightness-up"
            "NONE,XF86MonBrightnessDown,spawn,${noctalia} brightness-down"
            "NONE,XF86KbdBrightnessUp,spawn,${noctalia} keyboard-backlight-up"
            "NONE,XF86KbdBrightnessDown,spawn,${noctalia} keyboard-backlight-down"
            "NONE,XF86AudioPlay,spawn,${noctalia} media toggle"
            "NONE,XF86AudioNext,spawn,${noctalia} media next"
            "NONE,XF86AudioPrev,spawn,${noctalia} media previous"
          ];

          mousebind = [
            "SUPER,btn_left,moveresize,curmove"
            "SUPER,btn_middle,togglefloating"
            "SUPER+CTRL,btn_left,moveresize,curresize"
          ];

          # Colours from Noctalia's mango template. Its hook only leaves this
          # read-only config alone if it finds a plain `source=` line; Mango
          # just logs a missing file (until Noctalia first writes it) and
          # reloads once it appears.
          source = [ "~/.config/mango/noctalia.conf" ];
          # Optional hand-kept monitor layout (Noctalia doesn't arrange outputs)
          source_optional = [ "~/.config/mango/monitors.conf" ];
        };

        bottomPrefixes = [ "source" ];
      };
    };
}
