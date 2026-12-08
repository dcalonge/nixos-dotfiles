{
  lib,
  linkFarm,
  writeText,
}:
let
  palettes = import ./_palettes.nix;

  roles = p: {
    surface = p.bg;
    surface_dim = p.dim;
    surface_bright = p.bg3;
    surface_container_lowest = p.dim;
    surface_container = p.bg1;
    surface_container_high = p.bg2;
    surface_container_highest = p.bg3;
    surface_variant = p.bg2;
    surface_tint = p.primary;
    on_background = p.fg;
    on_surface = p.fg;
    on_surface_variant = p.subtle;
    inverse_on_surface = p.bg;
    inverse_primary = p.primaryBg;
    outline = p.muted;
    outline_variant = p.bg4;

    primary = p.primary;
    on_primary = p.bg;
    primary_container = p.primaryBg;
    primary_fixed = p.primary;
    primary_fixed_dim = p.primary;

    secondary = p.secondary;
    on_secondary = p.bg;
    secondary_container = p.secondaryBg;
    on_secondary_container = p.secondary;
    secondary_fixed_dim = p.secondary;

    tertiary = p.tertiary;
    on_tertiary = p.bg;
    tertiary_container = p.tertiaryBg;
    on_tertiary_container = p.tertiary;
    tertiary_fixed = p.tertiary;
    on_tertiary_fixed = p.bg;

    error = p.red;
    on_error = p.bg;
    error_container = p.redBg;
    on_error_container = p.red;
  };

  theme =
    p:
    builtins.toJSON {
      image = "";
      colors = lib.mapAttrs (_: hex: { default.color = hex; }) (roles p);
    };
in
linkFarm "matugen-themes" (
  lib.mapAttrsToList (name: p: {
    name = "${name}.json";
    path = writeText "${name}.json" (theme p);
  }) palettes
  ++ [
    {
      name = "index.json";
      path = writeText "index.json" (
        builtins.toJSON (lib.mapAttrsToList (name: p: p // { inherit name; }) palettes)
      );
    }
  ]
)
