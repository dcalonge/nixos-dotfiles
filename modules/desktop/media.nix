{
  flake.modules.homeManager.desktop =
    { config, ... }:
    {
      programs.zathura = {
        enable = true;
        extraConfig = "include ${config.xdg.configHome}/zathura/noctaliarc";
      };

      programs.mpv.enable = true;

      programs.imv.enable = true;
    };
}
