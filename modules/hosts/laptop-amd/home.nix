{ config, ... }:
{
  flake.modules.nixos.laptop-amd.home-manager.users.${config.username} =
    { config, lib, ... }:
    let
      umbriel = lib.getExe' config.programs.umbriel.package "umbriel";
    in
    {
      programs.mpv.config.hwdec = "vulkan";

      programs.umbriel.settings = {
        output.eDP-1.scale = 1.2;

        # Take the panel off the desktop while the lid is closed
        events = {
          lid_close = "${umbriel} msg output-disable eDP-1";
          lid_open = "${umbriel} msg output-enable eDP-1";
        };
      };
    };
}
