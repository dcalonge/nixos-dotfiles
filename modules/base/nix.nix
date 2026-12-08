{ config, ... }:
let
  inherit (config) flakeDir;
in
{
  flake.modules.nixos.base = {
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      trusted-users = [ "@wheel" ];
      extra-substituters = [
        "https://dcalonge-nixos.cachix.org"
        "https://noctalia.cachix.org"
      ];
      extra-trusted-public-keys = [
        "dcalonge-nixos.cachix.org-1:limaHGVVie6OiPhOFQQmWDLrQKQrByCbmxZgWjzoeHU="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      ];
    };

    programs.nh = {
      enable = true;
      flake = flakeDir;
      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep-since 14d --keep 5";
      };
    };

    # Flakes need git to read this repo
    programs.git.enable = true;
  };
}
