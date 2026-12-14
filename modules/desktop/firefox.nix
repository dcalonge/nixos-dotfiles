{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    { pkgs, ... }:
    {
      home.sessionVariables.MOZ_WAKE_LOCK_TYPE = "WaylandIdleInhibit";

      programs.firefox = {
        enable = true;

        nativeMessagingHosts = [ pkgs.pywalfox-native ];

        policies.AIControls.Default = {
          Value = "blocked";
          Locked = true;
        };

        policies.DisableFirefoxAccounts = true;

        policies.ExtensionSettings =
          let
            amo = short: "https://addons.mozilla.org/firefox/downloads/latest/${short}/latest.xpi";
          in
          {
            "uBlock0@raymondhill.net" = {
              install_url = amo "ublock-origin";
              installation_mode = "force_installed";
              toolbar_pinned = false;
            };
            "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
              install_url = amo "bitwarden-password-manager";
              installation_mode = "force_installed";
              toolbar_pinned = false;
            };
            "pywalfox@frewacom.org" = {
              install_url = amo "pywalfox";
              installation_mode = "force_installed";
              toolbar_pinned = false;
            };
            "sponsorBlocker@ajay.app" = {
              install_url = amo "sponsorblock";
              installation_mode = "force_installed";
              toolbar_pinned = false;
            };
          };

        profiles.daniel = {
          id = 0;
          isDefault = true;
          extraConfig = builtins.readFile "${inputs.betterfox}/Fastfox.js";

          settings = {
            "browser.startup.page" = 3;
            "widget.use-xdg-desktop-portal.file-picker" = 1;
            "browser.sessionstore.resume_from_crash" = true;
            "sidebar.revamp" = false;
            "browser.uidensity" = 1;
            "browser.toolbars.bookmarks.visibility" = "never";
            "browser.tabs.drawInTitlebar" = true;
            "widget.gtk.native-context-menus" = true;
            "media.videocontrols.picture-in-picture.enabled" = false;
            "media.videocontrols.picture-in-picture.video-toggle.enabled" = false;
            "font.name.serif.x-western" = "JetBrainsMono Nerd Font";
            "font.name.sans-serif.x-western" = "JetBrainsMono Nerd Font";
            "font.name.monospace.x-western" = "JetBrainsMono Nerd Font";
          };

          search = {
            force = true;
            default = "ddg";
            privateDefault = "ddg";
          };
        };
      };
    };
}
