# hosts/common/optional/limine.nix — Limine boot manager (replaces systemd-boot).
# Graphical boot menu themed from the shared Gruvbox Material palette, with the
# wallpaper centred over a matching backdrop (image is 3480x2160, so centering
# avoids stretch distortion on 16:9 panels).
#
# Secure Boot, once per machine (sbctl ships on framework; elsewhere use
# `nix shell nixpkgs#sbctl`):
#   1. sudo sbctl create-keys
#   2. Put the firmware into Secure Boot Setup Mode (vendor-specific, in BIOS
#      setup), then: sudo sbctl enroll-keys -m -f
#      -m keeps Microsoft's keys, which Windows' bootloader and GPU option
#      ROMs are signed with; -f keeps the firmware's own built-in keys.
#   3. Set `boot.loader.limine.secureBoot.enable = true` in that host's file and
#      rebuild — Limine signs itself with the sbctl keys.
#   4. Leave Setup Mode and turn Secure Boot on; `sbctl status` confirms.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  palette = import ../../../config/stylix/palette.nix;
  c = name: lib.removePrefix "#" palette.${name};
  colors = names: lib.concatMapStringsSep ";" c names;
in
{
  # Hosts importing this file must not enable systemd-boot; force it off so a
  # leftover `systemd-boot.enable = true` can't leave two loaders fighting.
  boot.loader.systemd-boot.enable = lib.mkForce false;

  boot.loader.limine = {
    enable = true;
    # Cap the boot menu so old generations don't accumulate as stale entries.
    # This only limits what the menu lists — generations still exist on disk
    # until garbage-collected (`nh clean all`).
    maxGenerations = 5;

    # Fallback copy at the removable-media path. Limine is installed to
    # EFI/limine and booted through an NVRAM entry (canTouchEfiVariables), and a
    # BIOS flash or CMOS reset wipes that entry. The firmware then boots
    # EFI/BOOT/BOOTX64.EFI, which held a stale systemd-boot from before the move
    # to Limine. The path is relative to the ESP's limine/ folder, and the copy
    # is rewritten on every install. Not efiInstallAsRemovable: that would make
    # the fallback the *only* copy, and Windows (which shares home-desktop's
    # ESP) can rewrite EFI/BOOT/BOOTX64.EFI. This copy isn't signed or
    # config-enrolled, so once Secure Boot is on it won't boot, and the firmware
    # falls through to the next entry.
    additionalFiles."../efi/boot/BOOTX64.EFI" =
      "${config.boot.loader.limine.package}/share/limine/BOOTX64.EFI";

    style = {
      wallpapers = [ "${pkgs.gruvbox-wallpapers}/rainbow-nix.png" ];
      wallpaperStyle = "centered";
      backdrop = c "bg0Hard";

      interface = {
        branding = "NixOS";
        brandingColor = c "yellow";
        helpColor = c "gray";
        helpColorBright = c "fgBright";
      };

      # Terminal slots are black,red,green,brown,blue,magenta,cyan,gray — the
      # "brown" slot is the conventional yellow, matching kitty/tmux mappings.
      graphicalTerminal = {
        foreground = c "fg";
        brightForeground = c "fgBrighter";
        palette = colors [
          "bg0"
          "red"
          "green"
          "yellow"
          "blue"
          "purple"
          "aqua"
          "grayBright"
        ];
        brightPalette = colors [
          "gray"
          "red"
          "green"
          "yellow"
          "blue"
          "purple"
          "aqua"
          "fg"
        ];
      };
    };
  };
}
