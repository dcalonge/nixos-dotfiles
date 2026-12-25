{ config, ... }:
let
  inherit (config) flakeDir;

  overlay =
    final: _prev:
    let
      nhExe = final.lib.getExe' final.nh "nh";
      script =
        name: runtimeInputs:
        final.writeShellApplication {
          inherit name runtimeInputs;
          text = builtins.replaceStrings [ "@flakeDir@" ] [ flakeDir ] (builtins.readFile ./${name}.sh);
          bashOptions = [ ];
        };
      updater-root = final.writeShellApplication {
        name = "updater-root";
        runtimeInputs = [
          final.python3
          final.coreutils
        ];
        text = ''
          exec python3 -u ${./updater.py} --root ${nhExe} "$@"
        '';
        bashOptions = [ ];
      };
    in
    {
      dotfiles-scripts = with final; {
        screenshot = script "screenshot" [
          grim
          slurp
          wl-clipboard
          libnotify
          coreutils
        ];
        updater = final.writeShellApplication {
          name = "updater";
          runtimeInputs = [
            git
            nh
            python3
          ];
          text = ''
            exec python3 -u ${./updater.py} "${flakeDir}" ${updater-root}/bin/updater-root ${nhExe} "$@"
          '';
          bashOptions = [ ];
        };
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
