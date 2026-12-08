{
  flake.modules.nixos.base = {
    swapDevices = [
      {
        device = "/var/lib/swapfile";
        size = 8 * 1024;
        priority = 10;
      }
    ];

    zramSwap = {
      enable = true;
      algorithm = "zstd";
      priority = 100;
    };
  };
}
