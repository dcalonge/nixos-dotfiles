{ config, inputs, ... }:
let
  nixvim = config.flake.modules.nixvim.neovim;
in
{
  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      imports = [ inputs.nixvim.homeModules.nixvim ];

      programs.nixvim = {
        enable = true;
        defaultEditor = true;
        viAlias = true;
        vimAlias = true;

        # The Nixvim settings from the other files in this folder
        imports = [ nixvim ];

        # Colours come from Noctalia's neovim template, which writes
        # lua/matugen.lua for base16-nvim and reloads it on SIGUSR1. Its hook
        # only leaves init.lua alone if it already loads that module.
        extraPlugins = [ pkgs.vimPlugins.base16-nvim ];
        extraConfigLua = builtins.readFile ./files/config/autocmds.lua + ''
          local ok, matugen = pcall(require, 'matugen')
          if ok then matugen.setup() end
        '';

        extraPackages = with pkgs; [
          fd
          lazygit
          ripgrep
        ];
      };
    };
}
