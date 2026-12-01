# nix — NixOS Configuration

Declarative, reproducible NixOS workstations using **Nix Flakes** and **Home Manager**.

## Hosts

| Host | Profile | Compositor | Features |
|------|---------|------------|----------|
| `home-desktop` | Gaming workstation (i7-13700K, RTX 40-series) | Hyprland | full stack |
| `framework`    | Framework 13 Pro (Core Ultra X7 358H, Arc Xe3) | Hyprland | full stack minus NVIDIA/CUDA; LUKS root |

## Structure

```
flake.nix                        # inputs, mkHost helper, devShells
hosts/
  home-desktop/                  # RTX 40-series gaming workstation
  framework/                     # Framework 13 Pro (Panther Lake, LUKS + btrfs, powersave specialisation)
  common/optional/               # Import-composition feature files
    productivity.nix             #   Hyprland, DMS greeter, PipeWire, Syncthing
    nvidia.nix                   #   NVIDIA open driver (RTX 40-series)
    gaming.nix                   #   Steam, Gamemode, Gamescope, controllers
    development.nix              #   Language runtimes, dev tools
    cloud-tools.nix              #   kubectl, helm, opentofu, cloud CLIs
    ...                          #   see CLAUDE.md for full table
modules/
  nixos/base.nix                 # Core system: packages, networking, fonts
  home/                          # Home Manager modules
    shell.nix                    #   Zsh, Starship, fzf, zoxide, atuin, tmux
    editor.nix                   #   Zed (primary) + VSCode (backup)
    apps.nix                     #   Kitty, btop, mpv, Zathura
    theme.nix                    #   Dark-mode prefs, Thunar translucency, MIME defaults (Stylix owns the rest, icons included)
    firefox.nix                  #   Firefox, the browser: extensions, Gruvbox userChrome
    thunderbird.nix              #   Thunderbird, Gruvbox userChrome
    wm/hyprland.nix              #   Hyprland (compositor-gated)
    wm/dms.nix                   #   DMS desktop shell: bar, panels, notifications (compositor-gated)
    wm/dms-plugins.nix           #   DMS plugins, pinned and declared
    wm/outputs.nix               #   Portrait/landscape output split for the bars
    wm/wallpaper-engine.nix      #   linux-wallpaperengine over awww (wallpaperEngine hosts)
    wm/kanshi.nix                #   Docked/undocked display profiles (laptop)
home/max/                        # User config entry point + feature files
overlays/                        # Custom package overrides
pkgs/                            # Local derivations
```

## Rebuild

```bash
nixup              # nh os switch /etc/nixos  (auto-detects host by hostname)

# Or explicitly:
sudo nixos-rebuild switch --flake /etc/nixos#home-desktop
```

## First install

See [docs/guides/nix-install.md](docs/guides/nix-install.md) — uses nixos-anywhere for automated partitioning + install in one command.

## Adding things

See the table in `CLAUDE.md`. Short version:

| Want to add… | Where |
|---|---|
| System package (one host) | `environment.systemPackages` in `hosts/<name>/default.nix` |
| System package (all desktop hosts) | relevant `hosts/common/optional/*.nix` |
| New optional feature | New file in `hosts/common/optional/`, import in the hosts that need it |
| User package | `home.packages` in `home/max/packages.nix` |

## Theme

**Gruvbox Material Dark** throughout — Hyprland, DMS, Kitty, tmux, Starship, btop, Zed, Zathura, GTK, Qt.

## License

[MIT](LICENSE)
