{
  flake.modules.homeManager.base = {
    programs.git = {
      enable = true;
      settings.user = {
        name = "Daniel Calonge Jiménez";
        email = "dcalonge01@gmail.com";
      };
    };

    programs.yazi = {
      enable = true;
      enableFishIntegration = true;
      keymap.mgr.prepend_keymap = [
        {
          on = "?";
          run = "help";
          desc = "Open help";
        }
      ];
    };

    programs.btop = {
      enable = true;
      settings = {
        color_theme = "matugen";
        rounded_corners = false;
        shown_boxes = "cpu mem net proc gpu0";
        update_ms = 1000;
        proc_sorting = "cpu direct";
        shown_gpus = "nvidia amd intel";
        save_config_on_exit = false;
      };
    };
  };
}
