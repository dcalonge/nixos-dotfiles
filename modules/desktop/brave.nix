{
  flake.modules.nixos.desktop = {
    programs.chromium = {
      enable = true;
      extraOpts = {
        RestoreOnStartup = 1;
        BackgroundModeEnabled = false;
        SystemTitleBarEnabled = true;
        SyncDisabled = true;
        BookmarkBarEnabled = false;
        EditBookmarksEnabled = false;
        AutofillAddressEnabled = false;
        AutofillCreditCardEnabled = false;
        NetworkPredictionOptions = 2;
        MetricsReportingEnabled = false;
        BraveP3AEnabled = false;
        BraveStatsPingEnabled = false;
        BraveWebDiscoveryEnabled = false;
        ExtensionSettings = {
          "nngceckbapebfimnlniiiahkandclblb" = {
            toolbar_pin = "default_unpinned";
          };
          "mnjggcdmjocbbbhaepdhchncahnbgone" = {
            toolbar_pin = "default_unpinned";
          };
        };
      };
    };
  };

  flake.modules.homeManager.desktop =
    { config, ... }:
    {
      programs.brave-origin = {
        enable = true;
        commandLineArgs = [
          "--enable-features=OverlayScrollbar"
          "--load-extension=${config.xdg.dataHome}/noctalia/brave-origin-theme"
        ];
        extensions = [
          "nngceckbapebfimnlniiiahkandclblb" # Bitwarden
          "mnjggcdmjocbbbhaepdhchncahnbgone" # SponsorBlock
        ];
      };

      xdg.mimeApps = {
        enable = true;
        defaultApplications = {
          "text/html" = "brave-origin.desktop";
          "application/xhtml+xml" = "brave-origin.desktop";
          "x-scheme-handler/http" = "brave-origin.desktop";
          "x-scheme-handler/https" = "brave-origin.desktop";
          "x-scheme-handler/about" = "brave-origin.desktop";
          "x-scheme-handler/unknown" = "brave-origin.desktop";
        };
      };
    };
}
