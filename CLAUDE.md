# CLAUDE.md

NixOS workstation configuration: **Nix Flakes** + **Home Manager**, declarative and idempotent. Each `.nix` file's header comment explains its own design and gotchas — read it before editing; this file holds only what spans files.

Two hosts, both workstations (servers live in the separate nixos-homelab repo):
- `home-desktop` — RTX 4070, gaming, Apollo streaming host, local AI (Ollama/ComfyUI/Open WebUI), homelab restic maintenance.
- `framework` — Framework 13 Pro (Core Ultra X7 358H / Arc Xe3), LUKS root, `nixos-hardware` module; adds WinBoat, Clight, Moonlight, WiFi geolocation, touchpad toggle.

## Layout

- `modules/nixos/base.nix` — the only option-flag module: `custom.base.{enable, username, timezone, powerManagement, firewall, hashedPasswordFile, sshKeys}`.
- `hosts/common/optional/*.nix` — import composition: self-contained config files, no options. `hosts/common/workstation.nix` imports `base.nix` plus every file both hosts use; each `hosts/<name>/default.nix` adds its extras. Hyprland and the DMS greeter are enabled in `productivity.nix`.
- `modules/home/` — HM program configuration and the `custom.hm.*` options it reads (compositor, monitors, wallpapers). Imported unconditionally from `home/max/default.nix`; GUI pieces gate on `custom.hm.compositor != "none"` (the default), which skips Hyprland and DMS entirely.
- `home/max/` — this user's own picks: packages, accounts, identities, per-app extras with no option behind them. One feature per file.
- Desktop shell: DMS 2.1 (nixpkgs' `dux-shell`) — `modules/home/wm/dms-package.nix`, `dms.nix`, `dms-plugins.nix`; design notes in `docs/SHELLS.md`. Wallpapers are awww's (`modules/home/wm/hyprland.nix`).
- Browser: Firefox (`modules/home/firefox.nix`).

## Footguns

- **`extraSpecialArgs`:** `mkHost` (flake.nix) sets `networking.hostName`, passes `machineType` (`"desktop"`/`"laptop"`) to NixOS and HM, and `sharedHmArgs // hmArgs` to `home-manager.extraSpecialArgs`. Never set `extraSpecialArgs` in a host's `default.nix` — it conflicts.
- **Colours:** `config/stylix/palette.nix` is the single source of truth. Plain-text configs are templates rendered by `config/stylix/palette-subst.nix` — write `@name@` / `@name-hex@` / `@name-rgb@` placeholders, never literal hex. Exceptions: `docs/SHORTCUTS.md`'s `@host@` (filled in `hyprland.nix`, don't route it through palette-subst) and `config/claude/statusline.sh`'s `@dirSubstitutions@` (filled in `home/max/claude.nix`). Theme is Gruvbox Material Dark everywhere.
- **Cross-repo:** Syncthing peers/folders (`productivity.nix`) are mirrored in nixos-homelab, as is the homelab restic repo (`restic-maintenance.nix`) — change both.
- **Tailnet-only services** (Ollama, ComfyUI, Open WebUI, lan-mouse, laptop Syncthing/KDE Connect) open their port on `tailscale0` only and assert `tailscale.nix`. Keep that pattern for anything without auth.
- **Files Claude Code or apps rewrite** (`~/.claude/settings.json`, Mixxx, Tauon) are merged on activation, not symlinked — in-app changes to declared keys revert on rebuild. Obsidian's `obsidian.json` is left unmanaged for the same reason.
- **Machine-local state, not in Nix:** the Obsidian vault at `~/Obsidian` (synced by Syncthing; a host joins via `obsidianHosts` with an *empty* folder), `~/.config/git/work.inc` and the work signing key.

## Adding things

| Want to add… | Where |
|---|---|
| System package, all hosts | `environment.systemPackages` in the relevant `hosts/common/optional/*.nix` |
| System package, one host | `hosts/<name>/default.nix` |
| New optional feature | New file in `hosts/common/optional/`; import from `workstation.nix` if every host wants it, else from the hosts that need it |
| User package | `home.packages` in `home/max/packages.nix` |
| New HM feature | New file in `home/max/`, add to imports in `home/max/default.nix` |
| Plain-text dotfile | `config/<app>/...` + `xdg.configFile` |
| Hypr script | `config/hypr-scripts/` — store symlink, so edits need `git add` + `nixup` |
| DMS widget / plugin QML | `config/dms/` — needs `nixup` + `systemctl --user restart shell-dms` |
| Package not in nixpkgs | `pkgs/<name>/`, exposed via `callPackage` in `overlays/default.nix` |

New files are invisible to the flake until `git add`ed.

## Workflow

- **Rebuild:** `nixup` (`nh os switch /etc/nixos`, host from hostname), or `sudo nixos-rebuild switch --flake /etc/nixos#<host>`.
- **Flake updates:** a weekly GitHub Action opens a `flake.lock: weekly update` PR and dispatches CI on it. Merge, then `nixup` per host.
- **Pre-commit:** `.githooks/pre-commit` runs nixfmt, statix, deadnix, shellcheck on the staged tree (`git config core.hooksPath .githooks`, or enter `nix develop`). `nix flake check` is CI-only. A Claude Code hook (`.claude/settings.json`) nixfmts each `.nix` file as it's edited.
- **Shell scripts:** shellcheck-clean, `bash`, `set -euo pipefail` — except long-running event loops in `config/hypr-scripts/`, which omit it on purpose.

## Security

- Never commit credentials (`github_pat`, `*.iso` are gitignored). The repo is public.
- Secrets go in sops (`sops.nix`, `secrets/*.yaml`, recipients in `.sops.yaml`) — never a literal in a `.nix` file (git + world-readable store). Edit with `sops secrets/common.yaml` on home-desktop. A new per-host file needs its own `.sops.yaml` rule above the admin-only catch-all.
- User password hash is `max-password-hash`; with `mutableUsers` it only applies at user creation — change passwords with `passwd`. The old inline hash in git history is exposed.
- `sshKeys = [ ]` by default; populate before enabling `services.openssh` for remote login.
- Secure Boot: `boot.loader.limine.secureBoot.enable = true` after `sbctl create-keys` + `sbctl enroll-keys` (see `limine.nix`).
