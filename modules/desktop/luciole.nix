{ inputs, ... }:
{
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      services.gvfs.enable = true;

      xdg.portal.extraPortals = [ inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default ];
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

    xdg.mimeApps = {
      enable = true;
      defaultApplications."inode/directory" = "dev.noctalia.luciole.desktop";
    };

    home.sessionVariables.GTK_USE_PORTAL = "1";
  };
}
