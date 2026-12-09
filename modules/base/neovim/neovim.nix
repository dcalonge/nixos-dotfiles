{ config, inputs, ... }:
let
  nixvim = config.flake.modules.nixvim.neovim;
in
{
  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      imports = [ inputs.nixvim.homeModules.nixvim ];

      xdg.configFile."nvim/lazyvim.json".text = "{}";

      programs.nixvim = {
        enable = true;
        defaultEditor = true;
        viAlias = true;
        vimAlias = true;

        # The Nixvim settings from the other files in this folder
        imports = [ nixvim ];

        extraConfigLua = builtins.readFile ./files/config/autocmds.lua + ''
          pcall(vim.cmd.colorscheme, "noctalia")
        '';

        extraPackages = with pkgs; [
          fd
          lazygit
          ripgrep
        ];
      };
    };
}
