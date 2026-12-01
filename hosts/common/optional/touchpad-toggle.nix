# hosts/common/optional/touchpad-toggle.nix — let the user switch touchpads
# off and on (Super+Shift+T, config/hypr-scripts/touchpad-toggle.sh).
#
# Through the kernel, not Hyprland: writing 1 to an input device's sysfs
# `inhibited` attribute stops its events at the source, 0 resumes them, and
# the compositor never loses the device. Hyprland's own per-device
# `enabled = false` detaches the pointer for the rest of the session — nothing
# short of a new login brings it back (2026-12-02).
#
# The attribute is root-only by default, so this hands it to the `users`
# group for every device named "…Touchpad", on add and on change (a driver
# rebind re-creates the device under a new inputN). The worst any member can
# do with it is switch a touchpad off.
{ pkgs, ... }:
let
  inherit (pkgs) coreutils;
in
{
  services.udev.extraRules = ''
    ACTION!="remove", SUBSYSTEM=="input", KERNEL=="input*", ATTR{name}=="*Touchpad", RUN+="${coreutils}/bin/chgrp users /sys%p/inhibited", RUN+="${coreutils}/bin/chmod g+w /sys%p/inhibited"
  '';
}
