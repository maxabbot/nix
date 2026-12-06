# hosts/common/optional/dj.nix — DJing on a Pioneer DDJ-400 with Mixxx.
#
# Rekordbox has no Linux build; Mixxx ships a DDJ-400 mapping. The DDJ-400 is
# USB class-compliant (MIDI + a 4-channel sound card), so no driver is needed.
#
# First run in Mixxx (Preferences):
#   - Controllers → "Pioneer DDJ-400" → Load mapping "Pioneer DDJ-400".
#   - Sound Hardware → Sound API "JACK" (PipeWire's JACK, enabled in
#     productivity.nix) → Main = DDJ-400 ch 1-2, Headphones = DDJ-400 ch 3-4.
#   If only 2 channels show up, set the DDJ-400's profile to "Pro Audio"
#   (pavucontrol → Configuration), which exposes all four outputs.
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.mixxx ];

  # Mixxx's uaccess rules: lets the logged-in user open USB/HID controllers
  # (the DDJ-400 itself is MIDI, which ALSA already grants, but HID-mapped
  # controllers need these).
  services.udev.packages = [ pkgs.mixxx ];
}
