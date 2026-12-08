# CLAUDE.md

## Project Overview

NixOS workstation configuration using **Nix Flakes** and **Home Manager**. Declarative, reproducible, fully idempotent.

Two hosts: `home-desktop` (RTX 40-series, Hyprland, gaming) and `framework` (Framework 13 Pro, Core Ultra X7 358H / Arc Xe3 — the shared workstation stack without home-desktop's NVIDIA/CUDA/fan2go, Apollo streaming host and homelab-repo maintenance, plus WinBoat, Clight and WiFi geolocation; LUKS-encrypted root, `nixos-hardware` platform module). Both are workstations; servers live in a separate repo.

## Key Conventions

### Module system

Two patterns in use:

1. **Option-flag modules** (`modules/nixos/`) — only `base.nix` remains here. Exposes `custom.base.*` options; hosts set these to configure timezone, username, power management, etc.

2. **Import composition** (`hosts/common/optional/`) — pure config files, no options. Each file is self-contained: it declares packages, services, and options directly. `hosts/common/workstation.nix` imports `base.nix` plus every optional file both hosts use (and sets `custom.base.enable`); each host imports it and adds only its extras (home-desktop: nvidia, cuda, gaming-streaming, fan2go, restic-maintenance, ollama, comfyui, open-webui; framework: winboat, clight, moonlight, geoclue-iwd, touchpad-toggle).

The `hyprland` NixOS module is enabled inside `hosts/common/optional/productivity.nix`. The shared HM modules (`modules/home/`) are imported unconditionally from `home/max/default.nix`; GUI pieces gate themselves on `custom.hm.compositor != "none"` (the option's default). Rule of thumb: `modules/home/` holds program configuration and the `custom.hm.*` options it reads (compositor, monitors, wallpapers); `home/max/` holds this user's own picks — packages, accounts, identities, per-app extras with no option behind them.

### Option hierarchy (base module only)

```
custom.base.{enable, username, timezone, powerManagement, firewall, hashedPasswordFile, sshKeys}
```

### hosts/common/optional/ files

| File | Purpose |
|---|---|
| `development.nix` | Language runtimes, dev tools, nix-ld (sshd configured but disabled; direnv is per-user in `home/max/cli.nix`) |
| `podman.nix` | Podman + Docker compat |
| `expo.nix` | Android Studio, and opens Metro's port (8081/tcp) so a phone can load an Expo dev build (both hosts; LAN-wide on home-desktop, tailnet-only on framework — Metro serves app source). Toolchains stay in per-project flakes; adb USB access comes from systemd's uaccess rules |
| `libvirt.nix` | libvirt / QEMU-KVM |
| `winboat.nix` | WinBoat (Windows 11 guest, apps over RDP) for Power BI Desktop, on Podman — asserts `podman.nix`. `chattr +C` the install folder before first-run setup (framework only) |
| `db-gui.nix` | Beekeeper Studio, mycli, litecli, PostgreSQL 18 client tools (`psql`, `pg_dump`) |
| `duckdb.nix` | DuckDB |
| `cloud-tools.nix` | kubectl, helm, opentofu, AWS/Azure/GCP CLIs, SSM Session Manager plugin (`aws ssm start-session` tunnels) |
| `productivity.nix` | Hyprland, the DMS greeter (unstable's `dux-greeter` module + package on greetd — DMS 2.1 split the greeter out of the shell, so 26.05's `dms-greeter` module is disabled; in its own Lua Hyprland; hosts append monitor/cursor lines to `compositor.customConfig`; its background is DMS's lock wallpaper), PipeWire, core desktop apps, gvfs (Luciole's trash/media/remote), syncthing. Syncthing: flake-authoritative (`overrideDevices`/`overrideFolders`, so GUI changes revert on rebuild), folder `~/SyncDrive` shared with the homelab (hub, tailnet) and the workstations, plus `obsidian` (`~/Obsidian`, on the hosts in `obsidianHosts`, shared with the homelab only; `workspace*.json` and `.git` ignored), every peer dialled by tailnet name with discovery, relays and UPnP off (its port is tailnet-only on the laptop, like KDE Connect's); each workstation's cert/key comes from `secrets/<hostname>.yaml` when that file exists (hosts without one generate their own), so device IDs survive a reinstall. Peers/folders are mirrored in the nixos-homelab repo — change both |
| `stylix.nix` | Stylix theming (base16 Gruvbox Material, fonts, cursor) |
| `creative-apps.nix` | GIMP, Inkscape, Krita; LMMS 1.3 (upstream AppImage via `lmms-appimage` flake input, not nixpkgs' stale 1.2.2) + Surge XT for LV2 synths |
| `dj.nix` | Mixxx for the Pioneer DDJ-400 (built-in mapping; class-compliant, no driver) + Mixxx's controller uaccess udev rules. Audio via PipeWire's JACK: Main = DDJ ch 1-2, Headphones = ch 3-4 (DDJ profile "Pro Audio" if only 2 channels show) |
| `streaming-tools.nix` | Shotcut, LosslessCut, gpu-screen-recorder |
| `google-chrome.nix` | Google Chrome |
| `pwas.nix` | Declarative "installed" web apps (Teams, Google Chat, WhatsApp, Outlook, OneDrive, Immich and AI Chat — tailnet-only — plus the Keychron Launcher and NuPhy IO WebHID configurators, at their exact origins) via Chrome `--app` mode — `.desktop` entries generated with `makeDesktopItem`, edit the `apps` list here to add/remove. `icon` is required: a Papirus name, or a store path for apps Papirus lacks (Immich and AI Chat use pinned upstream logos) |
| `luciole.nix` | Noctalia's binary cache (`noctalia.cachix.org`) for Luciole, the file manager (both hosts; the app itself is `home/max/luciole.nix`), and Luciole as the portal's FileChooser (GTK fallback; restates hyprland's `default`, since `/etc/xdg`'s `hyprland-portals.conf` replaces the package's). Firefox uses the portal picker (`modules/home/firefox.nix`). First switch needs the cache passed by hand — command in the file header |
| `comms.nix` | Zoom (Discord is per-user, in `home/max/discord.nix`) |
| `nvidia.nix` | NVIDIA driver (open, RTX 40-series) |
| `cuda.nix` | CUDA / cuDNN stack |
| `gaming.nix` | Steam, Gamemode, Gamescope, Mangohud, controllers |
| `wine.nix` | Wine (WoW64 staging), winetricks, DXVK |
| `gaming-streaming.nix` | Apollo (Sunshine fork) — the streaming *host*; imports `moonlight.nix` so a host is also a client. Desktop-only: `capSysAdmin` + `openFirewall`. Carries `apollo-cve-2026-32253.patch` (client-cert validation fix Apollo merged but never released) — drop it once `apollo-flake` builds a fixed Apollo |
| `moonlight.nix` | Moonlight — the streaming *client* alone, no service and no firewall hole (framework) |
| `fan2go.nix` | Moving-average fan control (home-desktop; replaces fancontrol) |
| `lan-mouse.nix` | Software KVM between home-desktop and framework: opens its port on `tailscale0` only (asserts `tailscale.nix`), peers are pinned by tailnet IP (`ips` in `lanMouse` — lan-mouse's own resolver returns nothing for MagicDNS names). Config in `home/max/lan-mouse.nix` + `lanMouse` hmArgs; on/off from the Control Center's Lan Mouse tile (`config/dms/lanMouseTile/`) |
| `logitech.nix` | Solaar + logitech-udev-rules for Unifying/Bolt peripherals (MX Ergo S); also owns the Bolt receiver's wakeup-disable udev rule, so it follows the receiver between machines. Tray unit + `config/solaar/rules.yaml` wiring in `modules/home/wm/hyprland.nix` (Solaar owns `config.yaml`, so only `rules.yaml` is declared). Pairing and key diversion are per-machine device state — see the file header |
| `keyboards.nix` | Configurator/flashing access for the programmable keyboards: QMK udev rules (Sofle bootloader/DFU), NuPhy Air75 V3 hidraw rule, Vial hidraw rule, Keychron (vendor `3434`, M7 mouse) hidraw rule for Keychron Launcher (home-desktop, framework) |
| `clight.nix` | Ambient-light auto-brightness for the internal panel (framework). Backlight module only — gamma/dimmer/keyboard/screen are off (DMS Night Mode and hypridle own those); DPMS stays on with `-1` (never) timeouts, because with dimmer *and* DPMS off Clight force-disables inhibit and the tile's Pause stops working; fades off (clightd 5.9 drops to raw 0 when fading to the current level); curves floored at 3% so darkness never blacks the panel; clightd built without DDC (overlay) so docked monitors stay with the DMS slider; the package's XDG autostart entry (an unconfigured second Clight that blanks the screen) is hidden; never order clight after hypridle (ordering cycle drops clight's start). Its tile is DMS's first-party `dankClight` plugin, installed wherever `services.clight` is on, patched so an icon tap toggles pause from Clight's live state |
| `tailscale.nix` | Tailscale client (reaches the Tailscale-only services in the servers repo) + systemd-resolved for MagicDNS. Log in once per machine with `sudo tailscale up --operator=max` |
| `touchpad-toggle.nix` | udev rule making each touchpad's sysfs `inhibited` switch writable by `users`, for `Super+Shift+T` (`config/hypr-scripts/touchpad-toggle.sh`; `test` = off for 5 s). Kernel-level on purpose: Hyprland's per-device `enabled = false` can't be undone within a session (framework) |
| `geoclue-iwd.nix` | WiFi geolocation under iwd (framework), for DMS's auto-located weather: GeoClue's wifi source only scans via wpa_supplicant, so a root timer (10 min + NetworkManager `up`) has iwd scan, looks the BSSIDs up on BeaconDB and writes `/etc/geolocation` for GeoClue's static source (wifi source kept for its GeoIP fallback); a BeaconDB 404 deletes the file. home-desktop instead pins Christchurch with `enableStatic` (Spark's GeoIP says Auckland) |
| `sops.nix` | sops-nix secrets (both hosts): decrypts `secrets/*.yaml` with the host age key at `/var/lib/sops-nix/key.txt`; sets `custom.base.hashedPasswordFile`. Recipients in `.sops.yaml`; admin key shared with the homelab repo. Per-host files `secrets/home-desktop.yaml` and `secrets/framework.yaml` (Syncthing identity) are decryptable by admin + that host only |
| `plymouth.nix` | Boot splash (both hosts) — Gruvbox bg + spinning snowflake; also themes the framework LUKS prompt. Own script theme (`config/plymouth/`, Stylix's plymouth target disabled): it re-centres every frame, since the displays change mid-splash (simpledrm → real KMS driver) |
| `limine.nix` | Limine boot manager, Gruvbox-themed menu + wallpaper (both hosts; replaces systemd-boot — for Secure Boot use `boot.loader.limine.secureBoot`) |
| `btrfs.nix` | The btrfs-with-`@nix` disko layout (both hosts): systemd-initrd retry for `initrd-find-nixos-closure` across btrfs's first-mount window, plus a monthly `autoScrub` |
| `restic.nix` | Nightly restic backup of the home folder to B2 (both hosts): bucket `maxabbot-workstation-backup`, one repo per host at `/<hostname>` with its own password, B2 key and healthchecks.io check, all under `restic-workstation/` in `secrets/<hostname>.yaml`. Off (with an eval warning) until that block exists — the setup steps are in the file header. Excludes Steam (bar `userdata`), caches, toolchains, VM images, `~/SyncDrive` (the homelab backs it up) and `~/Old PC backup`. Each host prunes its own repo monthly (`restic-home-maintenance`); `sudo restic-home …` is the repo with its environment set |
| `ollama.nix` | Ollama on the RTX 4070 (home-desktop): unstable's `ollama-cuda` from `cache.nixos-cuda.org` (the first switch needs the cache passed by hand — command in the file header), port 11434 on `tailscale0` only (Ollama has no auth; asserts `tailscale.nix`). `loadModels` pulls the declared models after a switch; 32k context with flash attention + q8 KV cache. opencode (`home/max/opencode.nix`) is the client on both hosts. Usage, model sizes and speeds: `docs/guides/local-ai.md` |
| `comfyui.nix` | ComfyUI image/video generation (home-desktop): unstable's service module (imported by path) and `pkgs.unstableCuda`'s package (flake.nix: unstable with `cudaSupport`), so CUDA torch comes from `cache.nixos-cuda.org` (asserts `ollama.nix`, which adds the cache). Port 8188 on `tailscale0` only (no auth). FLUX.2 klein 4B declared in `models` (pinned HF revisions, ~16 GB); other models by hand into `/var/lib/comfyui/models/` or via ComfyUI-Manager (`--enable-manager`) — custom nodes can't pip-install, so their deps go in `extraPackages`. Shares VRAM with Ollama |
| `open-webui.nix` | Open WebUI, a chat page for Ollama (home-desktop): port 8080 on `tailscale0` only, single-user with no login (`WEBUI_AUTH` off — can't become multi-user without a fresh `/var/lib/open-webui`). Package from `pkgs.unstableCuda`, only because it's unfree and `cache.nixos-cuda.org` carries it. Opened as the "AI Chat" app (`pwas.nix`); asserts `ollama.nix` |
| `restic-maintenance.nix` | Weekly `restic check` and monthly `forget --prune` of the *homelab's* B2 repo (home-desktop only; backs nothing up). Repo and password must match nixos-homelab's; `sudo restic-repo …` |

### Home Manager

- Wired as a NixOS module via `home-manager.nixosModules.home-manager`.
- `mkHost` sets `networking.hostName`, passes `machineType` (`"desktop"` / `"laptop"`) as a module argument to both NixOS and HM modules, and passes `hmArgs` to `home-manager.extraSpecialArgs`. **Do not** add `extraSpecialArgs` inside a host's `default.nix` — this conflicts with `mkHost` and is a recurring footgun.
- Shared args (git name/email) live in `sharedHmArgs` in `flake.nix`; per-host args override via `sharedHmArgs // hmArgs`.
- `home/max/` is split into feature files: `default.nix` (entry), `calendar.nix` (dcal, DMS's calendar daemon, as a user service; accounts are per-machine — `dcal account add caldav` for the homelab's Radicale, `dcal account add microsoft` for work), `dictation.nix` (voxtype voice dictation, Whisper large-v3-turbo on each host's own GPU via Vulkan — the 4070, or framework's Arc (~2 s for a 10 s sentence); on per host with the `dictation` hmArg (both); `Super+Z` toggles record/type — a toggle because Hyprland release binds need the modifiers still held), `opencode.nix` (opencode, unstable's, pointed at home-desktop's Ollama over the tailnet — its `models` must be ones that host has pulled), `claude.nix` (Claude Code: the package + `sox` for voice mode, and its theme + status line, merged into `~/.claude/settings.json` on activation — Claude Code rewrites that file, so it isn't a symlink, and an in-app `/theme` change reverts on rebuild; plus `claude-account` (`pkgs/claude-account/`), which saves logins (`.credentials.json` + `~/.claude.json`'s `oauthAccount`) under `~/.claude/accounts/` and swaps between them with settings/memory shared — the claudeUsage widget's popout drives it), `git.nix` (commits and tags SSH-signed with a per-machine `~/.ssh/git-signing` key, created on activation; its `.pub` goes on GitHub as a *Signing Key*, not an auth key. GitHub won't take one key on two accounts, so the work account uses a machine-local `~/.ssh/git-signing-work` set in the untracked `~/.config/git/work.inc`; `allowed_signers` trusts every `git-signing*.pub`), `cli.nix`, `desktop.nix` (hides Apollo's Sunshine launcher entries), `kando.nix` (Kando pie menus as a user service; `Super+A` / `Super+Shift+A` call its global shortcuts `apps` (app wheel) and `system` (lock/suspend/reboot/logout); bundled default theme recoloured from the palette via `menuThemeColors`; menus.json/config.json declared there as read-only store symlinks, so Kando's editor can't save — each item's arrow quickSelectKey must match its angle; window rule in `hyprland.lua`), `lan-mouse.nix`, `luciole.nix` (Luciole, Noctalia's Wayland file manager, from the `luciole` input pinned to a release tag — the default file manager: `Super+E`, `inode/directory` and "Show in folder" (its FileManager1 D-Bus service); browses archives itself, File Roller stays the archive default from elsewhere; `config.toml` declared, `colors.toml` mapped from the palette like the DMS theme; Luciole's Settings page writes `settings.toml`, which overrides the declared values), `packages.nix`, `spicetify.nix` (the Spotify client, patched at build time via the `spicetify-nix` input — so no plain `spotify` in `packages.nix`; colour-only Gruvbox theme mapped from the palette by hand, Stylix's spicetify target off; extensions, snippets and custom apps listed there), `discord.nix` (Discord + Vencord via the `nixcord` input, which packages Discord itself from a pinned upstream build — `nix flake update nixcord` updates it; plugins declared there, in-client toggles revert on rebuild; Stylix's nixcord target themes it), `mixxx.nix` (a "Pioneer DDJ-400 (Rekordbox defaults)" Mixxx mapping: the stock DDJ-400 files from `pkgs.mixxx` plus `config/mixxx/Pioneer-DDJ-400-rekordbox.js`, which overrides stock functions — sync latches, double-press LOAD clones the other deck, single-slot Beat FX, start-up SysEx re-sent once PortMidi's output is up; installed to `~/.mixxx/controllers`. `config/mixxx/apply-settings.py` writes the mapping choice, BEAT FX effect list and DDJ sound outputs into Mixxx's own files on activation — skipped while Mixxx runs or before its first run), `tauon.nix` (Tauon Music Box, the local music library player — mpv stays the single-file default; Gruvbox theme rendered from the palette by `config/tauon/gruvbox-material.ttheme`, selected by setting `theme-name` in `tauon.conf` on activation, since Tauon rewrites that file), `terminal-toys.nix`, `tui-themes.nix` (palette themes for TUIs with no Stylix target — currently VisiData, via kitty's ANSI slots).
- Setting `compositor = "none"` skips Hyprland and the DMS shell entirely via `mkIf`.
- The browser is Firefox (`modules/home/firefox.nix`; Zen was removed 2026-11-29): owns links, `Super+B` and `$BROWSER`, HM `programs.firefox` with extensions from the `firefox-addons` input. Its chrome colours live in userChrome from the palette (Stylix's target only supplies fonts and reader mode), and the chrome is opaque — the hover-expanded vertical-tab sidebar leaves stale frames over a translucent window.
- Wallpapers are awww's (`modules/home/wm/hyprland.nix`): `wallpaper`/`wallpaperPortrait`/`wallpaperNight` hmArgs. `hypr-wallpaper` sets day or night (sunset–sunrise from `dms ipc call night getSchedule`) at login, on `nixup` when the images change, and on a 5-min timer that only acts at a day/night change, so DMS picker picks survive. `wallpaperEngine = true` (home-desktop) adds `modules/home/wm/wallpaper-engine.nix`: linux-wallpaperengine as a user service over awww, outputs → Workshop IDs set at runtime with `wallpaper-engine set <output> <id>` (needs Wallpaper Engine installed in Steam).
- The desktop shell is DMS (DankMaterialShell, 2.1 — nixpkgs' `dux-shell`): `modules/home/wm/dms-package.nix` (the patched package), `modules/home/wm/dms.nix` (declared settings/bars, `shell-dms.service`) and `modules/home/wm/dms-plugins.nix`; design notes in `docs/SHELLS.md`.

### Rebuild

```bash
nixup   # nh os switch /etc/nixos  (auto-detects host by hostname)
# or explicitly:
sudo nixos-rebuild switch --flake /etc/nixos#<host>
```

### Flake updates

`.github/workflows/update-flake-lock.yml` opens (or refreshes) a `flake.lock: weekly update` PR every Monday morning NZ time, then dispatches `ci.yml` on its branch (a GITHUB_TOKEN-opened PR doesn't trigger CI by itself). Merge it, then `nixup` per host; nh shows the package diff before switching. Needs the repo setting "Allow GitHub Actions to create and approve pull requests".

### Pre-commit hook

`.githooks/pre-commit` runs CI's fast jobs (nixfmt, statix, deadnix, shellcheck) on the staged tree in a few seconds. `nix flake check` stays CI-only. Turn it on once per clone with `git config core.hooksPath .githooks` (entering `nix develop` also does it). Skip it with `--no-verify`.

### Shell scripts

All `*.sh` linted with shellcheck; quote properly. Use `bash` and prefer `set -euo pipefail` for new scripts (long-running event loops in `config/hypr-scripts/` intentionally omit it so one failed poll doesn't kill the loop).

### Machine-local state (not in Nix)

- **Obsidian vault:** `~/Obsidian` (moved from `~/Documents/Personal` on 2026-09-30). Since 2026-11-26 it is synced by Syncthing (`folders.obsidian` in `productivity.nix`, homelab as hub), replacing Obsidian Sync, which stays on until every device that edits the vault has joined. Then it gets switched off on all of them at once. A host joins via `obsidianHosts`, starting from an empty `~/Obsidian` (move any existing copy aside first, or every file that differs becomes a sync-conflict file). Only the `obsidian` package is declared; the vault's location lives in `~/.config/obsidian/obsidian.json`, which Obsidian rewrites itself, so it is deliberately not managed by Home Manager. On a fresh machine: let Syncthing fill `~/Obsidian`, then "Open folder as vault".

## Adding things

| Want to add… | Where |
|---|---|
| System-wide package (all desktop hosts) | `environment.systemPackages` in the relevant `hosts/common/optional/*.nix` |
| System-wide package (one host only) | `environment.systemPackages` in `hosts/<name>/default.nix` |
| New optional feature | New file in `hosts/common/optional/`; import it from `hosts/common/workstation.nix` if every host wants it, else from the hosts that need it |
| User package | `home.packages` in `home/max/packages.nix` |
| New HM feature | New file in `home/max/`, add to imports in `home/max/default.nix` |
| Plain-text dotfile | `config/<app>/...` + wire via `xdg.configFile` |
| Hypr script | `config/hypr-scripts/` — deployed as a store symlink to `~/.config/hypr/scripts/`, so edits need `git add` + `nixup` to take effect |
| DMS widget / plugin QML | `config/dms/` — installed into the DMS package or a plugin by `modules/home/wm/dms-package.nix` / `dms-plugins.nix`; needs `nixup` + `systemctl --user restart shell-dms` |
| Package not in nixpkgs | Add derivation under `pkgs/<name>/`, expose via `callPackage` in `overlays/default.nix` |

## Security

- Never commit credentials — `github_pat`, `*.iso` are gitignored.
- Secrets go in sops (`hosts/common/optional/sops.nix`, `secrets/*.yaml`, recipients in `.sops.yaml`) — never a literal in a `.nix` file, which lands in git and the world-readable store. Edit with `sops secrets/common.yaml` on home-desktop; a new per-host file needs its own `.sops.yaml` rule (above the admin-only catch-all) so it isn't encrypted to every host. The user password hash is `max-password-hash`; with `mutableUsers` on it only applies at user creation, so existing machines change password with `passwd`. The old inline hash is still in git history — treat that password as exposed.
- `sshKeys = [ ]` is empty by default; populate before enabling `services.openssh` for remote login.
- Secure boot: on the Limine hosts, set `boot.loader.limine.secureBoot.enable = true` after running `sbctl create-keys` + `sbctl enroll-keys` (see the `limine.nix` header).

## Theme

**Gruvbox Material Dark** across all apps. `config/stylix/palette.nix` is the single source of truth for colour values: Stylix (`hosts/common/optional/stylix.nix`) derives its base16 scheme from it and owns GTK/Qt/fonts/cursor; apps with richer needs (kitty, tmux, Starship, cava, limine, plymouth) have their Stylix targets disabled and interpolate the palette in their Nix modules instead. Plain-text configs (`shortcuts.css`, `hyprland.lua`, `config/plymouth/*`, plus `config/dms/gruvbox-material.json` for the DMS shell and `config/lock/gruvbox-rainbow-framework.svg`, framework's lock-screen background — it and the rainbow Nix wallpaper (Limine, the DMS lock) are rasterised by `pkgs/gruvbox-wallpapers` — and `config/claude/statusline.sh`, Claude Code's status line) are templates: `config/stylix/palette-subst.nix` renders their `@name@` / `@name-hex@` / `@name-rgb@` placeholders from the palette at build time — write placeholders there, never literal hex. Only `config/fastfetch/config.jsonc` is untemplated (named ANSI colours, nothing to sync).

Two `@token@`s are *not* palette placeholders. `docs/SHORTCUTS.md` carries `@host@`, substituted with the hostname in `modules/home/wm/hyprland.nix` (via `osConfig`) so the cheat sheet names the machine it's deployed on — don't route that file through `palette-subst.nix`. `config/claude/statusline.sh` carries `@dirSubstitutions@`, which `home/max/claude.nix` fills (after the palette pass) from Starship's `directory.substitutions`, so the status line's folder icons follow the prompt's.
