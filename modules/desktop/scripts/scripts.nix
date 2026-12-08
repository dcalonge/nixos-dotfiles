{ config, ... }:
let
  inherit (config) flakeDir;

  overlay =
    final: _prev:
    let
      script =
        name: runtimeInputs:
        final.writeShellApplication {
          inherit name runtimeInputs;
          text = builtins.replaceStrings [ "@flakeDir@" ] [ flakeDir ] (builtins.readFile ./${name}.sh);
          bashOptions = [ ];
        };
    in
    {
      dotfiles-scripts = with final; {
        brave-theme = script "brave-theme" [
          imagemagick
          jq
          coreutils
        ];
        screenshot = script "screenshot" [
          grim
          slurp
          wl-clipboard
          libnotify
          coreutils
        ];
        updater = script "updater" [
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
