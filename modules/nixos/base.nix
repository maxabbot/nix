# modules/nixos/base.nix — Core system packages, networking, fonts, and services.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.base;
in
{
  options.custom.base = {
    enable = lib.mkEnableOption "base system configuration";

    username = lib.mkOption {
      type = lib.types.str;
      default = "max";
      description = "Primary non-root username.";
    };

    timezone = lib.mkOption {
      type = lib.types.str;
      default = "Pacific/Auckland";
      description = "System timezone (TZ database name).";
    };

    powerManagement = lib.mkOption {
      type = lib.types.enum [
        "power-profiles-daemon"
        "tlp"
      ];
      default = "power-profiles-daemon";
      description = "Power management daemon to use.";
    };

    firewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the kernel firewall.";
    };

    hashedPasswordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Path to a file holding the primary user's password hash (set by hosts/common/optional/sops.nix).";
    };

    sshKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SSH authorized public keys for the primary user.";
    };
  };

  config = lib.mkIf cfg.enable {
    # ── Hardware ──────────────────────────────────────────────────────────────────
    hardware = {
      bluetooth = {
        enable = true;
        powerOnBoot = true;
      };
      enableAllFirmware = true;
      enableRedistributableFirmware = true;
    };

    # ── Locale & timezone ──────────────────────────────────────────────────────
    time.timeZone = cfg.timezone;
    i18n.defaultLocale = "en_NZ.UTF-8";
    # Christchurch NZ. Clight's day/night timing (clight.nix) and DMS Night
    # Mode's sunset schedule (modules/home/wm/dms.nix, via osConfig) read this.
    location = {
      latitude = -43.53;
      longitude = 172.64;
    };

    # ── Kernel ─────────────────────────────────────────────────────────────────
    # Known risk: home-desktop builds the out-of-tree it87 module (fan2go)
    # against this kernel — a `latest` bump can break the module until the
    # driver catches up. Accepted; fall back to the default LTS kernel if it bites.
    # mkDefault so a host with an out-of-tree driver constraint can pin an older
    # kernel without mkForce.
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

    # ── Networking ─────────────────────────────────────────────────────────────
    networking.networkmanager.enable = true;
    networking.firewall.enable = cfg.firewall;

    # ── Services ──────────────────────────────────────────────────────────────────
    services = {
      blueman.enable = true;
      printing.enable = true;
      # mDNS: lets CUPS find network printers and resolves .local names.
      avahi = {
        enable = true;
        nssmdns4 = true;
      };
      # Firmware updates from LVFS: `fwupdmgr refresh && fwupdmgr update`.
      fwupd.enable = true;
      timesyncd.enable = lib.mkDefault true;
      power-profiles-daemon.enable = cfg.powerManagement == "power-profiles-daemon";
      # TLP settings live in the host file (see framework's powersave); base only enables it.
      tlp.enable = cfg.powerManagement == "tlp";
      gnome.gnome-keyring.enable = true;
      # gpg-agent is the ssh agent (enableSSHSupport below, and ~/.ssh/config
      # pins IdentityAgent to its socket), so gnome-keyring's would sit unused.
      gnome.gcr-ssh-agent.enable = false;
      upower.enable = true;
    };

    # ── Security / auth ────────────────────────────────────────────────────────
    security = {
      polkit.enable = true;
      rtkit.enable = true; # required by PipeWire real-time scheduling
      # An asterisk per keystroke at sudo's password prompt (shows the length
      # to anyone watching; passwd/mkpasswd have no equivalent).
      sudo.extraConfig = "Defaults pwfeedback";
    };

    programs = {
      gnupg.agent = {
        enable = true;
        enableSSHSupport = true;
      };

      # ── Shell ────────────────────────────────────────────────────────────────
      zsh.enable = true;

      # nh clean replaces nix.gc (the two conflict): unlike nix-collect-garbage it
      # also prunes user/HM profile generations and stale result gcroots.
      nh = {
        enable = true;
        flake = "/etc/nixos";
        clean = {
          enable = true;
          dates = "weekly";
          # The newest 10 plus anything from the last 3 days. 14 days kept ~30
          # with daily nixups; Limine only lists 5 (maxGenerations) anyway.
          extraArgs = "--keep 10 --keep-since 3d";
        };
      };
    };

    # ── Primary user ───────────────────────────────────────────────────────────
    users.users.${cfg.username} = {
      isNormalUser = true;
      # No group here may be root-equivalent, or sudo's password guards
      # nothing — any process running as this user could take root silently:
      #   - podman: the group owns /run/podman/podman.sock, the *rootful*
      #     socket (`docker -H unix:///run/podman/podman.sock run -v /:/h`).
      #     Containers here are rootless (WinBoat included) and never use it.
      #   - libvirtd: full qemu:///system, which can hand a VM the raw disk.
      #     Without the group, virt-manager asks polkit for the admin password.
      #   - input: raw evdev, i.e. every keystroke on every keyboard, whatever
      #     window has focus. The NuPhy configurator gets uaccess instead
      #     (keyboards.nix) and `autoclick` runs theclicker through sudo.
      # kvm isn't needed either: /dev/kvm is 0666 (systemd's default).
      extraGroups = [
        "wheel"
        "networkmanager"
        "audio"
        "video"
        "render"
        "lp"
      ]
      ++ lib.optionals config.programs.steam.enable [ "gamemode" ];
      shell = pkgs.zsh;
      inherit (cfg) hashedPasswordFile;
      openssh.authorizedKeys.keys = cfg.sshKeys;
    };

    # ── System packages ────────────────────────────────────────────────────────
    environment.systemPackages = with pkgs; [
      # Core utilities
      coreutils
      findutils
      gnused
      gnutar
      bc
      curl
      wget
      rsync
      openssh
      gnupg
      man-db
      man-pages
      bash-completion

      # Networking tools
      inetutils
      dnsutils
      traceroute
      nethogs
      iotop
      wireguard-tools
      openvpn
      networkmanagerapplet

      # Filesystem
      dosfstools
      exfatprogs
      btrfs-progs
      p7zip
      unzip
      unrar
      zip
      gparted
      parted

      # Wayland / display
      xdg-utils
      xdg-user-dirs
      wl-clipboard
      qt5.qtwayland
      qt6.qtwayland
      libsForQt5.qt5ct
      kdePackages.qt6ct

      # CLI essentials. Several (bat, eza, fzf, ripgrep, tmux, fastfetch, btop)
      # also come from Home Manager, configured; these copies are for root and
      # any session without HM.
      git
      git-lfs
      bat
      eza
      fd
      fzf
      ripgrep
      jq
      zsh
      tmux
      fastfetch
      btop
      delta
      libnotify

      # Monitoring
      lm_sensors
    ];

    # ── Fonts ──────────────────────────────────────────────────────────────────
    fonts = {
      enableDefaultPackages = true;
      fontDir.enable = true;
      packages = with pkgs; [
        nerd-fonts.jetbrains-mono
        noto-fonts-color-emoji
        # Common web fonts, so pages that name them get the real face instead
        # of Inter (the sans-serif default) with different metrics.
        noto-fonts
        roboto
        open-sans
      ];
      # Fontconfig's metric aliases send Helvetica to TeX Gyre Heros, which
      # renders thin in Chrome; Liberation Sans has the same metrics. Mac
      # monospace names have no alias at all, so code fell back to Inter.
      # prepend puts the face ahead of those aliases in the match list.
      fontconfig.localConf = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
        <fontconfig>
          <match target="pattern">
            <test name="family"><string>Helvetica</string></test>
            <edit name="family" mode="prepend" binding="strong"><string>Liberation Sans</string></edit>
          </match>
          <match target="pattern">
            <test name="family"><string>Menlo</string></test>
            <edit name="family" mode="prepend" binding="strong"><string>JetBrainsMono Nerd Font Mono</string></edit>
          </match>
          <match target="pattern">
            <test name="family"><string>Monaco</string></test>
            <edit name="family" mode="prepend" binding="strong"><string>JetBrainsMono Nerd Font Mono</string></edit>
          </match>
          <match target="pattern">
            <test name="family"><string>SF Mono</string></test>
            <edit name="family" mode="prepend" binding="strong"><string>JetBrainsMono Nerd Font Mono</string></edit>
          </match>
        </fontconfig>
      '';
    };

    # ── XDG portals (base — compositor modules add their own) ─────────────────
    xdg.portal =
      let
        gtkPortal = pkgs.xdg-desktop-portal-gtk;
      in
      {
        enable = true;
        extraPortals = [ gtkPortal ];
        configPackages = [ gtkPortal ];
      };

    # ── Nix settings ───────────────────────────────────────────────────────────
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      download-buffer-size = 268435456; # 256 MiB
      # max-jobs stays at NixOS's "auto" (one job per core): both hosts have
      # the RAM for it (32 and 62 GiB). A small-RAM host should cap it, and
      # bring `cores` down to match — parallel heavy C++ builds are how a
      # former 16 GB host hit the OOM killer.
    };

    # Compressed RAM swap. Gives memory pressure somewhere to spill during large
    # rebuilds; on framework it fills before the @swap swapfile does.
    zramSwap.enable = true;

    # ── Userspace OOM killer ─────────────────────────────────────────────────
    # NixOS runs systemd-oomd by default but monitors no cgroups, so it never
    # acts. These have it kill the worst cgroup once memory pressure (time
    # stalled on reclaim) stays high, before the desktop freezes — the kernel's
    # OOM killer only fires when RAM *and* swap are gone, and framework has
    # ~47 GiB of swap. Pressure, not free memory, which is also why this is
    # oomd and not earlyoom. User slices cover apps; the system slice covers
    # nix-daemon builds (and ollama on home-desktop). oomd kills a whole
    # cgroup, so keybind-launched apps get their own scope (`app()` in
    # config/hypr/hyprland.lua) rather than sharing Hyprland's.
    systemd.oomd = {
      enableUserSlices = true;
      enableSystemSlice = true;
    };
  };
}
