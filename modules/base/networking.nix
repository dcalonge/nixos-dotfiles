{ config, ... }:
{
  flake.modules.nixos.base = {
    # NetworkManager with its default wpa_supplicant backend (the iwd one is
    # experimental), so Quickshell's Wi-Fi panel can drive it. It gets DNS from
    # DHCP and hands it to systemd-resolved, which /etc/resolv.conf points at.
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };
    users.users.${config.username}.extraGroups = [ "networkmanager" ];

    services.resolved.enable = true;
  };
}
