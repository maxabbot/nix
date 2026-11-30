# modules/home/default.nix — Root Home Manager module; imports all sub-modules.
{ ... }:
{
  imports = [
    ./shell.nix
    ./editor.nix
    ./apps.nix
    ./theme.nix
    ./firefox.nix
    ./thunderbird.nix
    ./wm/hyprland.nix
    ./wm/kanshi.nix
    ./wm/dms.nix
    ./wm/wallpaper-engine.nix
  ];
}
