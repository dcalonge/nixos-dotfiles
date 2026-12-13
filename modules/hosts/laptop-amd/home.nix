{ config, ... }:
{
  flake.modules.nixos.laptop-amd.home-manager.users.${config.username} =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      umbriel = lib.getExe' config.programs.umbriel.package "umbriel";
      monitors = "${config.xdg.configHome}/umbriel/monitors.toml";
      defaultMonitors = pkgs.writeText "umbriel-monitors.toml" ''
        [output."eDP-1"]
        scale = 1.2
      '';
    in
    {
      programs.mpv.config.hwdec = "vulkan";

      # Seed default built-in display scale once so DisplaysPanel can overwrite it
      home.activation.seedUmbrielMonitors = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [ ! -e ${lib.escapeShellArg monitors} ]; then
          run install -Dm644 ${defaultMonitors} ${lib.escapeShellArg monitors}
        fi
      '';

      programs.umbriel.settings = {
        events = {
          lid_close = "${umbriel} msg output-disable eDP-1";
          lid_open = "${umbriel} msg output-enable eDP-1";
        };
      };
    };
}
