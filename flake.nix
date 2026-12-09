{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    import-tree.url = "github:denful/import-tree";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The compositor, with its NixOS and Home Manager modules. Like noctalia,
    # its `cachix` branch only moves to commits in noctalia.cachix.org.
    umbriel.url = "github:noctalia-dev/umbriel/cachix";

    nixvim = {
      url = "github:nix-community/nixvim";
    };

    betterfox = {
      url = "github:yokoffing/Betterfox";
      flake = false;
    };

    # The desktop shell. The `cachix` branch only moves to commits already in
    # noctalia.cachix.org, and its nixpkgs isn't overridden so the cache hits.
    # Preferred over nixpkgs' noctalia and Home Manager's module: it is newer,
    # and its module has extraPackages and a Type=notify service.
    noctalia.url = "github:noctalia-dev/noctalia/cachix";

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";
  };

  # Every .nix file under modules/ is a flake-parts module (paths containing
  # "/_" are skipped).
  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
