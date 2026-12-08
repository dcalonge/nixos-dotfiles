{ config, inputs, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  flake.nixosConfigurations.laptop-amd = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      nixos.base
      nixos.desktop
      nixos.laptop-amd
    ];
  };

  flake.modules.nixos.laptop-amd = {
    imports = [ ./_hardware-configuration.nix ];

    networking.hostName = "laptop-amd";

    zramSwap.memoryPercent = 50;

    hardware.cpu.amd.updateMicrocode = true;

    hardware.amdgpu.initrd.enable = true;

    environment.sessionVariables.LIBVA_DRIVER_NAME = "radeonsi";
  };
}
