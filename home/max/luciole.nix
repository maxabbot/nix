# Luciole — Noctalia's native Wayland file manager, on trial alongside Thunar.
# Thunar stays the default (Super+E, inode/directory in modules/home/theme.nix);
# start Luciole from the launcher. If it sticks, move those two over and drop
# Thunar's bits (productivity.nix, theme.nix, apps.nix).
#
# Package and HM module come from the `luciole` flake input, pinned to a
# release tag; its binary cache is hosts/common/optional/luciole.nix.
#
# config.toml is declared here and read-only; Luciole's Settings page writes
# its own overrides to settings.toml, which wins over config.toml — reset a
# setting there to get the declared value back. colors.toml maps the palette
# onto Luciole's Material roles the same way the DMS theme does
# (config/dms/gruvbox-material.json); shadow and scrim keep their defaults.
{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  gui = config.custom.hm.compositor != "none";
  palette = import ../../config/stylix/palette.nix;

  # Upstream's package registers org.freedesktop.FileManager1 ("Show in
  # folder"), and the per-user profile comes before the system one in the
  # D-Bus search path, so it would take that over from Thunar. Hidden while
  # Luciole is on trial; drop this wrapper when it becomes the default. A
  # wrapper rather than an override keeps the cached build. rm without -f, so
  # a renamed file fails the build instead of slipping through.
  upstream = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;
  luciole = pkgs.symlinkJoin {
    inherit (upstream) pname version meta;
    paths = [ upstream ];
    postBuild = ''
      rm $out/share/dbus-1/services/dev.noctalia.luciole.FileManager1.service
    '';
  };

  colors = with palette; {
    primary = yellow;
    on_primary = bg0;
    primary_container = accentBg;
    on_primary_container = fgBright;

    secondary = blue;
    on_secondary = bg0;
    secondary_container = bg2;
    on_secondary_container = fg;

    tertiary = aqua;
    on_tertiary = bg0;
    tertiary_container = bg2;
    on_tertiary_container = fg;

    error = red;
    on_error = bg0;
    error_container = diffDelBg;
    on_error_container = fg;

    surface = bg0;
    surface_container_low = bgAlt;
    surface_container = bgAlt;
    surface_container_high = bg1;
    surface_container_highest = bg2;
    on_surface = fg;
    on_surface_variant = grayBright;

    outline_variant = bg2;
    hover = aqua;
    on_hover = bg0;
  };
in
{
  imports = [ inputs.luciole.homeModules.default ];

  config = lib.mkIf gui {
    programs.luciole = {
      enable = true;
      package = luciole;
      settings = {
        schema_version = 1;
        browser = {
          # Thunar's details view.
          view_mode = "list";
          # Translucent like Thunar and kitty; Hyprland blurs behind it.
          background_opacity = 0.75;
          color_scheme = "auto";
        };
      };
    };

    # "auto" reads [colors]; Dark/Light in Settings would fall back to
    # Luciole's built-in palettes.
    xdg.configFile."luciole/colors.toml".source =
      (pkgs.formats.toml { }).generate "luciole-colors.toml"
        {
          inherit colors;
        };
  };
}
