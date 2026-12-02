# Repository Audit — 2026-11-05 (security pass 2026-11-27, clarity pass 2026-12-01)

**2026-11-27:** a security-only pass over both hosts, read from the running
framework system and `nix eval` of both configurations (the live firewall and
`/etc/shadow` need root and were not read). Its fixes are the S6–S9 rows in §1;
S1 is restated and S10–S11 are new in §3. S4 is fixed.

Scope of the 2026-11-05 audit: the whole repo on `main`, plus the running framework system. The
2026-07-07 audit is in git history; its open items (secrets, xorg warnings) are
carried forward below where they still apply. During this audit work-laptop
(51b1c7e) and the vm host (20cb6c0) were removed, so two hosts remain:
home-desktop and framework.

Severity key: 🔴 fix soon · 🟡 worth fixing · 🔵 suggestion / cleanup

## Clarity pass — 2026-12-01

Code clarity and maintainability across the whole repo, not security (that
was 2026-11-27). Four parallel reviews (DMS; Hyprland and scripts; hosts,
flake and pkgs; Home Manager and docs), each finding checked by grep, `nix
eval` or against the deployed dux-shell 2.1.2. statix, deadnix, shellcheck
and nixfmt were already clean. Items are C-numbered; strike-through = done.

### Bugs

- ~~C1~~ `nixshell` alias expanded to `nix shell nixpkgs# pkg` (space after
  `#`), so it always failed. Now a function that prefixes every argument.
- ~~C2~~ `dc = "podman-compose"` named a command nothing installed.
  `podman.nix` installs podman-compose (also gives `podman compose` a provider).
- ~~C3~~ hyprland.lua said the game→primary rules are "skipped on hosts with no
  fixed primary (kanshi-owned)", but framework sets `primaryName = "eDP-1"`
  (added after that comment), so docked games open on the laptop panel and
  eDP-1 is the RANDR primary. Behaviour kept (user's call); comment
  corrected.
- ~~C4~~ Leaving gaming mode redressed bare outputs with the *day* image
  regardless of phase. `gaming-toggle.sh` and `wallpaper-fill.sh`'s
  nothing-to-copy fallback now run `hypr-wallpaper --force` (now on PATH).
- ~~C5~~ `wallpaperSeeds` said "every wallpaper in the repo" but hardcoded 3
  of 5, so home-desktop's picker never offered mountains-2 / waterfall-2. Built
  from `readDir config/wallpapers` now.
- ~~C6~~ The first-run `dmsDefaultBar` seed lacked 2.1's `hideOnFullscreen`
  (would land undefined on a fresh machine), and `controlCenterDefault` had
  the brightness/volume sliders without `small`. Both re-synced to 2.1.2.
- ~~C7~~ `tmux-sessionizer` decided "no server" from `pgrep -x tmux`, which
  matches clients, not a detached server → "duplicate session". The
  `has-session` path already covers every case; targets use `=` exact match.
- ~~C8~~ kitty ran at its stock 11pt: Stylix's `sizes.terminal = 13` only
  reached it through the kitty target, which is off. 13pt tried and
  rejected; 11pt kept, PACKAGES.md to say so.

### Dead code

- ~~C9~~ Seven DMS tooltip patches (RamMonitor, CpuTemperature,
  GpuTemperature, DiskUsage, Clock, Weather, IdleInhibitor) plus Clock.qml's
  import patch, for widgets on no bar (bars are declared; the dock is off and
  holds launcher/apps/trash only). Only BarSystemMonitor uses tooltips.
- ~~C10~~ `gaming.nix`: `services.udev.packages = [ pkgs.steam ]` — the
  package has no `lib/udev`; rules come from `hardware.steam-hardware`.
- ~~C11~~ `dpms.sh toggle` (its caller, the old Settings "Wake" chip, went in
  f77e07c); `refocus_if_dark`'s comment rewritten for hold-off.
- ~~C12~~ `outputs.nix`'s unused `allOutputs`.
- ~~C13~~ `custom.base.hashedPassword` / `initialPassword` (pre-sops, unset).
- C14 `dms.nix` legacy `DankMaterialShell` dir migration: done on framework
  (both paths are already symlinks). Check home-desktop, then drop it.
- ~~C15~~ Empty untracked `config/sddm/`.

### Structure

- ~~C16~~ `hosts/common/workstation.nix` imports base.nix + the 26 shared
  optional modules and sets `custom.base.enable`; hosts list only extras.
  corefonts + i2c → productivity.nix, `canTouchEfiVariables` → limine.nix
  (its dead systemd-boot guard dropped). Package/font/unit/etc/firewall sets
  evaluated identical.
- ~~C17~~ `dms-package.nix` holds the patched package (derivation unchanged
  by the move); `patchQml` prepends `share/quickshell/dms/`; the five longest
  bodies are `config/dms/patches/*.qml`; `controlCenterAdd` derives from
  `controlCenterOrder`; `barWidget` → `ifInstalled`; `patchPlugin` helper in
  dms-plugins.nix. *Not done:* one named binding per patch group (the chain
  is commented per group instead). The nixMonitor/dankscale detail page and
  the deviceBatteries gauge copies became `ccDetailPage` / `batteryGauge`
  (2026-12-02; plugin output identical bar whitespace).
- ~~C18~~ `config/hypr-scripts/lib.sh`: `GAMING_STATE_FILE`, `AWWW_FX`,
  `newest_wins`, `wait_kanshi_applied` (Nix side: `awwwFx`).
  `outputs.nix`'s `isPortrait` (transform 1/3/5/7) is the one rotated test.
  gaming-toggle's DPMS kick goes through dpms.sh. hyprland.lua's gaming rules
  driven by one `gameClasses` list. *Not done:* login/activation could call
  `wallpaper-redress.sh` instead of choosing portrait vs cheat-sheet
  themselves. shortcuts-wallpaper.sh's three python3 passes are one awk
  function (2026-12-02; same HTML).
- ~~C19~~ kanshi.nix helpers (`internalOn`/`internalOff`/`anyOther`/
  `profile`); generated config identical.
- ~~C20~~ `hosts/common/restic-common.nix`: endpoint, B2 wait, ping,
  hardening. restic-maintenance stays home-desktop-only by design.
- ~~C21~~ `custom.hm.nvidia` from `osConfig` videoDrivers;
  `monitors.primaryName` defaults from `monitors.primary`.
- ~~C22~~ eza/bat/Zed/nano duplicates; base.nix's system copies of HM tools
  kept for root/non-HM sessions (commented). CLAUDE.md states the
  `home/max` vs `modules/home` rule. lan-mouse's port is set once, in
  the NixOS module, and passed to HM as `lanMousePort` (2026-12-02).

### Comments and docs

- ~~C23~~ Stale code comments fixed (flake.nix, firefox/apps/palette
  headers, hyprlock, work-laptop, Vial rule now uaccess-only, DMS 2.x file
  names and version history, hyprland.lua header/cava/wallpaper).
- ~~C24~~ SHELLS.md: per-widget settings, five more plugins, "four things",
  2.1, weather via GeoClue, Control Center homes for rebuild/keybinds/capture.
- ~~C25~~ PACKAGES.md, TODO.md, SHORTCUTS.md, config-comparison.md,
  README.md and both framework guides re-synced with the code.

### Latent

- ~~`builtins.fromJSON` on a monitor's scale (hyprland.nix, kanshi.nix) fails
  evaluation on `scale = auto`, which `monitorToLua` allows.~~ Fixed
  2026-12-02: `outputs.nix`'s `scaleOf` returns null for `auto`; Xft.dpi
  guesses 1x, and kanshi's internal-scale default stops with a message asking
  for an explicit `custom.hm.kanshi.internal.scale`.

## Tooling results

- `nix flake check --no-build` passes for both hosts. The only warnings are
  the nine *"The xorg package set has been deprecated"* ones, all from
  `apollo-flake` on home-desktop.
- statix, deadnix, shellcheck (every script, `config/scripts/autoclick`
  included) and nixfmt-tree are clean. The NixOS and Home Manager `warnings`
  lists are empty on both hosts.
- framework's toplevel built from HEAD was identical to the running system.
- Every palette `@token@` in the templates resolves; every MIME default names
  a desktop file that exists.
- No failed system or user units. The 91 quickshell coredumps on 2026-11-05
  12:48–12:54 came from a nested-Hyprland greeter preview, not from config.

---

## 1. Fixed in this pass

| Commit | Fix |
|---|---|
| 7eeda73 | delta was never git's pager: HM's `programs.delta.enableGitIntegration` defaults to false |
| 7eeda73 | tmux `Prefix+f` ran the sessionizer through `run-shell`, which has no TTY, so fzf couldn't start; it uses `display-popup` now |
| 7eeda73 | `alias cc="cargo check"` shadowed the C compiler; now `ck` |
| 7eeda73 | Zed's nil formatter called a bare `nixfmt`, which is only on PATH in the devShell |
| 96cc62b | direnv was hooked twice (system `programs.direnv` and HM); only HM's remains |
| 96cc62b | `hyprland.lua` still loaded DMS's `outputs.lua`, superseded by the live-apply patch; any file DMS wrote would have overridden `monitors.lua` on reload |
| 96cc62b | Nix Monitor's icon named "FiraCode Nerd Font", which isn't installed |
| 96cc62b | `resume-probe.sh` watched hyprlock, removed in 2249eb0; it now records logind's LockedHint and the DMS lock's quickshell process |
| 02265e7 | framework opened KDE Connect (1714-1764) and Steam Remote Play on every network; KDE Connect is tailnet-only and Remote Play closed on the laptop (`machineType`) |
| b475523 | Docs drift: SHORTCUTS (`z`, scratchpad, lid), PACKAGES (ncspot, sessionizer key), SHELLS (`wake-monitors.sh`), config-comparison (secrets, Secure Boot), TODO (SDDM), README, and the stale cross-references in `logitech.nix` and `lan-mouse.nix` |
| 2668c0e | `gaming-toggle.sh` hardcoded DP-3/DP-2; the bind now passes `monitors.lua`'s connectors. Its exit path also drew the cheat sheet over home-desktop's `wallpaperPortrait` (cave.jpg); it uses `wallpaper-redress.sh`, which picks the right one |
| 2668c0e | The system monitor pill ran `nvtop -s` every 2 s per bar; one shared `GpuStatsService` singleton now polls, every 10 s on battery and only while a pill is shown |
| 2668c0e | Cleanups: no-op opacity rules in `hyprland.lua`; `MOZ_ENABLE_WAYLAND` and `QT_AUTO_SCREEN_SCALE_FACTOR`; duplicate `wl-clipboard`, `enable32Bit` and `vulkan-loader`; `libva-utils` moved out of `extraPackages`; `max-jobs` left at NixOS's `"auto"` instead of a cap both hosts overrode |
| ea585ed | CI only evaluated, so the `--replace-fail` patches to DMS, its greeter and plugins broke only at local build time; flake `checks` now hold those 11 derivations and CI builds them (`nix flake check` without `--no-build`) whenever a file they're built from changed; other pushes only evaluate. CI's shellcheck also covers `config/scripts/autoclick` now |
| 6c3e2ce | CI builds the checks only when a file they're built from changed; other pushes evaluate only |
| ce41270 | Output-neutral refactor (both toplevels byte-identical): `dms.nix`'s `hostName == "framework"` checks became the `lockWallpaper` hmArg and `custom.hm.dms.hiddenOutputs`; `mkHost` sets `networking.hostName` and forwards `machineType`, dropping the unused specialArgs; one `location` in `base.nix` for Clight and gammastep; kanshi's internal panel defaults from `monitors.primary`; ignored `? defaults` and the unused `custom.base.fancontrol` removed |
| 9e633e2 | OpenRGB on home-desktop only; `claude-code-nix` follows `nixpkgs-unstable` (one fewer nixpkgs in the lock) |
| 20b1f9f | HM activation uses `run` instead of the deprecated `$DRY_RUN_CMD`, and a dry run no longer writes `.hm-tmp` files (B2). Style: framework's second `boot` block, delta's literal hex (now palette `diffAddBg`/`diffDelBg`), `config/sddm/` (wallpaper moved to `config/wallpapers/`), `hyprland.lua`'s header. Docs: PACKAGES.md's missing apps, SHELLS.md on DMS's layout pages |
| d84e6c4 | DMS's Hyprland Layout Overrides wrote an unloaded `layout.lua` and ran `hyprctl reload` on every regeneration (13 on 2026-11-05), dropping live session state. Explicit overrides now apply live over `hyprctl eval`; Auto/Off keep `hyprland.lua`'s values, and with none set DMS no longer reloads Hyprland. The unusable Xray toggles are hidden |
| 2cd7c44 | DMS's cursor page wrote an unloaded `cursor.lua` (then reloaded Hyprland); it now applies live like the layout page. Its Window Rules page wrote `windowrules.lua` that nothing loaded; `hyprland.lua` now loads it after its own rules (DMS reports them active) |
| 580f364 | The discontinued Wine-GE runner (`wine-ge-custom`, GE-Proton8-26) is gone; Lutris gets nixpkgs' GE-Proton (the Steam build) as a wine version, run through `umu-launcher` |
| 091eabe | S3: Apollo (pinned 0.4.7-alpha.1, its latest release) had CVE-2026-32253, a client-certificate validation bypass that let an untrusted client pass as paired. Apollo merged the fix to master but never released it; `gaming-streaming.nix` now applies it as a patch |
| 14f28ff | S5: Syncthing's port is tailnet-only on the laptop (open on home-desktop's LAN), the workstations dial each other by tailnet name, and global/local discovery, relays and UPnP router forwarding are off |
| 731ca18 | Style: `gaming-toggle.sh` runs with `set -uo pipefail` (not `-e`, on purpose — see its header), tested on both paths against stub tools. Zed's `claude-haiku-4-5` is the newest Haiku Zed offers, so no change |
| (2026-11-05) | S2: `.claude/settings.json` (public repo) no longer pre-approves `git *`, `nix *`, `python3 *`, `curl *` or `gh api *`; read-only `git`, `nix` and `gh run` subcommands replace them. The broad rules live in the gitignored `.claude/settings.local.json` on machines that want them |
| 2026-11-27 | S6 (with S4): the user was in three groups that each bypassed sudo's password. `podman` owns `/run/podman/podman.sock`, the rootful socket (`-v /:/host` → root); every container here is rootless, WinBoat's included, and the rootful store was empty. `libvirtd` is full `qemu:///system`, which can attach the raw disk to a VM; virt-manager now asks polkit for the admin password. `input` (S4) read every keystroke on every keyboard regardless of focus. All three are gone from `base.nix`, plus `kvm` (`/dev/kvm` is 0666). The NuPhy configurator's hidraw rule is uaccess now (`keyboards.nix`, a `59-nuphy.rules` package like Vial's), and `autoclick` runs theclicker through sudo |
| 2026-11-27 | S7: the Chrome Cast rule (`google-chrome.nix`) accepted UDP by *source* port 1900/5353 from any private address to **any** port, ahead of the final reject. A sender picks its own source port, so on any café/office network framework's tailnet-only UDP services (KDE Connect 1716, Syncthing 22000, lan-mouse 4242, LLMNR 5355) were reachable. Now limited to `--dport 32768:60999`, Chrome's ephemeral range |
| 2026-11-27 | S8: systemd-resolved answered and queried LLMNR on every link (spoofable on public wifi, Responder-style); `LLMNR = false` in `tailscale.nix`. MagicDNS and avahi cover name resolution |
| 2026-11-27 | S9: `.claude/settings.json` pre-approved `hyprctl *`, and `hyprctl dispatch exec` runs any command, skipping the permission prompt entirely. Narrowed to read-only subcommands (`monitors`, `clients`, `devices`, `getoption`, …, with and without `-j`); `nh os *` (switch to any flake) narrowed to `nh os build *`. `nixup *` stays — it switches this repo only and still needs sudo |

## 2. Verified on hardware — not bugs

Read from code and logs these looked plausible. On 2026-11-05 the user
confirmed all three work:

- Fingerprint unlock on the DMS lock screen. fprintd's "Device was already
  claimed" at each lock is noise.
- Nix Monitor's rebuild button (`nh os switch` with no terminal).
- The docked kanshi layout survives `hyprctl reload`, so the reload fallbacks
  in `dpms.sh` and `gaming-toggle.sh` need no `kanshictl reload` after them.

---

## 3. Open — security

### 🔴 S1 — Dead recipients and an unrotated password
Still open on 2026-11-27. `.sops.yaml` is clean, but `secrets/common.yaml`
hasn't been touched since 2026-09-28: it is still encrypted to the removed vm
key (`age1l4gy…`) and the old work-laptop key (`age16yfh…`), so either private
key decrypts the password hash, and that hash is therefore not a rotated one.
The old inline hash (`$y$j9T$2U13…`) is in the history of a **public** GitHub
repo, open to offline cracking. On home-desktop, where the admin key lives:
`sops updatekeys secrets/common.yaml`, `passwd` on both machines, then
`sops set` the new hash (command in TODO.md). With S6 fixed, the password is
again what stands between a user-level compromise and root.

### 🟡 S10 — home-desktop has no disk encryption or Secure Boot
It holds the most valuable keys in either repo: the admin age key
(`~/.config/sops/age/keys.txt`, which decrypts every secret here *and* in
nixos-homelab), the homelab's B2 prune key (`restic-maintenance.nix`), both
restic passwords and its Syncthing identity — all readable by anyone who boots
the machine from USB or takes the disk. Options: LUKS + TPM2 + Secure Boot like
framework at the next reinstall (disko can't add LUKS in place), or move the
admin key onto a hardware token now (age-plugin-yubikey), which also keeps it
away from user-level processes.

### ~~🟡 S11 — B2 versioning doesn't stop a key holder~~ — fixed 2026-12-02
**Confirmed from Backblaze's docs (2026-11-27).** Both restic files rely on "a
delete is a hide that lives 30 days". That holds for restic's own deletes,
which name no version. But B2's S3 `DeleteObject` *with* a `versionId`
"permanently deletes" that version, and native `b2_delete_file_version` needs
only `deleteFiles` — which every key here has (restic must delete its lock
files). So a stolen workstation key can list and erase every version of that
host's repository, and home-desktop's `restic/b2-prune` key the whole homelab
bucket. Bucket versioning plus the lifecycle rule doesn't help.

**Likely fix: Object Lock with a default retention period** (~30 days, mode
Governance, and no key gets `bypassGovernance`; Compliance can't be bypassed
even by the account owner). Enabling Object Lock alone locks nothing — the
default retention is what locks each new upload. Locked versions refuse a
permanent delete, but a delete without a version ID still adds a hide marker,
which recent write-ups report is all restic's S3 backend (0.13+) does: backup,
`forget` and `prune` succeed, the hidden versions stay stored (and billed)
until retention ends, then the lifecycle rule removes them. That would make
the "Object Lock breaks restic outright" comments in `restic.nix` and
`restic-maintenance.nix` stale — but nothing official confirms it, and older
restic-forum reports (0.12) say otherwise.

**Tested 2026-12-02 — the fix works.** The script passed 9/9 on a scratch
bucket (Object Lock, default retention **Compliance** 1 day, Read and Write
key scoped to the bucket): restic init, two backups, `forget --prune` and
`check` all succeeded; prune left 2 hide markers with 4 versions still stored;
a versionId delete was refused (AccessDenied), with and without
`--bypass-governance-retention`, and the version survived. Compliance rather
than Governance means D says nothing about whether a web-UI key carries
`bypassGovernance` — so use Compliance on the real buckets too: it's the mode
tested, and nobody, the account owner included, can erase a locked version.
Its cost is that nothing can be deleted early, which the 30-day lifecycle
rule already implies for anything restic deletes.

**Rolled out 2026-12-02:** Object Lock with default retention Compliance
30 days is on for `maxabbot-workstation-backup` and the homelab bucket;
nixos-homelab's docs and comments are updated to match. Objects written
before that stay unprotected until pruned or aged out. Left: delete the
scratch bucket and its key once its 1-day lock has run out (TODO.md).

Original plan, kept for the record: **run `docs/b2-object-lock-test.sh`** against a scratch bucket (Object
Lock, Governance, 1 day) with a read/write key lacking `bypassGovernance`. It
checks restic init/backup/forget --prune/check, that prune left hide markers,
and that versionId deletes — with and without the governance bypass — are
refused. If it passes: enable Object Lock + default retention on
`maxabbot-workstation-backup` and (in nixos-homelab) the homelab bucket, and
fix those comments. Lock can be enabled on an existing bucket but never
disabled, and covers only objects written afterwards, so old packs stay
unprotected until pruned or aged out. It doesn't cover a compromised B2
*account* — keep 2FA on it.

Sources: [B2 S3 DeleteObject](https://www.backblaze.com/apidocs/s3-delete-object),
[b2_delete_file_version](https://www.backblaze.com/b2/docs/b2_delete_file_version.html),
[B2 Object Lock](https://www.backblaze.com/docs/en/cloud-storage-object-lock),
[restic + B2 Object Lock guide](https://wardio.net/guides/restic-b2-object-lock/),
[restic forum, 2021](https://forum.restic.net/t/anyone-using-restic-with-b2-backblaze-and-object-locks/4277).

## 4. Open — bugs

None known.

## 5. Open — design

- ~~🟡 **No backups or snapshots.**~~ restic to B2 is live on both hosts
  (2026-11-26, `restic.nix`); local btrfs snapshots are still absent.
- 🔵 framework sends nearby wifi BSSIDs to BeaconDB every 10 minutes
  (`geoclue-iwd.nix`). Intended, and a privacy trade rather than a security
  hole.

## 6. Open — style

None known.

## 7. Open — docs

None known.

---

## What's in good shape

Both hosts evaluate and lint clean, and CI builds the patched DMS packages
whenever something they're built from changes. The layering is consistent: import composition for features, one option
module, and Home Manager gated on the compositor. Nearly every host-specific
workaround carries a comment explaining why. Secrets are on sops-nix, Secure
Boot and TPM unlock (with a PIN) are on for framework, sshd is off on both
hosts, framework's peer services are tailnet-only, `trusted-users` is root
alone, CUPS and the Syncthing GUI listen on localhost only, and the restic
units are sandboxed. The only secret ever committed in plaintext is the one
password hash (S1). Inputs are fresh; `apollo-flake`
tracks Apollo's last release, patched for its one known CVE. The confirmed bugs were all small; the larger risks left are
operational: the password rotation and dead sops recipients (S1), and an
unencrypted home-desktop holding the admin key (S10).
