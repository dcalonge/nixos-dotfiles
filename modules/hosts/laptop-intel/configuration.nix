{ config, inputs, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  flake.nixosConfigurations.laptop-intel = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      nixos.base
      nixos.desktop
      nixos.laptop-intel
    ];
  };

  flake.modules.nixos.laptop-intel =
    { pkgs, ... }:
    {
      imports = [ ./_hardware-configuration.nix ];

      networking.hostName = "laptop-intel";

      zramSwap.memoryPercent = 100;

      hardware.cpu.intel.updateMicrocode = true;

      hardware.graphics.extraPackages = [
        pkgs.intel-media-driver
        pkgs.libvdpau-va-gl
      ];

      environment.sessionVariables = {
        LIBVA_DRIVER_NAME = "iHD";
        VDPAU_DRIVER = "va_gl";
      };

      services.thermald.enable = true;

      hardware.intel-gpu-tools.enable = true;
    };
}
