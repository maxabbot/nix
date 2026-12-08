# hosts/common/workstation.nix — what every workstation host imports: the base
# module and the optional features both hosts share. A host imports this plus
# its hardware files and its own extras (see each host's default.nix).
_: {
  imports = [
    ../../modules/nixos/base.nix
    ./optional/development.nix
    ./optional/podman.nix
    ./optional/expo.nix
    ./optional/libvirt.nix
    ./optional/db-gui.nix
    ./optional/duckdb.nix
    ./optional/cloud-tools.nix
    ./optional/productivity.nix
    ./optional/creative-apps.nix
    ./optional/dj.nix
    ./optional/streaming-tools.nix
    ./optional/google-chrome.nix
    ./optional/comms.nix
    ./optional/luciole.nix
    ./optional/pwas.nix
    ./optional/stylix.nix
    ./optional/gaming.nix
    ./optional/wine.nix
    ./optional/lan-mouse.nix
    ./optional/logitech.nix
    ./optional/keyboards.nix
    ./optional/tailscale.nix
    ./optional/limine.nix
    ./optional/plymouth.nix
    ./optional/sops.nix
    ./optional/btrfs.nix
    ./optional/restic.nix
  ];

  custom.base.enable = true;
}
