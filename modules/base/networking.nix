{ config, ... }:
{
  flake.modules.nixos.base = {
    # Default wpa_supplicant backend: NixOS marks the iwd one experimental
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      # The home router ignores wired DHCP requests that carry a client ID
      settings.connection-ethernet = {
        match-device = "type:ethernet";
        "ipv4.dhcp-client-id" = "none";
      };
      # Native captive portal detection for Quickshell's Wi-Fi panel
      settings.connectivity = {
        uri = "http://nmcheck.gnome.org/check_network_status.txt";
        response = "NetworkManager is online";
        interval = 300;
      };
    };
    users.users.${config.username}.extraGroups = [ "networkmanager" ];

    services.resolved.enable = true;
  };
}
