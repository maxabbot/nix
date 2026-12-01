# home/max/desktop.nix — launcher entries hidden from the app menu.
#
# Apollo (gaming-streaming.nix, home-desktop) ships Sunshine's desktop entries
# under its upstream names; the streaming host runs as a service and is
# managed from its web UI, so the launcher only offers dead "start Sunshine"
# items. Harmless where Apollo isn't installed.
_: {
  xdg.desktopEntries = {
    sunshine = {
      name = "Sunshine";
      noDisplay = true;
      exec = "sunshine";
    };
    "dev.lizardbyte.app.Sunshine" = {
      name = "Sunshine";
      noDisplay = true;
      exec = "sunshine";
    };
    "dev.lizardbyte.app.Sunshine.terminal" = {
      name = "Sunshine (terminal)";
      noDisplay = true;
      exec = "sunshine";
    };
  };

  # Night light is DMS's Night Mode (modules/home/wm/dms.nix), not gammastep.
}
