# TODO

---

## Before deploying a new host

### Framework

Install prep and the full test list: [`docs/guides/framework-post-install.md`](docs/guides/framework-post-install.md).

### Hardware configuration

Both hosts have a real `hardware-configuration.nix` (framework's landed 2026-11-02). For a new host, generate it on first install:

```bash
sudo nixos-generate-config --root /mnt
cp /mnt/etc/nixos/hardware-configuration.nix hosts/<name>/hardware-configuration.nix
```

### Secrets

- Finish the sops move (config landed 2026-09-28, `hosts/common/optional/sops.nix`):
  - ~~Install each host's age key~~ — done: both hosts have `/var/lib/sops-nix/key.txt` (framework's confirmed against `.sops.yaml` 2026-11-26) and the staged `.bootstrap/` copies are deleted
  - ~~Rotate the password~~ — done on both hosts: framework 2026-12-01 (login password, keyring in Seahorse; LUKS passphrase and TPM PIN rotated too, though neither was exposed), home-desktop 2026-12-07 (`passwd`, Login keyring in Seahorse). `max-password-hash` in `secrets/common.yaml` is the new password (checked against it), so fresh installs no longer get the exposed one
  - ~~Back up the admin key~~ — done 2026-11-26: the admin key and both workstations' restic repo passwords are in the password manager
  - Drop the dead recipients from `secrets/common.yaml` (AUDIT.md S1, last step). It is still encrypted to the removed VM key (`age1l4gy…`) and the old work-laptop key (`age16yfh…`) — `.sops.yaml` only applies on create or `updatekeys`, so the 2026-12-07 `sops set` wrapped the new hash for them too. On home-desktop: `sops updatekeys -y secrets/common.yaml`, then `sops rotate -i secrets/common.yaml` (fresh data key, so the history copy's key can't open later versions), commit, and close S1 in AUDIT.md. No new password needed: it is four random words, and those keys would only yield its yescrypt hash
- Maybe: SSH into home-desktop (e.g. from framework). Undecided how — `sshKeys` in `custom.base` + `services.openssh`, or Tailscale SSH (no sshd, tailnet ACLs). Either way, populate `sshKeys` before enabling `services.openssh`

---

## Install (nixos-anywhere)

See [`docs/guides/nix-install.md`](docs/guides/nix-install.md) (check the target disk with `lsblk` first — on home-desktop `nvme0n1` is the Windows disk).

---

## Post-install checklist

A smoke test for a fresh install; framework's full list is in [`docs/guides/framework-post-install.md`](docs/guides/framework-post-install.md). Both current hosts have passed it.

All hosts:

- [ ] DMS greeter (dux-greeter) appears on the right monitor; logging in starts Hyprland
- [ ] DMS bar shows with Gruvbox colours; `Super+D` opens the launcher
- [ ] Gruvbox Material in GTK and Qt apps; kitty has the right font and colours
- [ ] `git log -p` pages through delta with the Gruvbox diff tints
- [ ] `nixup` rebuilds
- [ ] Night mode comes on at sunset (DMS)
- [ ] `notify-send test` shows a DMS notification
- [ ] `d ps` works (podman)
- [ ] Syncthing UI at `localhost:8384`, peers connected over the tailnet
- [ ] `sudo tailscale up --operator=max` done; sops secrets decrypt (`sudo ls /run/secrets` lists them)
- [ ] restic: first snapshot taken, `restic-home` restore tested
- [ ] Commit signing: `~/.ssh/git-signing.pub` added to GitHub as a Signing Key

home-desktop only:

- [ ] `nvidia-smi` shows the GPU
- [ ] Steam launches, Proton available
- [ ] Apollo UI at `https://localhost:47990`

---

## Up next

- [x] **Theming: Hyprland windows + DMS** — bring DMS in line with the Hyprland window styling; add transparency to DMS panels/popouts
- [x] **DMS Settings as a drop-down** instead of a window — done in 2ba26d8 (pinned under the bar, `hyprland.lua`)
- [x] **Fix DMS display settings**
- [x] **Cursor sharing with the framework (lan-mouse)** — working over the tailnet (confirmed 2026-11-10)
- [x] **Fix game mode** — the side screen stayed dark after leaving gaming mode; the exit path now kicks the outputs it parked with a DPMS off/on (2026-11-26)
- [x] **Fix `Super+Q` closing every instance** — should close only the focused window
- [x] **Backblaze B2 backups** of home-desktop and framework — `hosts/common/optional/restic.nix`, live on both hosts 2026-11-26: first snapshots taken and a restore tested on each (framework: 6.7 GiB, `~/Projects` restored and diffed clean). Nightly, monitored by healthchecks.io
- [ ] **Framework dbx: confirm fwupd applies the next one.** Setup Mode ("Erase all Secure Boot Settings") wiped the dbx; it was rebuilt by hand from LVFS's `DBXUpdate-20260707-x64.cab` (291 hashes). On 2026-11-27 fwupd reads it as `20260707` (it used to say `None`), flags it updatable, and 20260707 is LVFS's newest — so the next dbx should arrive through plain `fwupdmgr update`. Unconfirmed until one is published. Either way PCR 7 changes: unlock with the passphrase once, then re-enrol the TPM (`--wipe-slot=tpm2`). Manual fallback if fwupd fails: take the `.bin` from the LVFS cab (`gcab -x`), prefix the attributes `67 00 00 00` (signed for append — `27` is refused), `sudo dd` it to `/sys/firmware/efi/efivars/dbx-d719b2cb-3d3a-4596-a3bc-dad00e67656f` in one write, reboot
- [x] **Framework BIOS 3.04** — installed 2026-11-27 via `fwupdmgr update` (capsule-on-disk, so no fwupd EFI binary to sign, and Secure Boot didn't block it). Afterwards: 03.04 running, Secure Boot still enabled with the sbctl keys, dbx untouched (291 hashes, 20260707); TPM re-enrolled with a PIN afterwards
- [x] **Obsidian off EOL Electron** — unstable's 1.15.0 renders on Electron 43 (tested 2026-11-27); the Electron 42 hold and the last `permittedInsecurePackages` entry are gone. Since replaced by upstream's AppImage on its own Electron (`pkgs/obsidian-appimage/`)
- [x] **Hardware-test the 2026-12-01 clarity refactor** (all passed 2026-12-07) (AUDIT.md "Clarity pass") — paths that only run on real events:
  - [x] Gaming mode on/off (`Super+Shift+G`) on home-desktop (OK 2026-12-07): the portrait screen comes back lit (DPMS kick now via `dpms.sh`), and the wallpaper matches day/night (`hypr-wallpaper --force`)
  - [x] framework dock/undock (OK 2026-12-02): both externals light up (`dock-kick.sh` / `tv-fit.sh` now use `lib.sh`), and a newly connected screen gets a wallpaper (`wallpaper-fill.sh`)
  - [x] home-desktop: next `restic-check` / `restic-prune` run still pings healthchecks.io (OK 2026-12-07: start + success pings, 4 min 12 s) (scripts now from `restic-common.nix`)
- [ ] **Local AI first switch on home-desktop** — Ollama, ComfyUI, opencode (2026-12-02). The first switch needs the CUDA cache passed by hand, then the checks: [`docs/guides/local-ai.md`](docs/guides/local-ai.md). Fill in measured speeds there
- [ ] **Abliterated pentest models + agent** (added 2026-12-09) — abliterated Qwen 3.5 9B/35B-A3B in `loadModels` (`ollama.nix`), an opencode `pentest` agent and the `inscope` scope guard (`opencode.nix`, `pentest.nix`). Picked from benchmarks, not run yet:
  - [ ] `git push`, then `nixup` on both hosts (home-desktop pulls ~50 GB; `OLLAMA_HOST=home-desktop ollama list` to watch)
  - [ ] Try the `pentest` agent (Tab in opencode) against maxabbot.com; confirm active commands prompt and `inscope` gates correctly
  - [ ] Check tool calling works — if calls come out as raw JSON, it's the Qwen chat-template issue from the Purpleshift benchmark
  - [ ] Verify this opencode build honours the `bash` pattern-allowlist; if not, set `bash = "ask"` as a plain string
- [x] **C14: drop the DMS legacy-dir migration** (done 2026-12-07) — on home-desktop, check `~/.config/DankMaterialShell` and `~/.local/state/DankMaterialShell` are symlinks to `dms`; if so, delete `dmsLegacyDirsMove` (and `dmsLegacyDirsLink` unless something still uses the old path) from `modules/home/wm/dms.nix`
- [x] **B2 Object Lock (AUDIT.md S11)** — tested and on for both buckets 2026-12-02 (Compliance, 30 days)
- [x] **Delete the Object Lock scratch bucket and its key** — done 2026-12-03 (emptied version by version first; B2 won't delete a bucket with hidden versions left)
- [ ] **home-desktop: delete `/etc/nixos/.claude/settings.local.json`** after `git pull` — its rules moved into the tracked `.claude/settings.json` (bffa6fc, 2026-12-09), and the old broad `git *` / `nix *` / `python3 *` / `curl *` allows there would still apply on top
- [ ] **WinBoat back to stable** once a nixpkgs release ships it on a supported Electron (moved to unstable 2026-11-27: 26.05's build bundled EOL Electron). Discord (nixcord, `home/max/discord.nix`) and Obsidian (upstream AppImage) no longer come from nixpkgs

## Future improvements

- [x] **Secrets management** — sops-nix (2026-09-28); key install done; password rotation still pending on home-desktop, see Secrets above
- [x] **Commit signing** — SSH signing in `home/max/git.nix` (2026-12-01). Live on both hosts: framework (personal key on maxabbot, work key on maxp42) and home-desktop (its `git-signing.pub` on maxabbot; its commits show Verified on GitHub, checked 2026-12-08)
- [x] **Backups** — `restic` → Backblaze B2 (home-desktop + framework), live 2026-11-26
- [x] **Pin Stylix** — on `release-26.05` (2026-11-30); master's new Noctalia target broke eval on HM 26.05. Release-check overrides and the kmscon/regreet `disabledModules` workaround removed
- [x] **Decide what `plymouth.nix` is for** — imported on both hosts, with its own script theme (`config/plymouth/`; Stylix's plymouth target is off) instead of the adi1090x "spin" theme.
