# NixOS Config Comparison

Comparing this repo against [Misterio77/nix-config](https://github.com/Misterio77/nix-config) and [fufexan/dotfiles](https://github.com/fufexan/dotfiles).

---

## Architecture / Module Pattern

**This repo** uses import composition for everything except base system config. `hosts/common/optional/` holds 20+ standalone config files; hosts list what they need in `imports = [...]`. `modules/nixos/base.nix` is the only remaining option-flag module (timezone, username, power management). This matches the Misterio77 pattern.

**Misterio77** uses import-based composition — `hosts/common/global/` (always loaded) + `hosts/common/optional/` (imported per-host). No option namespace at all; each feature is a standalone file that's either in the import list or isn't.

**fufexan** uses `flake-parts` as the flake framework instead of a hand-rolled `mkHost`, with a `system/` top-level for NixOS config split by category (`system/core/`, `system/hardware/`, `system/network/`, etc.).

---

## Home Manager Structure

**This repo**: `home/max/` split into `default.nix` (entry), `calendar.nix`, `claude.nix`, `git.nix`, `cli.nix`, `desktop.nix`, `discord.nix`, `lan-mouse.nix`, `packages.nix`, `spicetify.nix`, `terminal-toys.nix`, `tui-themes.nix`, with shared modules in `modules/home/`. Shared `git` args extracted into `sharedHmArgs` in `flake.nix` so per-host hmArgs only contain what differs.

**Misterio77**: `home/gabriel/features/cli/`, `features/desktop/hyprland/`, `features/games/`, etc. Per-host home files (`alcyone.nix`, `atlas.nix`) import only the features that host needs.

**fufexan**: `home/terminal/`, `home/programs/`, `home/services/`, `home/editors/`, `home/profiles/` for coarse machine roles.

This repo's split is shallower than the references — features aren't composable per-host yet — but it's no longer a single monolithic file.

---

## Secrets Management

**This repo**: `sops-nix` (`hosts/common/optional/sops.nix`) — `secrets/common.yaml` holds the login password hash, and per-host files hold each workstation's Syncthing identity; each host decrypts with its own plain age key. `sshKeys = [ ]` still. The old inline hash is in git history, so the password is being rotated: framework done 2026-12-01, home-desktop left (TODO.md).

**Misterio77**: `sops-nix` — encrypted `secrets.yaml` per host, committed to git, decrypted at activation via age/GPG.

**fufexan**: `agenix` — `secrets/*.age` files, same model.

---

## Feature Matrix

| Feature | This repo | Misterio77 | fufexan |
|---|---|---|---|
| Secure boot | Limine `secureBoot` (on for framework, off on home-desktop) | lanzaboote | lanzaboote |
| Secrets | sops-nix | sops-nix | agenix |
| Impermanence | No | Yes (ephemeral btrfs root) | No |
| Binary cache | No | Self-hosted (cache.m7.rs) | Cachix |
| Hyprland config | Lua files (+ Nix-generated fragments) | Nix DSL | Lua files |
| Bar | DMS (Quickshell) | waybar | Quickshell (QML) |
| CI | GitHub Actions | Hydra (self-hosted) | GitHub Actions |
| Git signing | SSH (per-machine key) | GPG | GPG |
| Flake framework | Hand-rolled mkHost | Hand-rolled | flake-parts |
| HM structure | Feature files | Feature directories | Category directories |
| Module pattern | Import composition (+ base options) | Import composition | Import composition |

---

## What's Worth Adopting

### Still to do

**Per-host polish:**
- **`nixos-hardware` modules** — low value for `home-desktop` (everything already configured manually); `framework` uses its platform module

**Only matters with multiple real hosts:**
- **Binary cache / Cachix** — worth it once custom derivations take time to build; `pkgs/` only carries small local derivations (the palette wallpapers, claude-account, obsidian-appimage) so far

**Advanced / optional:**
- **Impermanence** — ephemeral root forces explicit declaration of all persistent state; very clean but requires upfront planning
- **flake-parts** — only worth migrating to if the flake gets significantly more complex

### Done

- **`nh`** — in `modules/nixos/base.nix`; `nixup` alias and `sysup()` use `nh os switch /etc/nixos`
- **`nix-index` + `comma`** — `nix-index-database` flake input; `, <pkg>` to run anything; configured in `home/max/packages.nix`
- **`statix` + `deadnix` in CI** — `lint` job in `.github/workflows/ci.yml`
- **Dev shell** — `nix develop` gives nixfmt, statix, deadnix, nil; defined in `flake.nix`
- **Specialisation on the laptop** — `powersave` boot entry in `hosts/framework/default.nix` (swaps power-profiles-daemon out for TLP, since ppd is its default)
- **Secrets management** — sops-nix, 2026-09-28 (`hosts/common/optional/sops.nix`)
- **Secure boot** — Limine's `boot.loader.limine.secureBoot`, enrolled and on for framework (2026-11-03); home-desktop can follow with `sbctl create-keys` + `sbctl enroll-keys`
