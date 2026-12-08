{ config, ... }:
let
  inherit (config) username;
in
{
  # Noctalia Greeter on greetd: it lists the installed sessions (Umbriel) and
  # starts the one picked after logging in.
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      services.displayManager.noctalia-greeter = {
        enable = true;
        # Noctalia copies its wallpaper and colours to the greeter without a
        # password prompt
        passwordlessSyncUsers = [ username ];
        cursorTheme = {
          package = pkgs.adwaita-icon-theme;
          name = "Adwaita";
        };
        settings = {
          # Straight to the password step, as the old tty1 login did
          user.default = username;
          keyboard.layout = "es,us";
          cursor.size = 24;
        };
      };
    };

  flake.modules.homeManager.desktop =
    { config, lib, ... }:
    {
      programs.noctalia.settings = {
        # Sync the wallpaper, colours, font and monitor layout to the greeter
        # whenever they change in the session
        shell.greeter_sync.auto_sync = true;
        # and once at every login, since auto-sync only reacts to changes: a
        # fresh install or a wallpaper changed in Nix wouldn't reach it otherwise
        hooks.started = "${lib.getExe config.programs.noctalia.package} msg greeter-sync";
      };
    };
}
