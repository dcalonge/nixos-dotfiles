{ config, ... }:
let
  inherit (config) username;
in
{
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      services.displayManager.noctalia-greeter = {
        enable = true;
        passwordlessSyncUsers = [ username ];
        cursorTheme = {
          package = pkgs.adwaita-icon-theme;
          name = "Adwaita";
        };
        settings = {
          user.default = username;
          appearance = {
            hide_logo = true;
            scheme_selector_position = "hidden";
          };
          keyboard.layout = "es,us";
          cursor.size = 24;
        };
      };
    };

  flake.modules.homeManager.desktop =
    { config, lib, ... }:
    {
      programs.noctalia.settings = {
        shell.greeter_sync.auto_sync = true;
        hooks.started = "${lib.getExe config.programs.noctalia.package} msg greeter-sync";
      };
    };
}
