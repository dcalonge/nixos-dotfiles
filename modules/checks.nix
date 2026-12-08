{ config, lib, ... }:
let
  hosts = config.flake.nixosConfigurations;
  inherit (config) username;
in
{
  # `nix flake check` builds each host in full: the whole NixOS system
  # (`system.build.toplevel`), including its Home Manager generation, scripts,
  # Nixvim and Noctalia's config check. It also validates each host's Umbriel
  # config, which Umbriel's module leaves to runtime; as a separate check it
  # fails CI without blocking a local switch. Both the `check` and `update`
  # workflows build these, so a failure anywhere in either system fails CI.
  perSystem =
    { pkgs, system, ... }:
    {
      checks = lib.concatMapAttrs (
        name: host:
        let
          hm = host.config.home-manager.users.${username};
        in
        {
          "host-${name}" = host.config.system.build.toplevel;
          "umbriel-config-${name}" = pkgs.runCommand "umbriel-config-${name}" { } ''
            HOME=$TMPDIR ${lib.getExe' hm.programs.umbriel.package "umbriel"} config validate \
              -c ${hm.xdg.configFile."umbriel/config.toml".source}
            touch $out
          '';
        }
      ) (lib.filterAttrs (_: host: host.pkgs.stdenv.hostPlatform.system == system) hosts);
    };
}
