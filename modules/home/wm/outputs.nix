# modules/home/wm/outputs.nix — split the configured monitors into portrait and
# landscape connectors.
#
# Used by dms.nix to decide which output gets the trimmed bar layout, and by
# hyprland.nix (isPortrait) for the secondary's own wallpaper. Monitor strings
# look like "DP-2,3840x2160@60,1920x0,1.5,transform,1"; transform 1/3 (90°/270°)
# and 5/7 (the same, flipped) are portrait — as wallpaper-redress.sh checks at
# runtime.
#
# Also parses a monitor string's scale (scaleOf), for kanshi.nix and
# hyprland.nix's Xft.dpi.
#
# Usage: outputs = import ./outputs.nix { inherit lib; } config.custom.hm;
{ lib }:
cfg:
let
  monitorStrings = lib.filter (m: m != null) [
    cfg.monitors.primary
    cfg.monitors.secondary
  ];

  isPortrait =
    s:
    let
      parts = map lib.trim (lib.splitString "," s);
    in
    builtins.length parts >= 6
    && builtins.elemAt parts 4 == "transform"
    && lib.elem (builtins.elemAt parts 5) [
      "1"
      "3"
      "5"
      "7"
    ];

  connector = s: lib.head (lib.splitString "," s);

  # The scale field of a monitor string as a float, or null for "auto" (or a
  # missing field): Hyprland picks that scale at runtime, so Nix can't know it.
  # Callers decide what null means (a guess, or an error asking for a value).
  scaleOf =
    s:
    let
      parts = map lib.trim (lib.splitString "," s);
      field = if builtins.length parts >= 4 then builtins.elemAt parts 3 else "auto";
    in
    # + 0.0: integral scales are written as "2", and callers want a float.
    if field == "auto" then null else builtins.fromJSON field + 0.0;
in
rec {
  inherit isPortrait scaleOf;
  portraitOutputs = map connector (lib.filter isPortrait monitorStrings);
  landscapeOutputs = map connector (lib.filter (s: !isPortrait s) monitorStrings);
  hasPortrait = portraitOutputs != [ ];
}
