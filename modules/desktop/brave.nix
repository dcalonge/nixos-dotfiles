{ config, ... }:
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

    environment.etc."brave/policies/managed/matugen.json".source =
      "/home/${config.username}/.config/BraveSoftware/matugen-policy.json";
  };

  flake.modules.homeManager.desktop = {
    programs.brave-origin = {
      enable = true;
      extensions = [
        "nngceckbapebfimnlniiiahkandclblb" # Bitwarden
        "mnjggcdmjocbbbhaepdhchncahnbgone" # SponsorBlock
      ];
    };
  };
}
