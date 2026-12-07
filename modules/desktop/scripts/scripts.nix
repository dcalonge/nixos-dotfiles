{ config, ... }:
let
  inherit (config) flakeDir;

  overlay =
    final: _prev:
    let
      scriptExcluding =
        excludeShellChecks: name: runtimeInputs:
        final.writeShellApplication {
          inherit name runtimeInputs excludeShellChecks;
          text = builtins.replaceStrings [ "@flakeDir@" ] [ flakeDir ] (builtins.readFile ./${name}.sh);
          bashOptions = [ ];
        };
      script = scriptExcluding [ ];
    in
    {
      dotfiles-scripts = with final; {
        brave-theme = script "brave-theme" [
          imagemagick
          jq
          coreutils
        ];
        caps-lock = script "caps-lock" [
          libnotify
          gnugrep
          coreutils
        ];
        change-brightness = script "change-brightness" [
          brightnessctl
          libnotify
        ];
        change-volume = script "change-volume" [
          wireplumber
          libnotify
          gawk
        ];
        keyboard-backlight = script "keyboard-backlight" [
          brightnessctl
          libnotify
          coreutils
        ];
        kb-layout = script "kb-layout" [
          mango
          jq
          libnotify
          coreutils
        ];
        mute-mic = script "mute-mic" [
          wireplumber
          libnotify
          gnugrep
        ];
        screenshot = script "screenshot" [
          grim
          slurp
          wl-clipboard
          libnotify
          coreutils
        ];
        toggle-wlsunset = script "toggle-wlsunset" [ systemd ];
        updater = scriptExcluding [ "SC2016" ] "updater" [
          foot
          git
          nh
        ];
        updates = script "updates" [
          git
          jq
          coreutils
          gnused
        ];
      };
    };
in
{
  flake.modules.nixos.desktop = {
    nixpkgs.overlays = [ overlay ];
  };

  flake.modules.homeManager.desktop =
    { pkgs, ... }:
    {
      home.packages = builtins.attrValues pkgs.dotfiles-scripts;
    };
}
