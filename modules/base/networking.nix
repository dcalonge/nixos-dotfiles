{ config, ... }:
{
  flake.modules.nixos.base = {
    # NetworkManager (with iwd for Wi-Fi), so Quickshell's Wi-Fi menu can drive it
    networking.networkmanager = {
      enable = true;
      wifi.backend = "iwd";
    };
    users.users.${config.username}.extraGroups = [ "networkmanager" ];

    services.resolved.enable = true;
  };
}
