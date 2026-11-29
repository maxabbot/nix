{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    # Slack bundles its own Electron, and 26.05's build lags far enough that
    # it's EOL (Slack 4.49: Electron 41) — unpatched Chromium rendering
    # untrusted messages and embeds. Unstable tracks upstream releases
    # (2026-11-27: Electron 43). Move back to the stable set once a release
    # branch carries a supported Electron.
    # Discord isn't here: home/max/discord.nix installs it, with Vencord, from
    # Nixcord's pinned upstream build.
    unstable.slack
    zoom-us
  ];
}
