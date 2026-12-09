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
        events = {
          lid_close = "${umbriel} msg output-disable eDP-1";
          lid_open = "${umbriel} msg output-enable eDP-1";
        };
      };
    };
}
