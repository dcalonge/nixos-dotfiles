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
        view_mode = "miller";
        corner_radius_scale = 0.0;
        chooser_view_mode = "miller";
        always_show_tab_bar = false;
        operations_button = "busy";
        show_parent_button = false;
        show_new_folder_button = false;
        show_close_buttons = false;
      };
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications."inode/directory" = "dev.noctalia.luciole.desktop";
    };

    home.sessionVariables.GTK_USE_PORTAL = "1";
  };
}
