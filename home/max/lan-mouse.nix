# lan-mouse — software KVM between home-desktop and the framework.
# Enabled per-host via the `lanMouse` hmArgs in flake.nix; the firewall port
# is opened by hosts/common/optional/lan-mouse.nix on the same hosts.
#
# The daemon is off at login: start it from the Control Center's Lan Mouse
# tile or `systemctl --user start lan-mouse`. With activateOnStartup in
# flake.nix (set on both hosts since the link was confirmed 2026-11-03), the
# peer is live as soon as the daemon is: pushing the cursor off the shared
# edge crosses over. The tile (or `systemctl --user stop lan-mouse`) turns it
# off again; the unit stops with the graphical session either way.
#
# If capture is ever stuck on the other machine, the release bind is the
# default: LeftCtrl+LeftShift+LeftMeta+LeftAlt pressed together.
{
  lib,
  pkgs,
  # Defaulted in flake.nix sharedHmArgs — a `? {...}` default here would be
  # ignored (the module system resolves args before signature defaults apply).
  lanMouse,
  # The port hosts/common/optional/lan-mouse.nix opens (and passes in).
  lanMousePort,
  ...
}:
{
  config = lib.mkIf lanMouse.enable {
    home.packages = [ pkgs.lan-mouse ];

    # lan-mouse resolves hostnames with its own DNS client (reads
    # resolv.conf directly, bypassing NSS), so avahi/.local names won't work —
    # and in practice it came back empty for the bare MagicDNS name too
    # (`ips: []` in `lan-mouse -f cli` → `list`), leaving the link to time
    # out. lanMouse.ips in flake.nix pins the peers' tailnet addresses.
    xdg.configFile."lan-mouse/config.toml".source =
      (pkgs.formats.toml { }).generate "lan-mouse-config.toml"
        {
          port = lanMousePort;
          ${lanMouse.position} = {
            hostname = lanMouse.peer;
            activate_on_startup = lanMouse.activateOnStartup or false;
            # Clipboard hand-off: when the cursor crosses to the peer, push this
            # machine's clipboard to it over KDE Connect (productivity.nix —
            # tailnet-only on the laptop; device name = hostname).
            # Fails soft (logged by the daemon) if the peer isn't paired yet.
            enter_hook = "${lib.getExe' pkgs.kdePackages.kdeconnect-kde "kdeconnect-cli"} --send-clipboard --name ${lanMouse.peer}";
          }
          // lib.optionalAttrs (lanMouse ? ips) { inherit (lanMouse) ips; };
        };

    # Mirrors the upstream service/lan-mouse.service unit, minus its
    # WantedBy=graphical-session.target — started on demand only (the tile).
    systemd.user.services.lan-mouse = {
      Unit = {
        Description = "Lan Mouse input sharing daemon";
        After = [ "graphical-session.target" ];
        BindsTo = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${lib.getExe pkgs.lan-mouse} --daemon";
        Restart = "on-failure";
      };
    };
  };
}
