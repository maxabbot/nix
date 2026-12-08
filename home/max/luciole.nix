# Luciole — Noctalia's native Wayland file manager, the default file manager:
# Super+E (hyprland.lua), inode/directory (modules/home/theme.nix) and
# "Show in folder" (its org.freedesktop.FileManager1 D-Bus service, shipped in
# the package). It browses archives itself; File Roller stays the default for
# archives opened from elsewhere. "Open Terminal Here" uses $TERMINAL.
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
      settings = {
        schema_version = 1;
        browser = {
          view_mode = "list";
          # Translucent like kitty; Hyprland blurs behind it.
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
