# config/stylix/palette.nix — Gruvbox Material Dark, the single source of truth
# for every colour in the repo. Plain attrset: `import`-able from both NixOS
# modules (stylix.nix derives the base16 scheme from it) and Home Manager
# modules (tmux, starship, kitty, cava interpolate it).
#
# Names follow classic Gruvbox structural slots (bg0..bg4, fg) plus the
# gruvbox-material accent names. The base16 slot each value fills is noted
# so the mapping in stylix.nix stays auditable.
#
# Plain-text configs (shortcuts.css, hyprland.lua, plymouth, the DMS theme
# JSON, framework's lock-screen SVG, Claude Code's status line) are rendered
# from this palette at build time via palette-subst.nix — write @name@ /
# @name-hex@ / @name-rgb@ placeholders there, never literal hex.
# Only config/fastfetch/config.jsonc is untemplated (named ANSI colours).
{
  # ── Backgrounds (dark → light) ─────────────────────────────────────────────
  bg0Hard = "#1d2021"; # hard background (darkest surface, active-pill text)
  bg0 = "#282828"; # base00       default background
  bgAlt = "#32302f"; # soft background (inputs, tiles)
  bg1 = "#3c3836"; # base01       status bar / capsule background
  bg2 = "#504945"; # base02       selection background
  bg3 = "#665c54"; # base03       mid background
  bg4 = "#7c6f64"; # lightest background / dimmest grey
  gray = "#928374"; # base04      comments / dim foreground
  grayBright = "#a89984"; # brightest grey (muted text on soft bg)

  # ── Foregrounds (default → light) ──────────────────────────────────────────
  fg = "#d4be98"; # base05        default foreground
  fgBright = "#ddc7a1"; # base06  lighter foreground
  fgBrighter = "#e2cca9"; # base07 lightest foreground

  # ── Accents ────────────────────────────────────────────────────────────────
  red = "#ea6962"; # base08
  orange = "#e78a4e"; # base09
  yellow = "#d8a657"; # base0A
  green = "#a9b665"; # base0B
  aqua = "#89b482"; # base0C
  blue = "#7daea3"; # base0D
  purple = "#d3869b"; # base0E
  brown = "#bd6f3e"; # base0F

  # ── Derived surfaces ───────────────────────────────────────────────────────
  # Tinted blends with no base16 slot and no gruvbox-material name of their
  # own. They live here anyway so the templates can stay free of literal hex;
  # stylix.nix maps base16 by explicit name, so these are never picked up as
  # part of the scheme.
  accentBg = "#544834"; # bg0→yellow 25%, selected row / text selection (DMS primaryContainer)
  diffAddBg = "#1e4920"; # dark green fill, added lines (delta, home/max/git.nix)
  diffDelBg = "#4a1020"; # dark red fill, removed lines (delta)
}
