# hosts/home-desktop/default.nix — Gaming/desktop workstation (RTX 40-series, Hyprland).
{ config, pkgs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disk-config.nix
    ../common/workstation.nix
    ../common/optional/nvidia.nix
    ../common/optional/cuda.nix
    ../common/optional/gaming-streaming.nix
    ../common/optional/fan2go.nix
    ../common/optional/restic-maintenance.nix
    ../common/optional/ollama.nix
    ../common/optional/comfyui.nix
    ../common/optional/open-webui.nix
  ];

  # ── Steam gamescope session (greeter "Steam" entry) ──────────────────────────
  # gaming.nix enables gamescopeSession but leaves args empty, so gamescope
  # defaults to 720p @ 60 Hz and may render to the wrong connector — hence the
  # off resolution and lag on this 1440p/165 Hz panel. Pin the DP-3 gaming mode
  # (this is host-specific, which is why it lives here and not in shared
  # gaming.nix, which framework imports too). Matches DP-3's native mode.
  # --rt requests realtime scheduling for lower input latency.
  programs.steam.gamescopeSession.args = [
    "-W"
    "2560"
    "-H"
    "1440"
    "-r"
    "165"
    "-O"
    "DP-3"
    "--rt"
  ];

  services = {
    # ── Audio ──────────────────────────────────────────────────────────────────
    # Default sink is the Built-in analog line out for general apps.
    pipewire.wireplumber.extraConfig = {
      # Make the onboard analog line-out the default sink. WirePlumber picks the
      # highest-priority node as the auto-default, so raise analog above the
      # NVIDIA HDMI outputs. NOTE: a *manually* chosen default (pavucontrol or the
      # DMS output picker) is stored in ~/.local/state/wireplumber/default-nodes
      # and overrides priority — if HDMI ever sticks, clear it with
      # `wpctl set-default <analog-id>`.
      "20-default-sink" = {
        "node.rules" = [
          {
            matches = [ { "node.name" = "alsa_output.pci-0000_00_1f.3.analog-stereo"; } ];
            actions.update-props = {
              "priority.session" = 2000;
              "priority.driver" = 2000;
            };
          }
        ];
      };
    };

    # udev: the keyboard rules (NuPhy, Vial, QMK) live in
    # hosts/common/optional/keyboards.nix; the Bolt receiver's wakeup rule in
    # hosts/common/optional/logitech.nix, so each follows the device rather
    # than this host.
  };

  # ── Login greeter: DP-3 only ─────────────────────────────────────────────────
  # The greeter's Hyprland would otherwise light the rotated 4K monitor too and
  # centre the login there. Appended to productivity.nix's greeter config.
  services.displayManager.dux-greeter.compositor.customConfig = ''
    hl.monitor({ output = "DP-2", disabled = true })
  '';

  # ── RGB ──────────────────────────────────────────────────────────────────────
  # OpenRGB for the board/RAM/peripheral lighting: the package plus its udev
  # rules (device access for the logged-in user). The SMBus devices it drives
  # sit on the i2c buses enabled above. Desktop-only — the laptop has no RGB.
  services.udev.packages = [ pkgs.openrgb-with-all-plugins ];

  boot = {
    # ── ITE IT8689E hardware monitor (Gigabyte Z790 UD AX) ─────────────────────
    # Mainline it87 doesn't support this chip; the out-of-tree driver does.
    # Required for fan2go (and pwmconfig) to see the PWM controls.
    # Pinned past nixpkgs' 2025-12-26 snapshot: upstream PR #128 (merged
    # 2026-08-24, Intel bridge fix #140 on 2026-10-02) makes manual PWM work on
    # Gigabyte IT8689E boards. Before it, every header but SYS_FAN2 accepted
    # pwmN writes and ignored them (the BIOS kept control). MMIO is on by default.
    # Drop this override once nixpkgs' it87 is newer than 2026-10-02.
    extraModulePackages = [
      (config.boot.kernelPackages.it87.overrideAttrs (_: {
        version = "unstable-2026-10-02";
        name = "it87-unstable-2026-10-02-${config.boot.kernelPackages.kernel.version}";
        src = pkgs.fetchFromGitHub {
          owner = "frankcrawford";
          repo = "it87";
          rev = "bd7a566c8a60fe0308d67e26761e16260368191a";
          hash = "sha256-Xh882j0YK9RF+YqMoP7JydbSLmotxqMTUqF1pjZ6CVE=";
        };
      }))
    ];
    kernelModules = [ "it87" ];

    # ── DDR5 SPD temp sensor breaks resume ──────────────────────────────────────
    # spd5118 (per-DIMM DDR5 temperature, kernel ≥6.11) fails its async resume
    # callback ("regmap_read failed: -6" / ENXIO) after suspend, which can stall
    # resume at a black screen. Per-DIMM RAM temps aren't used for anything here
    # (fan2go reads coretemp + it8689 only), so drop the module.
    blacklistedKernelModules = [ "spd5118" ];

    # ── aarch64 emulation ───────────────────────────────────────────────────────
    # Registers qemu-user as a binfmt_misc handler (and adds aarch64-linux to
    # nix's extra-platforms) so this box can build the Raspberry Pi's aarch64
    # SD image locally.
    binfmt.emulatedSystems = [ "aarch64-linux" ];

    # ── Bootloader ──────────────────────────────────────────────────────────────
    # Limine (themed menu + generation cap) comes from ../common/optional/limine.nix.
    # Windows boots off the same ESP (its disk has no ESP of its own). systemd-boot
    # auto-detected it; Limine needs an explicit chainload entry.
    loader.limine.extraEntries = ''
      /Windows
          protocol: chainload
          path: boot():/EFI/Microsoft/Boot/bootmgfw.efi
    '';
  };

  # ── CPU long-term power limit (PL1) ──────────────────────────────────────────
  # The BIOS runs the i7-13700K at PL1 = PL2 = 253 W, more than the MasterLiquid
  # 360L Core can shed. A 4-min all-core stress-ng (2026-12-07) pinned the
  # package at 100°C and throttled throughout, even with every fan at full. So
  # PL1 drops to 190 W (PL2 stays at 253 W for short bursts), costing roughly
  # 5-8% sustained multi-core. Rewritten after resume in case firmware restores
  # its own value. Fan curves: hosts/common/optional/fan2go.nix.
  systemd.services.cpu-power-limit = {
    description = "Set the CPU package's long-term RAPL power limit";
    wantedBy = [
      "multi-user.target"
      "post-resume.target"
    ];
    after = [ "post-resume.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      echo 190000000 > /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw
    '';
  };

  # ── Secrets admin ────────────────────────────────────────────────────────────
  # This is the only host holding the admin age key (~/.config/sops/age/keys.txt),
  # so it is the only one that needs the tools: `sops secrets/*.yaml` here and in
  # the nixos-homelab repo, and `age-keygen` for new host keys (sops.nix header).
  environment.systemPackages = [
    pkgs.sops
    pkgs.age
    pkgs.openrgb-with-all-plugins # RGB, above
  ];

  # ── Location ─────────────────────────────────────────────────────────────────
  # Wired, and Spark's GeoIP says Auckland, so GeoClue (DMS's auto-located
  # weather) gets a fixed Christchurch instead — city centre, which
  # is all the weather needs. The laptop locates by wifi (geoclue-iwd.nix).
  services.geoclue2 = {
    enableStatic = true;
    staticLatitude = -43.532;
    staticLongitude = 172.636;
    staticAltitude = 10.0;
    staticAccuracy = 5000.0;
  };

  # networking.hostName comes from mkHost (flake.nix).

  system.stateVersion = "24.11";
}
