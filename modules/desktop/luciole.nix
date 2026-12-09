{ inputs, ... }:
{
  flake.modules.nixos.desktop = {
    services.gvfs.enable = true;
  };

  flake.modules.homeManager.desktop = {
    imports = [ inputs.luciole.homeModules.default ];

    programs.luciole = {
      enable = true;
      settings.browser = {
        show_hidden = true;
        sort_by = "modified";
        sort_descending = true;
      };
    };
  };
}
