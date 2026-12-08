# Noctalia's binary cache, for Luciole (home/max/luciole.nix). The flake input
# doesn't follow our nixpkgs, so the cached build matches; without the cache
# it compiles Luciole plus its own gdk-pixbuf and librsvg.
#
# nix.settings only reach nix-daemon after a switch, so the first switch with
# this file would compile it all. Prebuild once as root with the cache passed
# by hand, then switch:
#   sudo nix build --no-link \
#     /etc/nixos#nixosConfigurations.$(hostname).config.system.build.toplevel \
#     --option extra-substituters https://noctalia.cachix.org \
#     --option extra-trusted-public-keys noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=
#   nixup
#
# Luciole is also the file picker (Open/Save dialogs) for apps that ask the
# desktop portal for one: FileChooser goes to Luciole, then GTK as fallback.
# This replaces hyprland's own hyprland-portals.conf (files under /etc/xdg win
# over the package's), so its `default` is restated. Apps that draw the GTK
# dialog themselves keep it; Firefox is switched to the portal in
# modules/home/firefox.nix. A changed portal setup reaches running apps after
# `systemctl --user restart xdg-desktop-portal` or a fresh login.
{ pkgs, inputs, ... }:
{
  xdg.portal = {
    extraPortals = [ inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default ];
    config.hyprland = {
      default = [
        "hyprland"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };
  };

  nix.settings = {
    substituters = [ "https://noctalia.cachix.org" ];
    trusted-public-keys = [ "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=" ];
  };
}
