{
  flake.modules.nixos.desktop = {
    programs.chromium = {
      enable = true;
      extraOpts = {
        RestoreOnStartup = 1;
        BookmarkBarEnabled = false;
        PasswordManagerEnabled = false;
        AutofillAddressEnabled = false;
        AutofillCreditCardEnabled = false;
        SearchSuggestEnabled = false;
        NetworkPredictionOptions = 2;
        MetricsReportingEnabled = false;
        BraveP3AEnabled = false;
        BraveStatsPingEnabled = false;
        BraveWebDiscoveryEnabled = false;
      };
    };
  };

  flake.modules.homeManager.desktop =
    { config, ... }:
    {
      programs.brave-origin = {
        enable = true;
        commandLineArgs = [
          # Theme installed by Noctalia's brave-origin template
          "--load-extension=${config.xdg.dataHome}/noctalia/brave-origin-theme"
        ];
        extensions = [
          "nngceckbapebfimnlniiiahkandclblb" # Bitwarden
          "mnjggcdmjocbbbhaepdhchncahnbgone" # SponsorBlock
        ];
      };
    };
}
