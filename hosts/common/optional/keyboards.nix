# keyboards.nix — configurator / flashing access for the programmable keyboards
# (NuPhy Air75 V3, splitkb Aurora Sofle v2 running Vial) and the Keychron M7
# mouse. Imported by the hosts they get plugged into (home-desktop, framework).
{ pkgs, ... }:
{
  # QMK udev rules (bootloader/DFU access for flashing the Sofle).
  hardware.keyboard.qmk.enable = true;

  # Both rules use TAG+="uaccess" (access for whoever holds the active seat),
  # not a group: the "input" group would also expose every keyboard's evdev
  # node (base.nix). uaccess can't live in extraRules — that lands in
  # 99-local.rules, after 73-seat-late.rules has processed the tag — so each
  # ships as a package whose filename sorts before it.
  services.udev = {
    packages = [
      # NuPhy Air75 V3 — hidraw access for the nuphy.io configurator.
      (pkgs.writeTextFile {
        name = "nuphy-udev-rules";
        destination = "/etc/udev/rules.d/59-nuphy.rules";
        text = ''
          KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="19f5", ATTRS{idProduct}=="1028", MODE="0660", TAG+="uaccess"
        '';
      })
      # Vial (splitkb Aurora Sofle v2, 8d1d:ec32) — hidraw access for the
      # vial.rocks WebHID configurator. The serial match is Vial's magic
      # prefix, common to every Vial-enabled board, so this covers future ones.
      (pkgs.writeTextFile {
        name = "vial-udev-rules";
        destination = "/etc/udev/rules.d/59-vial.rules";
        text = ''
          KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", MODE="0660", TAG+="uaccess"
        '';
      })
      # Keychron (vendor 3434: the M7 mouse, wired or via its 8K receiver) —
      # hidraw access for the Keychron Launcher WebHID configurator (Chrome
      # only). Vendor-wide, so any later Keychron board works too. Over
      # Bluetooth the device has no USB vendor attr; configure it wired.
      # The second line opens the raw USB node (/dev/bus/usb/…) for WebUSB,
      # as the NixOS wiki's Keychron M6 page does — kept for firmware
      # updates, though settings work over hidraw alone. "This Brand Is
      # Currently Not Supported" means the wrong origin: Launcher must be
      # opened at launcher.keychron.com exactly (a trailing-dot host fails).
      (pkgs.writeTextFile {
        name = "keychron-udev-rules";
        destination = "/etc/udev/rules.d/59-keychron.rules";
        text = ''
          KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", MODE="0660", TAG+="uaccess"
          SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="3434", MODE="0660", TAG+="uaccess"
        '';
      })
    ];
  };
}
